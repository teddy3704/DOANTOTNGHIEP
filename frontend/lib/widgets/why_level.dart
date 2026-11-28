import 'package:flutter/material.dart';

import '../core/data_profile.dart';
import '../core/display_text.dart';
import '../models/learning_health.dart';
import '../core/risk_text.dart';
import 'learning_health_widgets.dart';

/// TINH-GON 3.1: bảng "Vì sao ở mức này" — từng dấu hiệu, giá trị thật, mức ảnh hưởng (trọng số), chỉ số và ngưỡng
/// (ngưỡng lấy từ server, không gõ cứng). Dùng chung cho sinh viên và giảng viên nên hai bên luôn thấy cùng số.
class WhyLevelTable extends StatelessWidget {
  final int score;
  final HealthLevel? level;
  final List<HealthReason> reasons;
  final HealthMetrics metrics;
  final HealthThresholds thresholds;

  const WhyLevelTable({
    super.key,
    required this.score,
    required this.level,
    required this.reasons,
    required this.metrics,
    required this.thresholds,
  });

  int _points(String code) =>
      reasons.where((r) => r.code == code).fold(0, (sum, r) => sum + r.points);

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final real = DataProfile.isReal;
    final m = metrics;
    final rows = <(String, String, int)>[
      (
        real ? 'Số ngày chưa nộp bài' : 'Số ngày không vào lớp trên LMS',
        m.daysSinceLast == null
            ? (real ? 'Chưa từng nộp' : 'Chưa từng vào')
            : '${m.daysSinceLast} ngày',
        _points('INACTIVE'),
      ),
      ('Bài quá hạn chưa nộp', '${m.overdue} bài', _points('OVERDUE')),
      (
        real ? 'Tiến độ (hoạt động có chấm điểm)' : 'Tiến độ',
        m.progress == null
            ? 'Chưa có dữ liệu'
            : '${formatPercentageVi(m.progress)}'
                  '${m.total > 0 ? ' (${m.completed}/${m.total})' : ''}',
        _points('LOW_PROGRESS'),
      ),
      (
        real ? 'Lượt nộp bài trong 7 ngày' : 'Hoạt động trong 7 ngày',
        '${m.eventsLast7Days}',
        _points('NO_RECENT_EVENTS'),
      ),
    ];
    final (bg, fg) = healthColors(context, level);
    TableRow row(List<Widget> cells, {bool header = false}) => TableRow(
      decoration: header
          ? BoxDecoration(color: theme.colorScheme.surfaceContainerHighest)
          : null,
      children: [
        for (final c in cells)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
            child: c,
          ),
      ],
    );
    Text b(String s) => Text(s, style: theme.textTheme.labelLarge);
    return Card(
      key: const Key('why-level'),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 12, 12, 8),
            child: Text('Vì sao ở mức này', style: theme.textTheme.titleMedium),
          ),
          Table(
            columnWidths: const {
              0: FlexColumnWidth(2.2),
              1: FlexColumnWidth(1.6),
              2: IntrinsicColumnWidth(),
            },
            defaultVerticalAlignment: TableCellVerticalAlignment.middle,
            children: [
              row([
                b('Dấu hiệu'),
                b('Giá trị'),
                b('Ảnh hưởng (trọng số)'),
              ], header: true),
              for (final (label, value, points) in rows)
                row([
                  Text(label),
                  Text(value),
                  Text(
                    points > 0 ? '${impactShort(points)} ($points)' : 'Không',
                    textAlign: TextAlign.end,
                    style: points > 0
                        ? TextStyle(
                            color: theme.colorScheme.error,
                            fontWeight: FontWeight.w600,
                          )
                        : null,
                  ),
                ]),
            ],
          ),
          Container(
            color: bg,
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Chỉ số cần chú ý $score/${thresholds.max} · mức ${level?.label ?? 'chưa rõ'}',
                  key: const Key('why-total'),
                  style: theme.textTheme.titleSmall?.copyWith(color: fg),
                ),
                const SizedBox(height: 2),
                Text(
                  'Mức Vàng từ ${thresholds.watch}, mức Đỏ từ ${thresholds.needsSupport}.',
                  key: const Key('why-thresholds'),
                  style: theme.textTheme.bodySmall?.copyWith(color: fg),
                ),
                if (real && m.overdue == 0)
                  Text(
                    'Không có bài quá hạn nên số ngày chưa nộp không được tính.',
                    style: theme.textTheme.bodySmall?.copyWith(color: fg),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// GỌN 3.1: nói bằng sự việc trên màn chính — "Nộp 1 trong 3 bài quá hạn để lên mức Xanh." (không đưa điểm theo dõi ra ngoài).
/// "Nộp 1 trong 3 bài quá hạn để lên mức Xanh." — từ trường action (máy chủ mới); với máy chủ cũ thì cắt title
/// ở " thì sẽ chuyển lên mức" (câu từ 23/11) hoặc " thì điểm" (câu trước đó). 27/11 (C1): trước đây chỉ cắt dạng cũ
/// nên câu mới bị lặp "… thì sẽ chuyển lên mức Xanh. để lên mức Xanh.".
String improvementFact(HealthImprovement i) {
  var what = i.action.trim();
  if (what.isEmpty) {
    what = i.title.trim();
    for (final marker in const [' thì sẽ chuyển lên mức', ' thì điểm']) {
      final cut = what.indexOf(marker);
      if (cut > 0) {
        what = what.substring(0, cut);
        break;
      }
    }
    if (what.endsWith('.')) what = what.substring(0, what.length - 1);
  }
  return i.levelTo.isEmpty ? '$what.' : '$what để lên mức ${i.levelTo}.';
}

/// TINH-GON 3.1: "Làm gì để lên mức tốt hơn", mỗi dòng có số điểm trước và sau (server tính bằng RiskScore).
class ImprovementList extends StatelessWidget {
  final List<HealthImprovement> items;
  const ImprovementList({super.key, required this.items});

  @override
  Widget build(BuildContext context) {
    if (items.isEmpty) return const SizedBox.shrink();
    final theme = Theme.of(context);
    return Card(
      key: const Key('improvements'),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Làm gì để lên mức tốt hơn',
              style: theme.textTheme.titleMedium,
            ),
            const SizedBox(height: 4),
            for (final i in items)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(
                      Icons.trending_down,
                      size: 20,
                      color: theme.colorScheme.primary,
                    ),
                    const SizedBox(width: 8),
                    Expanded(child: Text(i.title)),
                  ],
                ),
              ),
            Text(
              'Giả định mỗi bài nộp hôm nay được tính là một hoạt động hoàn thành.',
              style: theme.textTheme.bodySmall,
            ),
          ],
        ),
      ),
    );
  }
}
