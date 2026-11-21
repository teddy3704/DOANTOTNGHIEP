// Regression tests for the 21/11 student fixes: undated tasks, GPA choices keyed by course, independent
// attendance sources, overview GPA reload, course search/filter, reorganised entry points.
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:lms_mobile_app/core/app_features.dart';
import 'package:lms_mobile_app/core/text_search.dart';
import 'package:lms_mobile_app/models/portal.dart';
import 'package:lms_mobile_app/models/student_course.dart';
import 'package:lms_mobile_app/models/student_course_detail.dart';
import 'package:lms_mobile_app/screens/gon/notification_bell.dart';
import 'package:lms_mobile_app/screens/gon/student_courses_gon.dart';
import 'package:lms_mobile_app/screens/gon/student_gon.dart';
import 'package:lms_mobile_app/screens/student/portal/gpa_simulation_tab.dart';
import 'package:lms_mobile_app/screens/student/student_course_detail_screen.dart';
import 'package:lms_mobile_app/screens/student/student_task_center_screen.dart';

import 'support/mock_api.dart';

StudentTask task(
  int id, {
  String status = 'pending',
  DateTime? due,
  String course = 'Toán rời rạc',
  int courseId = 1,
  String title = 'Bài tập',
}) => StudentTask.fromJson({
  'courseid': courseId,
  'course_name': course,
  'source_id': id,
  'title': '$title $id',
  'task_type': 'assignment',
  'due_time': due == null ? null : due.millisecondsSinceEpoch ~/ 1000,
  'task_status': status,
});

SimCourse sim(String code, {String? forecast, int credits = 3}) => SimCourse(
  code: code,
  name: 'Học phần $code',
  credits: credits,
  status: ProgramStatus.inProgress,
  forecastLetter: forecast,
);

GpaSimulation simulation(List<SimCourse> courses) => GpaSimulation(
  gpa4: 3.0,
  credits: 60,
  remainingCredits: 9,
  bands: const [GradeBand('Giỏi', 3.2), GradeBand('Khá', 2.5)],
  conversion: const [
    LetterGrade('A', 8.5, 4, 10),
    LetterGrade('B', 7, 3, 8.4),
    LetterGrade('C', 5.5, 2, 6.9),
  ],
  courses: courses,
);

void main() {
  final now = DateTime(2026, 11, 21, 9);

  group('Việc cần làm: mỗi việc đúng một nhóm, không mất việc chưa có hạn', () {
    test('undated pending task is grouped as "Chưa có hạn"', () {
      final tasks = [
        task(1, due: now.subtract(const Duration(days: 1))),
        task(2),
        task(3, due: now.add(const Duration(days: 20))),
        task(4, status: 'completed'),
        task(5, status: 'unknown', due: now.subtract(const Duration(days: 3))),
      ];
      final groups = groupStudentTasks(tasks, now);
      final byTitle = {for (final g in groups) g.title: g.tasks};
      expect(byTitle['Quá hạn']!.single.sourceId, 1);
      expect(byTitle['Chưa có hạn']!.single.sourceId, 2);
      expect(byTitle['Sắp tới']!.single.sourceId, 3);
      expect(byTitle['Đã hoàn thành']!.single.sourceId, 4);
      // Unknown status with a past deadline is neither upcoming nor overdue.
      expect(byTitle['Chưa rõ trạng thái']!.single.sourceId, 5);
      final all = [for (final g in groups) ...g.tasks.map((t) => t.sourceId)];
      expect(all..sort(), [1, 2, 3, 4, 5]);
    });

    test('grouping by course keeps every task', () {
      final tasks = [
        task(1, courseId: 1),
        task(2, courseId: 2, course: 'Lập trình web'),
        task(3, courseId: 1),
      ];
      final groups = groupStudentTasks(
        tasks,
        now,
        grouping: TaskGrouping.course,
      );
      expect(groups.map((g) => g.tasks.length).fold<int>(0, (a, b) => a + b), 3);
    });

    test('search ignores accents and filters by course', () {
      final tasks = [
        task(1, course: 'Toán rời rạc'),
        task(2, courseId: 2, course: 'Lập trình web'),
      ];
      expect(
        filterTasks(tasks, TaskFilter.all, now, query: 'toan roi')
            .map((t) => t.sourceId),
        [1],
      );
      expect(
        filterTasks(tasks, TaskFilter.all, now, courseKey: 'id:2')
            .map((t) => t.sourceId),
        [2],
      );
      expect(foldSearch('Đường  Ưu'), 'duong uu');
      expect(matchesSearch('', ['x']), isTrue);
    });

    testWidgets('undated task row says "Chưa có hạn", not "Chưa đến hạn"', (
      tester,
    ) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(body: CompactTaskTile(task: task(9), now: now)),
        ),
      );
      expect(find.textContaining('Chưa có hạn'), findsOneWidget);
      expect(find.textContaining('Chưa đến hạn'), findsNothing);
    });
  });

  group('GPA dự kiến: lựa chọn gắn với học phần, không với vị trí', () {
    // The shipped build (bản gọn) picks grades with chips.
    setUp(() => AppFeatures.debugSetCompact(true));
    tearDown(() => AppFeatures.debugSetCompact(false));

    test('keys are stable and unique', () {
      expect(
        simCourseKeys([sim('A'), sim('B'), sim('A')]),
        ['A', 'B', 'A#2'],
      );
    });

    Future<void> pump(WidgetTester tester, GpaSimulation s) =>
        tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: SingleChildScrollView(
                child: GpaSimulationView(sim: s, embedded: true),
              ),
            ),
          ),
        );

    ChoiceChip chip(WidgetTester tester, String code, String letter) =>
        tester.widget<ChoiceChip>(find.byKey(Key('pick-$code-$letter')));

    testWidgets('choice follows the course after refresh, reorder and removal', (
      tester,
    ) async {
      await pump(tester, simulation([sim('A'), sim('B', forecast: 'C')]));
      await tester.ensureVisible(find.byKey(const Key('pick-A-A')));
      await tester.tap(find.byKey(const Key('pick-A-A')));
      await tester.pump();
      expect(chip(tester, 'A', 'A').selected, isTrue);

      // Refresh with the list reordered: A keeps "A", B keeps its forecast.
      await pump(tester, simulation([sim('B', forecast: 'C'), sim('A')]));
      expect(chip(tester, 'A', 'A').selected, isTrue);
      expect(chip(tester, 'B', 'C').selected, isTrue);
      expect(chip(tester, 'B', 'A').selected, isFalse);

      // A removed: no crash, the choice is not moved to B.
      await pump(tester, simulation([sim('B', forecast: 'C')]));
      expect(tester.takeException(), isNull);
      expect(chip(tester, 'B', 'C').selected, isTrue);
      expect(chip(tester, 'B', 'A').selected, isFalse);
    });

    testWidgets('an untouched course follows the new forecast after refresh', (
      tester,
    ) async {
      await pump(tester, simulation([sim('B', forecast: 'C')]));
      await pump(tester, simulation([sim('B', forecast: 'B')]));
      expect(chip(tester, 'B', 'B').selected, isTrue);
    });
  });

  group('Học phần: tìm không dấu, lọc, không trùng', () {
    StudentCourse course(int id, String name, {int overdue = 0}) =>
        StudentCourse(
          courseId: id,
          courseName: name,
          courseShortname: 'HP$id',
          pendingTasks: 0,
          overdueTasks: overdue,
        );

    test('duplicates are dropped and order is stable', () {
      final g = groupCoursesByTerm([
        course(1, 'Toán rời rạc'),
        course(2, 'Lập trình web'),
        course(1, 'Toán rời rạc'),
      ], null);
      expect(g.single.courses.map((c) => c.courseId), [1, 2]);
    });

    test('filter by accent-free query, code and overdue', () {
      final groups = groupCoursesByTerm([
        course(1, 'Toán rời rạc'),
        course(2, 'Lập trình web', overdue: 2),
      ], null);
      expect(
        filterCourseGroups(groups, 'toan', CourseFilter.all)
            .single
            .courses
            .single
            .courseId,
        1,
      );
      expect(
        filterCourseGroups(groups, 'hp2', CourseFilter.all)
            .single
            .courses
            .single
            .courseId,
        2,
      );
      expect(
        filterCourseGroups(groups, '', CourseFilter.overdue)
            .single
            .courses
            .single
            .courseId,
        2,
      );
      expect(filterCourseGroups(groups, 'xyz', CourseFilter.all), isEmpty);
    });

    testWidgets('no result is told apart from no course, and can be cleared', (
      tester,
    ) async {
      final api = testApi(
        client: MockClient((r) async {
          if (r.url.path.endsWith('/courses')) {
            return http.Response(
              jsonEncode([
                {'courseid': 1, 'course_name': 'Toán rời rạc'},
              ]),
              200,
              headers: {'content-type': 'application/json; charset=utf-8'},
            );
          }
          return http.Response('{}', 500);
        }),
      );
      await tester.pumpWidget(
        MaterialApp(
          home: CoursesGonTab(api: api, unread: UnreadCounter(api)),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Toán rời rạc'), findsOneWidget);
      await tester.enterText(find.byKey(const Key('course-search')), 'xyz');
      await tester.pumpAndSettle();
      expect(find.text('Không tìm thấy học phần phù hợp'), findsOneWidget);
      expect(find.text('Bạn chưa có học phần trên LMS'), findsNothing);
      await tester.tap(find.byKey(const Key('course-clear-filters')));
      await tester.pumpAndSettle();
      expect(find.text('Toán rời rạc'), findsOneWidget);
    });
  });

  group('Chuyên cần: hai nguồn tải và thử lại độc lập', () {
    testWidgets('LMS fails, app attendance still shows; retry LMS alone', (
      tester,
    ) async {
      var lmsFails = true;
      var appCalls = 0;
      final api = testApi(
        client: MockClient((r) async {
          final p = r.url.path;
          const json = {'content-type': 'application/json; charset=utf-8'};
          if (p.endsWith('/courses/7/attendance')) {
            return lmsFails
                ? http.Response('{}', 500)
                : http.Response(
                    jsonEncode({'attendance_percentage': 80}),
                    200,
                    headers: json,
                  );
          }
          if (p.endsWith('/attendance')) {
            appCalls++;
            return http.Response(
              jsonEncode({
                'appAvailable': true,
                'testData': false,
                'courses': [
                  {
                    'courseId': 7,
                    'courseName': 'Toán rời rạc',
                    'sessions': [
                      {
                        'sessionId': 3,
                        'date': '2026-11-20',
                        'status': 'PRESENT',
                        'counted': true,
                      },
                    ],
                    'stats': {
                      'countedSessions': 1,
                      'present': 1,
                      'late': 0,
                      'excused': 0,
                      'absent': 0,
                      'unmarked': 0,
                      'rateNumerator': 1,
                      'rateDenominator': 1,
                      'attendanceRate': 100.0,
                    },
                  },
                ],
              }),
              200,
              headers: json,
            );
          }
          return http.Response('[]', 200, headers: json);
        }),
      );
      await tester.pumpWidget(
        MaterialApp(
          home: StudentCourseDetailScreen(
            course: StudentCourse(courseId: 7, courseName: 'Toán rời rạc'),
            apiService: api,
            initialTab: 4,
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('attendance-retry-lms')), findsOneWidget);
      expect(find.byKey(const Key('my-attendance-app')), findsOneWidget);
      expect(find.byKey(const Key('my-session-3')), findsOneWidget);

      lmsFails = false;
      await tester.tap(find.byKey(const Key('attendance-retry-lms')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('attendance-retry-lms')), findsNothing);
      expect(find.textContaining('80'), findsWidgets);
      // Retrying LMS did not reload the app source.
      expect(appCalls, 1);
    });
  });

  group('Tổng quan: GPA tải lại thật sự', () {
    testWidgets('error card retries with a new request', (tester) async {
      var calls = 0;
      var fail = true;
      final api = testApi(
        client: MockClient((r) async {
          const json = {'content-type': 'application/json; charset=utf-8'};
          final p = r.url.path;
          if (p.contains('/portal/') && p.endsWith('/summary')) {
            calls++;
            return fail
                ? http.Response('{}', 500)
                : http.Response(
                    jsonEncode({'cumulativeGpa4': 3.1, 'cumulativeCredits': 80}),
                    200,
                    headers: json,
                  );
          }
          if (p.endsWith('/learning-health')) {
            return http.Response(
              jsonEncode({'courses': [], 'summary': ''}),
              200,
              headers: json,
            );
          }
          return http.Response('[]', 200, headers: json);
        }),
      );
      await tester.pumpWidget(
        MaterialApp(
          home: StudentOverviewTab(
            api: api,
            unread: UnreadCounter(api),
            onGpa: () {},
            onForecast: (_) {},
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('gpa-card-error')), findsOneWidget);
      final before = calls;
      fail = false;
      await tester.ensureVisible(find.byKey(const Key('gpa-card-retry')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('gpa-card-retry')));
      await tester.pumpAndSettle();
      expect(calls, before + 1);
      expect(find.byKey(const Key('gpa-card')), findsOneWidget);
    });

    testWidgets('no task at all is not reported as "all done"', (tester) async {
      final api = testApi(
        client: MockClient((r) async {
          const json = {'content-type': 'application/json; charset=utf-8'};
          if (r.url.path.endsWith('/learning-health')) {
            return http.Response(
              jsonEncode({'courses': [], 'summary': ''}),
              200,
              headers: json,
            );
          }
          if (r.url.path.contains('/portal/')) {
            return http.Response('{}', 500);
          }
          return http.Response('[]', 200, headers: json);
        }),
      );
      await tester.pumpWidget(
        MaterialApp(
          home: StudentOverviewTab(
            api: api,
            unread: UnreadCounter(api),
            onGpa: () {},
            onForecast: (_) {},
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Chưa có việc cần làm trên LMS'), findsOneWidget);
      expect(find.textContaining('hoàn thành tất cả'), findsNothing);
    });
  });

  group('Lối vào chức năng', () {
    test('every existing student tool keeps an entry, grouped', () {
      final keys = [
        for (final (_, items) in StudyToolsScreen.groups)
          ...items.map((i) => i.$1),
      ];
      for (final k in [
        'calendar',
        'plan',
        'goals',
        'reminders',
        'focus',
        'flashcards',
        'analytics',
        'achievements',
        'attendance',
      ]) {
        expect(keys, contains(k));
      }
      expect(StudyToolsScreen.groups.length, greaterThanOrEqualTo(3));
      // Quick shortcuts on Tổng quan point into the same hub entries.
      for (final k in StudyToolsScreen.quick) {
        expect(keys, contains(k));
      }
      // Rèn luyện lives in Học vụ (with transcript, programme, decisions).
      expect(
        AcademicRecordsSection.entries.map((e) => e.$1),
        ['transcript', 'program', 'conduct', 'decisions'],
      );
    });
  });
}
