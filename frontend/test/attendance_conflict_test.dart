// 23/11 (C6) — two devices on one attendance session. The fake server below implements versions,
// filters, paging and the per-student merge (expected status) exactly like AttendanceService.save.
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:lms_mobile_app/models/teaching.dart';
import 'package:lms_mobile_app/screens/gon/attendance_gon.dart';

import 'support/mock_api.dart';

http.Response _json(Object body, [int status = 200]) => http.Response.bytes(
  utf8.encode(jsonEncode(body)),
  status,
  headers: {'content-type': 'application/json; charset=utf-8'},
);

class _Server {
  int version = 1;
  String status = 'DRAFT';
  final Map<int, String?> marks = {for (var i = 1; i <= 4; i++) i: null};
  final writes = <Map<String, dynamic>>[];
  final done = <String>{};
  bool offline = false;

  Map<String, dynamic> session() => {
    'sessionId': 7,
    'courseId': 99,
    'date': '2026-11-23',
    'status': status,
    'version': version,
    'isTest': true,
  };

  Map<String, dynamic> counts() => {
    'total': marks.length,
    'present': marks.values.where((s) => s == 'PRESENT').length,
    'late': marks.values.where((s) => s == 'LATE').length,
    'excused': marks.values.where((s) => s == 'EXCUSED').length,
    'absent': marks.values.where((s) => s == 'ABSENT').length,
    'unmarked': marks.values.where((s) => s == null).length,
  };

  /// What device B does: a normal save at the current version.
  void otherDeviceSets(int user, String? status) {
    marks[user] = status;
    version++;
  }

  MockClient client() => MockClient((r) async {
    if (r.method != 'GET') {
      if (offline) throw http.ClientException('mất kết nối');
      final body = jsonDecode(r.body) as Map<String, dynamic>;
      writes.add(body);
      if (done.contains(body['requestId'])) {
        return _json({
          'session': session(),
          'counts': counts(),
          'replayed': true,
        });
      }
      final merge = body['merge'] == true;
      if (body['version'] != version && !merge) {
        return _json({
          'status': 409,
          'code': 'VERSION_CONFLICT',
          'currentVersion': version,
        }, 409);
      }
      final list = (body['marks'] as List).cast<Map<String, dynamic>>();
      final conflicts = [
        for (final m in list)
          if (m['expected'] != null &&
              (marks[m['userId']] ?? 'UNMARKED') != m['expected'] &&
              marks[m['userId']] != m['status'])
            {
              'userId': m['userId'],
              'expected': m['expected'],
              'current': marks[m['userId']] ?? 'UNMARKED',
              'mine': m['status'] ?? 'UNMARKED',
            },
      ];
      if (conflicts.isNotEmpty) {
        return _json({
          'status': 409,
          'code': 'MARK_CONFLICT',
          'currentVersion': version,
          'conflicts': conflicts,
        }, 409);
      }
      for (final m in list) {
        marks[m['userId'] as int] = m['status'] as String?;
      }
      version++;
      done.add(body['requestId'] as String);
      return _json({
        'session': session(),
        'counts': counts(),
        'changed': list.length,
        'replayed': false,
      });
    }
    final status = r.url.queryParameters['status'];
    final rows = [
      for (final e in marks.entries)
        if (status == null ||
            (status == 'UNMARKED' ? e.value == null : e.value == status))
          {
            'userId': e.key,
            'student_code': '${2290000 + e.key}',
            'status': e.value,
          },
    ];
    final offset = int.tryParse(r.url.queryParameters['offset'] ?? '') ?? 0;
    final limit = int.tryParse(r.url.queryParameters['limit'] ?? '') ?? 100;
    return _json({
      'session': session(),
      'counts': counts(),
      'rosterDrift': {'added': 0, 'removed': 0},
      'total': rows.length,
      'offset': offset,
      'limit': limit,
      'items': rows.skip(offset).take(limit).toList(),
    });
  });
}

void main() {
  late _Server server;
  setUp(() => server = _Server());

  Future<void> open(WidgetTester tester) async {
    tester.view.physicalSize = const Size(390, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        home: AttendanceSessionScreen(
          api: testApi(client: server.client()),
          sessionId: 7,
          cls: const TeachingClass(courseId: 99, name: 'Lớp thử'),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('A edits at v1, B saves the same student (v2), A changes the '
      'filter and gets v2, A saves: B is not overwritten; A is asked', (
    tester,
  ) async {
    await open(tester);
    await tester.tap(find.byKey(const Key('mark-1-PRESENT')));
    await tester.tap(find.byKey(const Key('mark-2-LATE')));
    await tester.pump();
    expect(find.text('Chưa lưu: 2 thay đổi'), findsOneWidget);

    server.otherDeviceSets(1, 'ABSENT'); // device B, version 2

    // Filter change reloads the list with version 2: changes kept, conflict visible on the row.
    await tester.tap(find.byKey(const Key('session-filter-all')));
    await tester.pumpAndSettle();
    expect(find.text('Chưa lưu: 2 thay đổi'), findsOneWidget);
    expect(find.byKey(const Key('elsewhere-1')), findsOneWidget);
    expect(find.textContaining('Nơi khác vừa lưu: Vắng'), findsOneWidget);

    await tester.tap(find.byKey(const Key('session-save')));
    await tester.pumpAndSettle();
    final first = server.writes.first;
    expect(first['version'], 1, reason: 'the version the changes were made on');
    expect(first['merge'], isTrue);
    expect(
      server.marks[1],
      'ABSENT',
      reason: 'nothing written while unresolved',
    );
    expect(server.marks[2], isNull);
    expect(find.byKey(const Key('mark-conflict-dialog')), findsOneWidget);
    expect(
      find.text('Nơi khác đã lưu: Vắng\nBạn chọn: Có mặt'),
      findsOneWidget,
    );

    // Default = keep B's result; A's other change is saved.
    await tester.tap(find.byKey(const Key('conflict-apply')));
    await tester.pumpAndSettle();
    expect(server.marks[1], 'ABSENT');
    expect(server.marks[2], 'LATE');
    expect(find.text('Đã lưu'), findsOneWidget);
  });

  testWidgets('A chooses its own value for the conflicting student: applied '
      'knowingly; a third change elsewhere is caught again', (tester) async {
    await open(tester);
    await tester.tap(find.byKey(const Key('mark-1-PRESENT')));
    await tester.pump();
    server.otherDeviceSets(1, 'ABSENT');
    await tester.tap(find.byKey(const Key('session-save')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('conflict-mine-1')));
    await tester.pump();
    await tester.tap(find.byKey(const Key('conflict-apply')));
    await tester.pumpAndSettle();
    expect(server.marks[1], 'PRESENT');
    final last = server.writes.last;
    expect((last['marks'] as List).single['expected'], 'ABSENT');
  });

  testWidgets('B changed another student only: A saves without a dialog and '
      'keeps B', (tester) async {
    await open(tester);
    await tester.tap(find.byKey(const Key('mark-2-LATE')));
    await tester.pump();
    server.otherDeviceSets(3, 'EXCUSED');
    await tester.tap(find.byKey(const Key('session-save')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('mark-conflict-dialog')), findsNothing);
    expect(server.marks[2], 'LATE');
    expect(server.marks[3], 'EXCUSED');
  });

  testWidgets('both devices chose the same value: not a conflict', (
    tester,
  ) async {
    await open(tester);
    await tester.tap(find.byKey(const Key('mark-1-ABSENT')));
    await tester.pump();
    server.otherDeviceSets(1, 'ABSENT');
    await tester.tap(find.byKey(const Key('session-filter-all')));
    await tester.pumpAndSettle();
    expect(find.text('Đã lưu'), findsOneWidget, reason: 'nothing left to save');
  });

  testWidgets('network lost while saving: not reported as saved; retry with '
      'the same request id does not write twice', (tester) async {
    await open(tester);
    await tester.tap(find.byKey(const Key('mark-4-PRESENT')));
    await tester.pump();
    server.offline = true;
    await tester.tap(find.byKey(const Key('session-save')));
    await tester.pumpAndSettle();
    expect(find.text('Chưa lưu: 1 thay đổi'), findsOneWidget);
    expect(find.textContaining('Đã lưu 1'), findsNothing);
    server.offline = false;
    await tester.tap(find.byKey(const Key('session-save')));
    await tester.pumpAndSettle();
    expect(server.marks[4], 'PRESENT');
    expect(server.version, 2, reason: 'one write only');
    expect(find.text('Đã lưu'), findsOneWidget);
  });

  testWidgets('"Để sau" keeps the changes unsaved and the original base', (
    tester,
  ) async {
    await open(tester);
    await tester.tap(find.byKey(const Key('mark-1-PRESENT')));
    await tester.pump();
    server.otherDeviceSets(1, 'ABSENT');
    await tester.tap(find.byKey(const Key('session-save')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('conflict-later')));
    await tester.pumpAndSettle();
    expect(find.text('Chưa lưu: 1 thay đổi'), findsOneWidget);
    expect(server.marks[1], 'ABSENT');
    // Saving again asks again (never overwrites silently).
    await tester.tap(find.byKey(const Key('session-save')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('mark-conflict-dialog')), findsOneWidget);
  });

  testWidgets('finalised session: edit asks a reason, saves it, no framework '
      'error when the dialog closes (seen on the emulator 24/11)', (
    tester,
  ) async {
    server.status = 'FINAL';
    await open(tester);
    await tester.tap(find.byKey(const Key('mark-2-EXCUSED')));
    await tester.pump();
    await tester.tap(find.byKey(const Key('session-save')));
    await tester.pumpAndSettle();
    expect(find.text('Sửa buổi đã chốt'), findsOneWidget);
    await tester.enterText(
      find.byKey(const Key('reason-field')),
      'Có giấy phép',
    );
    await tester.tap(find.byKey(const Key('reason-ok')));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(server.writes.single['reason'], 'Có giấy phép');
    expect(server.marks[2], 'EXCUSED');
  });
}
