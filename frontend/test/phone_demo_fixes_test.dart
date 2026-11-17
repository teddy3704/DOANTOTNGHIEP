import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:lms_mobile_app/core/theme/app_theme.dart';
import 'package:lms_mobile_app/screens/student/student_main_screen.dart';
import 'package:lms_mobile_app/screens/teacher/teacher_home_screen.dart';
import 'package:lms_mobile_app/screens/teacher/teacher_main_screen.dart';
import 'package:lms_mobile_app/services/reminder_service.dart';
import 'package:lms_mobile_app/widgets/logout_button.dart';

import 'reminder_test.dart' show FakeGateway, MemoryStore;
import 'support/mock_api.dart';

/// Phone used on demo day: 1080x2340 px at 450 dpi (384x832 dp), font scale 1.0.
void phone(WidgetTester t) {
  t.view.devicePixelRatio = 2.8125;
  t.view.physicalSize = const Size(1080, 2340);
  addTearDown(t.view.resetPhysicalSize);
  addTearDown(t.view.resetDevicePixelRatio);
}

/// Seventeen taught courses with short names like the ones on the teacher account.
Map<String, dynamic> course(int i) => {
  'courseid': 100 + i,
  'course_name': 'Học phần số $i với tên dài',
  'course_shortname': 'COURSE${i}_CTK4${i % 10}X',
  'student_count': 40,
  'average_progress': 30.0 + i * 3,
  'students_need_attention': 1,
  'needs_grading_count': 2,
  'upcoming_deadlines_7_days': 0,
};

void main() {
  testWidgets('Teacher home progress chart labels never overlap on the phone', (
    t,
  ) async {
    phone(t);
    final api = testApi(
      client: MockClient((r) async {
        final end = r.url.pathSegments.last;
        final Object data = end == 'courses'
            ? [for (var i = 1; i <= 17; i++) course(i)]
            : <Object>[];
        return http.Response(
          jsonEncode(data),
          200,
          headers: {'content-type': 'application/json; charset=utf-8'},
        );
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
    final labels = find.byKey(
      const Key('progress-chart-label'),
      skipOffstage: false,
    );
    await t.dragUntilVisible(
      labels.first,
      find.byType(ListView).first,
      const Offset(0, -200),
    );
    await t.pumpAndSettle();
    expect(t.takeException(), isNull);
    expect(find.byKey(const Key('progress-chart-scroll')), findsOneWidget);

    final rects = [
      for (final e in labels.evaluate())
        t.getRect(find.byWidget(e.widget, skipOffstage: false)),
    ]..sort((a, b) => a.left.compareTo(b.left));
    expect(rects, hasLength(17));
    for (var i = 1; i < rects.length; i++) {
      expect(
        rects[i].left,
        greaterThanOrEqualTo(rects[i - 1].right),
        reason: 'label $i overlaps label ${i - 1}',
      );
    }
  });

  for (final teacher in [false, true]) {
    final who = teacher ? 'teacher' : 'student';

    testWidgets('$who: Back and ← on a tab root keep the session', (t) async {
      phone(t);
      final api = testApi(
        client: MockClient((r) async => http.Response('', 404)),
      );
      var signedOut = false;
      await t.pumpWidget(
        MaterialApp(
          theme: AppTheme.lightTheme,
          home: Builder(
            builder: (context) => Scaffold(
              body: TextButton(
                onPressed: () async {
                  await Navigator.push<void>(
                    context,
                    MaterialPageRoute(
                      builder: (_) => teacher
                          ? TeacherMainScreen(apiService: api)
                          : StudentMainScreen(
                              apiService: api,
                              reminders: ReminderService(
                                gateway: FakeGateway(),
                                store: MemoryStore(),
                              ),
                            ),
                    ),
                  );
                  signedOut =
                      true; // what LoginScreen does when the main screen is left
                },
                child: const Text('login'),
              ),
            ),
          ),
        ),
      );
      await t.tap(find.text('login'));
      await t.pumpAndSettle();
      final main = teacher
          ? find.byType(TeacherMainScreen)
          : find.byType(StudentMainScreen);
      int tab() =>
          t.widget<NavigationBar>(find.byType(NavigationBar)).selectedIndex;

      // System Back on Home: nothing happens.
      await t.binding.handlePopRoute();
      await t.pumpAndSettle();
      expect(main, findsOneWidget);
      expect(tab(), 0);

      // Courses tab root: system Back returns to Home.
      await t.tap(find.byIcon(Icons.school_outlined));
      await t.pumpAndSettle();
      expect(tab(), teacher ? 1 : 2);
      await t.binding.handlePopRoute();
      await t.pumpAndSettle();
      expect(main, findsOneWidget);
      expect(tab(), 0);

      // Courses tab root: the app-bar ← (if shown) also returns to Home.
      await t.tap(find.byIcon(Icons.school_outlined));
      await t.pumpAndSettle();
      final arrow = find.byType(BackButton).hitTestable();
      if (arrow.evaluate().isNotEmpty) {
        await t.tap(arrow.first);
        await t.pumpAndSettle();
        expect(main, findsOneWidget);
        expect(tab(), 0);
      }
      expect(signedOut, isFalse);

      // Sign-out from the account menu still leaves the main screen.
      signOut(t.element(find.byType(NavigationBar)));
      await t.pumpAndSettle();
      expect(main, findsNothing);
      expect(signedOut, isTrue);
    });
  }
}
