import '../core/theme/app_colors.dart';
import 'package:flutter/material.dart';

/// 25/11: height of one [MetricCard] cell in a 2-column grid, growing with the text size. A fixed aspect
/// ratio cut the value off at 360 dp, text 1,3 (seen on the emulator: "12" half hidden).
double metricTileExtent(BuildContext context, {bool subtitle = false}) {
  final scale = MediaQuery.textScalerOf(context).scale(1).clamp(1.0, 2.0);
  return 64 + (subtitle ? 96 : 76) * scale;
}

class MetricCard extends StatelessWidget {
  final String title;
  final String value;
  final IconData icon;
  final Color iconColor;
  final String? subtitle;

  /// Optional: opens details; the card then shows a chevron.
  final VoidCallback? onTap;

  const MetricCard({
    super.key,
    required this.title,
    required this.value,
    required this.icon,
    required this.iconColor,
    this.subtitle,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(onTap: onTap, child: _body(context)),
    );
  }

  Widget _body(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      // 25/11: ô hẹp (lưới 2 cột ở 360 dp, chữ lớn): biểu tượng to bên cạnh làm nhãn bị cắt ("Chuỗi ngà…").
      // Khi hẹp, biểu tượng nhỏ lên trên, nhãn dùng hết bề ngang; cỡ chữ giữ nguyên.
      final scale = MediaQuery.textScalerOf(context).scale(1);
      return box.maxWidth < 150 * scale + 60
          ? _stacked(context)
          : _wide(context);
    },
  );

  Widget _texts(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    mainAxisSize: MainAxisSize.min,
    children: [
      Text(
        title,
        maxLines: 2,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(
          fontSize: 13,
          color: context.muted,
          fontWeight: FontWeight.w500,
        ),
      ),
      const SizedBox(height: 4),
      Text(
        value,
        maxLines: 2,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(
          fontSize: 20,
          fontWeight: FontWeight.bold,
          color: context.strong,
        ),
      ),
      if (subtitle != null) ...[
        const SizedBox(height: 2),
        Text(
          subtitle!,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(fontSize: 12, color: context.muted),
        ),
      ],
    ],
  );

  Widget _stacked(BuildContext context) => Padding(
    padding: const EdgeInsets.all(12),
    child: SingleChildScrollView(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(6),
                decoration: BoxDecoration(
                  color: iconColor.withValues(alpha: 0.1),
                  shape: BoxShape.circle,
                ),
                child: Icon(icon, color: iconColor, size: 18),
              ),
              const Spacer(),
              if (onTap != null)
                Icon(Icons.chevron_right, size: 20, color: context.muted),
            ],
          ),
          const SizedBox(height: 6),
          _texts(context),
        ],
      ),
    ),
  );

  Widget _wide(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(12.0),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: iconColor.withValues(alpha: 0.1),
              shape: BoxShape.circle,
            ),
            child: Icon(icon, color: iconColor, size: 24),
          ),
          const SizedBox(width: 16),
          Expanded(child: SingleChildScrollView(child: _texts(context))),
          if (onTap != null)
            Icon(Icons.chevron_right, size: 20, color: context.muted),
        ],
      ),
    );
  }
}
