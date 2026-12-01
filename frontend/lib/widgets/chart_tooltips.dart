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
BarTouchData clearBarTouch(
  String? Function(int x) text, {
  ValueChanged<String?>? onPick,
}) => BarTouchData(
  enabled: true,
  touchCallback: onPick == null
      ? null
      : (event, response) {
          final g = response?.spot?.touchedBarGroup;
          if (g != null && event.isInterestedForInteractions) {
            onPick(text(g.x));
          }
        },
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
  String? Function(int x, List<LineBarSpot> spots) text, {
  ValueChanged<String?>? onPick,
}) => LineTouchData(
  touchCallback: onPick == null
      ? null
      : (event, response) {
          final spots = response?.lineBarSpots;
          if (spots != null && spots.isNotEmpty) {
            onPick(text(spots.first.x.round(), spots));
          }
        },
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

/// 01/12 — chi tiết GIỮ LẠI sau khi chạm (ô chú thích của fl_chart tắt ngay khi nhấc tay): biểu đồ gọi [pick] với
/// nội dung của cột/điểm vừa chạm; khung dưới biểu đồ hiện nội dung đó cho tới khi chạm chỗ khác.
class ChartWithDetail extends StatefulWidget {
  final Widget Function(BuildContext context, ValueChanged<String?> pick) chart;
  final String hint;
  const ChartWithDetail({
    super.key,
    required this.chart,
    this.hint = 'Chạm vào biểu đồ để xem chi tiết.',
  });

  @override
  State<ChartWithDetail> createState() => _ChartWithDetailState();
}

class _ChartWithDetailState extends State<ChartWithDetail> {
  String? _detail;

  void _pick(String? v) {
    if (v != null && v != _detail && mounted) setState(() => _detail = v);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        widget.chart(context, _pick),
        const SizedBox(height: 8),
        AnimatedSwitcher(
          duration: const Duration(milliseconds: 150),
          child: _detail == null
              ? Text(
                  widget.hint,
                  key: const ValueKey('chart-hint'),
                  textAlign: TextAlign.center,
                  style: theme.textTheme.bodySmall,
                )
              : Container(
                  key: const Key('chart-detail'),
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 8,
                  ),
                  decoration: BoxDecoration(
                    color: theme.colorScheme.secondaryContainer,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Text(
                    _detail!,
                    style: theme.textTheme.bodyLarge?.copyWith(
                      color: theme.colorScheme.onSecondaryContainer,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
        ),
      ],
    );
  }
}
