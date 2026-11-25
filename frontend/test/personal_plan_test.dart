// 23/11 (D3) — personal plan journey: from a task → day/minutes → saved → shown with its LMS link →
// edited → ticked (≠ submitted on the LMS) → deleted; duplicates asked; personal study items.
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:lms_mobile_app/screens/student/student_task_center_screen.dart';
import 'package:lms_mobile_app/screens/student/study_plan_screen.dart';

import 'support/mock_api.dart';

http.Response _json(Object body, [int status = 200]) => http.Response.bytes(
  utf8.encode(jsonEncode(body)),
  status,
  headers: {'content-type': 'application/json; charset=utf-8'},
);

String _d(DateTime d) =>
    '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

/// Small stand-in for StudyPlanService with the same rules for duplicates and links.
class _PlanServer {
  final today = DateTime.now();
  final items = <Map<String, dynamic>>[];
  final requests = <String>[];
  var nextId = 100;
  final due = DateTime.now().add(const Duration(days: 3));

  Map<String, dynamic> lmsOf(Map<String, dynamic> i) => i['sourceId'] == 5
      ? {
          'lmsLinked': true,
          'lms': {
            'due': due.millisecondsSinceEpoch ~/ 1000,
            'done': false,
            'courseModuleId': 905,
          },
        }
      : {};

  Map<String, dynamic> week() => {
    'today': _d(today),
    'dailyMinutes': 60,
    'personalItems': true,
    'days': [
      for (var i = 0; i < 7; i++)
        {
          'date': _d(today.add(Duration(days: i))),
          'items': [
            for (final it in items)
              if (it['date'] == _d(today.add(Duration(days: i))))
                {...it, ...lmsOf(it)},
          ],
        },
    ],
  };

  MockClient client() => MockClient((r) async {
    final p = r.url.path;
    requests.add('${r.method} ${p.split('/api/v1').last}');
    if (p.endsWith('/tasks')) {
      return _json([
        {
          'source_id': 5,
          'courseid': 13,
          'course_name': 'Kiểm thử phần mềm',
          'title': 'Bài tập 2',
          'task_type': 'assignment',
          'task_status': 'pending',
          'source_status': 'new',
          'coursemoduleid': 905,
          'due_time': due.millisecondsSinceEpoch ~/ 1000,
        },
      ]);
    }
    if (p.endsWith('/courses')) {
      return _json([
        {'courseid': 13, 'course_name': 'Kiểm thử phần mềm'},
      ]);
    }
    if (r.method == 'POST' && p.endsWith('/study-plan/items')) {
      final b = jsonDecode(r.body) as Map<String, dynamic>;
      if (b['sourceType'] != 'custom') {
        final days = [
          for (final it in items)
            if (it['sourceId'] == b['sourceId'] && it['status'] == 'planned')
              it['date'],
        ];
        if (days.contains(b['date'])) {
          return _json({
            'status': 409,
            'code': 'PLAN_DUPLICATE_SAME_DAY',
            'days': days,
          }, 409);
        }
        if (days.isNotEmpty && b['allowAnotherDay'] != true) {
          return _json({
            'status': 409,
            'code': 'PLAN_ALREADY_PLANNED',
            'days': days,
          }, 409);
        }
      }
      final it = {
        'id': nextId++,
        'date': b['date'],
        'courseId': b['sourceType'] == 'custom' ? b['courseId'] : 13,
        'sourceType': b['sourceType'],
        'sourceId': b['sourceId'],
        'title': b['sourceType'] == 'custom' ? b['title'] : 'Bài tập 2',
        'minutes': b['minutes'],
        'status': 'planned',
        'origin': 'manual',
        'note': ?b['note'],
      };
      items.add(it);
      return _json({...it, ...lmsOf(it)});
    }
    final edit = RegExp(r'/study-plan/items/(\d+)$').firstMatch(p);
    if (edit != null) {
      final it = items.firstWhere((i) => i['id'] == int.parse(edit.group(1)!));
      if (r.method == 'DELETE') {
        items.remove(it);
        return http.Response('', 204);
      }
      final b = jsonDecode(r.body) as Map<String, dynamic>;
      it['date'] = b['date'] ?? it['date'];
      it['minutes'] = b['minutes'] ?? it['minutes'];
      final note = b['note'] as String?;
      if (note == null || note.isEmpty) {
        it.remove('note');
      } else {
        it['note'] = note;
      }
      return _json({...it, ...lmsOf(it)});
    }
    final status = RegExp(r'/study-plan/items/(\d+)/status$').firstMatch(p);
    if (status != null) {
      final it = items.firstWhere(
        (i) => i['id'] == int.parse(status.group(1)!),
      );
      it['status'] = (jsonDecode(r.body) as Map)['status'];
      return _json({...it, ...lmsOf(it)});
    }
    if (p.endsWith('/study-plan')) return _json(week());
    return _json({});
  });
}

void main() {
  late _PlanServer server;
  setUp(() => server = _PlanServer());

  void phone(WidgetTester tester) {
    tester.view.physicalSize = const Size(390 * 3, 900 * 3);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
  }

  testWidgets('task → add to plan (day, minutes, note) → "Xem" opens that '
      'day with the LMS due; second add on another day asks first', (
    tester,
  ) async {
    phone(tester);
    final api = testApi(client: server.client());
    await tester.pumpWidget(
      MaterialApp(home: StudentTaskCenterScreen(api: api)),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('task-plan-assignment-5')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('plan-task-title')), findsOneWidget);
    expect(find.textContaining('Hạn trên LMS'), findsOneWidget);
    final tomorrow = server.today.add(const Duration(days: 1));
    await tester.tap(find.byKey(Key('plan-day-${tomorrow.day}')));
    await tester.tap(find.byKey(const Key('plan-min-90')));
    await tester.enterText(find.byKey(const Key('plan-note')), 'Làm câu 1-3');
    await tester.tap(find.byKey(const Key('plan-sheet-save')));
    await tester.pumpAndSettle();
    expect(server.items.single['date'], _d(tomorrow));
    expect(server.items.single['minutes'], 90);
    expect(server.items.single['note'], 'Làm câu 1-3');
    expect(server.items.single['sourceId'], 5);
    expect(find.textContaining('Đã thêm vào kế hoạch'), findsOneWidget);
    expect(find.textContaining('Trong kế hoạch: Ngày mai'), findsOneWidget);

    // Again, another day: asked, then added only after confirming.
    await tester.tap(find.byKey(const Key('task-plan-assignment-5')));
    await tester.pumpAndSettle();
    final later = server.today.add(const Duration(days: 2));
    await tester.tap(find.byKey(Key('plan-day-${later.day}')));
    await tester.tap(find.byKey(const Key('plan-sheet-save')));
    await tester.pumpAndSettle();
    expect(find.text('Việc này đã có trong kế hoạch'), findsOneWidget);
    expect(server.items, hasLength(1));
    await tester.tap(find.byKey(const Key('plan-add-another')));
    await tester.pumpAndSettle();
    expect(server.items, hasLength(2));

    // Same day again: refused, the sheet stays open with the message, nothing typed is lost.
    await tester.tap(find.byKey(const Key('task-plan-assignment-5')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(Key('plan-day-${tomorrow.day}')));
    await tester.enterText(find.byKey(const Key('plan-note')), 'ghi chú');
    await tester.tap(find.byKey(const Key('plan-sheet-save')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('plan-sheet-error')), findsOneWidget);
    expect(find.text('ghi chú'), findsOneWidget);
    expect(server.items, hasLength(2));
  });

  testWidgets('plan: item shows its LMS due and "Bạn thêm"; edit moves it; '
      'tick = studied, not submitted; delete removes it', (tester) async {
    phone(tester);
    final tomorrow = server.today.add(const Duration(days: 1));
    server.items.add({
      'id': 1,
      'date': _d(tomorrow),
      'courseId': 13,
      'sourceType': 'assign',
      'sourceId': 5,
      'title': 'Bài tập 2',
      'minutes': 60,
      'status': 'planned',
      'origin': 'manual',
    });
    final api = testApi(client: server.client());
    await tester.pumpWidget(
      MaterialApp(
        home: StudyPlanScreen(api: api, initialDate: tomorrow),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.textContaining('Bạn thêm'), findsOneWidget);
    // 23/11 (emulator): the options menu must be its own accessibility node, not merged into the checkbox.
    expect(
      find.descendant(
        of: find.byType(CheckboxListTile),
        matching: find.byType(PopupMenuButton<String>),
      ),
      findsNothing,
    );
    expect(find.byTooltip('Tùy chọn'), findsOneWidget);
    // Day chips are buttons a screen reader can activate (not only a label).
    final chip = tester.getSemantics(
      find.bySemanticsLabel(RegExp(r'trong kế hoạch$')).first,
    );
    expect(chip.getSemanticsData().hasAction(SemanticsAction.tap), isTrue);
    expect(find.textContaining('Chưa nộp trên LMS · hạn'), findsOneWidget);

    // Edit: move to the day after.
    await tester.tap(find.byTooltip('Tùy chọn'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('plan-edit-1')));
    await tester.pumpAndSettle();
    final next = server.today.add(const Duration(days: 2));
    await tester.tap(find.byKey(Key('plan-day-${next.day}')));
    await tester.tap(find.byKey(const Key('plan-min-45')));
    await tester.tap(find.byKey(const Key('plan-sheet-save')));
    await tester.pumpAndSettle();
    expect(server.items.single['date'], _d(next));
    expect(server.items.single['minutes'], 45);
    expect(find.byKey(const Key('plan-item-1')), findsOneWidget);

    // Tick = studied; the LMS line still shows the deadline (not "submitted").
    await tester.tap(find.byKey(const Key('plan-item-1')));
    await tester.pumpAndSettle();
    expect(server.items.single['status'], 'done');
    expect(find.textContaining('Đã học'), findsWidgets);
    expect(find.textContaining('Chưa nộp trên LMS · hạn'), findsOneWidget);
    expect(find.textContaining('Đã nộp bài trên LMS'), findsNothing);
    await tester.tap(find.byKey(const Key('plan-item-1')));
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('Tùy chọn'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('plan-delete-1')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('plan-delete-ok')));
    await tester.pumpAndSettle();
    expect(server.items, isEmpty);
    expect(find.text('Đã xóa khỏi kế hoạch'), findsOneWidget);
  });

  testWidgets('personal study item: title required, course optional, keyboard '
      'does not hide the save button', (tester) async {
    phone(tester);
    final api = testApi(client: server.client());
    await tester.pumpWidget(MaterialApp(home: StudyPlanScreen(api: api)));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('plan-add')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('plan-sheet-save')));
    await tester.pumpAndSettle();
    expect(find.text('Hãy nhập nội dung cần học.'), findsOneWidget);
    expect(server.items, isEmpty);
    tester.view.viewInsets = const FakeViewPadding(bottom: 300 * 3);
    await tester.enterText(find.byKey(const Key('plan-title')), 'Ôn chương 3');
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.byKey(const Key('plan-sheet-save')));
    await tester.tap(find.byKey(const Key('plan-sheet-save')));
    await tester.pumpAndSettle();
    expect(server.items.single['title'], 'Ôn chương 3');
    expect(server.items.single['sourceType'], 'custom');
    expect(find.text('Ôn chương 3'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
