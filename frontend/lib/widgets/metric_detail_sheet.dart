import 'package:flutter/material.dart';

import '../core/display_text.dart';
import '../core/theme/app_colors.dart';
import '../models/student_course.dart';

/// What a home figure is: the course rows behind it and how the backend averages them
/// (views derived.student_dashboard / derived.student_course_progress / student_attendance_summary).
enum HomeMetric { progress, attendance }

/// Mean of the rows shown, to one decimal, so the sheet can say whether it matches the tile.
double? metricMean(Iterable<double> values) {
  final list = values.toList();
  if (list.isEmpty) return null;
  return list.reduce((a, b) => a + b) / list.length;
}

Future<void> showHomeMetricSheet(
  BuildContext context, {
  required HomeMetric metric,
  required double? shown,
  required List<StudentCourse> courses,
  required void Function(StudentCourse) onCourse,
}) => showModalBottomSheet<void>(
  context: context,
  isScrollControlled: true,
  useSafeArea: true,
  showDragHandle: true,
  builder: (sheet) => DraggableScrollableSheet(
    expand: false,
    initialChildSize: .8,
    minChildSize: .4,
    maxChildSize: .95,
    builder: (_, controller) => HomeMetricDetail(
      metric: metric,
      shown: shown,
      courses: courses,
      controller: controller,
      onCourse: (c) {
        Navigator.pop(sheet);
        onCourse(c);
      },
    ),
  ),
);

class HomeMetricDetail extends StatelessWidget {
  final HomeMetric metric;
  final double? shown;
  final List<StudentCourse> courses;
  final ScrollController? controller;
  final void Function(StudentCourse) onCourse;
  const HomeMetricDetail({
    super.key,
    required this.metric,
    required this.shown,
    required this.courses,
    required this.onCourse,
    this.controller,
  });

  bool get _progress => metric == HomeMetric.progress;
  double? _value(StudentCourse c) =>
      _progress ? c.progressPercentage : c.attendancePercentage;

  @override
  Widget build(BuildContext context) {
    final rows = courses.where((c) => _value(c) != null).toList()
      ..sort((a, b) => _value(a)!.compareTo(_value(b)!));
    final missing = courses.length - rows.length;
    final mean = metricMean(rows.map((c) => _value(c)!));
    final matches =
        shown == null || mean == null || (mean - shown!).abs() <= 0.1;
    final theme = Theme.of(context);
    return ListView(
      key: const Key('home-metric-sheet'),
      controller: controller,
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
      children: [
        Text(
          _progress
              ? 'Tiến độ (theo hoạt động có chấm điểm)'
              : 'Điểm chuyên cần',
          style: theme.textTheme.titleMedium?.copyWith(
            fontWeight: FontWeight.bold,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          formatPercentageVi(shown),
          style: theme.textTheme.headlineMedium?.copyWith(
            fontWeight: FontWeight.bold,
          ),
        ),
        const SizedBox(height: 8),
        Text(
          _progress
              ? 'Tiến độ của mỗi khóa là số hoạt động có chấm điểm đã hoàn thành chia cho tổng số '
                    'hoạt động có chấm điểm của khóa đó. Con số trên Trang chủ là trung bình cộng của '
                    'các khóa; khóa chưa có hoạt động có chấm điểm không được tính.'
              : 'Điểm chuyên cần của mỗi khóa lấy từ điểm của hoạt động điểm danh trên LMS (điểm đạt '
                    'được chia cho điểm tối đa). Con số trên Trang chủ là trung bình cộng của các khóa '
                    'có điểm danh.',
          style: TextStyle(fontSize: 13.5, color: context.muted, height: 1.35),
        ),
        if (!matches) ...[
          const SizedBox(height: 8),
          Text(
            'Trung bình của các khóa dưới đây là ${formatPercentageVi(mean)}; con số trên Trang chủ '
            'do máy chủ tính trên toàn bộ khóa học bạn đã ghi danh.',
            key: const Key('home-metric-mismatch'),
            style: TextStyle(fontSize: 13, color: Colors.orange.shade800),
          ),
        ],
        const SizedBox(height: 12),
        for (final c in rows)
          Card(
            margin: const EdgeInsets.only(bottom: 8),
            child: InkWell(
              borderRadius: BorderRadius.circular(12),
              onTap: () => onCourse(c),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(12, 10, 4, 10),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            c.courseName,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontWeight: FontWeight.w600),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            _progress
                                ? 'Đã hoàn thành ${c.completedTasks ?? 0}/${c.totalTasks ?? 0} hoạt động · ${formatPercentageVi(_value(c))}'
                                : formatPercentageVi(_value(c)),
                            style: TextStyle(
                              fontSize: 13,
                              color: context.muted,
                            ),
                          ),
                          const SizedBox(height: 6),
                          LinearProgressIndicator(
                            value: (_value(c)! / 100).clamp(0.0, 1.0),
                            minHeight: 6,
                            borderRadius: BorderRadius.circular(3),
                          ),
                        ],
                      ),
                    ),
                    Icon(Icons.chevron_right, color: context.muted),
                  ],
                ),
              ),
            ),
          ),
        if (missing > 0)
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Text(
              _progress
                  ? '$missing khóa chưa có hoạt động có chấm điểm, không được tính.'
                  : '$missing khóa không có dữ liệu điểm danh trên LMS, không được tính.',
              key: const Key('home-metric-missing'),
              style: TextStyle(fontSize: 13, color: context.muted),
            ),
          ),
      ],
    );
  }
}
