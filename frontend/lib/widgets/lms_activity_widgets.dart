import 'package:flutter/material.dart';

import '../models/lms_activity.dart';
import '../services/api_service.dart';
import 'async_tab.dart';

/// 27/11 (C3) — hoạt động trên LMS từ nhật ký. Mọi widget ở đây: không có dữ liệu nhật ký (CSDL cũ) hoặc lỗi tải thì
/// không hiện gì (chỉ số tham khảo, không chặn màn chính); có dữ liệu thì luôn kèm "Tính đến ngày xuất dữ liệu …" và
/// "Chỉ số tham khảo, không tính vào mức cảnh báo".
class _Once<T> extends StatefulWidget {
  final Future<T> Function() load;
  final Widget Function(BuildContext, T) builder;
  const _Once({super.key, required this.load, required this.builder});
  @override
  State<_Once<T>> createState() => _OnceState<T>();
}

class _OnceState<T> extends State<_Once<T>> {
  late final Future<T> _future = widget.load();
  @override
  Widget build(BuildContext context) => FutureBuilder<T>(
    future: _future,
    builder: (context, snap) => snap.hasData
        ? widget.builder(context, snap.data as T)
        : const SizedBox.shrink(),
  );
}

Widget _footnote(BuildContext context, DateTime? asOf, String note) => Text(
  [lmsAsOfText(asOf), if (note.isNotEmpty) note].join(' · '),
  style: Theme.of(context).textTheme.bodySmall,
);

/// Sinh viên, chi tiết học phần: "Lần cuối bạn vào học phần này: N ngày trước".
class StudentLmsActivityLine extends StatelessWidget {
  final ApiService api;
  final int courseId;
  const StudentLmsActivityLine({
    super.key,
    required this.api,
    required this.courseId,
  });

  @override
  Widget build(BuildContext context) => _Once<LmsActivity>(
    load: () => api.getMyLmsActivity(courseId),
    builder: (context, a) {
      if (!a.available) return const SizedBox.shrink();
      return DetailCard(
        key: const Key('lms-activity-student'),
        title: 'Hoạt động trên LMS',
        children: [
          Text(
            a.hasData && a.daysSinceLastAccess != null
                ? 'Lần cuối bạn vào học phần này: ${lmsDaysAgo(a.daysSinceLastAccess!)}'
                : 'Chưa có dữ liệu truy cập',
          ),
          if (a.hasData && a.activeDays14 != null)
            Text('Số ngày có hoạt động trong 14 ngày: ${a.activeDays14}'),
          const SizedBox(height: 4),
          _footnote(context, a.asOf, a.note),
        ],
      );
    },
  );
}

/// Giảng viên, hồ sơ sinh viên: thẻ "Hoạt động trên LMS" + nhóm của sinh viên trong học phần.
class TeacherLmsActivityCard extends StatelessWidget {
  final ApiService api;
  final int courseId, studentId;
  const TeacherLmsActivityCard({
    super.key,
    required this.api,
    required this.courseId,
    required this.studentId,
  });

  @override
  Widget build(BuildContext context) => _Once<LmsActivity>(
    load: () => api.getStudentLmsActivity(courseId, studentId),
    builder: (context, a) {
      if (!a.available) return const SizedBox.shrink();
      final theme = Theme.of(context);
      return DetailCard(
        key: const Key('lms-activity-teacher'),
        title: 'Hoạt động trên LMS',
        children: [
          if (a.groups.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: Wrap(
                spacing: 6,
                runSpacing: 4,
                children: [
                  for (final g in a.groups)
                    Chip(
                      key: Key('lms-group-$g'),
                      label: Text(g),
                      visualDensity: VisualDensity.compact,
                    ),
                ],
              ),
            ),
          if (!a.hasData)
            const Text('Chưa có dữ liệu truy cập')
          else ...[
            DetailLine(
              'Lần vào học phần gần nhất',
              lmsDaysAgo(a.daysSinceLastAccess ?? 0),
            ),
            DetailLine(
              'Số ngày hoạt động trong 14 ngày',
              '${a.activeDays14 ?? 0}',
            ),
            DetailLine('Lượt xem tài liệu', '${a.resourceViews ?? 0}'),
            DetailLine('Lượt xem bài tập', '${a.assignmentViews ?? 0}'),
            if (a.weekly.isNotEmpty) ...[
              const SizedBox(height: 8),
              Text('Hoạt động theo tuần', style: theme.textTheme.titleSmall),
              const SizedBox(height: 4),
              WeeklyBars(weeks: a.weekly, daily: a.daily, asOf: a.asOf),
            ],
          ],
          const SizedBox(height: 4),
          _footnote(context, a.asOf, a.note),
        ],
      );
    },
  );
}

/// Biểu đồ cột theo tuần (số sự kiện); có nhãn đọc màn hình cho cả biểu đồ.
/// 01/12: có [daily] thì mỗi cột chạm được → bảng chi tiết 7 ngày của tuần (ngày nào vào học, bao nhiêu thao tác,
/// mấy giờ). Ngày sau mốc dữ liệu [asOf] ghi rõ "Sau ngày xuất dữ liệu", không ghi là "Không vào học".
class WeeklyBars extends StatelessWidget {
  final List<(DateTime, int)> weeks;
  final List<LmsDay> daily;
  final DateTime? asOf;
  const WeeklyBars({
    super.key,
    required this.weeks,
    this.daily = const [],
    this.asOf,
  });

  static String _dm(DateTime d) =>
      '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}';

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final maxV = weeks.fold<int>(1, (m, w) => w.$2 > m ? w.$2 : m);
    final total = weeks.fold<int>(0, (s, w) => s + w.$2);
    final tappable = daily.isNotEmpty;
    final step = weeks.length > 8 ? 2 : 1;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Semantics(
          label:
              '${weeks.length} tuần, tổng $total hoạt động, tuần nhiều nhất $maxV',
          child: SizedBox(
            key: const Key('lms-weekly-bars'),
            height: 64,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (var i = 0; i < weeks.length; i++)
                  Expanded(
                    child: Semantics(
                      button: tappable,
                      label:
                          'Tuần ${_dm(weeks[i].$1)}: ${weeks[i].$2} hoạt động',
                      excludeSemantics: true,
                      child: InkWell(
                        key: Key('lms-week-$i'),
                        onTap: tappable
                            ? () => showWeekDays(context, weeks[i])
                            : null,
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 1.5),
                          child: Align(
                            alignment: Alignment.bottomCenter,
                            child: FractionallySizedBox(
                              heightFactor: weeks[i].$2 == 0
                                  ? 0.02
                                  : (weeks[i].$2 / maxV).clamp(0.06, 1.0),
                              widthFactor: 1,
                              child: DecoratedBox(
                                decoration: BoxDecoration(
                                  color: scheme.primary,
                                  borderRadius: const BorderRadius.vertical(
                                    top: Radius.circular(3),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 2),
        ExcludeSemantics(
          child: Row(
            children: [
              for (var i = 0; i < weeks.length; i++)
                Expanded(
                  child: i % step == 0
                      ? FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text(
                            _dm(weeks[i].$1),
                            style: Theme.of(context).textTheme.labelSmall,
                          ),
                        )
                      : const SizedBox.shrink(),
                ),
            ],
          ),
        ),
        if (tappable)
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Text(
              'Chạm vào một cột để xem sinh viên vào học ngày nào.',
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ),
      ],
    );
  }

  static const _weekdays = [
    'Thứ Hai',
    'Thứ Ba',
    'Thứ Tư',
    'Thứ Năm',
    'Thứ Sáu',
    'Thứ Bảy',
    'Chủ nhật',
  ];

  /// Bảng chi tiết 7 ngày (thứ Hai → Chủ nhật) của một tuần.
  Future<void> showWeekDays(BuildContext context, (DateTime, int) week) {
    final start = DateTime(week.$1.year, week.$1.month, week.$1.day);
    final byDay = {
      for (final d in daily) DateTime(d.date.year, d.date.month, d.date.day): d,
    };
    final cutoff = asOf == null
        ? null
        : DateTime(asOf!.year, asOf!.month, asOf!.day);
    final days = [for (var i = 0; i < 7; i++) start.add(Duration(days: i))];
    final active = days.where(byDay.containsKey).length;
    final counted = days
        .where((d) => cutoff == null || !d.isAfter(cutoff))
        .length;
    return showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (context) {
        final theme = Theme.of(context);
        return SafeArea(
          child: SingleChildScrollView(
            key: const Key('lms-week-days'),
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  'Tuần ${_dm(start)} – ${_dm(days.last)}',
                  style: theme.textTheme.titleMedium,
                ),
                const SizedBox(height: 4),
                Text(
                  '${week.$2} hoạt động · vào học $active/$counted ngày',
                  style: theme.textTheme.bodyMedium,
                ),
                const SizedBox(height: 8),
                for (var i = 0; i < 7; i++)
                  _dayTile(
                    context,
                    _weekdays[i],
                    days[i],
                    byDay[days[i]],
                    cutoff != null && days[i].isAfter(cutoff),
                  ),
                const SizedBox(height: 8),
                Text(
                  'Theo nhật ký LMS, chỉ tính thao tác của chính sinh viên; giờ Việt Nam.',
                  style: theme.textTheme.bodySmall,
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _dayTile(
    BuildContext context,
    String weekday,
    DateTime date,
    LmsDay? d,
    bool afterExport,
  ) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final String detail;
    if (afterExport) {
      detail = 'Sau ngày xuất dữ liệu';
    } else if (d == null) {
      detail = 'Không vào học';
    } else {
      final time = d.firstAt == null
          ? ''
          : d.firstAt == d.lastAt
          ? ' · lúc ${d.firstAt}'
          : ' · ${d.firstAt}–${d.lastAt}';
      detail = '${d.events} hoạt động$time';
    }
    return ListTile(
      dense: true,
      contentPadding: EdgeInsets.zero,
      leading: Icon(
        d != null ? Icons.check_circle : Icons.remove_circle_outline,
        color: d != null ? scheme.primary : scheme.outline,
        size: 20,
      ),
      title: Text('$weekday ${_dm(date)}'),
      trailing: Text(
        detail,
        style: theme.textTheme.bodyMedium?.copyWith(
          color: d != null ? null : scheme.outline,
          fontWeight: d != null ? FontWeight.w600 : null,
        ),
      ),
    );
  }
}

/// Giảng viên, chi tiết lớp: "N sinh viên không vào học phần từ 14 ngày trở lên".
class ClassLmsActivityLine extends StatelessWidget {
  final ApiService api;
  final int courseId;
  const ClassLmsActivityLine({
    super.key,
    required this.api,
    required this.courseId,
  });

  @override
  Widget build(BuildContext context) => _Once<ClassLmsActivity>(
    load: () => api.getClassLmsActivity(courseId),
    builder: (context, c) {
      if (!c.available || c.students == 0) return const SizedBox.shrink();
      return Padding(
        key: const Key('lms-activity-class'),
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              '${c.inactive} sinh viên không vào học phần từ ${c.inactiveDays} ngày trở lên',
              style: Theme.of(context).textTheme.bodyMedium,
            ),
            if (c.noData > 0)
              Text(
                '${c.noData} sinh viên chưa có dữ liệu truy cập',
                style: Theme.of(context).textTheme.bodySmall,
              ),
            _footnote(context, c.asOf, c.note),
          ],
        ),
      );
    },
  );
}
