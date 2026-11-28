import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lms_mobile_app/core/theme/app_theme.dart';
import 'package:lms_mobile_app/models/learning_health.dart';
import 'package:lms_mobile_app/widgets/learning_health_widgets.dart';

/// 28/11 (P3.1): ứng dụng hỗ trợ đủ chế độ Sáng / Tối / Theo máy. Chữ trên nền của từng mức Xanh / Vàng / Đỏ
/// phải đạt tương phản WCAG AA cho chữ thường (≥ 4,5:1) ở CẢ HAI chế độ.
double _luminance(Color c) {
  double ch(double v) =>
      v <= 0.03928 ? v / 12.92 : math.pow((v + 0.055) / 1.055, 2.4).toDouble();
  return 0.2126 * ch(c.r) + 0.7152 * ch(c.g) + 0.0722 * ch(c.b);
}

double contrast(Color a, Color b) {
  final la = _luminance(a), lb = _luminance(b);
  final hi = math.max(la, lb), lo = math.min(la, lb);
  return (hi + 0.05) / (lo + 0.05);
}

void main() {
  for (final (name, theme) in [
    ('sáng', AppTheme.lightTheme),
    ('tối', AppTheme.darkTheme),
  ]) {
    testWidgets('chế độ $name: chữ trên nền mỗi mức đạt ≥ 4,5:1', (
      tester,
    ) async {
      final ratios = <String, double>{};
      await tester.pumpWidget(
        MaterialApp(
          theme: theme,
          home: Builder(
            builder: (context) {
              for (final level in [...HealthLevel.values, null]) {
                final (bg, fg) = healthColors(context, level);
                ratios[level?.label ?? 'chưa có'] = contrast(bg, fg);
              }
              return const SizedBox();
            },
          ),
        ),
      );
      expect(ratios.length, 4);
      for (final e in ratios.entries) {
        expect(
          e.value,
          greaterThanOrEqualTo(4.5),
          reason: 'mức ${e.key}, chế độ $name: ${e.value.toStringAsFixed(2)}:1',
        );
      }
    });
  }

  testWidgets('ba mức có nền khác nhau ở cả hai chế độ', (tester) async {
    for (final theme in [AppTheme.lightTheme, AppTheme.darkTheme]) {
      final bgs = <Color>{};
      await tester.pumpWidget(
        MaterialApp(
          theme: theme,
          home: Builder(
            builder: (context) {
              for (final level in HealthLevel.values) {
                bgs.add(healthColors(context, level).$1);
              }
              return const SizedBox();
            },
          ),
        ),
      );
      expect(bgs.length, 3);
    }
  });
}
