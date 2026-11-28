// 27/11 (C1): "Vì sao ở mức này" / Tổng quan từng hiện "… thì sẽ chuyển lên mức Xanh. để lên mức Xanh."
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lms_mobile_app/models/learning_health.dart';
import 'package:lms_mobile_app/widgets/why_level.dart';

HealthImprovement _item(String title, {String action = ''}) =>
    HealthImprovement.fromJson({
      'code': 'SUBMIT_OVERDUE',
      'title': title,
      if (action.isNotEmpty) 'action': action,
      'levelTo': 'Xanh',
      'count': 1,
      'scoreFrom': 90,
      'scoreTo': 15,
    });

void main() {
  const want = 'Nộp 1 trong 3 bài quá hạn để lên mức Xanh.';

  test('máy chủ mới: dùng trường action', () {
    expect(
      improvementFact(
        _item(
          'Nộp 1 trong 3 bài quá hạn thì sẽ chuyển lên mức Xanh.',
          action: 'Nộp 1 trong 3 bài quá hạn',
        ),
      ),
      want,
    );
  });

  test('máy chủ 23/11 (không có action): cắt " thì sẽ chuyển lên mức"', () {
    expect(
      improvementFact(
        _item('Nộp 1 trong 3 bài quá hạn thì sẽ chuyển lên mức Xanh.'),
      ),
      want,
    );
  });

  test('máy chủ cũ hơn: cắt " thì điểm"', () {
    expect(
      improvementFact(
        _item('Nộp 1 trong 3 bài quá hạn thì điểm giảm từ 90 xuống 15.'),
      ),
      want,
    );
  });

  for (final title in [
    'Nộp 1 trong 3 bài quá hạn thì sẽ chuyển lên mức Xanh.',
    'Nộp 1 trong 3 bài quá hạn thì điểm giảm từ 90 xuống 15.',
  ]) {
    testWidgets('hiển thị không lặp "mức Xanh. để lên mức" ($title)', (
      tester,
    ) async {
      await tester.pumpWidget(
        MaterialApp(home: Scaffold(body: Text(improvementFact(_item(title))))),
      );
      expect(find.text(want), findsOneWidget);
      expect(find.textContaining('mức Xanh. để lên mức'), findsNothing);
      expect(find.textContaining('thì sẽ chuyển'), findsNothing);
    });
  }
}
