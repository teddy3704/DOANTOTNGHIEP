// 21/11 (c): the class is a workspace (support / forecast / overview / students → profile) and the roster keeps its
// grouping controls with an honest note when the source has no cohort or major per student.
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:lms_mobile_app/models/calendar_event.dart';
import 'package:lms_mobile_app/models/teaching.dart';
import 'package:lms_mobile_app/screens/gon/notification_bell.dart';
import 'package:lms_mobile_app/screens/gon/teacher_classes_gon.dart';
import 'package:lms_mobile_app/screens/teacher/teacher_monitoring_screens.dart';

import 'support/mock_api.dart';

const _json = {'content-type': 'application/json; charset=utf-8'};

TeachingClass _cls({bool rosterOnly = false}) => TeachingClass.fromJson({
  'courseId': 7,
  'courseName': 'Lập trình web',
  'termLabel': 'HK1 2026-2027',
  'dataScope': rosterOnly ? 'CHI_GHI_DANH' : 'DAY_DU',
  'studentCount': 2,
});

http.Client _api({List<Map<String, Object?>>? groups}) => MockClient((r) async {
  final p = r.url.path;
  if (p.endsWith('/classes/7')) {
    return http.Response(
      jsonEncode({
        'courseId': 7,
        'courseName': 'Lập trình web',
        'termLabel': 'HK1 2026-2027',
        'dataScope': 'DAY_DU',
        'studentCount': 2,
      }),
      200,
      headers: _json,
    );
  }
  if (p.endsWith('/classes/summary')) {
    return http.Response(
      jsonEncode({
        'groupBy': 'term',
        'totals': {'classes': 1, 'enrolments': 2, 'uniqueStudents': 2},
        'terms': [],
        'groups': [
          {'key': 'HK1', 'label': 'HK1 2026-2027', 'classes': 1, 'enrolments': 2, 'uniqueStudents': 2},
        ],
      }),
      200,
      headers: _json,
    );
  }
  if (p.endsWith('/classes')) {
    return http.Response(
      jsonEncode({
        'total': 1,
        'offset': 0,
        'limit': 30,
        'items': [
          {'courseId': 7, 'courseName': 'Lập trình web', 'termLabel': 'HK1 2026-2027', 'dataScope': 'DAY_DU', 'studentCount': 2},
        ],
      }),
      200,
      headers: _json,
    );
  }
  if (p.endsWith('/classes/7/students')) {
    return http.Response(
      jsonEncode({
        'classTotal': 2,
        'total': 2,
        'offset': 0,
        'levelsComputed': true,
        'groups':
            groups ??
            [
              {'key': '_none', 'label': 'Chưa xác định', 'students': 2},
            ],
        'items': [
          {'userId': 31, 'student_code': '2100001', 'level': 'RED'},
          {'userId': 32, 'level': 'GREEN'},
        ],
      }),
      200,
      headers: _json,
    );
  }
  return http.Response('[]', 200, headers: _json);
});

void main() {
  testWidgets('class detail opens support / forecast already scoped to this class', (
    tester,
  ) async {
    final opened = <int>[];
    final api = testApi(client: _api());
    await tester.pumpWidget(
      MaterialApp(
        home: ClassDetailScreen(api: api, initial: _cls(), onOpenTab: opened.add),
      ),
    );
    await tester.pumpAndSettle();
    for (final key in [
      'class-overview',
      'class-students',
      'class-attendance',
      'class-activities',
      'class-analytics',
      'class-support',
      'class-forecast',
    ]) {
      await tester.scrollUntilVisible(find.byKey(Key(key)), 100);
      expect(find.byKey(Key(key)), findsOneWidget, reason: key);
    }
    await tester.tap(find.byKey(const Key('class-support')));
    await tester.pumpAndSettle();
    expect(opened, [1]);
  });

  testWidgets('opening a scoped tab from a class goes back to Lớp tôi dạy, never to the sign-in screen below', (
    tester,
  ) async {
    final opened = <int>[];
    final api = testApi(client: _api());
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => Scaffold(
            body: Center(
              child: TextButton(
                onPressed: () => Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => Scaffold(
                      body: ClassesTab(
                        api: api,
                        unread: UnreadCounter(api, teacher: true),
                        onOpenTab: opened.add,
                      ),
                    ),
                  ),
                ),
                child: const Text('SIGN-IN'),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('SIGN-IN'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Lập trình web').first);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('class-support')));
    await tester.pumpAndSettle();
    expect(opened, [1]);
    expect(find.text('SIGN-IN'), findsNothing);
    expect(find.byType(ClassesTab), findsOneWidget);
  });

  testWidgets('roster: row opens the learning profile; no-MSSV row stays distinguishable', (
    tester,
  ) async {
    final api = testApi(client: _api());
    await tester.pumpWidget(
      MaterialApp(home: ClassStudentsScreen(api: api, cls: _cls())),
    );
    await tester.pumpAndSettle();
    expect(find.text('2100001'), findsOneWidget);
    expect(find.text('Không có MSSV · ID LMS 32'), findsOneWidget);
    await tester.tap(find.text('2100001'));
    await tester.pumpAndSettle();
    expect(find.byType(StudentMonitoringDetailScreen), findsOneWidget);
  });

  testWidgets('roster: grouping control stays; unavailable criterion says why', (
    tester,
  ) async {
    final api = testApi(client: _api());
    await tester.pumpWidget(
      MaterialApp(home: ClassStudentsScreen(api: api, cls: _cls())),
    );
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('students-groupby')), findsOneWidget);
    expect(find.byKey(const Key('students-group-unavailable')), findsOneWidget);
    expect(find.textContaining('khóa tuyển'), findsWidgets);
    await tester.tap(find.text('Ngành'));
    await tester.pumpAndSettle();
    // The other criterion is checked on its own and still reachable.
    expect(find.textContaining('Chưa nhóm theo ngành'), findsOneWidget);
  });

  testWidgets('roster: groups shown when the source has values', (tester) async {
    final api = testApi(
      client: _api(
        groups: [
          {'key': 'K47', 'label': 'K47', 'students': 1},
          {'key': '_none', 'label': 'Chưa xác định', 'students': 1},
        ],
      ),
    );
    await tester.pumpWidget(
      MaterialApp(home: ClassStudentsScreen(api: api, cls: _cls())),
    );
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('roster-group-K47')), findsOneWidget);
    expect(find.byKey(const Key('students-group-unavailable')), findsNothing);
  });

  test('calendar event keeps its course id so a tap can open that course', () {
    final e = CalendarEvent.fromJson({
      'uid': 'd1',
      'type': 'deadline',
      'title': 'Bài 1',
      'courseId': 7,
      'courseName': 'Lập trình web',
      'start': '2026-11-22T10:00:00Z',
    });
    expect(e.courseId, 7);
  });
}
