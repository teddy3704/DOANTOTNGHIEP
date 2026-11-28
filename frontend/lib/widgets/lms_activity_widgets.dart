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
              WeeklyBars(weeks: a.weekly),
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
class WeeklyBars extends StatelessWidget {
  final List<(DateTime, int)> weeks;
  const WeeklyBars({super.key, required this.weeks});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final maxV = weeks.fold<int>(1, (m, w) => w.$2 > m ? w.$2 : m);
    final total = weeks.fold<int>(0, (s, w) => s + w.$2);
    return Semantics(
      label:
          '${weeks.length} tuần, tổng $total hoạt động, tuần nhiều nhất $maxV',
      excludeSemantics: true,
      child: SizedBox(
        key: const Key('lms-weekly-bars'),
        height: 64,
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            for (final w in weeks)
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 1.5),
                  child: FractionallySizedBox(
                    heightFactor: w.$2 == 0
                        ? 0.02
                        : (w.$2 / maxV).clamp(0.06, 1.0),
                    alignment: Alignment.bottomCenter,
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
          ],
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
