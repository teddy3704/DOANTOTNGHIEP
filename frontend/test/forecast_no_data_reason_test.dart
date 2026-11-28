// 27/11 (C7): máy chủ không dự báo khi học phần dùng cách tổng hợp điểm khác mặc định → màn nói rõ lý do.
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:lms_mobile_app/models/grade_forecast.dart';
import 'package:lms_mobile_app/screens/student/grade_forecast_screen.dart';

import 'support/mock_api.dart';

void main() {
  const reason = 'Học phần dùng cách tổng hợp điểm khác mặc định';

  test('model đọc noDataReason; máy chủ cũ không có trường này', () {
    expect(
      GradeForecast.fromJson({
        'items': [],
        'noDataReason': reason,
      }).noDataReason,
      reason,
    );
    expect(GradeForecast.fromJson({'items': []}).noDataReason, isNull);
  });

  testWidgets('màn dự báo hiện lý do, không hiện "chưa có bài tính điểm"', (
    tester,
  ) async {
    final api = testApi(
      client: MockClient(
        (r) async => http.Response.bytes(
          utf8.encode(
            jsonEncode({
              'current': null,
              'passPercent': 50,
              'items': [],
              'gradedContribution': 0,
              'remainingWeight': 0,
              'noDataReason': reason,
            }),
          ),
          200,
          headers: {'content-type': 'application/json; charset=utf-8'},
        ),
      ),
    );
    await tester.pumpWidget(
      MaterialApp(
        home: GradeForecastScreen(
          api: api,
          courseId: 13,
          courseName: 'Học phần',
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('forecast-no-data-reason')), findsOneWidget);
    expect(find.textContaining(reason), findsOneWidget);
    expect(find.text('Học phần chưa có bài tính điểm'), findsNothing);
  });
}
