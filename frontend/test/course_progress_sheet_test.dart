import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:lms_mobile_app/core/theme/app_theme.dart';
import 'package:lms_mobile_app/screens/teacher/teacher_course_detail_screen.dart';
import 'package:lms_mobile_app/screens/teacher/teacher_home_screen.dart';

import 'support/mock_api.dart';

Map<String, dynamic> course(int id, String short, double progress) => {
  'courseid': id,
  'course_name': 'Khóa $short',
  'course_shortname': short,
  'student_count': 6,
  'average_progress': progress,
  'students_need_attention': 0,
  'needs_grading_count': 0,
  'upcoming_deadlines_7_days': 0,
};

Map<String, dynamic> student(int id, double? progress) => {
  'userid': id,
  'fullname': 'SV $id',
  'progress': progress,
  'completed_activities': progress == null ? 0 : (progress / 50).round(),
  'total_tracked_activities': 2,
};

http.Response json(Object data) => http.Response(
  jsonEncode(data),
  200,
  headers: {'content-type': 'application/json; charset=utf-8'},
);

void main() {
  testWidgets('Tapping a course on the progress chart explains its bar', (
    t,
  ) async {
    t.view.devicePixelRatio = 2.8125;
    t.view.physicalSize = const Size(1080, 2340);
    addTearDown(t.view.resetPhysicalSize);
    addTearDown(t.view.resetDevicePixelRatio);
    final requested = <String>[];
    final api = testApi(
      client: MockClient((r) async {
        final path = r.url.path;
        requested.add(path);
        if (path.endsWith('/courses')) {
          return json([
            course(1, 'DPctk47', 62.0),
            course(13429, 'DATN-K46', 70.0),
            course(3, 'OOP', 40.0),
          ]);
        }
        if (path.endsWith('/13429/class-insights')) {
          return json({
            'summary': {'student_count': 6, 'tracked_activities': 2},
            'students': [
              student(1, 100),
              student(2, 100),
              student(3, 100),
              student(4, 50),
              student(5, 0),
              student(6, null),
            ],
          });
        }
        if (path.endsWith('/13429/assignments')) {
          return json([
            {
              'source_id': 9,
              'task_type': 'assignment',
              'title': 'Nộp báo cáo đồ án',
              'student_count': 6,
              'done_count': 4,
            },
          ]);
        }
        return json(<Object>[]);
      }),
    );
    addTearDown(api.dispose);
    await t.pumpWidget(
      MaterialApp(
        theme: AppTheme.lightTheme,
        home: TeacherHomeScreen(apiService: api),
      ),
    );
    await t.pumpAndSettle();
    expect(find.text('Chạm vào cột để xem chi tiết.'), findsOneWidget);

    final label = find.byWidgetPredicate(
      (w) =>
          w is Text &&
          w.key == const Key('progress-chart-label') &&
          w.data == 'DATN-K46',
    );
    await t.dragUntilVisible(
      label,
      find.byType(ListView).first,
      const Offset(0, -200),
    );
    await t.pumpAndSettle();
    await t.tap(label);
    await t.pumpAndSettle();
    expect(t.takeException(), isNull);

    final sheet = find.byKey(const Key('course-progress-sheet'));
    expect(sheet, findsOneWidget);
    expect(
      find.descendant(of: sheet, matching: find.text('Khóa DATN-K46')),
      findsOneWidget,
    );
    expect(
      t.widget<Text>(find.byKey(const Key('course-progress-rank'))).data,
      'Xếp hạng: cao nhất trong 3 khóa trên biểu đồ',
    );
    expect(
      t.widget<Text>(find.byKey(const Key('course-progress-why'))).data,
      'Khóa có 2 hoạt động có chấm điểm; 3/5 sinh viên đã hoàn thành tất cả, '
      '1 sinh viên hoàn thành từ 50% trở lên và 1 sinh viên dưới 50%, '
      'nên tiến độ trung bình là 70,0% (cao nhất trong 3 khóa trên biểu đồ).',
    );
    await t.dragUntilVisible(
      find.text('4/6 sinh viên'),
      sheet,
      const Offset(0, -200),
    );
    expect(find.text('4/6 sinh viên'), findsOneWidget);
    expect(
      find.textContaining('SV 1'),
      findsNothing,
      reason: 'counts only, no names',
    );
    expect(requested.any((p) => p.endsWith('/13429/class-insights')), isTrue);

    final open = find.byKey(const Key('course-progress-open'));
    await t.dragUntilVisible(open, sheet, const Offset(0, -200));
    await t.tap(open);
    await t.pumpAndSettle();
    final detail = t.widget<TeacherCourseDetailScreen>(
      find.byType(TeacherCourseDetailScreen),
    );
    expect(detail.course.courseId, 13429);
    expect(detail.initialTab, 4);
  });
}
