// 23/11 (E) — "So sánh tiến độ các lớp": scope, coverage groups, denominators, phone layout.
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:lms_mobile_app/models/teaching.dart';
import 'package:lms_mobile_app/screens/gon/class_comparison_gon.dart';

import 'support/mock_api.dart';

http.Response _json(Object body, [int status = 200]) => http.Response.bytes(
  utf8.encode(jsonEncode(body)),
  status,
  headers: {'content-type': 'application/json; charset=utf-8'},
);

Map<String, dynamic> _row(
  int id,
  String name, {
  double? avg,
  int roster = 40,
  int with_ = 38,
  double? coverage,
  String? reason,
}) => {
  'courseId': id,
  'courseName': name,
  'courseCode': 'CT01',
  'termLabel': 'HK1 2026-2027',
  'dataScope': reason == 'ROSTER_ONLY' ? 'CHI_GHI_DANH' : 'DAY_DU',
  'roster': roster,
  'withProgress': with_,
  'trackedActivities': reason == null ? 6 : 0,
  'averageProgress': ?avg,
  'coverage': ?coverage,
  'allDone': 1,
  'atLeastHalf': 2,
  'belowHalf': 3,
  'reason': ?reason,
};

void main() {
  late List<Uri> calls;
  var fail = false;
  MockClient backend() => MockClient((r) async {
    calls.add(r.url);
    if (fail) return http.Response('', 503);
    final term = r.url.queryParameters['term'];
    return _json({
      'term': term ?? 'all',
      'subject': r.url.queryParameters['subject'] ?? 'all',
      'terms': [
        {'key': 'HK1 2026-2027', 'label': 'HK1 2026-2027', 'classes': 4},
        {'key': 'HK2 2025-2026', 'label': 'HK2 2025-2026', 'classes': 1},
      ],
      'subjects': [
        {'key': 'CT01', 'label': 'CT01', 'classes': 4},
        {'key': '_nocode', 'label': 'Chưa có mã môn', 'classes': 4},
      ],
      'minCoverage': 50,
      'dataAsOf': DateTime(2026, 11, 12).millisecondsSinceEpoch ~/ 1000,
      'basis':
          'Tiến độ của một sinh viên = % hoạt động có chấm điểm đã nộp bài.',
      'comparable': [
        _row(
          1,
          'Kiểm thử phần mềm - CTK48A (lớp có tên rất dài để kiểm tra hiển thị trên điện thoại)',
          avg: 81.0,
          with_: 30,
          coverage: 75,
        ),
        _row(2, 'Kiểm thử phần mềm - CTK48B', avg: 72.4, coverage: 95),
      ],
      'lowCoverage': [
        _row(
          3,
          'Kiểm thử phần mềm - CTK48C',
          avg: 99.0,
          with_: 10,
          coverage: 25,
        ),
      ],
      'noData': [
        _row(
          4,
          'Lớp chỉ ghi danh',
          roster: 60,
          with_: 0,
          reason: 'ROSTER_ONLY',
        ),
      ],
    });
  });

  setUp(() {
    calls = [];
    fail = false;
  });

  for (final scale in [1.0, 1.3]) {
    testWidgets('groups, denominators, opens a class; 360 dp text $scale', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(360, 780);
      tester.view.devicePixelRatio = 1;
      tester.platformDispatcher.textScaleFactorTestValue = scale;
      addTearDown(tester.view.reset);
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      TeachingClass? opened;
      await tester.pumpWidget(
        MaterialApp(
          home: ClassComparisonScreen(
            api: testApi(client: backend()),
            onOpenClass: (c) => opened = c,
          ),
        ),
      );
      await tester.pumpAndSettle();
      // First open = newest term, not every term mixed.
      expect(calls.last.queryParameters['term'], 'HK1 2026-2027');
      expect(
        find.textContaining('dữ liệu LMS (bản xuất) đến 12/11/2026'),
        findsOneWidget,
      );
      expect(
        find.text('Đủ dữ liệu (2) · chọn một môn để xếp hạng'),
        findsOneWidget,
      );
      expect(find.text('1.'), findsNothing, reason: 'không xếp hạng khác môn');
      expect(
        find.text('30/40 SV có số liệu · 6 hoạt động có chấm điểm'),
        findsOneWidget,
      );
      expect(find.text('81,0%'), findsOneWidget);
      await tester.scrollUntilVisible(
        find.text('Ít dữ liệu, dưới 50% SV (1)'),
        200,
      );
      // 25/11: ô Học kỳ/Môn xếp dọc → dòng của nhóm có thể nằm dưới tiêu đề, ngoài vùng đã dựng ở 360 dp.
      await tester.scrollUntilVisible(find.text('99,0%'), 200);
      expect(
        find.text('99,0%'),
        findsOneWidget,
        reason: 'shown, but not ranked above',
      );
      await tester.scrollUntilVisible(
        find.byKey(const PageStorageKey('compare-nodata')),
        200,
      );
      await tester.tap(find.byKey(const PageStorageKey('compare-nodata')));
      await tester.pumpAndSettle();
      expect(
        find.text('Chỉ có danh sách ghi danh, không có hoạt động · 60 SV'),
        findsOneWidget,
      );
      expect(
        find.byKey(const Key('compare-avg-4')),
        findsNothing,
        reason: 'no 0%',
      );
      await tester.scrollUntilVisible(
        find.byKey(const Key('compare-row-2')),
        -200,
      );
      await tester.tap(find.byKey(const Key('compare-row-2')));
      expect(opened?.courseId, 2);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets(
    'xếp hạng chỉ trong một môn có mã; "Chưa có mã môn" không xếp hạng',
    (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: ClassComparisonScreen(api: testApi(client: backend())),
        ),
      );
      await tester.pumpAndSettle();
      Future<void> pick(String label) async {
        await tester.tap(
          find.byKey(const ValueKey('compare-subject-HK1 2026-2027')),
        );
        await tester.pumpAndSettle();
        await tester.tap(find.text(label).last);
        await tester.pumpAndSettle();
      }

      await pick('CT01 (4)');
      expect(calls.last.queryParameters['subject'], 'CT01');
      expect(find.text('Đủ dữ liệu để so sánh (2)'), findsOneWidget);
      expect(find.text('1.'), findsOneWidget);
      await pick('Chưa có mã môn (4)');
      expect(calls.last.queryParameters['subject'], '_nocode');
      expect(
        find.text('Đủ dữ liệu (2) · lớp chưa có mã môn, không xếp hạng'),
        findsOneWidget,
      );
      expect(find.text('1.'), findsNothing);
    },
  );

  testWidgets('load error: retry, never zeros', (tester) async {
    fail = true;
    await tester.pumpWidget(
      MaterialApp(
        home: ClassComparisonScreen(api: testApi(client: backend())),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('compare-retry')), findsOneWidget);
    expect(find.textContaining('0%'), findsNothing);
    fail = false;
    await tester.tap(find.byKey(const Key('compare-retry')));
    await tester.pumpAndSettle();
    expect(find.textContaining('Đủ dữ liệu (2)'), findsOneWidget);
  });
}
