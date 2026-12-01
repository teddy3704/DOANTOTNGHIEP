import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:lms_mobile_app/core/app_features.dart';
import 'package:lms_mobile_app/core/app_settings.dart';
import 'package:lms_mobile_app/models/learning_health.dart';
import 'package:lms_mobile_app/models/student_course.dart';
import 'package:lms_mobile_app/models/student_terms.dart';
import 'package:lms_mobile_app/models/teacher_support.dart';
import 'package:lms_mobile_app/models/teaching.dart';
import 'package:lms_mobile_app/screens/gon/attendance_gon.dart';
import 'package:lms_mobile_app/screens/gon/notification_bell.dart';
import 'package:lms_mobile_app/screens/gon/student_courses_gon.dart';
import 'package:lms_mobile_app/screens/gon/teacher_classes_gon.dart';
import 'package:lms_mobile_app/screens/gon/teacher_gon.dart';

import 'support/mock_api.dart';

/// 21/11 — "Lớp tôi dạy", lọc "Cần hỗ trợ" theo học phần, điểm danh trên ứng dụng, Học phần của sinh viên.
/// Mọi mã, tên ở đây là dữ liệu tổng hợp.
http.Response _json(Object body, [int status = 200]) => http.Response.bytes(
  utf8.encode(jsonEncode(body)),
  status,
  headers: {'content-type': 'application/json; charset=utf-8'},
);

Future<void> _phone(
  WidgetTester tester, {
  double width = 360,
  double scale = 1.0,
}) async {
  tester.view.physicalSize = Size(width, 800);
  tester.view.devicePixelRatio = 1;
  tester.platformDispatcher.textScaleFactorTestValue = scale;
  addTearDown(tester.view.reset);
  addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
}

Map<String, dynamic> _cls(
  int id,
  String name, {
  String term = 'HK1 2026-2027',
  String scope = 'DAY_DU',
  int n = 40,
}) => {
  'courseId': id,
  'courseName': name,
  'courseShortname': 'S$id',
  'courseCode': id.isEven ? '20CT22${id % 100}' : null,
  'termKey': term,
  'termLabel': term,
  'termSource': scope == 'DAY_DU' ? 'DANH_MUC' : 'NGAY_BAT_DAU',
  'termEstimated': scope != 'DAY_DU',
  'dataScope': scope,
  'roles': ['editingteacher'],
  'studentCount': n,
  'coTeachers': id % 3 == 0 ? 1 : 0,
};

void main() {
  setUp(() {
    AppFeatures.debugSetCompact(true);
    AppSettings.presentationMode.value = false;
  });
  tearDown(() => AppFeatures.debugSetCompact(null));

  group('Cần hỗ trợ: lọc theo học phần (góp ý 20/11)', () {
    SupportStudent row(int course, String level, int score, String reason) =>
        SupportStudent(
          userId: 1,
          courseId: course,
          score: score,
          name: '2290001',
          courseName: 'HP $course',
          level: HealthLevel.parse(level),
          reasons: [
            HealthReason.fromJson({
              'points': score,
              'label': reason,
              'code': 'OVERDUE',
            }),
          ],
        );

    test('sinh viên Đỏ ở A, Vàng ở B: lọc B hiện mức Vàng và lý do của B', () {
      final a = row(10, 'RED', 80, 'A: 3 bài quá hạn');
      final b = row(20, 'YELLOW', 40, 'B: 1 bài quá hạn');
      final merged = SupportStudent(
        userId: 1,
        courseId: 10,
        score: 80,
        name: '2290001',
        courseName: 'HP 10',
        level: HealthLevel.red,
        courseCount: 2,
        courseDetails: [a, b],
        reasons: a.reasons,
      );
      final onlyB = filterSupport([merged], courseId: 20);
      expect(onlyB.single.level, HealthLevel.yellow);
      expect(onlyB.single.courseId, 20);
      expect(onlyB.single.topReason, 'B: 1 bài quá hạn');
      expect(
        filterSupport([merged], courseId: 20, level: LevelFilter.red),
        isEmpty,
        reason: 'ở B em không phải mức Đỏ',
      );
      expect(
        filterSupport([merged], courseId: 10).single.level,
        HealthLevel.red,
      );
      expect(
        filterSupport([merged]).single.level,
        HealthLevel.red,
        reason: 'tất cả = mức tổng hợp (lớp nặng nhất)',
      );
      expect(filterSupport([merged], courseId: 30), isEmpty);
    });
  });

  group('Phạm vi chung giữa Lớp tôi dạy và Cần hỗ trợ', () {
    MockClient support(List<String> calls) => MockClient((r) async {
      calls.add(r.url.query);
      final course = r.url.queryParameters['courseId'];
      if (course == '777') {
        return _json({'status': 403, 'code': 'NOT_YOUR_CLASS'}, 403);
      }
      return _json({
        'thresholds': {'watch': 30, 'needsSupport': 60, 'max': 100},
        'scope': course == null ? 'ALL' : 'COURSE',
        'totals': {
          'students': course == null ? 2 : 1,
          'red': 1,
          'yellow': course == null ? 1 : 0,
          'courses': 2,
        },
        'total': course == null ? 2 : 1,
        'courses': [
          {
            'courseId': 11,
            'courseName': 'Lớp A',
            'studentCount': 30,
            'flagged': 1,
          },
          {
            'courseId': 12,
            'courseName': 'Lớp B',
            'studentCount': 30,
            'flagged': 1,
          },
        ],
        'students': [],
      });
    });

    testWidgets(
      'lớp chỉ có ghi danh (không có ở tab) → giữ Tất cả, không gọi API với lớp đó',
      (tester) async {
        await _phone(tester);
        final calls = <String>[];
        final api = testApi(client: support(calls));
        await tester.pumpWidget(
          MaterialApp(
            home: SupportTab(
              api: api,
              unread: UnreadCounter(api, teacher: true),
              scope: ValueNotifier<int?>(777),
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(calls.where((q) => q.contains('courseId=777')), isEmpty);
        expect(
          find.text('2 sinh viên cần hỗ trợ ở 2 học phần'),
          findsOneWidget,
        );
        expect(find.text('Thử lại'), findsNothing);
      },
    );

    testWidgets(
      'lớp có ở tab → mở sẵn đúng lớp, ghi rõ mức của riêng học phần',
      (tester) async {
        await _phone(tester);
        final calls = <String>[];
        final api = testApi(client: support(calls));
        await tester.pumpWidget(
          MaterialApp(
            home: SupportTab(
              api: api,
              unread: UnreadCounter(api, teacher: true),
              scope: ValueNotifier<int?>(12),
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(calls.last, contains('courseId=12'));
        expect(find.text('1 sinh viên cần hỗ trợ ở Lớp B'), findsOneWidget);
        expect(
          find.textContaining('mức của riêng học phần này'),
          findsOneWidget,
        );
      },
    );
  });

  group('Lớp tôi dạy', () {
    late List<String> calls;
    late Completer<void>? slowSummary;
    MockClient backend({bool fail = false}) => MockClient((r) async {
      final p = r.url.path;
      calls.add('${r.url.path}?${r.url.query}');
      if (p.endsWith('/classes/summary')) {
        if (fail) return _json({'status': 500}, 500);
        final q = r.url.queryParameters['q'] ?? '';
        if (q == 'cham') {
          await slowSummary?.future; // phản hồi cũ đến sau phản hồi mới
          return _json({
            'totals': {'classes': 99},
            'terms': [],
            'groups': [],
          });
        }
        final subject = r.url.queryParameters['groupBy'] == 'subject';
        return _json({
          'groupBy': subject ? 'subject' : 'term',
          'totals': {
            'classes': 72,
            'enrolments': 2900,
            'uniqueStudents': 1500,
            'fullData': 20,
            'rosterOnly': 52,
            'allClasses': 72,
          },
          'terms': [
            {'key': 'HK1 2026-2027', 'label': 'HK1 2026-2027', 'classes': 70},
            {'key': '_none', 'label': 'Chưa xác định học kỳ', 'classes': 2},
          ],
          'groups': subject
              ? [
                  {
                    'key': '20CT2204',
                    'label': '20CT2204 · Hệ điều hành',
                    'classes': 2,
                    'enrolments': 80,
                    'uniqueStudents': 79,
                  },
                  {
                    'key': '_nocode',
                    'label': 'Chưa có mã môn trong LMS',
                    'classes': 70,
                    'enrolments': 2820,
                    'uniqueStudents': 1450,
                  },
                ]
              : [
                  {
                    'key': 'HK1 2026-2027',
                    'label': 'HK1 2026-2027',
                    'classes': 70,
                    'enrolments': 2800,
                    'uniqueStudents': 1480,
                    'rosterOnly': 51,
                  },
                  {
                    'key': '_none',
                    'label': 'Chưa xác định học kỳ',
                    'classes': 2,
                    'enrolments': 100,
                    'uniqueStudents': 90,
                    'rosterOnly': 1,
                  },
                ],
        });
      }
      if (p.endsWith('/classes')) {
        final offset = int.parse(r.url.queryParameters['offset'] ?? '0');
        final group = r.url.queryParameters['group'];
        final total = group == '_none' ? 2 : 70;
        final items = [
          for (var i = offset; i < total && i < offset + 30; i++)
            _cls(
              1000 + i,
              'Lớp học phần có tên rất dài để kiểm tra xuống dòng số $i - CTK48B, THK47SP',
              scope: i.isEven ? 'DAY_DU' : 'CHI_GHI_DANH',
            ),
        ];
        return _json({
          'total': total,
          'offset': offset,
          'limit': 30,
          'items': items,
        });
      }
      if (p.contains('/classes/') && p.endsWith('/students')) {
        final offset = int.parse(r.url.queryParameters['offset'] ?? '0');
        return _json({
          'classTotal': 120,
          'total': 120,
          'offset': offset,
          'limit': 50,
          'groups': [
            {'key': '_none', 'label': 'Chưa xác định', 'students': 120},
          ],
          'items': [
            for (var i = offset; i < 120 && i < offset + 50; i++)
              {
                'userId': 5000 + i,
                'student_code': '${2290000 + i}',
                'enrolMethods': ['manual'],
              },
          ],
        });
      }
      if (RegExp(r'/classes/\d+$').hasMatch(p)) {
        return _json({
          ..._cls(1001, 'Lớp chỉ có ghi danh', scope: 'CHI_GHI_DANH'),
          'lmsAttendance': {'kind': 'NONE'},
        });
      }
      if (p.endsWith('/notifications')) return _json([]);
      return _json({'message': 'not mocked'}, 404);
    });

    setUp(() {
      calls = [];
      slowSummary = null;
    });

    Future<void> open(
      WidgetTester tester,
      MockClient client, {
      double scale = 1.0,
    }) async {
      await _phone(tester, scale: scale);
      final api = testApi(client: client);
      await tester.pumpWidget(
        MaterialApp(
          home: ClassesTab(api: api, unread: UnreadCounter(api, teacher: true)),
        ),
      );
      await tester.pumpAndSettle();
    }

    for (final scale in [1.0, 1.5]) {
      testWidgets(
        'nhóm thu gọn, tải lớp của nhóm theo trang, không tràn ở 360 dp (chữ $scale)',
        (tester) async {
          await open(tester, backend(), scale: scale);
          expect(tester.takeException(), isNull);
          expect(
            find.text('72 lớp · 1500 sinh viên · 2900 lượt ghi danh'),
            findsOneWidget,
          );
          // Nhóm đầu (học kỳ mới nhất) mở sẵn, chỉ 30 lớp đầu được tải.
          expect(calls.where((c) => c.contains('/classes?')).length, 1);
          expect(
            calls.firstWhere((c) => c.contains('/classes?')),
            contains('offset=0'),
          );
          final more = find.byKey(const Key('group-more-HK1 2026-2027'));
          await tester.scrollUntilVisible(
            more,
            400,
            scrollable: find.byType(Scrollable).first,
          );
          expect(find.text('Xem thêm (40 lớp)'), findsOneWidget);
          await tester.tap(more);
          await tester.pumpAndSettle();
          expect(calls.last, contains('offset=30'));
          expect(tester.takeException(), isNull);
          expect(find.text('Chỉ có ghi danh'), findsWidgets);
        },
      );
    }

    testWidgets(
      'bấm số tổng: thấy thành phần (đủ dữ liệu + chỉ ghi danh, lượt và người)',
      (tester) async {
        await open(tester, backend());
        await tester.tap(find.byKey(const Key('classes-totals')));
        await tester.pumpAndSettle();
        expect(
          find.text('72 = 20 lớp đủ dữ liệu + 52 lớp chỉ có ghi danh'),
          findsOneWidget,
        );
        expect(find.textContaining('người khác nhau'), findsOneWidget);
      },
    );

    testWidgets(
      'đổi nhóm theo Môn và lọc học kỳ gửi lên máy chủ; Xóa lọc về mặc định',
      (tester) async {
        await open(tester, backend());
        await tester.tap(find.text('Môn'));
        await tester.pumpAndSettle();
        expect(
          calls.lastWhere((c) => c.contains('summary')),
          contains('groupBy=subject'),
        );
        expect(find.text('Chưa có mã môn trong LMS'), findsOneWidget);
        await tester.ensureVisible(find.byKey(const Key('term-HK1 2026-2027')));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('term-HK1 2026-2027')));
        await tester.pumpAndSettle();
        expect(
          calls.lastWhere((c) => c.contains('summary')),
          contains('term=HK1'),
        );
        await tester.tap(find.byKey(const Key('classes-clear')));
        await tester.pumpAndSettle();
        expect(
          calls.lastWhere((c) => c.contains('summary')),
          isNot(contains('term=')),
        );
      },
    );

    testWidgets(
      'tìm có debounce; phản hồi cũ đến muộn không ghi đè kết quả mới',
      (tester) async {
        slowSummary = Completer<void>();
        await open(tester, backend());
        await tester.enterText(find.byKey(const Key('classes-search')), 'cham');
        await tester.pump(const Duration(milliseconds: 100));
        expect(
          calls.where((c) => c.contains('q=cham')),
          isEmpty,
          reason: 'chưa hết thời gian chờ',
        );
        await tester.pump(ClassesTab.debounce);
        expect(calls.where((c) => c.contains('q=cham')), isNotEmpty);
        await tester.enterText(
          find.byKey(const Key('classes-search')),
          'he dieu hanh',
        );
        await tester.pump(ClassesTab.debounce);
        await tester.pumpAndSettle();
        slowSummary!.complete();
        await tester.pumpAndSettle();
        expect(
          find.text('99 lớp · 0 sinh viên · 0 lượt ghi danh'),
          findsNothing,
        );
        expect(
          find.text('72 lớp · 1500 sinh viên · 2900 lượt ghi danh'),
          findsOneWidget,
        );
      },
    );

    testWidgets('lỗi tải có Thử lại, không hiện số 0', (tester) async {
      await open(tester, backend(fail: true));
      expect(find.byKey(const Key('classes-error')), findsOneWidget);
      expect(find.textContaining('0 lớp'), findsNothing);
    });

    testWidgets(
      'chi tiết lớp chỉ có ghi danh: nói rõ giới hạn, không có mục bài tập; danh sách SV phân trang',
      (tester) async {
        await open(tester, backend());
        await tester.tap(find.byKey(const Key('class-1001')));
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('roster-only-note')), findsOneWidget);
        expect(find.byKey(const Key('class-activities')), findsNothing);
        expect(find.byKey(const Key('class-attendance')), findsOneWidget);
        await tester.tap(find.byKey(const Key('class-students')));
        await tester.pumpAndSettle();
        expect(find.text('Đang hiện 50/120 sinh viên'), findsOneWidget);
        await tester.scrollUntilVisible(
          find.byKey(const Key('students-more')),
          600,
          scrollable: find.byType(Scrollable).first,
        );
        await tester.tap(find.byKey(const Key('students-more')));
        await tester.pumpAndSettle();
        expect(
          find.text('Đang hiện 100/120 sinh viên'),
          findsNothing,
          reason: 'dòng đếm ở đầu đã cuộn khỏi màn',
        );
        expect(calls.last, contains('offset=50'));
        expect(tester.takeException(), isNull);
      },
    );
  });

  group('Điểm danh trên ứng dụng', () {
    test('requestId là UUID v4; đếm tạm tính theo thay đổi chưa lưu', () {
      final id = newRequestId();
      expect(
        RegExp(
          r'^[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$',
        ).hasMatch(id),
        isTrue,
      );
      expect(newRequestId(), isNot(id));
      final c = adjustCounts(
        const AttendanceCounts(total: 5, present: 1, unmarked: 4),
        {1: null, 2: null, 3: AttendanceStatus.present},
        {1: AttendanceStatus.absent, 2: AttendanceStatus.late, 3: null},
      );
      expect((c.present, c.late, c.absent, c.unmarked), (0, 1, 1, 3));
    });

    late List<http.Request> writes;
    late int version;
    late bool offline;
    late bool conflict;
    late Map<int, String?> marks;
    Map<String, dynamic> session(String status) => {
      'sessionId': 7,
      'courseId': 99,
      'date': '2026-11-21',
      'status': status,
      'version': version,
      'isTest': true,
    };
    Map<String, dynamic> counts() => {
      'total': marks.length,
      for (final (k, v) in [
        ('present', 'PRESENT'),
        ('late', 'LATE'),
        ('excused', 'EXCUSED'),
        ('absent', 'ABSENT'),
      ])
        k: marks.values.where((s) => s == v).length,
      'unmarked': marks.values.where((s) => s == null).length,
    };
    MockClient backend() => MockClient((r) async {
      final p = r.url.path;
      if (r.method != 'GET') {
        writes.add(r);
        if (offline) throw http.ClientException('mất kết nối');
        final body = jsonDecode(r.body) as Map<String, dynamic>;
        if (conflict) {
          return _json({
            'status': 409,
            'code': 'VERSION_CONFLICT',
            'currentVersion': version + 1,
          }, 409);
        }
        if (p.endsWith('/marks')) {
          for (final m
              in (body['marks'] as List).cast<Map<String, dynamic>>()) {
            marks[m['userId'] as int] = m['status'] as String?;
          }
        }
        if (p.endsWith('/finalize') &&
            marks.values.any((v) => v == null) &&
            body['allowUnmarked'] != true) {
          return _json({
            'status': 409,
            'code': 'UNMARKED_REMAINING',
            'unmarked': marks.values.where((v) => v == null).length,
          }, 409);
        }
        version++;
        return _json({
          'session': session(p.endsWith('/finalize') ? 'FINAL' : 'DRAFT'),
          'counts': counts(),
          'changed': 1,
        });
      }
      if (p.contains('/attendance/sessions/')) {
        return _json({
          'session': session('DRAFT'),
          'counts': counts(),
          'rosterDrift': {'added': 0, 'removed': 0},
          'total': marks.length,
          'offset': 0,
          'limit': 100,
          'items': [
            for (final e in marks.entries)
              {
                'userId': e.key,
                'student_code': '${2290000 + e.key}',
                'status': e.value,
              },
          ],
        });
      }
      return _json({'message': 'not mocked'}, 404);
    });

    setUp(() {
      writes = [];
      version = 1;
      offline = false;
      conflict = false;
      marks = {for (var i = 1; i <= 3; i++) i: null};
    });

    Future<void> open(WidgetTester tester, {double scale = 1.0}) async {
      await _phone(tester, scale: scale);
      await tester.pumpWidget(
        MaterialApp(
          home: Builder(
            builder: (context) => Scaffold(
              body: Center(
                child: TextButton(
                  onPressed: () => Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => AttendanceSessionScreen(
                        api: testApi(client: backend()),
                        sessionId: 7,
                        cls: const TeachingClass(courseId: 99, name: 'Lớp thử'),
                      ),
                    ),
                  ),
                  child: const Text('mở'),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('mở'));
      await tester.pumpAndSettle();
    }

    testWidgets(
      '01/12: điểm danh chỉ xem: không tạo buổi; nhóm Vắng nhiều / Đi học đều; mở một buổi xem trạng thái',
      (tester) async {
        await _phone(tester);
        final client = MockClient((r) async {
          final p = r.url.path;
          if (r.method != 'GET') {
            writes.add(r);
            return _json({'message': 'không được ghi'}, 405);
          }
          if (p.endsWith('/classes/99/attendance')) {
            return _json({
              'lms': {'kind': 'NONE', 'source': ''},
              'app': {
                'available': true,
                'testData': false,
                'sessions': [
                  {
                    ...session('FINAL'),
                    'title': 'Buổi 1',
                    'roster': 3,
                    'marked': 3,
                    'present': 1,
                    'late': 1,
                    'excused': 0,
                    'absent': 1,
                  },
                ],
                'stats': {
                  'countedSessions': 1,
                  'present': 1,
                  'late': 1,
                  'absent': 1,
                  'rateNumerator': 2,
                  'rateDenominator': 3,
                  'attendanceRate': 66.7,
                },
              },
            });
          }
          if (p.endsWith('/classes/99/attendance/summary')) {
            Map<String, Object> row(
              int id,
              String g,
              int pr,
              int ab,
              double rate,
            ) => {
              'userId': id,
              'student_code': '${2290000 + id}',
              'countedSessions': 10,
              'present': pr,
              'late': 0,
              'excused': 0,
              'absent': ab,
              'attendanceRate': rate,
              'group': g,
            };
            return _json({
              'countedSessions': 10,
              'regularMinRate': 90.0,
              'regularMaxAbsent': 1,
              'frequentAbsentMin': 3,
              'frequentAbsentMaxRate': 80.0,
              'groups': {
                'FREQUENT_ABSENT': 1,
                'NORMAL': 0,
                'REGULAR': 2,
                'NO_DATA': 0,
              },
              'students': [
                row(1, 'FREQUENT_ABSENT', 6, 4, 60.0),
                row(2, 'REGULAR', 10, 0, 100.0),
                row(3, 'REGULAR', 9, 1, 90.0),
              ],
            });
          }
          if (p.contains('/attendance/sessions/')) {
            return _json({
              'session': session('FINAL'),
              'counts': {
                'total': 3,
                'present': 1,
                'late': 1,
                'excused': 0,
                'absent': 1,
                'unmarked': 0,
              },
              'rosterDrift': {'added': 0, 'removed': 0},
              'total': 3,
              'offset': 0,
              'limit': 100,
              'items': [
                {'userId': 1, 'student_code': '2290001', 'status': 'ABSENT'},
                {'userId': 2, 'student_code': '2290002', 'status': 'PRESENT'},
                {'userId': 3, 'student_code': '2290003', 'status': 'LATE'},
              ],
            });
          }
          return _json({'message': 'not mocked'}, 404);
        });
        await tester.pumpWidget(
          MaterialApp(
            home: ClassAttendanceScreen(
              api: testApi(client: client),
              cls: const TeachingClass(courseId: 99, name: 'Lớp thử'),
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        expect(find.byKey(const Key('attendance-create')), findsNothing);
        expect(find.text('Vắng nhiều (1)'), findsOneWidget);
        expect(find.text('Đi học đều (2)'), findsOneWidget);
        // Mặc định nhóm Vắng nhiều: chỉ sinh viên vắng 4 buổi.
        expect(find.text('2290001'), findsOneWidget);
        expect(find.text('2290002'), findsNothing);
        await tester.tap(find.text('Đi học đều (2)'));
        await tester.pumpAndSettle();
        expect(find.text('2290002'), findsOneWidget);
        expect(find.text('2290003'), findsOneWidget);
        expect(find.text('2290001'), findsNothing);
        // Mở một buổi: chỉ xem trạng thái từng sinh viên.
        await tester.ensureVisible(find.byKey(const Key('session-7')));
        await tester.tap(find.byKey(const Key('session-7')));
        await tester.pumpAndSettle();
        expect(
          find.byKey(const Key('attendance-session-view')),
          findsOneWidget,
        );
        expect(find.text('Vắng'), findsWidgets);
        expect(find.text('Đi trễ'), findsWidgets);
        expect(writes, isEmpty, reason: 'không có yêu cầu ghi nào');
      },
    );

    for (final scale in [1.0, 1.3]) {
      testWidgets(
        'mặc định Chưa ghi nhận; sửa hiện "Chưa lưu"; nút Lưu/Chốt luôn thấy (chữ $scale)',
        (tester) async {
          await open(tester, scale: scale);
          expect(tester.takeException(), isNull);
          expect(find.textContaining('Chưa ghi nhận 3 / 3'), findsOneWidget);
          expect(find.text('Đã lưu'), findsOneWidget);
          await tester.tap(find.byKey(const Key('mark-1-PRESENT')));
          await tester.pump();
          expect(find.text('Chưa lưu: 1 thay đổi'), findsOneWidget);
          expect(find.textContaining('Có mặt 1 ·'), findsOneWidget);
          expect(find.byKey(const Key('session-save')), findsOneWidget);
          expect(find.byKey(const Key('session-finalize')), findsOneWidget);
          expect(writes, isEmpty, reason: 'chưa bấm Lưu thì chưa ghi gì');
        },
      );
    }

    testWidgets('rời màn khi chưa lưu có cảnh báo; Ở lại giữ thay đổi', (
      tester,
    ) async {
      await open(tester);
      await tester.tap(find.byKey(const Key('mark-2-ABSENT')));
      await tester.pump();
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.text('1 thay đổi chưa lưu'), findsOneWidget);
      await tester.tap(find.byKey(const Key('leave-stay')));
      await tester.pumpAndSettle();
      expect(find.text('Chưa lưu: 1 thay đổi'), findsOneWidget);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('leave-discard')));
      await tester.pumpAndSettle();
      expect(find.text('mở'), findsOneWidget);
      expect(writes, isEmpty);
    });

    testWidgets(
      'mất kết nối: giữ thay đổi, báo Chưa lưu; thử lại gửi CÙNG requestId',
      (tester) async {
        await open(tester);
        await tester.tap(find.byKey(const Key('mark-1-LATE')));
        await tester.pump();
        offline = true;
        await tester.tap(find.byKey(const Key('session-save')));
        await tester.pumpAndSettle();
        expect(find.textContaining('Chưa lưu:'), findsWidgets);
        expect(find.text('Chưa lưu: 1 thay đổi'), findsOneWidget);
        offline = false;
        await tester.tap(find.byKey(const Key('session-save')));
        await tester.pumpAndSettle();
        expect(writes, hasLength(2));
        final ids = writes
            .map((w) => (jsonDecode(w.body) as Map)['requestId'])
            .toSet();
        expect(ids, hasLength(1), reason: 'retry không được tạo lệnh ghi mới');
        expect(find.text('Đã lưu'), findsOneWidget);
        expect(marks[1], 'LATE');
      },
    );

    testWidgets(
      'xung đột phiên bản: báo tải lại để đối chiếu, giữ thay đổi nếu chọn giữ',
      (tester) async {
        await open(tester);
        await tester.tap(find.byKey(const Key('mark-3-EXCUSED')));
        await tester.pump();
        conflict = true;
        await tester.tap(find.byKey(const Key('session-save')));
        await tester.pumpAndSettle();
        expect(find.text('Buổi vừa được thay đổi ở nơi khác'), findsOneWidget);
        conflict = false;
        await tester.tap(find.byKey(const Key('conflict-keep')));
        await tester.pumpAndSettle();
        expect(find.text('Chưa lưu: 1 thay đổi'), findsOneWidget);
      },
    );

    testWidgets(
      'chốt khi còn chưa ghi nhận: hỏi rõ số còn thiếu, không biến thành vắng',
      (tester) async {
        await open(tester);
        await tester.tap(find.byKey(const Key('mark-1-PRESENT')));
        await tester.pump();
        await tester.tap(find.byKey(const Key('session-finalize')));
        await tester.pumpAndSettle();
        expect(find.text('Còn 2 sinh viên chưa ghi nhận'), findsOneWidget);
        await tester.tap(find.byKey(const Key('finalize-anyway')));
        await tester.pumpAndSettle();
        final fin = writes
            .where((w) => w.url.path.endsWith('/finalize'))
            .single;
        expect((jsonDecode(fin.body) as Map)['allowUnmarked'], isTrue);
        expect(marks[2], isNull);
        expect(marks[3], isNull);
      },
    );
  });

  group('Học phần của sinh viên', () {
    test(
      'nhóm theo học kỳ: học kỳ hiện tại trước, không trùng, học phần thiếu học kỳ ở cuối',
      () {
        final courses = [
          StudentCourse(courseId: 1, courseName: 'A'),
          StudentCourse(courseId: 2, courseName: 'B'),
          StudentCourse(courseId: 3, courseName: 'C'),
        ];
        final terms = StudentTerms.fromJson({
          'complete': true,
          'terms': [
            {
              'key': 'HK2 2025-2026',
              'label': 'HK2 2025-2026',
              'current': false,
              'courses': [
                {
                  'name': 'A',
                  'status': 'LMS_ONLY',
                  'source': 'LMS_ONLY',
                  'lmsCourseId': 1,
                },
              ],
            },
            {
              'key': 'HK1 2026-2027',
              'label': 'HK1 2026-2027',
              'current': true,
              'courses': [
                {
                  'name': 'B',
                  'status': 'LMS_ONLY',
                  'source': 'LMS_ONLY',
                  'lmsCourseId': 2,
                },
                {
                  'name': 'B lặp',
                  'status': 'LMS_ONLY',
                  'source': 'LMS_ONLY',
                  'lmsCourseId': 2,
                },
              ],
            },
          ],
        });
        final g = groupCoursesByTerm(courses, terms);
        expect(g.map((e) => e.key), [
          'HK1 2026-2027',
          'HK2 2025-2026',
          '_none',
        ]);
        expect(g.first.courses.map((c) => c.courseId), [2]);
        expect(g.last.courses.map((c) => c.courseId), [3]);
        expect(groupCoursesByTerm(courses, null).single.courses, hasLength(3));
      },
    );

    testWidgets(
      'điểm danh của mình: tách LMS (chỉ đọc) và trên ứng dụng, chỉ buổi đã chốt',
      (tester) async {
        await _phone(tester);
        final api = testApi(
          client: MockClient(
            (r) async => _json({
              'appAvailable': true,
              'testData': false,
              'courses': [
                {
                  'courseId': 5,
                  'courseName': 'HP 5',
                  'lms': {
                    'kind': 'GRADE_ONLY',
                    'percent': 90.0,
                    'itemName': 'Điểm danh',
                    'source': 'Bản xuất LMS 11/2026 (chỉ đọc)',
                  },
                  'stats': {
                    'countedSessions': 2,
                    'present': 1,
                    'late': 0,
                    'excused': 1,
                    'absent': 0,
                    'unmarked': 0,
                    'rateNumerator': 1,
                    'rateDenominator': 1,
                    'attendanceRate': 100.0,
                  },
                  'sessions': [
                    {
                      'sessionId': 1,
                      'date': '2026-11-20',
                      'startTime': '07:30',
                      'status': 'PRESENT',
                      'counted': true,
                    },
                    {
                      'sessionId': 2,
                      'date': '2026-11-21',
                      'status': 'EXCUSED',
                      'counted': true,
                    },
                  ],
                },
              ],
            }),
          ),
        );
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: SingleChildScrollView(
                child: MyCourseAttendanceView(api: api, courseId: 5),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(
          find.textContaining('Điểm chuyên cần từ LMS: 90,0%'),
          findsOneWidget,
        );
        expect(find.textContaining('Không phải số buổi'), findsOneWidget);
        expect(
          find.textContaining('Tỷ lệ có mặt 100,0% (1/1 lượt) trên 2 buổi'),
          findsOneWidget,
        );
        expect(find.text('Vắng có phép'), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );
  });
}
