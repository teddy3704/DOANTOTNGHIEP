// 27/11 (C3, C5): hoạt động trên LMS từ nhật ký + nhóm sinh viên. Chỉ số tham khảo, luôn kèm ngày xuất dữ liệu;
// không có dữ liệu thì nói "Chưa có dữ liệu truy cập" (không hiện 0); máy chủ không có nhật ký (v3) thì không hiện gì.
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:lms_mobile_app/models/teaching.dart';
import 'package:lms_mobile_app/screens/gon/teacher_classes_gon.dart';
import 'package:lms_mobile_app/widgets/lms_activity_widgets.dart';

import 'support/mock_api.dart';

http.Response _json(Object body) => http.Response.bytes(
  utf8.encode(jsonEncode(body)),
  200,
  headers: {'content-type': 'application/json; charset=utf-8'},
);

const _base = {
  'available': true,
  'asOf': '2026-11-12',
  'note': 'Chỉ số tham khảo, không tính vào mức cảnh báo',
};

Widget _host(Widget w) => MaterialApp(
  home: Scaffold(body: ListView(children: [w])),
);

void main() {
  testWidgets(
    'sinh viên: lần cuối vào học phần + ngày xuất dữ liệu + ghi chú tham khảo',
    (tester) async {
      final api = testApi(
        client: MockClient(
          (r) async => _json({
            ..._base,
            'hasData': true,
            'daysSinceLastAccess': 3,
            'activeDays14': 5,
          }),
        ),
      );
      await tester.pumpWidget(
        _host(StudentLmsActivityLine(api: api, courseId: 7)),
      );
      await tester.pumpAndSettle();
      expect(
        find.text('Lần cuối bạn vào học phần này: 3 ngày trước'),
        findsOneWidget,
      );
      expect(
        find.textContaining('Tính đến ngày xuất dữ liệu 12/11/2026'),
        findsOneWidget,
      );
      expect(
        find.textContaining('Chỉ số tham khảo, không tính vào mức cảnh báo'),
        findsOneWidget,
      );
    },
  );

  testWidgets('không có sự kiện: "Chưa có dữ liệu truy cập", không hiện 0', (
    tester,
  ) async {
    final api = testApi(
      client: MockClient((r) async => _json({..._base, 'hasData': false})),
    );
    await tester.pumpWidget(
      _host(StudentLmsActivityLine(api: api, courseId: 7)),
    );
    await tester.pumpAndSettle();
    expect(find.text('Chưa có dữ liệu truy cập'), findsOneWidget);
    expect(find.textContaining('0 ngày'), findsNothing);
  });

  testWidgets('máy chủ không có nhật ký (v3) hoặc lỗi: không hiện gì', (
    tester,
  ) async {
    final api = testApi(
      client: MockClient((r) async => _json({'available': false})),
    );
    await tester.pumpWidget(
      _host(StudentLmsActivityLine(api: api, courseId: 7)),
    );
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('lms-activity-student')), findsNothing);
    final failing = testApi(
      client: MockClient((r) async => http.Response('', 500)),
    );
    await tester.pumpWidget(
      _host(TeacherLmsActivityCard(api: failing, courseId: 7, studentId: 9)),
    );
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('lms-activity-teacher')), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'giảng viên: chip nhóm, chỉ số, biểu đồ tuần, đúng đường dẫn lớp/sinh viên',
    (tester) async {
      Uri? called;
      final api = testApi(
        client: MockClient((r) async {
          called = r.url;
          return _json({
            ..._base,
            'hasData': true,
            'daysSinceLastAccess': 15,
            'activeDays14': 0,
            'resourceViews': 12,
            'assignmentViews': 4,
            'weekly': [
              {'weekStart': '2026-10-26', 'events': 8},
              {'weekStart': '2026-11-02', 'events': 0},
              {'weekStart': '2026-11-09', 'events': 3},
            ],
            'groups': ['Nhóm 12'],
          });
        }),
      );
      await tester.pumpWidget(
        _host(TeacherLmsActivityCard(api: api, courseId: 7, studentId: 9)),
      );
      await tester.pumpAndSettle();
      expect(
        called?.path,
        endsWith('/teachers/$mockTeacherId/classes/7/students/9/lms-activity'),
      );
      expect(find.text('Nhóm 12'), findsOneWidget);
      expect(find.textContaining('15 ngày trước'), findsOneWidget);
      expect(find.byKey(const Key('lms-weekly-bars')), findsOneWidget);
      expect(
        find.bySemanticsLabel(RegExp('3 tuần, tổng 11 hoạt động')),
        findsOneWidget,
      );
    },
  );

  testWidgets('01/12: chạm một cột tuần hiện ngày nào sinh viên vào học', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(400, 1200);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final api = testApi(
      client: MockClient(
        (r) async => _json({
          ..._base,
          'hasData': true,
          'daysSinceLastAccess': 0,
          'activeDays14': 3,
          'resourceViews': 2,
          'assignmentViews': 1,
          'weekly': [
            {'weekStart': '2026-11-02', 'events': 7},
            {'weekStart': '2026-11-09', 'events': 3},
          ],
          'daily': [
            {
              'date': '2026-11-03',
              'events': 5,
              'firstAt': '08:12',
              'lastAt': '10:45',
            },
            {
              'date': '2026-11-05',
              'events': 2,
              'firstAt': '21:00',
              'lastAt': '21:00',
            },
            {
              'date': '2026-11-12',
              'events': 3,
              'firstAt': '19:50',
              'lastAt': '20:30',
            },
          ],
          'groups': [],
        }),
      ),
    );
    await tester.pumpWidget(
      _host(TeacherLmsActivityCard(api: api, courseId: 7, studentId: 9)),
    );
    await tester.pumpAndSettle();
    expect(
      find.text('Chạm vào một cột để xem sinh viên vào học ngày nào.'),
      findsOneWidget,
    );
    await tester.tap(find.byKey(const Key('lms-week-0')));
    await tester.pumpAndSettle();
    expect(find.text('Tuần 02/11 – 08/11'), findsOneWidget);
    expect(find.text('7 hoạt động · vào học 2/7 ngày'), findsOneWidget);
    expect(find.text('Thứ Ba 03/11'), findsOneWidget);
    expect(find.text('5 hoạt động · 08:12–10:45'), findsOneWidget);
    expect(find.text('2 hoạt động · lúc 21:00'), findsOneWidget);
    expect(find.text('Không vào học'), findsNWidgets(5));
    await tester.tapAt(const Offset(200, 20));
    await tester.pumpAndSettle();
    // Tuần cuối: ngày sau mốc dữ liệu (12/11) không bị coi là "Không vào học".
    await tester.tap(find.byKey(const Key('lms-week-1')));
    await tester.pumpAndSettle();
    expect(find.text('3 hoạt động · vào học 1/4 ngày'), findsOneWidget);
    expect(find.text('Sau ngày xuất dữ liệu'), findsNWidgets(3));
    expect(find.text('Không vào học'), findsNWidgets(3));
    expect(tester.takeException(), isNull);
  });

  testWidgets('chi tiết lớp: số SV không vào ≥ 14 ngày', (tester) async {
    final api = testApi(
      client: MockClient(
        (r) async => _json({
          ..._base,
          'students': 40,
          'noData': 2,
          'inactive': 6,
          'inactiveDays': 14,
          'hasGroups': true,
        }),
      ),
    );
    await tester.pumpWidget(_host(ClassLmsActivityLine(api: api, courseId: 7)));
    await tester.pumpAndSettle();
    expect(
      find.text('6 sinh viên không vào học phần từ 14 ngày trở lên'),
      findsOneWidget,
    );
    expect(find.text('2 sinh viên chưa có dữ liệu truy cập'), findsOneWidget);
  });

  for (final lmsGroups in [true, false]) {
    testWidgets(
      'danh sách lớp: lựa chọn "Nhóm" chỉ khi học phần có nhóm ($lmsGroups)',
      (tester) async {
        final seen = <String>[];
        final api = testApi(
          client: MockClient((r) async {
            seen.add(r.url.queryParameters['groupBy'] ?? '');
            final byLms = r.url.queryParameters['groupBy'] == 'lmsgroup';
            return _json({
              'classTotal': 3,
              'total': 3,
              'offset': 0,
              'groupBy': byLms ? 'lmsgroup' : 'cohort',
              'lmsGroups': lmsGroups,
              'groups': byLms
                  ? [
                      {'key': 'Nhóm 1', 'label': 'Nhóm 1', 'students': 2},
                      {'key': '_none', 'label': 'Chưa vào nhóm', 'students': 1},
                    ]
                  : [
                      {'key': '_none', 'label': 'Chưa xác định', 'students': 3},
                    ],
              'items': [
                {'userId': 1, 'student_code': '2212001'},
                {'userId': 2, 'student_code': '2212002'},
                {'userId': 3, 'student_code': '2212003'},
              ],
            });
          }),
        );
        await tester.pumpWidget(
          MaterialApp(
            home: ClassStudentsScreen(
              api: api,
              cls: const TeachingClass(courseId: 99, name: 'Lớp thử'),
            ),
          ),
        );
        await tester.pumpAndSettle();
        final seg = find.byKey(const Key('students-groupby-lms'));
        expect(seg, lmsGroups ? findsOneWidget : findsNothing);
        if (lmsGroups) {
          await tester.tap(seg);
          await tester.pumpAndSettle();
          expect(seen.last, 'lmsgroup');
          expect(find.text('Nhóm 1 (2)'), findsOneWidget);
          expect(find.text('Chưa vào nhóm (1)'), findsOneWidget);
        }
      },
    );
  }
}
