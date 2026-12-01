import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';

/// 01/12 — ô chú thích khi chạm biểu đồ: chữ lớn, nền đậm, đủ rộng, không tràn ra ngoài biểu đồ, ghi rõ học kỳ/ngày
/// và giá trị bằng dấu phẩy thập phân. Dùng chung cho mọi biểu đồ phía sinh viên.
const chartTipStyle = TextStyle(
  color: Colors.white,
  fontSize: 14,
  fontWeight: FontWeight.w600,
  height: 1.35,
);
const _tipColor = Color(0xEE263238);
const _tipPadding = EdgeInsets.symmetric(horizontal: 12, vertical: 8);

/// Số thập phân kiểu Việt Nam: 2.68 → "2,68".
String viNum(num v, [int digits = 2]) =>
    v.toStringAsFixed(digits).replaceAll('.', ',');

/// Cột: [text] nhận chỉ số cột (x của nhóm) và trả nội dung chú thích (null = không hiện).
BarTouchData clearBarTouch(String? Function(int x) text) => BarTouchData(
  enabled: true,
  touchTooltipData: BarTouchTooltipData(
    getTooltipColor: (_) => _tipColor,
    tooltipBorderRadius: BorderRadius.circular(8),
    tooltipPadding: _tipPadding,
    maxContentWidth: 240,
    fitInsideHorizontally: true,
    fitInsideVertically: true,
    getTooltipItem: (group, groupIndex, rod, rodIndex) {
      final t = text(group.x);
      return t == null ? null : BarTooltipItem(t, chartTipStyle);
    },
  ),
);

/// Đường: một ô chú thích cho cả điểm chạm (gộp mọi đường cùng x); [text] nhận x và các điểm đang chạm.
LineTouchData clearLineTouch(
  String? Function(int x, List<LineBarSpot> spots) text,
) => LineTouchData(
  touchTooltipData: LineTouchTooltipData(
    getTooltipColor: (_) => _tipColor,
    tooltipBorderRadius: BorderRadius.circular(8),
    tooltipPadding: _tipPadding,
    maxContentWidth: 260,
    fitInsideHorizontally: true,
    fitInsideVertically: true,
    getTooltipItems: (spots) {
      if (spots.isEmpty) return const [];
      final t = text(spots.first.x.round(), spots);
      return [
        for (var i = 0; i < spots.length; i++)
          i == 0 && t != null ? LineTooltipItem(t, chartTipStyle) : null,
      ];
    },
  ),
);
