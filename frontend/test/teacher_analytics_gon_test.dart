import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:lms_mobile_app/core/app_features.dart';
import 'package:lms_mobile_app/screens/gon/notification_bell.dart';
import 'package:lms_mobile_app/screens/gon/teacher_analytics_gon.dart';
import 'package:lms_mobile_app/screens/teacher/teacher_main_screen.dart';
import 'package:lms_mobile_app/widgets/async_tab.dart';

import 'support/mock_api.dart';

/// 17/11 (owner): phân tích lớp của giảng viên có lại trong bản gọn, trình bày gọn như bên sinh viên.
http.Response _json(Object body, [int status = 200]) => http.Response.bytes(
  utf8.encode(jsonEncode(body)),
  status,
  headers: {'content-type': 'application/json; charset=utf-8'},
);

Map<String, dynamic> _student(int id, String code, String group, int overdue) =>
    {
      'userid': id,
      'fullname': 'SV $id',
      'student_code': code,
      'group': group,
      'risk_score': group == 'needs_support' ? 70 : 10,
      'progress': 50.0,
      'overdue_tasks': overdue,
      'completed_tasks': 3,
      'total_tasks': 5,
    };

Map<String, dynamic> _insights({bool empty = false}) => {
  'data_mode': 'live',
  'summary': {
    'student_count': 4,
    'watch_count': 2,
    'average_progress': empty ? null : 62.5,
    'average_grade_percentage': empty ? null : 71.0,
    'graded_student_count': empty ? 0 : 3,
  },
  'watch_groups': {'needs_support': 1, 'watch': 1, 'on_track': 2, 'unknown': 0},
  'task_status': {'total': 20, 'completed': 12, 'pending': 5, 'overdue': 3},
  'students': [
    _student(1, '2299901', 'needs_support', 2),
    _student(2, '2299902', 'watch', 1),
    _student(3, '2299903', 'on_track', 0),
    _student(4, '2299904', 'on_track', 0),
  ],
  'low_completion_activities': [
    {
      'title': 'Bài tập tuần 3',
      'task_type': 'assign',
      'due_passed': true,
      'student_count': 4,
      'done_count': 1,
      'completion_rate': 25.0,
    },
  ],
};

MockClient _api({
  bool fail = false,
  bool noCourses = false,
  bool empty = false,
}) => MockClient((r) async {
  final p = r.url.path;
  if (p.endsWith('/class-insights')) {
    return fail
        ? _json({'message': 'lỗi'}, 500)
        : _json(_insights(empty: empty));
  }
  if (p.endsWith('/quiz-insights')) return _json({'quizzes': []});
  if (p.endsWith('/courses')) {
    return _json(
      noCourses
          ? []
          : [
              {'courseid': 7, 'course_name': 'Lập trình hướng đối tượng'},
            ],
    );
  }
  if (p.endsWith('/notifications')) return _json([]);
  return _json({'message': 'not mocked $p'}, 404);
});

Future<void> _phone(WidgetTester t, {double textScale = 1}) async {
  t.view.physicalSize = const Size(384, 820);
  t.view.devicePixelRatio = 1;
  t.platformDispatcher.textScaleFactorTestValue = textScale;
  addTearDown(t.view.reset);
  addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
}

Widget _tab(MockClient client) {
  final api = testApi(client: client);
  return MaterialApp(
    home: AnalyticsTab(api: api, unread: UnreadCounter(api, teacher: true)),
  );
}

Future<void> _see(WidgetTester t, Finder f) async {
  await t.scrollUntilVisible(f, 200, scrollable: find.byType(Scrollable).first);
  await t.pumpAndSettle();
}

void main() {
  setUp(() => AppFeatures.debugSetCompact(true));
  tearDown(() => AppFeatures.debugSetCompact(false));

  testWidgets('bản gọn của giảng viên có tab Phân tích', (tester) async {
    await _phone(tester);
    await tester.pumpWidget(
      MaterialApp(
        home: TeacherMainScreen(apiService: testApi(client: _api())),
      ),
    );
    await tester.pumpAndSettle();
    final nav = find.byKey(const Key('gon-teacher-nav'));
    // Nhãn chỉ hiện ở tab đang chọn: chạm theo biểu tượng, rồi kiểm nhãn.
    await tester.tap(
      find.descendant(of: nav, matching: find.byIcon(Icons.insights_outlined)),
    );
    await tester.pumpAndSettle();
    expect(
      find.descendant(of: nav, matching: find.text('Phân tích')),
      findsOneWidget,
    );
    expect(find.text('Phân tích lớp'), findsOneWidget);
    expect(find.text('Tình hình lớp học phần'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  for (final scale in [1.0, 1.3]) {
    testWidgets(
      'số liệu của lớp, có đơn vị, không tràn ở 384 dp (chữ $scale)',
      (tester) async {
        await _phone(tester, textScale: scale);
        await tester.pumpWidget(_tab(_api()));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        expect(find.text('4 sinh viên · 2 cần chú ý'), findsOneWidget);
        expect(find.text('Mức Đỏ: 1 sinh viên (25%)'), findsOneWidget);
        expect(find.text('Mức Xanh: 2 sinh viên (50%)'), findsOneWidget);
        await _see(tester, find.byKey(const Key('analytics-progress')));
        expect(
          find.textContaining('Tiến độ trung bình: 62,5%'),
          findsOneWidget,
        );
        expect(
          find.textContaining(
            'Điểm trung bình: 71,0% (7,1 / 10), 3 sinh viên có điểm',
          ),
          findsOneWidget,
        );
        await _see(tester, find.byKey(const Key('analytics-tasks')));
        expect(find.text('Đã nộp 12 / 20 lượt (60%)'), findsOneWidget);
        expect(
          find.text('Quá hạn chưa nộp: 3 lượt, 2 sinh viên'),
          findsOneWidget,
        );
        await _see(tester, find.byKey(const Key('analytics-low')));
        expect(
          find.text('Bài tập tuần 3: 1 / 4 sinh viên (đã qua hạn)'),
          findsOneWidget,
        );
        await _see(tester, find.byKey(const Key('analytics-open-full')));
        expect(tester.takeException(), isNull);
      },
    );
  }

  testWidgets(
    'chạm một mức hoặc thẻ bài quá hạn thì thấy đúng các sinh viên đó',
    (tester) async {
      await _phone(tester);
      await tester.pumpWidget(_tab(_api()));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('analytics-level-needs_support')));
      await tester.pumpAndSettle();
      expect(find.text('Mức Đỏ · 1 sinh viên'), findsOneWidget);
      expect(find.textContaining('2299901'), findsWidgets);
      expect(find.textContaining('2299903'), findsNothing);
      await tester.pageBack();
      await tester.pumpAndSettle();
      await _see(tester, find.byKey(const Key('analytics-tasks')));
      await tester.tap(find.byKey(const Key('analytics-tasks')));
      await tester.pumpAndSettle();
      expect(find.text('Có bài quá hạn · 2 sinh viên'), findsOneWidget);
      expect(find.textContaining('2299901'), findsWidgets);
      expect(find.textContaining('2299902'), findsWidgets);
      expect(find.textContaining('2299904'), findsNothing);
    },
  );

  testWidgets('trống và lỗi có câu hướng dẫn', (tester) async {
    await _phone(tester);
    await tester.pumpWidget(_tab(_api(noCourses: true)));
    await tester.pumpAndSettle();
    expect(find.text('Chưa có học phần được phân công'), findsOneWidget);
    await tester.pumpWidget(Container());
    await tester.pumpWidget(_tab(_api(fail: true)));
    await tester.pumpAndSettle();
    expect(find.byType(CourseLoadError), findsOneWidget);
  });

  // 28/11 (P3.4): lớp chưa có số liệu tiến độ/điểm → nói rõ vì sao, không hiện 0%.
  testWidgets('lớp chưa có số liệu: nói vì sao rỗng, không có 0%', (
    tester,
  ) async {
    await _phone(tester);
    await tester.pumpWidget(_tab(_api(empty: true)));
    await tester.pumpAndSettle();
    await _see(tester, find.byKey(const Key('analytics-progress')));
    expect(
      find.textContaining('Tiến độ trung bình: chưa có —'),
      findsOneWidget,
    );
    expect(
      find.textContaining('Điểm trung bình: chưa có bài nào được chấm'),
      findsOneWidget,
    );
    expect(find.textContaining('Tiến độ trung bình: 0'), findsNothing);
    expect(tester.takeException(), isNull);
  });
}
