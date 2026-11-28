// 28/11 (P3.2) — Xếp hạng các lớp CÙNG MỘT MÃ MÔN trên giao diện "So sánh tiến độ các lớp".
// Dữ liệu thật chưa có môn có mã nào đủ 2 lớp có số liệu (NOT_RUN trên emulator), nên dùng fixture: 3 lớp cùng mã
// CT01 đủ dữ liệu + 1 lớp CT01 ít dữ liệu. Kiểm: thứ hạng 1., 2., 3. đúng thứ tự máy chủ trả về (tiến độ giảm dần),
// mẫu số "n/N SV có số liệu" của từng lớp, lớp ít dữ liệu hiện số nhưng không mang thứ hạng.
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:lms_mobile_app/screens/gon/class_comparison_gon.dart';

import 'support/mock_api.dart';

Map<String, dynamic> _row(int id, double avg, int withP, int roster) => {
  'courseId': id,
  'courseName': 'Lập trình di động - Nhóm $id',
  'courseCode': 'CT01',
  'termLabel': 'HK1 2026-2027',
  'dataScope': 'DAY_DU',
  'roster': roster,
  'withProgress': withP,
  'trackedActivities': 5,
  'averageProgress': avg,
  'coverage': 100.0 * withP / roster,
  'allDone': 1,
  'atLeastHalf': 1,
  'belowHalf': 1,
};

void main() {
  testWidgets('ba lớp cùng mã môn: thứ hạng 1-2-3 và mẫu số từng lớp', (
    tester,
  ) async {
    final calls = <Uri>[];
    final client = MockClient((r) async {
      calls.add(r.url);
      final subject = r.url.queryParameters['subject'] ?? 'all';
      return http.Response.bytes(
        utf8.encode(
          jsonEncode({
            'term': r.url.queryParameters['term'] ?? 'all',
            'subject': subject,
            'terms': [
              {'key': 'HK1 2026-2027', 'label': 'HK1 2026-2027', 'classes': 4},
            ],
            'subjects': [
              {'key': 'CT01', 'label': 'CT01', 'classes': 4},
            ],
            'minCoverage': 50,
            'dataAsOf': 1794491463,
            'basis': 'Tiến độ lớp = trung bình của các sinh viên có số liệu.',
            // Máy chủ đã sắp theo tiến độ giảm dần (ClassComparisonTest).
            'comparable': [
              _row(11, 84.5, 36, 40),
              _row(12, 70.2, 28, 35),
              _row(13, 55.0, 20, 30),
            ],
            'lowCoverage': [_row(14, 95.0, 5, 40)],
            'noData': [],
          }),
        ),
        200,
        headers: {'content-type': 'application/json; charset=utf-8'},
      );
    });
    await tester.pumpWidget(
      MaterialApp(
        home: ClassComparisonScreen(api: testApi(client: client)),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(
      find.byKey(const ValueKey('compare-subject-HK1 2026-2027')),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('CT01 (4)').last);
    await tester.pumpAndSettle();
    expect(calls.last.queryParameters['subject'], 'CT01');
    expect(find.text('Đủ dữ liệu để so sánh (3)'), findsOneWidget);

    // Thứ hạng hiện theo đúng thứ tự từ trên xuống.
    final ranks = ['1.', '2.', '3.'].map(find.text).toList();
    for (final f in ranks) {
      expect(f, findsOneWidget);
    }
    final ys = ranks.map((f) => tester.getTopLeft(f).dy).toList();
    expect(ys[0] < ys[1] && ys[1] < ys[2], isTrue, reason: 'thứ tự 1 → 2 → 3');
    expect(
      find.text('4.'),
      findsNothing,
      reason: 'lớp ít dữ liệu không mang thứ hạng',
    );

    // Mẫu số của từng lớp đã xếp hạng, và tiến độ đúng lớp.
    for (final (withP, roster, avg) in [
      (36, 40, '84,5%'),
      (28, 35, '70,2%'),
      (20, 30, '55,0%'),
    ]) {
      expect(
        find.text('$withP/$roster SV có số liệu · 5 hoạt động có chấm điểm'),
        findsOneWidget,
      );
      expect(find.text(avg), findsOneWidget);
    }
    // Hạng 1 là lớp tiến độ cao nhất trong nhóm đủ dữ liệu, không phải lớp ít dữ liệu 95%.
    expect(
      tester.getTopLeft(find.text('84,5%')).dy,
      lessThan(tester.getTopLeft(find.text('70,2%')).dy),
    );
    await tester.scrollUntilVisible(find.text('95,0%'), 200);
    expect(
      find.text('5/40 SV có số liệu · 5 hoạt động có chấm điểm'),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);
  });
}
