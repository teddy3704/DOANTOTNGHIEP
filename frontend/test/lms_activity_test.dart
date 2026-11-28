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
