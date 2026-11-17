import 'dart:convert';

import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:lms_mobile_app/core/data_profile.dart';
import 'package:lms_mobile_app/core/theme/app_theme.dart';
import 'package:lms_mobile_app/screens/student/student_analytics_screen.dart';
import 'package:lms_mobile_app/screens/student/student_course_detail_screen.dart';
import 'package:lms_mobile_app/screens/student/student_dashboard_screen.dart';
import 'package:lms_mobile_app/services/reminder_service.dart';
import 'package:lms_mobile_app/widgets/peer_comparison_widgets.dart';

import 'reminder_test.dart' show FakeGateway, MemoryStore;
import 'support/mock_api.dart';

/// Demo phone: 1080x2340 px at 450 dpi (384x832 dp).
void phone(WidgetTester t) {
  t.view.devicePixelRatio = 2.8125;
  t.view.physicalSize = const Size(1080, 2340);
  addTearDown(t.view.resetPhysicalSize);
  addTearDown(t.view.resetDevicePixelRatio);
}

Map<String, dynamic> course(
  int id,
  String name, {
  double? progress,
  int done = 0,
  int total = 0,
  double? attendance,
}) => {
  'courseid': id,
  'course_name': name,
  'progress_percentage': progress,
  'completed_activities': done,
  'total_tracked_activities': total,
  'attendance_percentage': attendance,
  'pending_tasks': 0,
  'overdue_tasks': 0,
};

final courses = [
  course(1, 'Khóa cao', progress: 80, done: 4, total: 5, attendance: 100),
  course(2, 'Khóa thấp', progress: 40, done: 2, total: 5, attendance: 80),
  course(3, 'Khóa không chấm điểm'),
];

Map<String, dynamic> peer(List<int> counts) => {
  'suppressed': false,
  'classSize': counts.fold<int>(0, (a, b) => a + b),
  'mine': 77.8,
  'median': 66.7,
  'percentBelow': 70.9,
  'myBin': 3,
  'histogram': [
    for (final c in counts) {'count': c},
  ],
};

http.Response json(Object data) => http.Response(
  jsonEncode(data),
  200,
  headers: {'content-type': 'application/json; charset=utf-8'},
);

Widget app(Widget home, {double scale = 1}) => MaterialApp(
  theme: AppTheme.lightTheme,
  builder: (c, child) => MediaQuery(
    data: MediaQuery.of(c).copyWith(textScaler: TextScaler.linear(scale)),
    child: child!,
  ),
  home: home,
);

void main() {
  Future<void> home(WidgetTester t, {double shownProgress = 60}) async {
    phone(t);
    final api = testApi(
      client: MockClient((r) async {
        final path = r.url.path;
        if (path.endsWith('/dashboard')) {
          return json({
            'userid': 5,
            'total_courses': 3,
            'average_progress': shownProgress,
            'average_attendance_percentage': 90.0,
          });
        }
        if (path.endsWith('/courses')) return json(courses);
        return http.Response('', 404);
      }),
    );
    addTearDown(api.dispose);
    await t.pumpWidget(
      app(
        StudentDashboardScreen(
          apiService: api,
          reminders: ReminderService(
            gateway: FakeGateway(),
            store: MemoryStore(),
          ),
        ),
      ),
    );
    await t.pumpAndSettle();
  }

  Finder tile(String label) => find.byKey(Key('metric-tile-$label'));

  testWidgets('Home progress tile opens the per-course sheet, lowest first', (
    t,
  ) async {
    await home(t);
    await t.tap(tile(DataProfile.progress));
    await t.pumpAndSettle();
    expect(t.takeException(), isNull);
    final sheet = find.byKey(const Key('home-metric-sheet'));
    expect(sheet, findsOneWidget);
    final low = find.descendant(of: sheet, matching: find.text('Khóa thấp'));
    final high = find.descendant(of: sheet, matching: find.text('Khóa cao'));
    expect(t.getTopLeft(low).dy, lessThan(t.getTopLeft(high).dy));
    expect(find.textContaining('Đã hoàn thành 2/5 hoạt động'), findsOneWidget);
    // (40 + 80) / 2 = 60 = the tile: no mismatch note.
    expect(find.byKey(const Key('home-metric-mismatch')), findsNothing);
    expect(find.byKey(const Key('home-metric-missing')), findsOneWidget);

    await t.tap(low);
    await t.pumpAndSettle();
    expect(find.byType(StudentCourseDetailScreen), findsOneWidget);
  });

  testWidgets('Home attendance tile lists courses with attendance only', (
    t,
  ) async {
    await home(t);
    await t.tap(tile(DataProfile.isReal ? 'Điểm chuyên cần' : 'Chuyên cần'));
    await t.pumpAndSettle();
    final sheet = find.byKey(const Key('home-metric-sheet'));
    expect(sheet, findsOneWidget);
    expect(
      find.descendant(of: sheet, matching: find.text('Khóa không chấm điểm')),
      findsNothing,
    );
    expect(find.textContaining('1 khóa không có dữ liệu điểm danh'), findsOne);
    expect(find.byKey(const Key('home-metric-mismatch')), findsNothing);
  });

  testWidgets('Home sheet says so when the rows do not average to the tile', (
    t,
  ) async {
    await home(t, shownProgress: 70);
    await t.tap(tile(DataProfile.progress));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('home-metric-mismatch')), findsOneWidget);
  });

  for (final scale in [1.0, 1.3]) {
    testWidgets('Peer histogram axis stays readable at 384 dp, scale $scale', (
      t,
    ) async {
      phone(t);
      final api = testApi(
        client: MockClient((r) async {
          final path = r.url.path;
          if (path.endsWith('/peer-comparison')) {
            return json({
              'minClassSize': 5,
              'progress': peer([30, 10, 20, 82, 30]),
              'grade': peer([5, 5, 5, 5, 5]),
            });
          }
          if (path.endsWith('/courses')) return json([courses.first]);
          if (path.contains('/insights')) {
            return json({
              'summary': {'course_count': 12, 'average_progress': 76.1},
            });
          }
          return json(<Object>[]);
        }),
      );
      addTearDown(api.dispose);
      await t.pumpWidget(
        app(StudentAnalyticsScreen(apiService: api), scale: scale),
      );
      await t.pumpAndSettle();
      expect(t.takeException(), isNull);
      expect(find.text('76,1%'), findsOneWidget);
      expect(find.text('Tiến độ trung bình'), findsOneWidget);
      final chart = find.byType(BarChart, skipOffstage: false);
      await t.scrollUntilVisible(
        chart.first,
        300,
        scrollable: find.byType(Scrollable).first,
      );
      await t.pumpAndSettle();
      expect(t.takeException(), isNull);
      final numbers = find.descendant(
        of: find.byType(PeerComparisonCard),
        matching: find.byWidgetPredicate(
          (w) => w is Text && RegExp(r'^\d+$').hasMatch(w.data ?? ''),
        ),
      );
      // Before: one label per student (0..82) piled into a stripe.
      expect(numbers.evaluate().length, lessThan(12));
    });
  }

  Map<String, dynamic> insights() => {
    'summary': {
      'course_count': 3,
      'average_progress': 60.0,
      'active_days_in_range': 2,
    },
    'streak': {'current_days': 1, 'longest_days': 4},
    'activity_heatmap': {
      'has_data': true,
      'max_events': 3,
      'total_events': 4,
      'active_days': 2,
      'days': [
        for (var i = 0; i < 14; i++)
          {
            'date': '2026-11-${(i + 1).toString().padLeft(2, '0')}',
            'events': i == 3 ? 3 : (i == 9 ? 1 : 0),
          },
      ],
    },
    'progress_timeline': {
      'available': true,
      'points': [
        {'week_start': '2026-10-26', 'completed_in_week': 2},
        {'week_start': '2026-11-02', 'completed_in_week': 5},
      ],
    },
  };

  for (final scale in [1.0, 1.3]) {
    testWidgets(
      'Analytics tiles, week chart and day map open details at 384 dp, scale $scale',
      (t) async {
        phone(t);
        final api = testApi(
          client: MockClient((r) async {
            final path = r.url.path;
            if (path.contains('/insights')) return json(insights());
            if (path.endsWith('/courses')) return json(courses);
            return json(<Object>[]);
          }),
        );
        addTearDown(api.dispose);
        await t.pumpWidget(
          app(StudentAnalyticsScreen(apiService: api), scale: scale),
        );
        await t.pumpAndSettle();
        expect(t.takeException(), isNull);

        for (final key in [
          'analytics-tile-courses',
          'analytics-tile-streak',
          'analytics-tile-active-days',
        ]) {
          await t.tap(find.byKey(Key(key)));
          await t.pumpAndSettle();
          expect(
            find.byKey(const Key('analytics-explain-sheet')),
            findsOneWidget,
          );
          expect(t.takeException(), isNull);
          await t.tapAt(const Offset(20, 40));
          await t.pumpAndSettle();
        }
        expect(
          find.textContaining('Chuỗi dài nhất trong 180 ngày qua: 4 ngày'),
          findsNothing,
        );

        await t.tap(find.byKey(const Key('analytics-tile-progress')));
        await t.pumpAndSettle();
        final sheet = find.byKey(const Key('home-metric-sheet'));
        expect(sheet, findsOneWidget);
        expect(find.byKey(const Key('home-metric-mismatch')), findsNothing);
        await t.tapAt(const Offset(20, 40));
        await t.pumpAndSettle();

        final day = find.byKey(const Key('heatmap-day-3'), skipOffstage: false);
        await t.scrollUntilVisible(
          day,
          300,
          scrollable: find.byType(Scrollable).first,
        );
        await t.pumpAndSettle();
        await t.tap(day);
        await t.pump();
        expect(find.textContaining('Ngày 4/11/2026: 3'), findsOneWidget);
        expect(t.takeException(), isNull);
      },
    );
  }
}
