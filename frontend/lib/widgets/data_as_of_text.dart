import 'package:flutter/material.dart';

import '../core/data_clock.dart';

/// 28/11 (P1): một dòng nhỏ "Số liệu tính đến 12/11/2026 20:51" cạnh mức cảnh báo, số ngày chưa nộp và hoạt động LMS.
/// Không hiện gì khi dữ liệu theo thời gian thực (máy chủ không gửi `dataAsOf`).
class DataAsOfText extends StatelessWidget {
  const DataAsOfText({super.key, this.color, this.padding = EdgeInsets.zero});

  final Color? color;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) {
    final label = DataClock.label;
    if (label == null) return const SizedBox.shrink();
    return Padding(
      padding: padding,
      child: Text(
        label,
        key: const Key('data-as-of'),
        style: Theme.of(context).textTheme.bodySmall?.copyWith(color: color),
      ),
    );
  }
}
