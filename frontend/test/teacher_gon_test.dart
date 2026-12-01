import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:lms_mobile_app/core/app_features.dart';
import 'package:lms_mobile_app/core/app_settings.dart';
import 'package:lms_mobile_app/screens/teacher/teacher_main_screen.dart';
import 'package:lms_mobile_app/screens/teacher/teacher_notes_screen.dart';

import 'support/mock_api.dart';

/// 14/11 (P2): behaviour of the compact teacher app beyond the happy path already in gon_mode_test — the forecast tab
/// (course choice, group and one-student reminders cancelled without sending, open a student, reload on presentation
/// mode, empty and error states), the support list with several courses and many students, and a student followed in
/// several courses with many tasks and notes. Every name and code here is made up.
final int _now = DateTime.now().millisecondsSinceEpoch ~/ 1000;

http.Response _json(Object body, [int status = 200]) => http.Response.bytes(
  utf8.encode(jsonEncode(body)),
  status,
  headers: {'content-type': 'application/json; charset=utf-8'},
);

Map<String, dynamic> _task(int i, {bool overdue = true}) => {
  'title': 'Bài $i',
  'type': 'assignment',
  'dueTime': _now - (overdue ? i + 1 : -(i + 1)) * 86400,
  'status': overdue ? 'OVERDUE' : 'PENDING',
  'overdueDays': overdue ? i + 1 : 0,
};

Map<String, dynamic> _student(int id, String code, int course, String courseName, int score, String level,
    {int tasks = 1, List<Map<String, dynamic>> details = const []}) => {
  'userid': id,
  'fullname': code,
  'courseId': course,
  'courseName': courseName,
  'score': score,
  'level': level,
  'reasons': [
    {'points': 30, 'label': '3 bài quá hạn (≥3 bài)', 'code': 'OVERDUE'},
  ],
  'metrics': {'overdueTasks': 3, 'daysSinceLastActivity': 9, 'eventsLast7Days': 0},
  'improvements': [],
  'suggestions': [
    {'code': 'REMIND_OVERDUE', 'text': 'Nhắc sinh viên nộp các bài quá hạn.'},
  ],
  'tasks': [for (var i = 0; i < tasks; i++) _task(i)],
  'courseCount': details.isEmpty ? 1 : details.length,
  'courseDetails': details,
};

Map<String, dynamic> _forecast(String band) => {
  'passPercent': 50.0,
  'counts': {'NOT_FEASIBLE': 0, 'HIGH_RISK': 2, 'EFFORT': 0, 'SAFE': 1, 'SURE_PASS': 0, 'NO_DATA': 0},
  'students': [
    for (final id in [301, 302])
      {'userid': id, 'fullname': 'SV ${id - 300}', 'band': band, 'current': 20.0, 'need': 90.0, 'bestCase': 60.0,
        'gradedCount': 2, 'remainingCount': 2},
    {'userid': 303, 'fullname': 'SV 3', 'band': 'SAFE', 'current': 60.0, 'need': 40.0, 'bestCase': 80.0,
      'gradedCount': 2, 'remainingCount': 2},
  ],
};

class _Backend {
  final posts = <String>[];
  int forecastGets = 0;
  bool coursesEmpty = false;
  bool coursesFail = false;
  int manyStudents = 3;
  late final MockClient client = MockClient((r) async {
    final p = r.url.path;
    if (r.method != 'GET') {
      posts.add(p);
      return _json({'sent': 0});
    }
    if (p.endsWith('/grade-forecast')) {
      forecastGets++;
      return _json(_forecast('HIGH_RISK'));
    }
    if (p.endsWith('/courses')) {
      if (coursesFail) return _json({'message': 'lỗi'}, 500);
      if (coursesEmpty) return _json([]);
      return _json([
        {'courseid': 11, 'course_name': 'Học phần cũ', 'current_term': false},
        {'courseid': 12, 'course_name': 'Học phần đang dạy', 'current_term': true},
      ]);
    }
    if (p.endsWith('/support')) {
      final details = [
        _student(1, '2299001', 21, 'Lập trình Web', 80, 'RED', tasks: 10),
        _student(1, '2299001', 22, 'Cơ sở dữ liệu', 40, 'YELLOW', tasks: 2),
      ];
      return _json({
        'thresholds': {'watch': 30, 'needsSupport': 60, 'max': 100},
        'courses': [
          {'courseId': 21, 'courseName': 'Lập trình Web', 'studentCount': 40, 'flagged': manyStudents},
          {'courseId': 22, 'courseName': 'Cơ sở dữ liệu', 'studentCount': 35, 'flagged': 1},
        ],
        'students': [
          _student(1, '2299001', 21, 'Lập trình Web', 80, 'RED', tasks: 10, details: details),
          for (var i = 2; i <= manyStudents; i++)
            _student(i, '22990${i.toString().padLeft(2, '0')}', 21, 'Lập trình Web', 40, 'YELLOW'),
        ],
      });
    }
    if (p.endsWith('/notes')) {
      return _json([
        {'id': 1, 'content': 'Đã gặp em sau giờ học'},
      ]);
    }
    if (p.endsWith('/notifications')) return _json([]);
    if (p.contains('/portal/')) return _json({'code': 'PORTAL_NOT_LINKED'}, 404);
    return _json({'message': 'not mocked $p'}, 404);
  });
}

Future<void> _phone(WidgetTester tester) async {
  tester.view.physicalSize = const Size(384, 832);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
}

/// 21/11: màn đầu của giảng viên là "Lớp tôi dạy"; "Cần hỗ trợ" là tab thứ hai.
Future<void> _openSupport(WidgetTester tester) async {
  await tester.tap(find.descendant(
      of: find.byKey(const Key('gon-teacher-nav')), matching: find.byIcon(Icons.support_agent_outlined)));
  await tester.pumpAndSettle();
}

void main() {
  setUp(() {
    AppFeatures.debugSetCompact(true);
    AppSettings.presentationMode.value = false;
  });
  tearDown(() {
    AppFeatures.debugSetCompact(null);
    AppSettings.presentationMode.value = false;
  });

  late _Backend backend;
  Future<void> openForecast(WidgetTester tester) async {
    await _phone(tester);
    await tester.pumpWidget(MaterialApp(home: TeacherMainScreen(apiService: testApi(client: backend.client))));
    await tester.pumpAndSettle();
    // Nhãn chỉ hiện ở tab đang chọn (17/11 thêm tab Phân tích): chạm theo biểu tượng.
    await tester.tap(find.byIcon(Icons.query_stats_outlined));
    await tester.pumpAndSettle();
  }

  setUp(() => backend = _Backend());

  group('Dự báo qua môn (tab giảng viên)', () {
    testWidgets('học phần học kỳ hiện tại lên đầu, đổi học phần thì tải lại', (tester) async {
      await openForecast(tester);
      expect(tester.takeException(), isNull);
      expect(find.text('Theo dõi mục tiêu qua môn'), findsOneWidget);
      final dropdown = find.byKey(const Key('teacher-forecast-course'));
      expect(find.descendant(of: dropdown, matching: find.text('Học phần đang dạy')), findsOneWidget);
      final before = backend.forecastGets;
      await tester.tap(dropdown);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Học phần cũ').last);
      await tester.pumpAndSettle();
      expect(backend.forecastGets, before + 1);
      expect(find.descendant(of: dropdown, matching: find.text('Học phần cũ')), findsOneWidget);
    });

    testWidgets('nhắc cả nhóm và nhắc riêng: mở hộp soạn, bấm Hủy, không gửi gì', (tester) async {
      await openForecast(tester);
      await tester.tap(find.text('Nguy cơ cao (2)'));
      await tester.pumpAndSettle();
      final group = find.byKey(const Key('forecast-remind-group'));
      await tester.ensureVisible(group);
      await tester.pumpAndSettle();
      expect(find.text('Nhắc cả nhóm (2)'), findsOneWidget);
      await tester.tap(group);
      await tester.pumpAndSettle();
      expect(find.text('Gửi'), findsOneWidget);
      expect(find.textContaining('rất quan trọng để em qua môn'), findsWidgets);
      await tester.tap(find.text('Hủy'));
      await tester.pumpAndSettle();
      final one = find.text('Nhắc riêng').first;
      await tester.ensureVisible(one);
      await tester.pumpAndSettle();
      await tester.tap(one);
      await tester.pumpAndSettle();
      expect(find.text('Gửi'), findsOneWidget);
      await tester.tap(find.text('Hủy'));
      await tester.pumpAndSettle();
      expect(backend.posts, isEmpty, reason: 'Hủy không gửi nhắc nào');
    });

    testWidgets('chạm một sinh viên mở ghi chú của em đó', (tester) async {
      await openForecast(tester);
      // 01/12: danh sách ẩn mặc định; bấm "Xem cả N sinh viên" mới hiện.
      expect(find.text('SV 1'), findsNothing);
      await tester.ensureVisible(find.byKey(const Key('forecast-toggle')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('forecast-toggle')));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('SV 1'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('SV 1'));
      await tester.pumpAndSettle();
      expect(find.byType(TeacherNotesScreen), findsOneWidget);
    });

    testWidgets('bật chế độ trình chiếu ở Tài khoản thì dự báo tải lại; đổi giao diện; Back về Cần hỗ trợ', (tester) async {
      await openForecast(tester);
      final before = backend.forecastGets;
      await tester.tap(find.byKey(const Key('teacher-account')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('presentation-mode')));
      await tester.pumpAndSettle();
      expect(AppSettings.presentationMode.value, isTrue);
      await tester.tap(find.text('Tối'));
      await tester.pumpAndSettle();
      expect(AppSettings.themeMode.value, ThemeMode.dark);
      await tester.tapAt(const Offset(192, 60)); // đóng bảng Tài khoản
      await tester.pumpAndSettle();
      expect(backend.forecastGets, greaterThan(before));
      AppSettings.themeMode.value = ThemeMode.system;
      // Nút Back của hệ thống ở tab khác đưa về tab đầu (21/11: Lớp tôi dạy), không thoát.
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('classes-search')), findsOneWidget);
    });

    testWidgets('chưa được phân công học phần; lỗi tải có Thử lại', (tester) async {
      backend.coursesEmpty = true;
      await openForecast(tester);
      expect(find.text('Chưa có học phần được phân công'), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
      backend
        ..coursesEmpty = false
        ..coursesFail = true;
      await openForecast(tester);
      expect(find.text('Thử lại'), findsWidgets);
      backend.coursesFail = false;
      await tester.tap(find.text('Thử lại').last);
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('teacher-forecast-course')), findsOneWidget);
    });
  });

  group('Cần hỗ trợ: nhiều học phần, nhiều sinh viên', () {
    testWidgets('lọc theo học phần, "Xem thêm", không khớp bộ lọc', (tester) async {
      backend.manyStudents = 35;
      await _phone(tester);
      await tester.pumpWidget(MaterialApp(home: TeacherMainScreen(apiService: testApi(client: backend.client))));
      await tester.pumpAndSettle();
      await _openSupport(tester);
      expect(tester.takeException(), isNull);
      final more = find.byKey(const Key('support-more'));
      await tester.scrollUntilVisible(more, 600, scrollable: find.byType(Scrollable).first);
      expect(find.text('Xem thêm (5)'), findsOneWidget);
      await tester.tap(more);
      await tester.pumpAndSettle();
      expect(more, findsNothing);
      await tester.drag(find.byType(Scrollable).first, const Offset(0, 20000));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('support-course')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Cơ sở dữ liệu (1)').last);
      await tester.pumpAndSettle();
      expect(find.text('2299001'), findsOneWidget, reason: 'em theo dõi ở cả hai học phần');
      expect(find.text('2299002'), findsNothing);
      await tester.enterText(find.byKey(const Key('support-search')), '9999');
      await tester.pumpAndSettle();
      expect(find.text('Không có sinh viên khớp bộ lọc'), findsOneWidget);
    });

    testWidgets('em theo dõi ở hai học phần: nhắc ở học phần thứ hai, "Và N bài khác", ghi chú', (tester) async {
      await _phone(tester);
      await tester.pumpWidget(MaterialApp(home: TeacherMainScreen(apiService: testApi(client: backend.client))));
      await tester.pumpAndSettle();
      await _openSupport(tester);
      await tester.tap(find.text('2299001'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      final andMore = find.text('Và 2 bài khác.');
      await tester.scrollUntilVisible(andMore, 300, scrollable: find.byType(Scrollable).first);
      expect(andMore, findsOneWidget);
      final second = find.byKey(const Key('support-remind-22'));
      await tester.scrollUntilVisible(second, 300, scrollable: find.byType(Scrollable).first);
      await tester.tap(second);
      await tester.pumpAndSettle();
      expect(find.text('Gửi'), findsOneWidget);
      await tester.tap(find.text('Hủy'));
      await tester.pumpAndSettle();
      final notes = find.byKey(const Key('support-notes'));
      await tester.scrollUntilVisible(notes, 300, scrollable: find.byType(Scrollable).first);
      expect(find.text('• Đã gặp em sau giờ học'), findsOneWidget);
      await tester.tap(find.byKey(const Key('support-open-notes')));
      await tester.pumpAndSettle();
      expect(find.byType(TeacherNotesScreen), findsOneWidget);
      await tester.pageBack();
      await tester.pumpAndSettle();
      expect(backend.posts, isEmpty);
    });
  });
}
