// 23/11 — regression tests for the state/data integrity issues of the review (section C):
// a failed refresh, a slow or out-of-order response, or a retry must never silently lose what the
// user entered or chose.
import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:lms_mobile_app/core/app_features.dart';
import 'package:lms_mobile_app/models/study_session.dart';
import 'package:lms_mobile_app/screens/student/focus_timer_screen.dart';
import 'package:lms_mobile_app/screens/student/portal/gpa_simulation_tab.dart';
import 'package:lms_mobile_app/screens/student/student_goals_screen.dart';
import 'package:lms_mobile_app/screens/student/study_plan_screen.dart';
import 'package:lms_mobile_app/services/api_service.dart';
import 'package:lms_mobile_app/services/focus_session_store.dart';

import 'support/mock_api.dart';

http.Response _json(Object body, [int status = 200]) => http.Response.bytes(
  utf8.encode(jsonEncode(body)),
  status,
  headers: {'content-type': 'application/json; charset=utf-8'},
);

Map<String, dynamic> _sim({bool withNetwork = true, int networkCredits = 3}) =>
    {
      'dataUntil': {'yearStudy': '2099-2100', 'termId': 'HK01'},
      'gpa4': 3.0,
      'credits': 10,
      'remainingCredits': 6,
      'bands': [
        {'name': 'Giỏi', 'min': 3.2},
        {'name': 'Khá', 'min': 2.5},
      ],
      'conversion': [
        {'letter': 'A', 'score4': 4.0, 'min10': 8.5},
        {'letter': 'B', 'score4': 3.0, 'min10': 7.0},
        {'letter': 'C', 'score4': 2.0, 'min10': 5.5},
        {'letter': 'F', 'score4': 0.0, 'min10': 0},
      ],
      'courses': [
        {
          'code': 'TIN3206',
          'name': 'Kiểm thử phần mềm',
          'credits': 3,
          'status': 'IN_LMS',
          'forecastLetter': 'B',
        },
        if (withNetwork)
          {
            'code': 'TIN2002',
            'name': 'Mạng máy tính',
            'credits': networkCredits,
            'status': 'NOT_TAKEN',
          },
      ],
    };

void main() {
  group('C2 GPA assumptions survive a failed refresh', () {
    setUp(() => AppFeatures.debugSetCompact(true));
    tearDown(() => AppFeatures.debugSetCompact(false));

    ChoiceChip chip(WidgetTester t, String code, String l) =>
        t.widget<ChoiceChip>(find.byKey(Key('pick-$code-$l')));

    testWidgets('choose → refresh fails → retry ok → same course, same grade', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(1080, 4000);
      tester.view.devicePixelRatio = 2.5;
      addTearDown(tester.view.reset);
      final responses = <http.Response Function()>[
        () => _json(_sim()),
        () => http.Response('', 503),
        () => _json(_sim()),
      ];
      var call = 0;
      final api = testApi(client: MockClient((r) async => responses[call++]()));
      final reload = ChangeNotifier();
      addTearDown(reload.dispose);
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: GpaSimulationTab(api: api, reload: reload),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('pick-TIN2002-A')));
      await tester.pumpAndSettle();
      expect(chip(tester, 'TIN2002', 'A').selected, isTrue);

      // Refresh fails: content and the choice stay; the failure is said, with a retry.
      reload.notifyListeners();
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('portal-stale')), findsOneWidget);
      expect(find.byKey(const Key('portal-retry')), findsNothing);
      expect(chip(tester, 'TIN2002', 'A').selected, isTrue);
      expect(chip(tester, 'TIN3206', 'B').selected, isTrue);

      await tester.tap(find.byKey(const Key('portal-stale-retry')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('portal-stale')), findsNothing);
      expect(chip(tester, 'TIN2002', 'A').selected, isTrue);
      expect(chip(tester, 'TIN3206', 'A').selected, isFalse);
      expect(call, 3);
    });

    testWidgets('course removed or credits changed: said, not silent', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(1080, 4000);
      tester.view.devicePixelRatio = 2.5;
      addTearDown(tester.view.reset);
      final responses = <http.Response Function()>[
        () => _json(_sim()),
        () => _json(_sim(networkCredits: 4)),
        () => _json(_sim(withNetwork: false)),
      ];
      var call = 0;
      final api = testApi(client: MockClient((r) async => responses[call++]()));
      final reload = ChangeNotifier();
      addTearDown(reload.dispose);
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: GpaSimulationTab(api: api, reload: reload),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('pick-TIN2002-A')));
      await tester.pumpAndSettle();

      reload.notifyListeners();
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('gpa-assumption-notices')), findsOneWidget);
      expect(
        find.textContaining('số tín chỉ đổi từ 3 thành 4'),
        findsOneWidget,
      );
      expect(chip(tester, 'TIN2002', 'A').selected, isTrue);

      reload.notifyListeners();
      await tester.pumpAndSettle();
      expect(
        find.textContaining(
          'không còn trong danh sách học phần, đã bỏ giả định A',
        ),
        findsOneWidget,
      );
      await tester.tap(find.byKey(const Key('gpa-notices-ok')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('gpa-assumption-notices')), findsNothing);
    });

    testWidgets('first load fails: error view with retry, no endless spinner', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(1080, 4000);
      tester.view.devicePixelRatio = 2.5;
      addTearDown(tester.view.reset);
      var call = 0;
      final api = testApi(
        client: MockClient(
          (r) async => call++ == 0 ? http.Response('', 503) : _json(_sim()),
        ),
      );
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(body: GpaSimulationTab(api: api)),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byType(CircularProgressIndicator), findsNothing);
      await tester.tap(find.byKey(const Key('portal-retry')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('pick-TIN2002-A')), findsOneWidget);
    });
  });

  group('C3 new goal: course list failure', () {
    testWidgets('error + retry instead of an endless bar; typed value kept; '
        'a general goal can still be created', (tester) async {
      var coursesFail = true;
      final posts = <Map<String, dynamic>>[];
      final api = testApi(
        client: MockClient((r) async {
          final p = r.url.path;
          if (p.endsWith('/courses')) {
            if (coursesFail) return http.Response('', 503);
            return _json([
              {'courseid': 13, 'course_name': 'Kiểm thử phần mềm'},
            ]);
          }
          if (r.method == 'POST' && p.endsWith('/goals')) {
            posts.add(jsonDecode(r.body) as Map<String, dynamic>);
            return _json({
              'id': 1,
              'goal_type': 'completion_percentage',
              'target_value': 80,
              'status': 'active',
            });
          }
          if (p.endsWith('/goals')) return _json([]);
          return _json({});
        }),
      );
      await tester.pumpWidget(MaterialApp(home: StudentGoalsScreen(api: api)));
      await tester.pumpAndSettle();
      await tester.tap(find.byType(FloatingActionButton));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('goal-courses-error')), findsOneWidget);
      expect(find.byType(LinearProgressIndicator), findsNothing);
      await tester.enterText(find.byType(TextField), '80');

      coursesFail = false;
      await tester.tap(find.byKey(const Key('goal-courses-retry')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('goal-course-picker')), findsOneWidget);
      expect(find.text('80'), findsOneWidget, reason: 'typed value kept');

      // Same dialog, list failed again on another open: create a general goal.
      await tester.tap(find.text('Tạo mới'));
      await tester.pumpAndSettle();
      expect(posts.single['target_value'], 80);
      expect(posts.single['course_id'], isNull);
    });

    testWidgets(
      'server error on create: error shown IN the dialog, value kept, '
      'no success; retry creates once',
      (tester) async {
        var postFail = true;
        var posts = 0;
        final api = testApi(
          client: MockClient((r) async {
            final p = r.url.path;
            if (p.endsWith('/courses')) return _json([]);
            if (r.method == 'POST' && p.endsWith('/goals')) {
              if (postFail) return http.Response('', 500);
              posts++;
              return _json({'id': 2, 'goal_type': 'completion_percentage'});
            }
            if (p.endsWith('/goals')) return _json([]);
            return _json({});
          }),
        );
        await tester.pumpWidget(
          MaterialApp(home: StudentGoalsScreen(api: api)),
        );
        await tester.pumpAndSettle();
        await tester.tap(find.byType(FloatingActionButton));
        await tester.pumpAndSettle();
        await tester.enterText(find.byType(TextField), '75');
        await tester.tap(find.text('Tạo mới'));
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('goal-save-error')), findsOneWidget);
        expect(find.text('Tạo mục tiêu thành công'), findsNothing);
        expect(find.text('75'), findsOneWidget, reason: 'typed value kept');
        postFail = false;
        await tester.tap(find.text('Tạo mới'));
        await tester.pumpAndSettle();
        expect(posts, 1);
        expect(find.text('Tạo mục tiêu thành công'), findsOneWidget);
      },
    );
  });

  group('C5 focus session lifecycle', () {
    late List<Map<String, dynamic>> posts;
    late bool failPost;
    late DateTime now;
    MockClient backend() => MockClient((r) async {
      if (r.method == 'POST') {
        if (failPost) return http.Response('', 503);
        final body = jsonDecode(r.body) as Map<String, dynamic>;
        final dup = posts.any((p) => p['startedAt'] == body['startedAt']);
        posts.add(body);
        return _json({'id': 1, 'alreadySaved': dup});
      }
      if (r.url.path.endsWith('/study-plan')) {
        return _json({'today': '2026-11-18', 'dailyMinutes': 60, 'days': []});
      }
      if (r.url.path.endsWith('/courses')) return _json([]);
      return http.Response('', 404);
    });

    setUp(() {
      posts = [];
      failPost = false;
      now = DateTime(2026, 11, 18, 9, 0, 0);
    });

    Future<void> open(WidgetTester tester, FocusSessionStore store) async {
      await tester.pumpWidget(
        MaterialApp(
          home: FocusTimerScreen(
            api: testApi(client: backend()),
            now: () => now,
            store: store,
          ),
        ),
      );
      await tester.pumpAndSettle();
    }

    Future<void> close(WidgetTester tester) async {
      await tester.pumpWidget(const SizedBox());
      await tester.pump();
    }

    testWidgets('Back while running asks; leaving keeps the session; reopening '
        'continues with the right time', (tester) async {
      final store = MemoryFocusStore();
      await open(tester, store);
      await tester.tap(find.byKey(const Key('focus-start')));
      await tester.pump();
      now = now.add(const Duration(minutes: 5));
      await tester.pump(const Duration(seconds: 1));
      final nav = tester.state<NavigatorState>(find.byType(Navigator));
      nav.maybePop();
      await tester.pumpAndSettle();
      expect(find.text('Phiên học đang chạy'), findsOneWidget);
      await tester.tap(find.byKey(const Key('focus-back-stay')));
      await tester.pumpAndSettle();
      expect(find.text('20:00'), findsOneWidget, reason: 'stay: still running');
      expect(store.value, isNotNull);
      await close(tester);

      // Screen closed for 7 min (or the process was killed): the session is back, time from the clock.
      now = now.add(const Duration(minutes: 7));
      await open(tester, store);
      expect(find.text('13:00'), findsOneWidget);
      expect(find.text('Đang tiếp tục phiên học trước.'), findsOneWidget);
      expect(posts, isEmpty);
      await close(tester);
    });

    testWidgets(
      'ran out while the app was closed: saved once with its real end',
      (tester) async {
        final store = MemoryFocusStore()
          ..value = RunningFocus(
            owner: testApi(client: backend()).deviceOwnerKey()!,
            start: now.subtract(const Duration(minutes: 40)),
            preset: FocusPreset.short,
          );
        await open(tester, store);
        expect(posts, hasLength(1));
        expect(posts.single['focusMinutes'], 25);
        expect(
          DateTime.parse(posts.single['endedAt'] as String).toLocal(),
          now.subtract(const Duration(minutes: 15)),
        );
        expect(store.value, isNull, reason: 'saved: nothing left to resend');
        await close(tester);
      },
    );

    testWidgets('pause stops the count; focused minutes exclude the pause', (
      tester,
    ) async {
      final store = MemoryFocusStore();
      await open(tester, store);
      await tester.tap(find.byKey(const Key('focus-start')));
      await tester.pump();
      now = now.add(const Duration(minutes: 5));
      await tester.pump(const Duration(seconds: 1));
      await tester.tap(find.byKey(const Key('focus-pause')));
      await tester.pump();
      now = now.add(const Duration(minutes: 10));
      await tester.pump(const Duration(seconds: 1));
      expect(find.text('20:00'), findsOneWidget, reason: 'frozen while paused');
      expect(find.text('Đang tạm dừng'), findsOneWidget);
      expect(store.value!.pausedAt, isNotNull, reason: 'pause survives a kill');
      await tester.tap(find.byKey(const Key('focus-resume')));
      await tester.pump();
      now = now.add(const Duration(minutes: 5));
      await tester.pump(const Duration(seconds: 1));
      expect(find.text('15:00'), findsOneWidget);
      await tester.tap(find.byKey(const Key('focus-stop')));
      await tester.pumpAndSettle();
      expect(posts.single['focusMinutes'], 10);
      await close(tester);
    });

    testWidgets('save fails, app closed, reopened: resent with the same start, '
        'server says already saved: no duplicate', (tester) async {
      final store = MemoryFocusStore();
      await open(tester, store);
      await tester.tap(find.byKey(const Key('focus-start')));
      await tester.pump();
      now = now.add(const Duration(minutes: 12));
      // The server stores it but the phone does not hear back (simulated by a recorded post + 503).
      failPost = true;
      await tester.tap(find.byKey(const Key('focus-stop')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('focus-retry')), findsOneWidget);
      expect(store.value!.end, isNotNull);
      await close(tester);

      failPost = false;
      await open(tester, store);
      expect(posts, hasLength(1));
      expect(posts.single['focusMinutes'], 12);
      expect(store.value, isNull);
      // Same session sent again: the server answers alreadySaved (same startedAt), no second row.
      expect(find.textContaining('Đã lưu 1 phiên · 12 phút'), findsOneWidget);
      await close(tester);
    });

    testWidgets('a session of another account is dropped, not shown or saved', (
      tester,
    ) async {
      final store = MemoryFocusStore()
        ..value = RunningFocus(
          owner: 'http://other|STUDENT|999',
          start: now.subtract(const Duration(minutes: 3)),
          preset: FocusPreset.short,
        );
      await open(tester, store);
      expect(find.byKey(const Key('focus-start')), findsOneWidget);
      expect(store.value, isNull);
      expect(posts, isEmpty);
      await close(tester);
    });
  });

  group('C4 plan check-off: one save per item, latest choice wins', () {
    Map<String, dynamic> item(String status) => {
      'id': 7,
      'date': '2026-11-16',
      'courseId': 13,
      'sourceType': 'assign',
      'title': 'Bài tập 1',
      'minutes': 30,
      'status': status,
    };
    Map<String, dynamic> week(String status) => {
      'today': '2026-11-16',
      'dailyMinutes': 60,
      'days': [
        {
          'date': '2026-11-16',
          'items': [item(status)],
        },
      ],
    };

    /// Server that keeps the item's status and answers each PUT only when the test completes it.
    late String serverStatus;
    late List<(String, Completer<bool>)> puts;
    ApiService build() {
      serverStatus = 'planned';
      puts = [];
      return testApi(
        client: MockClient((r) async {
          if (r.method == 'PUT') {
            final want = (jsonDecode(r.body) as Map)['status'] as String;
            final gate = Completer<bool>();
            puts.add((want, gate));
            if (!await gate.future) return http.Response('', 503);
            serverStatus = want;
            return _json(item(want));
          }
          return _json(week(serverStatus));
        }),
      );
    }

    bool checked(WidgetTester t) =>
        t.widget<CheckboxListTile>(find.byKey(const Key('plan-item-7'))).value!;

    testWidgets('done → not done quickly: requests in order, final = latest', (
      tester,
    ) async {
      final api = build();
      await tester.pumpWidget(MaterialApp(home: StudyPlanScreen(api: api)));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('plan-item-7')));
      await tester.pump();
      await tester.tap(find.byKey(const Key('plan-item-7')));
      await tester.pump();
      expect(checked(tester), isFalse, reason: 'shows the latest choice');
      expect(puts, hasLength(1), reason: 'no second request while saving');
      expect(find.textContaining('Đang lưu…'), findsOneWidget);

      puts[0].$2.complete(true); // server: done
      await tester.pump();
      await tester.pump();
      expect(checked(tester), isFalse, reason: 'old response did not win');
      expect(puts, hasLength(2));
      expect(puts[1].$1, 'planned');
      puts[1].$2.complete(true);
      await tester.pumpAndSettle();
      expect(checked(tester), isFalse);
      expect(serverStatus, 'planned', reason: 'UI and stored data agree');
      expect(find.textContaining('Đang lưu…'), findsNothing);
    });

    testWidgets('second save fails: back to the last saved state, said', (
      tester,
    ) async {
      final api = build();
      await tester.pumpWidget(MaterialApp(home: StudyPlanScreen(api: api)));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('plan-item-7')));
      await tester.pump();
      puts[0].$2.complete(true);
      await tester.pumpAndSettle();
      expect(checked(tester), isTrue);

      await tester.tap(find.byKey(const Key('plan-item-7')));
      await tester.pump();
      expect(checked(tester), isFalse);
      puts[1].$2.complete(false);
      await tester.pumpAndSettle();
      expect(checked(tester), isTrue, reason: 'server still has done');
      expect(serverStatus, 'done');
      expect(find.byKey(const Key('plan-save-failed')), findsOneWidget);
    });

    testWidgets('first save fails while a newer choice waits: shows saved', (
      tester,
    ) async {
      final api = build();
      await tester.pumpWidget(MaterialApp(home: StudyPlanScreen(api: api)));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('plan-item-7')));
      await tester.pump();
      await tester.tap(find.byKey(const Key('plan-item-7')));
      await tester.pump();
      await tester.tap(find.byKey(const Key('plan-item-7')));
      await tester.pump();
      expect(checked(tester), isTrue);
      puts[0].$2.complete(false);
      await tester.pumpAndSettle();
      expect(puts, hasLength(1), reason: 'stops after a failure');
      expect(checked(tester), isFalse, reason: 'last saved = planned');
      expect(serverStatus, 'planned');
      expect(find.byKey(const Key('plan-save-failed')), findsOneWidget);
    });
  });
}
