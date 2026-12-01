import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:lms_mobile_app/core/app_features.dart';
import 'package:lms_mobile_app/core/app_settings.dart';
import 'package:lms_mobile_app/core/theme/app_theme.dart';
import 'package:lms_mobile_app/models/grade_forecast.dart';
import 'package:lms_mobile_app/models/learning_health.dart';
import 'package:lms_mobile_app/models/portal.dart';
import 'package:lms_mobile_app/models/teacher_support.dart';
import 'package:lms_mobile_app/screens/gon/notification_bell.dart';
import 'package:lms_mobile_app/screens/gon/teacher_gon.dart';
import 'package:lms_mobile_app/screens/student/grade_forecast_screen.dart';
import 'package:lms_mobile_app/screens/student/student_main_screen.dart';
import 'package:lms_mobile_app/screens/teacher/teacher_main_screen.dart';
import 'package:lms_mobile_app/widgets/async_tab.dart';

import 'support/mock_api.dart';

/// TINH-GON: bản gọn (APP_MODE=gon) — lối vào, nội dung ba điểm nổi bật, trạng thái trống/lỗi, không tràn ở 384 dp.
http.Response _json(Object body, [int status = 200]) => http.Response.bytes(
  utf8.encode(jsonEncode(body)),
  status,
  headers: {'content-type': 'application/json; charset=utf-8'},
);

final _now = DateTime.now().millisecondsSinceEpoch ~/ 1000;

Map<String, dynamic> _course(
  int id,
  String name,
  int score,
  String level, {
  int overdue = 0,
}) => {
  'courseId': id,
  'courseName': name,
  'score': score,
  'level': level,
  'reasons': [
    if (overdue >= 3)
      {
        'points': 30,
        'label': '$overdue bài quá hạn (≥3 bài)',
        'code': 'OVERDUE',
      },
    if (score >= 60)
      {
        'points': 40,
        'label': '20 ngày chưa nộp bài (≥14 ngày)',
        'code': 'INACTIVE',
      },
  ],
  'actions': [],
  'metrics': {
    'daysSinceLastActivity': 20,
    'overdueTasks': overdue,
    'progress': 80.0,
    'eventsLast7Days': 0,
    'completedActivities': 8,
    'totalActivities': 10,
  },
  'thresholds': {'watch': 30, 'needsSupport': 60, 'max': 100},
  'improvements': [
    if (score >= 30)
      {
        'code': 'SUBMIT_OVERDUE',
        'count': 1,
        'scoreFrom': score,
        'scoreTo': 15,
        'levelTo': 'Xanh',
        'title': 'Nộp 1 trong 3 bài quá hạn thì sẽ chuyển lên mức Xanh.',
      },
  ],
};

Map<String, dynamic> _terms({bool complete = true}) => {
  'complete': complete,
  'note': complete
      ? null
      : 'Chỉ gồm học phần có lớp trên LMS. Danh sách đầy đủ cần bảng điểm Portal.',
  'currentTerm': 'HK1 2026-2027',
  'terms': [
    {
      'key': 'HK1 2026-2027',
      'label': 'HK1 2026-2027',
      'current': true,
      'summary': {
        'courses': 3,
        'credits': 7,
        'inProgress': 2,
        'lmsOnly': 1,
        'gpa4': null,
      },
      'courses': [
        {
          'code': '20CT2202',
          'name': 'Phát triển ứng dụng Desktop',
          'credits': 4,
          'status': 'IN_PROGRESS',
          'source': 'BOTH',
          'lmsCourseId': 1,
          'level': 'RED',
          'reason': '3 bài quá hạn (≥3 bài)',
        },
        {
          'code': '20TA0003',
          'name': 'Tiếng Anh 3',
          'credits': 3,
          'status': 'IN_PROGRESS',
          'source': 'PORTAL_ONLY',
        },
        {
          'code': null,
          'name': 'Lập trình Web',
          'credits': null,
          'status': 'IN_PROGRESS',
          'source': 'LMS_ONLY',
          'notInPortal': true,
          'lmsCourseId': 2,
        },
      ],
    },
    {
      'key': 'HK3 2025-2026',
      'label': 'HK3 2025-2026',
      'current': false,
      'summary': {
        'courses': 1,
        'credits': 3,
        'inProgress': 0,
        'lmsOnly': 0,
        'gpa4': 3.0,
        'gpa10': 7.0,
      },
      'courses': [
        {
          'code': '20CT1201',
          'name': 'Cấu trúc dữ liệu',
          'credits': 3,
          'status': 'SCORED',
          'source': 'PORTAL_ONLY',
          'score10': 7.0,
          'score4': 3.0,
          'letter': 'B',
        },
      ],
    },
  ],
};

MockClient _studentApi({
  bool portalLinked = true,
  bool healthFails = false,
  Object? terms,
}) => MockClient((r) async {
  final p = r.url.path;
  if (p.endsWith('/terms')) {
    if (terms == 'fail') return _json({'message': 'lỗi'}, 500);
    return _json(terms ?? _terms());
  }
  if (p.endsWith('/portal/gpa-simulation')) {
    if (!portalLinked) return _json({'code': 'PORTAL_NOT_LINKED'}, 404);
    return _json({
      'gpa4': 2.3,
      'credits': 135,
      'remainingCredits': 18,
      'bands': [
        {'name': 'Khá', 'min': 2.5},
        {'name': 'Trung bình', 'min': 2.0},
      ],
      'conversion': [
        {'letter': 'A', 'min10': 8.5, 'score4': 4.0},
        {'letter': 'B', 'min10': 7.0, 'score4': 3.0},
        {'letter': 'D', 'min10': 4.0, 'score4': 1.0},
      ],
      'courses': [
        {
          'code': '20CT2202',
          'name': 'Phát triển ứng dụng Desktop',
          'credits': 4,
          'status': 'IN_LMS',
          'improvement': true,
          'previousScore4': 1.0,
        },
      ],
    });
  }
  if (p.endsWith('/learning-health')) {
    if (healthFails) return _json({'message': 'lỗi'}, 500);
    return _json({
      'level': 'RED',
      'counts': {'RED': 1, 'YELLOW': 1, 'GREEN': 1},
      'courses': [
        _course(1, 'Phát triển ứng dụng Desktop', 80, 'RED', overdue: 3),
        _course(2, 'Lập trình Web', 30, 'YELLOW', overdue: 3),
        _course(3, 'Cơ sở dữ liệu', 0, 'GREEN'),
      ],
    });
  }
  if (p.endsWith('/tasks')) {
    return _json([
      for (var i = 0; i < 3; i++)
        {
          'courseid': 1,
          'course_name': 'Phát triển ứng dụng Desktop',
          'title': 'Bài quá hạn ${i + 1}',
          'task_type': 'assignment',
          'due_time': _now - (i + 2) * 86400,
          'task_status': 'overdue',
          'moodle_path': '/mod/assign/view.php?id=${10 + i}',
          'coursemoduleid': 10 + i,
        },
      {
        'courseid': 2,
        'title': 'Bài đã xong',
        'task_type': 'assignment',
        'due_time': _now - 86400,
        'task_status': 'completed',
      },
    ]);
  }
  if (p.endsWith('/portal/summary')) {
    if (!portalLinked) return _json({'code': 'PORTAL_NOT_LINKED'}, 404);
    return _json({'cumulativeGpa4': 2.3, 'cumulativeCredits': 135});
  }
  if (p.endsWith('/notifications')) return _json([]);
  if (p.endsWith('/courses')) {
    return _json([
      {'courseid': 1, 'course_name': 'Phát triển ứng dụng Desktop'},
      {'courseid': 2, 'course_name': 'Lập trình Web'},
    ]);
  }
  if (p.endsWith('/grade-forecast')) {
    return _json({
      'current': 60.0,
      'passPercent': 50.0,
      'passSource': 'default',
      'gradedContribution': 30.0,
      'remainingWeight': 0.5,
      'items': [
        {
          'gradeItemId': 1,
          'name': 'Bài 1',
          'scorePercent': 60.0,
          'weight': 0.5,
        },
        {'gradeItemId': 2, 'name': 'Bài 2', 'weight': 0.5},
      ],
    });
  }
  return _json({'message': 'not mocked $p'}, 404);
});

Future<void> _phone(
  WidgetTester tester, {
  double textScale = 1.0,
  double width = 384,
}) async {
  tester.view.physicalSize = Size(width, 832);
  tester.view.devicePixelRatio = 1;
  tester.platformDispatcher.textScaleFactorTestValue = textScale;
  addTearDown(tester.view.reset);
  addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
}

Future<void> _see(WidgetTester tester, Finder f) async {
  await tester.scrollUntilVisible(
    f,
    150,
    scrollable: find.byType(Scrollable).last,
  );
  await tester.pumpAndSettle();
}

/// 21/11: màn đầu của giảng viên là "Lớp tôi dạy"; "Cần hỗ trợ" là tab thứ hai.
Future<void> _openSupport(WidgetTester tester, {bool settle = true}) async {
  await tester.tap(
    find.descendant(
      of: find.byKey(const Key('gon-teacher-nav')),
      matching: find.byIcon(Icons.support_agent_outlined),
    ),
  );
  if (settle) {
    await tester.pumpAndSettle();
  } else {
    await tester.pump();
  }
}

void main() {
  setUp(() => AppFeatures.debugSetCompact(true));
  tearDown(() {
    AppFeatures.debugSetCompact(false);
    AppFeatures.debugSetConfidence(null);
    AppSettings.presentationMode.value = false;
  });

  group('công tắc', () {
    test('mặc định là bản gọn; day_du bật bản đầy đủ', () {
      AppFeatures.debugSetCompact(null);
      // 14/11: kiểm theo cờ build, để lần chạy --dart-define=APP_MODE=day_du cũng đúng (trước đây luôn hỏng ở lần đó).
      if (const String.fromEnvironment('APP_MODE') == 'day_du') {
        expect(AppFeatures.mode, 'day_du');
        expect(AppFeatures.compact, isFalse);
      } else {
        expect(AppFeatures.mode, 'gon');
        expect(AppFeatures.compact, isTrue);
      }
      expect(AppFeatures.showConfidence, isFalse);
    });

    testWidgets(
      'bản gọn: 5 tab gồm Học phần và Việc cần làm, không còn lối vào chức năng phụ ở các tab chính',
      (tester) async {
        await _phone(tester);
        await tester.pumpWidget(
          MaterialApp(
            home: StudentMainScreen(apiService: testApi(client: _studentApi())),
          ),
        );
        await tester.pumpAndSettle();
        final nav = find.byKey(const Key('gon-student-nav'));
        expect(nav, findsOneWidget);
        // 21/11 (góp ý GVHD): Học phần và Việc cần làm là việc hằng ngày, vào trực tiếp từ thanh điều hướng.
        expect(
          find.descendant(
            of: nav,
            matching: find.byType(NavigationDestination),
          ),
          findsNWidgets(5),
        );
        expect(find.byKey(const Key('nav-courses')), findsOneWidget);
        expect(find.byKey(const Key('nav-tasks')), findsOneWidget);
        expect(find.byKey(const Key('student-account')), findsOneWidget);
        for (final hidden in ['Khóa học', 'Lịch học']) {
          expect(find.text(hidden), findsNothing, reason: hidden);
        }
        // Tìm kiếm (có từ bản đầy đủ) được khôi phục trên Tổng quan; công cụ học tập có lối tắt ngay trên Tổng quan.
        expect(find.byTooltip('Tìm kiếm'), findsOneWidget);
        await _see(tester, find.byKey(const Key('overview-tools')));
        expect(find.byKey(const Key('quick-calendar')), findsOneWidget);
        expect(find.text('Lịch hạn nộp'), findsOneWidget);
        expect(find.byKey(const Key('notification-bell')), findsOneWidget);
      },
    );

    testWidgets('bản đầy đủ vẫn còn tab Phân tích và Việc cần làm', (
      tester,
    ) async {
      AppFeatures.debugSetCompact(false);
      await _phone(tester);
      await tester.pumpWidget(
        MaterialApp(
          home: StudentMainScreen(apiService: testApi(client: _studentApi())),
        ),
      );
      await tester.pump();
      expect(find.byKey(const Key('gon-student-nav')), findsNothing);
      expect(find.text('Trang chủ'), findsWidgets);
      expect(find.byTooltip('Tìm kiếm'), findsOneWidget);
    });

    testWidgets(
      'công cụ học tập: màn riêng theo nhóm (lối tắt ở Tổng quan và Cá nhân); Cá nhân chỉ tài khoản, cài đặt, trợ giúp',
      (tester) async {
        await _phone(tester);
        await tester.pumpWidget(
          MaterialApp(
            home: StudentMainScreen(apiService: testApi(client: _studentApi())),
          ),
        );
        await tester.pumpAndSettle();
        await _see(tester, find.byKey(const Key('overview-tools')));
        await tester.tap(find.text('Tất cả').last);
        await tester.pumpAndSettle();
        expect(find.text('Công cụ học tập'), findsOneWidget);
        expect(find.text('Lập kế hoạch'), findsOneWidget);
        expect(find.text('Lịch hạn nộp và kế hoạch'), findsOneWidget);
        for (final key in [
          'tool-focus',
          'tool-flashcards',
          'tool-analytics',
          'tool-achievements',
          'tool-attendance',
        ]) {
          await _see(tester, find.byKey(Key(key)));
          expect(find.byKey(Key(key)), findsOneWidget, reason: key);
        }
        expect(find.text('Hẹn giờ cho một phiên học'), findsOneWidget);
        await tester.pageBack();
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('student-account')));
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('personal-tools')), findsOneWidget);
        expect(find.byKey(const Key('personal-other-tools')), findsNothing);
        for (final key in ['personal-reminders', 'personal-intro', 'logout']) {
          await _see(tester, find.byKey(Key(key)));
          expect(find.byKey(Key(key)), findsOneWidget, reason: key);
        }
        expect(tester.takeException(), isNull);
      },
    );
  });

  group('Tổng quan (cảnh báo sớm)', () {
    for (final scale in [1.0, 1.3]) {
      testWidgets(
        'cảnh báo cao nhất có nguyên nhân cụ thể, không tràn, dài tối đa 1,5 màn (chữ $scale)',
        (tester) async {
          await _phone(tester, textScale: scale);
          await tester.pumpWidget(
            MaterialApp(
              home: StudentMainScreen(
                apiService: testApi(client: _studentApi()),
              ),
            ),
          );
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
          expect(
            find.textContaining('Phát triển ứng dụng Desktop: 3 bài quá hạn'),
            findsOneWidget,
          );
          expect(
            find.textContaining('Còn 1 học phần khác cần chú ý'),
            findsOneWidget,
          );
          final scrollable = tester.state<ScrollableState>(
            find.byType(Scrollable).first,
          );
          final viewport = scrollable.position.viewportDimension;
          // 1,5 màn ở cỡ chữ 1,0; chữ phóng to 1,3 thì nội dung cao thêm tương ứng.
          expect(
            scrollable.position.maxScrollExtent + viewport,
            lessThanOrEqualTo(832 * 1.5 * scale + 1),
            reason:
                'Tổng quan dài ${scrollable.position.maxScrollExtent + viewport} dp',
          );
          expect(find.text('Việc ưu tiên'), findsOneWidget);
          // Đường đến toàn bộ việc cần làm.
          expect(find.text('Xem tất cả'), findsOneWidget);
          await _see(tester, find.byKey(const Key('gpa-card')));
          expect(tester.takeException(), isNull);
          // 14/11: tối đa 3 thẻ ở Tổng quan (cảnh báo, việc ưu tiên gộp một thẻ, GPA).
          final list = find.byType(CourseTabList);
          final cards = find.descendant(of: list, matching: find.byType(Card));
          final topLevel = tester
              .widgetList<Card>(cards)
              .where(
                (c) => find
                    .ancestor(of: find.byWidget(c), matching: find.byType(Card))
                    .evaluate()
                    .isEmpty,
              );
          expect(
            topLevel.length,
            lessThanOrEqualTo(3),
            reason: 'Tổng quan có ${topLevel.length} thẻ',
          );
          expect(
            find.descendant(
              of: find.byKey(const Key('priority-card')),
              matching: find.byIcon(Icons.error_outline),
            ),
            findsWidgets,
          );
        },
      );
    }

    testWidgets(
      'chi tiết: bảng "Vì sao ở mức này" với ngưỡng từ máy chủ và kịch bản lên mức',
      (tester) async {
        await _phone(tester);
        await tester.pumpWidget(
          MaterialApp(
            home: StudentMainScreen(apiService: testApi(client: _studentApi())),
          ),
        );
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('overview-top-cause')));
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('why-level')), findsOneWidget);
        expect(find.text('Chỉ số cần chú ý 80/100 · mức Đỏ'), findsOneWidget);
        expect(find.text('Mức Vàng từ 30, mức Đỏ từ 60.'), findsOneWidget);
        expect(find.text('Nhiều (30)'), findsOneWidget);
        expect(
          find.textContaining('+30'),
          findsNothing,
          reason: 'không trình bày như bị cộng điểm',
        );
        await _see(tester, find.textContaining('thì sẽ chuyển lên mức Xanh'));
        await _see(tester, find.text('Bài quá hạn 1'));
        expect(find.byKey(const Key('confidence-line')), findsNothing);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'không có bảng điểm Portal: báo chưa liên kết (khác với lỗi tải)',
      (tester) async {
        await _phone(tester);
        await tester.pumpWidget(
          MaterialApp(
            home: StudentMainScreen(
              apiService: testApi(client: _studentApi(portalLinked: false)),
            ),
          ),
        );
        await tester.pumpAndSettle();
        await _see(
          tester,
          find.text('Tài khoản chưa liên kết bảng điểm Portal'),
        );
      },
    );

    testWidgets('lỗi tải cảnh báo có nút thử lại, không hiện màn trắng', (
      tester,
    ) async {
      await _phone(tester);
      await tester.pumpWidget(
        MaterialApp(
          home: StudentMainScreen(
            apiService: testApi(client: _studentApi(healthFails: true)),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Thử lại'), findsWidgets);
    });
  });

  group('Điểm cần đạt', () {
    test(
      'Cách tính: không còn khả thi nói rõ điểm cao nhất có thể đạt; điểm 0 khác chưa có điểm',
      () {
        final f = GradeForecast.fromJson({
          'passPercent': 50.0,
          'passSource': 'default',
          'gradedContribution': 0.0,
          'remainingWeight': 0.5,
          'items': [
            {'gradeItemId': 1, 'name': 'A', 'scorePercent': 0.0, 'weight': 0.5},
            {'gradeItemId': 2, 'name': 'B', 'weight': 0.5},
          ],
        });
        expect(f.graded.length, 1, reason: 'điểm 0 là đã có điểm');
        final steps = ForecastMethodCard(data: f).steps().join('\n');
        expect(steps, contains('cần trung bình 100,0%'));
        expect(steps, contains('90%: không còn khả thi'));
        expect(steps, contains('điểm cao nhất có thể đạt là 50,0%'));
        final all = GradeForecast.fromJson({
          'passPercent': 50.0,
          'gradedContribution': 70.0,
          'remainingWeight': 0.0,
          'items': [
            {
              'gradeItemId': 1,
              'name': 'A',
              'scorePercent': 70.0,
              'weight': 1.0,
            },
          ],
        });
        expect(
          ForecastMethodCard(data: all).steps().join(),
          contains('Đã chấm hết các bài'),
        );
      },
    );

    testWidgets('chọn khóa và xem điểm cần đạt, có mục Cách tính', (
      tester,
    ) async {
      await _phone(tester);
      await tester.pumpWidget(
        MaterialApp(
          home: StudentMainScreen(apiService: testApi(client: _studentApi())),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byIcon(Icons.calculate_outlined));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('forecast-course-picker')), findsOneWidget);
      expect(find.byKey(const Key('forecast-conclusion')), findsOneWidget);
      await _see(tester, find.byKey(const Key('forecast-method')));
      expect(find.text('Cách tính'), findsOneWidget);
      expect(find.textContaining('Lưu làm mục tiêu'), findsNothing);
      expect(tester.takeException(), isNull);
    });
  });

  group('Giảng viên: Cần hỗ trợ', () {
    Map<String, dynamic> row(
      int id,
      String label,
      int score,
      String level,
      int overdue, {
      int courseId = 1,
    }) => {
      'userid': id,
      'fullname': label,
      'student_code': label,
      'courseId': courseId,
      'courseName': 'Lập trình hướng đối tượng',
      'courseShortname': 'OOP-K49A',
      'score': score,
      'level': level,
      'reasons': [
        {
          'points': 30,
          'label': '$overdue bài quá hạn (≥3 bài)',
          'code': 'OVERDUE',
        },
      ],
      'metrics': {
        'overdueTasks': overdue,
        'daysSinceLastActivity': 9,
        'eventsLast7Days': 0,
      },
      'improvements': [],
      'suggestions': [
        {
          'code': 'REMIND_OVERDUE',
          'text':
              'Nhắc sinh viên nộp các bài quá hạn; cân nhắc gia hạn nếu có lý do chính đáng.',
        },
      ],
      'tasks': [
        {
          'title': 'Bài 3',
          'type': 'assignment',
          'dueTime': _now - 5 * 86400,
          'status': 'OVERDUE',
          'overdueDays': 5,
        },
      ],
      'courseCount': 1,
    };

    MockClient teacherApi({bool empty = false, bool fail = false}) =>
        MockClient((r) async {
          final p = r.url.path;
          if (p.endsWith('/support')) {
            if (fail) return _json({'message': 'lỗi'}, 500);
            return _json({
              'thresholds': {'watch': 30, 'needsSupport': 60, 'max': 100},
              'courses': [
                {
                  'courseId': 1,
                  'courseName': 'Lập trình hướng đối tượng',
                  'courseShortname': 'OOP-K49A',
                  'studentCount': 40,
                  'flagged': empty ? 0 : 3,
                },
              ],
              'students': empty
                  ? []
                  : [
                      row(1, '2299901', 80, 'RED', 3),
                      row(2, '2298802', 40, 'YELLOW', 1),
                      row(3, 'Thiếu MSSV', 30, 'YELLOW', 0),
                    ],
            });
          }
          if (p.endsWith('/notifications')) return _json([]);
          if (p.endsWith('/notes')) return _json([]);
          if (p.contains('/portal/')) {
            return _json({'code': 'PORTAL_NOT_LINKED'}, 404);
          }
          return _json({'message': 'not mocked $p'}, 404);
        });

    test('lọc theo mức và tìm MSSV khớp phần đầu', () {
      SupportStudent s(int id, String label, String level) => SupportStudent(
        userId: id,
        courseId: 1,
        score: 50,
        name: label,
        courseName: 'A',
        level: HealthLevel.parse(level),
      );
      final all = [
        s(1, '2299901', 'RED'),
        s(2, '2298802', 'YELLOW'),
        s(3, '2112001', 'YELLOW'),
      ];
      expect(filterSupport(all, query: '229').map((e) => e.userId), [1, 2]);
      expect(
        filterSupport(all, query: '901'),
        isEmpty,
        reason: 'chỉ khớp phần đầu',
      );
      expect(filterSupport(all, level: LevelFilter.red).map((e) => e.userId), [
        1,
      ]);
      expect(
        filterSupport(
          all,
          level: LevelFilter.yellow,
          query: '22',
        ).map((e) => e.userId),
        [2],
      );
      expect(filterSupport(all, courseId: 9), isEmpty);
    });

    for (final scale in [1.0, 1.3]) {
      testWidgets(
        'danh sách MSSV, lọc, "Thiếu MSSV", không tràn ở 384 dp (chữ $scale)',
        (tester) async {
          await _phone(tester, textScale: scale);
          await tester.pumpWidget(
            MaterialApp(
              home: TeacherMainScreen(
                apiService: testApi(client: teacherApi()),
              ),
            ),
          );
          await tester.pumpAndSettle();
          await _openSupport(tester);
          expect(tester.takeException(), isNull);
          expect(find.byKey(const Key('gon-teacher-nav')), findsOneWidget);
          expect(
            find.text('3 sinh viên cần hỗ trợ ở 1 học phần'),
            findsOneWidget,
          );
          expect(find.text('2299901'), findsOneWidget);
          // 14/11: dòng ghi tên học phần đầy đủ, không phải tên ngắn trên LMS.
          expect(
            find.textContaining('Lập trình hướng đối tượng ·'),
            findsWidgets,
          );
          expect(find.textContaining('OOP-K49A ·'), findsNothing);
          final list = find
              .descendant(
                of: find.byType(ListView),
                matching: find.byType(Scrollable),
              )
              .first;
          await tester.scrollUntilVisible(
            find.text('Thiếu MSSV'),
            200,
            scrollable: list,
          );
          await tester.drag(list, const Offset(0, 3000));
          await tester.pumpAndSettle();
          await tester.enterText(
            find.byKey(const Key('support-search')),
            '22988',
          );
          await tester.pumpAndSettle();
          expect(find.text('2299901'), findsNothing);
          expect(find.text('2298802'), findsOneWidget);
          await tester.enterText(find.byKey(const Key('support-search')), '');
          await tester.tap(find.byKey(const Key('support-level-red')));
          await tester.pumpAndSettle();
          expect(find.text('2298802'), findsNothing);
          expect(find.text('2299901'), findsOneWidget);
        },
      );
    }

    testWidgets(
      'chi tiết: vì sao, bài đang ảnh hưởng, đề xuất, nhắc riêng, ghi chú',
      (tester) async {
        await _phone(tester);
        await tester.pumpWidget(
          MaterialApp(
            home: TeacherMainScreen(apiService: testApi(client: teacherApi())),
          ),
        );
        await tester.pumpAndSettle();
        await _openSupport(tester);
        await tester.tap(find.text('2299901'));
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('support-remind-top')), findsOneWidget);
        expect(find.byKey(const Key('why-level')), findsOneWidget);
        await _see(tester, find.textContaining('quá hạn 5 ngày'));
        await _see(tester, find.text('Đề xuất hỗ trợ'));
        await _see(tester, find.byKey(const Key('support-notes')));
        expect(find.text('Chưa có ghi chú về sinh viên này.'), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets('chế độ trình chiếu tắt tìm theo MSSV', (tester) async {
      AppSettings.presentationMode.value = true;
      await _phone(tester);
      await tester.pumpWidget(
        MaterialApp(
          home: TeacherMainScreen(apiService: testApi(client: teacherApi())),
        ),
      );
      await tester.pumpAndSettle();
      await _openSupport(tester);
      final field = tester.widget<TextField>(
        find.byKey(const Key('support-search')),
      );
      expect(field.enabled, isFalse);
      expect(find.text('Đang trình chiếu: tắt tìm theo MSSV'), findsOneWidget);
    });

    testWidgets('trạng thái trống và lỗi có câu hướng dẫn', (tester) async {
      await _phone(tester);
      await tester.pumpWidget(
        MaterialApp(
          home: TeacherMainScreen(
            apiService: testApi(client: teacherApi(empty: true)),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await _openSupport(tester);
      expect(find.text('Không có sinh viên cần hỗ trợ'), findsWidgets);
      await tester.pumpWidget(
        MaterialApp(
          home: TeacherMainScreen(
            key: const Key('again'),
            apiService: testApi(client: teacherApi(fail: true)),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await _openSupport(tester);
      expect(find.text('Thử lại'), findsWidgets);
    });

    testWidgets('đang tải hiện vòng chờ', (tester) async {
      await _phone(tester);
      final never = MockClient((r) => Completer<http.Response>().future);
      await tester.pumpWidget(
        MaterialApp(
          home: TeacherMainScreen(apiService: testApi(client: never)),
        ),
      );
      await tester.pump();
      expect(find.byKey(const Key('classes-loading')), findsOneWidget);
      await _openSupport(tester, settle: false);
      expect(find.byKey(const Key('support-loading')), findsOneWidget);
      await tester.pump(
        const Duration(minutes: 3),
      ); // hết thời gian chờ của ApiService
    });
  });

  group('Học kỳ (tab GPA dự kiến)', () {
    Future<void> openGpa(
      WidgetTester tester,
      MockClient api, {
      double scale = 1.0,
    }) async {
      await _phone(tester, textScale: scale);
      await tester.pumpWidget(
        MaterialApp(
          home: StudentMainScreen(apiService: testApi(client: api)),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(
        find.descendant(
          of: find.byKey(const Key('gon-student-nav')),
          matching: find.byIcon(Icons.school_outlined),
        ),
      );
      await tester.pumpAndSettle();
    }

    for (final scale in [1.0, 1.3]) {
      testWidgets(
        'mặc định học kỳ hiện tại, dòng tổng, nhãn nguồn, không tràn (chữ $scale)',
        (tester) async {
          await openGpa(tester, _studentApi(), scale: scale);
          expect(tester.takeException(), isNull);
          expect(find.text('HK1 2026-2027 (hiện tại)'), findsOneWidget);
          expect(
            find.text('3 học phần · 7 tín chỉ · 2 đang học'),
            findsOneWidget,
          );
          // 01/12: không còn nhãn nguồn dữ liệu (LMS/Portal) trên từng học phần.
          expect(find.byKey(const Key('term-source-20CT2202')), findsNothing);
          expect(find.text('Chỉ có trên Portal'), findsNothing);
          expect(find.text('Chưa có trong bảng điểm Portal'), findsNothing);
          expect(find.textContaining('Mức Đỏ: 3 bài quá hạn'), findsOneWidget);
        },
      );
    }

    testWidgets('chọn học kỳ khác: dòng tổng có GPA học kỳ', (tester) async {
      await openGpa(tester, _studentApi());
      await tester.ensureVisible(find.byKey(const Key('term-HK3 2025-2026')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('term-HK3 2025-2026')));
      await tester.pumpAndSettle();
      expect(
        find.text('1 học phần · 3 tín chỉ · GPA học kỳ 3,00 / 4'),
        findsOneWidget,
      );
      expect(find.textContaining('7,00 / 10 · B · 3,00 / 4'), findsOneWidget);
    });

    testWidgets('chạm học phần có lớp LMS mở đúng Điểm cần đạt của khóa đó', (
      tester,
    ) async {
      await openGpa(tester, _studentApi());
      await tester.tap(find.byKey(const Key('term-course-20CT2202')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('forecast-course-picker')), findsOneWidget);
      expect(find.text('Học phần · HK1 2026-2027'), findsOneWidget);
      expect(find.byKey(const Key('forecast-conclusion')), findsOneWidget);
    });

    testWidgets(
      'lớp của khoa khác: ghi "chưa có điểm trong dữ liệu", không mở Điểm cần đạt',
      (tester) async {
        final t = _terms();
        final rows = ((t['terms'] as List).first as Map)['courses'] as List;
        rows.add({
          'code': '20TR0001',
          'name': 'Triết học Mác - Lênin',
          'credits': 3,
          'status': 'IN_PROGRESS',
          'source': 'BOTH',
          'lmsNoGrades': true,
          'lmsCourseId': null,
        });
        rows.add({
          'code': null,
          'name': 'Giáo dục quốc phòng',
          'credits': null,
          'status': 'LMS_NO_GRADES',
          'source': 'LMS_ONLY',
          'notInPortal': true,
          'lmsNoGrades': true,
          'termFromStartDate': true,
          'lmsCourseId': 901,
        });
        for (final scale in [1.0, 1.3]) {
          await tester.pumpWidget(const SizedBox());
          await openGpa(tester, _studentApi(terms: t), scale: scale);
          expect(tester.takeException(), isNull);
          await tester.ensureVisible(
            find.byKey(const Key('term-course-20TR0001')),
          );
          await tester.pumpAndSettle();
          expect(
            find.text('Có lớp trên LMS, chưa có điểm trong dữ liệu'),
            findsNothing,
          );
          expect(find.textContaining('Lớp của khoa khác'), findsOneWidget);
          expect(
            find.byKey(const Key('term-guessed-Giáo dục quốc phòng')),
            findsNothing,
          );
          expect(find.text('Học kỳ suy từ ngày bắt đầu'), findsNothing);
          expect(
            find.descendant(
              of: find.byKey(const Key('term-course-20TR0001')),
              matching: find.byIcon(Icons.chevron_right),
            ),
            findsNothing,
          );
          await tester.tap(find.byKey(const Key('term-course-20TR0001')));
          await tester.pumpAndSettle();
          expect(
            find.byKey(const Key('forecast-course-picker')),
            findsNothing,
            reason: 'không mở Điểm cần đạt',
          );
          await tester.ensureVisible(
            find.byKey(const Key('term-course-Giáo dục quốc phòng')),
          );
          await tester.pumpAndSettle();
          await tester.tap(
            find.byKey(const Key('term-course-Giáo dục quốc phòng')),
          );
          await tester.pumpAndSettle();
          expect(find.byKey(const Key('forecast-course-picker')), findsNothing);
        }
      },
    );

    testWidgets(
      'chưa có bảng điểm: vẫn hiện học phần trên LMS, không có ghi chú về Portal',
      (tester) async {
        await openGpa(
          tester,
          _studentApi(portalLinked: false, terms: _terms(complete: false)),
        );
        expect(find.byKey(const Key('terms-incomplete')), findsNothing);
        // 01/12: không hiện ghi chú về bảng điểm Portal.
        expect(find.textContaining('bảng điểm Portal'), findsNothing);
      },
    );

    testWidgets('trống và lỗi có câu hướng dẫn', (tester) async {
      await openGpa(
        tester,
        _studentApi(terms: {'complete': true, 'terms': []}),
      );
      expect(find.text('Chưa có học phần nào'), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
      await openGpa(tester, _studentApi(terms: 'fail'));
      expect(find.text('Thử lại'), findsWidgets);
      // 14/11: Thử lại không được trả Future trong setState (lỗi cũ: assertion ở bản debug, không tải lại).
      await tester.tap(find.text('Thử lại').first);
      await tester.pumpAndSettle();
      final e = tester.takeException();
      expect(e is FlutterError || e is AssertionError, isFalse, reason: '$e');
      expect(
        find.text('Thử lại'),
        findsWidgets,
        reason: 'máy chủ vẫn lỗi: vẫn có Thử lại',
      );
    });
  });

  group('Số lần bấm (GỌN 5)', () {
    late int taps;
    Future<void> tap(WidgetTester tester, Finder f) async {
      taps++;
      await tester.ensureVisible(f);
      await tester.pumpAndSettle();
      await tester.tap(f);
      await tester.pumpAndSettle();
    }

    Future<void> student(WidgetTester tester) async {
      taps = 0;
      await _phone(tester);
      await tester.pumpWidget(
        MaterialApp(
          home: StudentMainScreen(apiService: testApi(client: _studentApi())),
        ),
      );
      await tester.pumpAndSettle();
    }

    Finder nav(IconData icon) => find.descendant(
      of: find.byKey(const Key('gon-student-nav')),
      matching: find.byIcon(icon),
    );

    testWidgets('1. học phần nào đang nguy cơ và vì sao: 0 lần bấm', (
      tester,
    ) async {
      await student(tester);
      expect(
        find.textContaining('Phát triển ứng dụng Desktop: 3 bài quá hạn'),
        findsOneWidget,
      );
      expect(find.byKey(const Key('overview-next-step')), findsOneWidget);
      expect(
        find.textContaining('điểm theo dõi'),
        findsNothing,
        reason: 'không đưa điểm nội bộ lên màn chính',
      );
      expect(taps, 0);
    });

    testWidgets('2. điểm cần đạt của một học phần: 2 lần bấm', (tester) async {
      await student(tester);
      await tap(tester, nav(Icons.school_outlined));
      await tap(tester, find.byKey(const Key('term-course-20CT2202')));
      expect(find.byKey(const Key('forecast-conclusion')), findsOneWidget);
      expect(
        find.textContaining('(4,0 / 10)'),
        findsOneWidget,
        reason: 'con số có đơn vị',
      );
      expect(taps, 2);
    });

    testWidgets('3. GPA nếu được B rồi xóa giả định: 3 lần bấm', (
      tester,
    ) async {
      await student(tester);
      await tap(tester, nav(Icons.school_outlined));
      // Cuộn không phải lần bấm.
      await tester.scrollUntilVisible(
        find.byKey(const Key('pick-20CT2202-B')),
        200,
        scrollable: find
            .descendant(
              of: find.byKey(const Key('gpa-tab-list')),
              matching: find.byType(Scrollable),
            )
            .first,
      );
      await tap(tester, find.byKey(const Key('pick-20CT2202-B')));
      expect(
        find.text('2,36 / 4'),
        findsOneWidget,
        reason: '(2,3 × 135 + 4 × (3 − 1)) ÷ 135',
      );
      await tap(tester, find.text('Xóa giả định'));
      expect(find.text('2,30 / 4'), findsWidgets);
      expect(taps, 3);
    });

    testWidgets('4. đủ học phần của học kỳ hiện tại: 1 lần bấm', (
      tester,
    ) async {
      await student(tester);
      await tap(tester, nav(Icons.school_outlined));
      expect(find.text('HK1 2026-2027 (hiện tại)'), findsOneWidget);
      expect(find.text('3 học phần · 7 tín chỉ · 2 đang học'), findsOneWidget);
      expect(taps, 1);
    });

    MockClient teacherApi() => MockClient((r) async {
      final p = r.url.path;
      if (p.endsWith('/support')) {
        return _json({
          'thresholds': {'watch': 30, 'needsSupport': 60, 'max': 100},
          'courses': [
            {
              'courseId': 1,
              'courseName': 'Lập trình hướng đối tượng',
              'studentCount': 40,
              'flagged': 1,
            },
          ],
          'students': [
            {
              'userid': 1,
              'fullname': '2299901',
              'courseId': 1,
              'courseName': 'Lập trình hướng đối tượng',
              'courseShortname': 'OOP-K49A',
              'score': 80,
              'level': 'RED',
              'reasons': [
                {
                  'points': 30,
                  'label': '3 bài quá hạn (≥3 bài)',
                  'code': 'OVERDUE',
                },
              ],
              'metrics': {'overdueTasks': 3},
              'improvements': [],
              'suggestions': [],
              'tasks': [],
              'courseCount': 1,
            },
          ],
        });
      }
      if (p.endsWith('/notifications') || p.endsWith('/notes')) {
        return _json([]);
      }
      return _json({'code': 'PORTAL_NOT_LINKED'}, 404);
    });

    // 21/11: màn đầu của giảng viên là "Lớp tôi dạy", nên "Cần hỗ trợ" cần 1 lần bấm (trước đây 0).
    testWidgets(
      '5–6. giảng viên: ai cần giúp và vì sao (1), soạn nhắc riêng (3, không gửi)',
      (tester) async {
        taps = 0;
        await _phone(tester);
        await tester.pumpWidget(
          MaterialApp(
            home: TeacherMainScreen(apiService: testApi(client: teacherApi())),
          ),
        );
        await tester.pumpAndSettle();
        await tap(
          tester,
          find.descendant(
            of: find.byKey(const Key('gon-teacher-nav')),
            matching: find.byIcon(Icons.support_agent_outlined),
          ),
        );
        expect(find.text('2299901'), findsOneWidget);
        expect(find.text('3 bài quá hạn (≥3 bài)'), findsOneWidget);
        expect(
          find.text('80'),
          findsNothing,
          reason: 'điểm theo dõi chỉ nằm trong màn Vì sao',
        );
        expect(taps, 1);
        await tap(tester, find.text('2299901'));
        await tap(tester, find.byKey(const Key('support-remind-top')));
        expect(find.text('Gửi'), findsOneWidget);
        expect(taps, 3);
        await tester.tap(find.text('Hủy'));
        await tester.pumpAndSettle();
      },
    );
  });

  group('Sáng/tối, 360/390/430 dp', () {
    for (final (width, dark, scale) in [
      for (final w in [360.0, 390.0, 430.0])
        for (final d in [false, true])
          for (final sc in [1.0, 1.3]) (w, d, sc),
    ]) {
      testWidgets(
        'các màn chính không tràn ($width dp, ${dark ? 'tối' : 'sáng'}, chữ $scale)',
        (tester) async {
          await _phone(tester, textScale: scale, width: width);
          await tester.pumpWidget(
            MaterialApp(
              theme: dark ? AppTheme.darkTheme : AppTheme.lightTheme,
              home: StudentMainScreen(
                apiService: testApi(client: _studentApi()),
              ),
            ),
          );
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
          for (final icon in [
            Icons.menu_book_outlined,
            Icons.checklist_outlined,
            Icons.calculate_outlined,
            Icons.school_outlined,
          ]) {
            await tester.tap(
              find.descendant(
                of: find.byKey(const Key('gon-student-nav')),
                matching: find.byIcon(icon),
              ),
            );
            await tester.pumpAndSettle();
            expect(tester.takeException(), isNull);
          }
          await tester.tap(find.byKey(const Key('student-account')).first);
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
        },
      );
    }
  });

  testWidgets(
    'giới thiệu bản gọn: 3 trang về việc chính, không so sánh với LMS, có Bỏ qua',
    (tester) async {
      await _phone(tester);
      await tester.pumpWidget(
        MaterialApp(
          home: StudentMainScreen(apiService: testApi(client: _studentApi())),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('student-account')));
      await tester.pumpAndSettle();
      await _see(tester, find.byKey(const Key('personal-intro')));
      await tester.tap(find.byKey(const Key('personal-intro')));
      await tester.pumpAndSettle();
      expect(find.text('Bắt đầu với việc học và lớp học'), findsOneWidget);
      expect(find.text('Biết việc cần làm hôm nay'), findsOneWidget);
      expect(find.textContaining('LMS và Portal chưa có'), findsNothing);
      expect(find.byKey(const Key('onboarding-skip')), findsOneWidget);
    },
  );

  for (final scale in [1.0, 1.3]) {
    testWidgets(
      'Lớp cố vấn: tiêu đề ngắn, hướng dẫn mở khi cần, không tràn ở 384 dp (chữ $scale)',
      (tester) async {
        await _phone(tester, textScale: scale);
        final api = testApi(
          client: MockClient((_) async => http.Response('', 404)),
        );
        await tester.pumpWidget(
          MaterialApp(
            home: AdvisorTab(
              api: api,
              unread: UnreadCounter(api, teacher: true),
              classes: const AdvisorClasses(['CTK46A'], true),
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        expect(find.byKey(const Key('screen-question')), findsOneWidget);
        expect(find.text('Theo dõi lớp cố vấn'), findsOneWidget);
        expect(find.textContaining('Khác LMS'), findsNothing);
        expect(find.byKey(const Key('screen-help')), findsOneWidget);
        expect(find.text('Lớp cố vấn CTK46A'), findsOneWidget);
      },
    );
  }

  testWidgets(
    'không còn dòng "Khác LMS" hay công tắc của nó (nội dung phục vụ báo cáo)',
    (tester) async {
      await _phone(tester);
      await tester.pumpWidget(
        MaterialApp(
          home: StudentMainScreen(apiService: testApi(client: _studentApi())),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.textContaining('Khác LMS'), findsNothing);
      expect(find.byKey(const Key('lms-diff')), findsNothing);
      await tester.tap(find.byKey(const Key('student-account')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('setting-lms-diff')), findsNothing);
    },
  );
}
