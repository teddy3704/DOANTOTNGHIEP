import 'package:flutter/material.dart';

import '../../core/display_text.dart';
import '../../core/theme/app_colors.dart';
import '../../models/class_insights.dart';
import '../../models/teacher_course.dart';
import '../../models/teacher_monitoring.dart';
import '../../services/api_service.dart';

/// Aggregate numbers behind one bar of "So sánh tiến độ các khóa học": counts only, no names.
class CourseProgressFacts {
  final int trackedActivities, withData, allDone, atLeastHalf, belowHalf;
  const CourseProgressFacts({
    required this.trackedActivities,
    required this.withData,
    required this.allDone,
    required this.atLeastHalf,
    required this.belowHalf,
  });

  /// Same basis as the bar (derived.teacher_course_overview): each student's graded-activity
  /// progress; students without a figure are not counted.
  factory CourseProgressFacts.of(ClassInsights c) {
    final rows = c.students.where((s) => s.progress != null).toList();
    final all = rows.where((s) => s.progress! >= 100).length;
    final half = rows
        .where((s) => s.progress! >= 50 && s.progress! < 100)
        .length;
    return CourseProgressFacts(
      trackedActivities:
          c.trackedActivities ??
          rows.fold<int>(
            0,
            (m, s) => s.totalActivities > m ? s.totalActivities : m,
          ),
      withData: rows.length,
      allDone: all,
      atLeastHalf: half,
      belowHalf: rows.length - all - half,
    );
  }

  /// One sentence built only from the numbers above.
  String why(String average, {String? rank}) =>
      'Khóa có $trackedActivities hoạt động có chấm điểm; $allDone/$withData sinh viên đã hoàn thành '
      'tất cả, $atLeastHalf sinh viên hoàn thành từ 50% trở lên và $belowHalf sinh viên dưới 50%, '
      'nên tiến độ trung bình là $average${rank == null ? '' : ' ($rank)'}.';
}

/// "cao nhất trong 17 khóa" / "thứ 3 trong 17 khóa", by average progress on the chart.
String courseRank(TeacherCourse course, List<TeacherCourse> chart) {
  final sorted = [
    ...chart,
  ]..sort((a, b) => (b.averageProgress ?? 0).compareTo(a.averageProgress ?? 0));
  final top = sorted.first.averageProgress ?? 0;
  final n = chart.length;
  if ((course.averageProgress ?? 0) >= top) {
    return 'cao nhất trong $n khóa trên biểu đồ';
  }
  final position = sorted.indexWhere((c) => c.courseId == course.courseId) + 1;
  return 'thứ $position trong $n khóa trên biểu đồ';
}

Future<void> showCourseProgressSheet(
  BuildContext context, {
  required ApiService api,
  required TeacherCourse course,
  required List<TeacherCourse> chart,
  required VoidCallback onOpenAnalytics,
}) => showModalBottomSheet<void>(
  context: context,
  isScrollControlled: true,
  useSafeArea: true,
  showDragHandle: true,
  builder: (sheet) => DraggableScrollableSheet(
    expand: false,
    initialChildSize: .85,
    minChildSize: .4,
    maxChildSize: .95,
    builder: (_, controller) => CourseProgressDetail(
      api: api,
      course: course,
      chart: chart,
      controller: controller,
      onOpenAnalytics: () {
        Navigator.pop(sheet);
        onOpenAnalytics();
      },
    ),
  ),
);

class CourseProgressDetail extends StatefulWidget {
  final ApiService api;
  final TeacherCourse course;
  final List<TeacherCourse> chart;
  final ScrollController? controller;
  final VoidCallback onOpenAnalytics;
  const CourseProgressDetail({
    super.key,
    required this.api,
    required this.course,
    required this.chart,
    required this.onOpenAnalytics,
    this.controller,
  });

  @override
  State<CourseProgressDetail> createState() => _CourseProgressDetailState();
}

class _CourseProgressDetailState extends State<CourseProgressDetail> {
  late final Future<ClassInsights> _insights = widget.api.getClassInsights(
    courseId: widget.course.courseId,
  );
  late final Future<List<MonitoredActivity>> _activities = () async {
    final out = <MonitoredActivity>[];
    for (final type in ['assignment', 'quiz']) {
      try {
        out.addAll(
          await widget.api.getTeacherActivities(widget.course.courseId, type),
        );
      } catch (_) {
        /* The list is extra detail; the sheet still shows the totals. */
      }
    }
    return out;
  }();

  @override
  Widget build(BuildContext context) {
    final c = widget.course;
    final theme = Theme.of(context);
    final average = formatPercentageVi(c.averageProgress);
    final rank = courseRank(c, widget.chart);
    final muted = TextStyle(fontSize: 13.5, color: context.muted, height: 1.35);
    return ListView(
      key: const Key('course-progress-sheet'),
      controller: widget.controller,
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
      children: [
        Text(
          c.courseName,
          style: theme.textTheme.titleMedium?.copyWith(
            fontWeight: FontWeight.bold,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          '${c.studentCount ?? 0} sinh viên · tiến độ trung bình $average',
          style: theme.textTheme.bodyMedium,
        ),
        const SizedBox(height: 2),
        Text(
          'Xếp hạng: $rank',
          key: const Key('course-progress-rank'),
          style: theme.textTheme.bodyMedium?.copyWith(
            fontWeight: FontWeight.w600,
          ),
        ),
        const SizedBox(height: 10),
        Text(
          'Tiến độ của mỗi sinh viên là số hoạt động có chấm điểm đã hoàn thành chia cho tổng số '
          'hoạt động có chấm điểm của khóa. Tiến độ trung bình của khóa là trung bình cộng tiến độ '
          'của các sinh viên có số liệu.',
          style: muted,
        ),
        const SizedBox(height: 16),
        FutureBuilder<ClassInsights>(
          future: _insights,
          builder: (context, snap) {
            if (snap.connectionState != ConnectionState.done) {
              return const Padding(
                padding: EdgeInsets.all(16),
                child: Center(child: CircularProgressIndicator()),
              );
            }
            if (snap.hasError || snap.data == null) {
              return Text(
                'Không tải được số liệu chi tiết của khóa. Vui lòng thử lại.',
                style: TextStyle(color: Colors.red.shade700),
              );
            }
            final f = CourseProgressFacts.of(snap.data!);
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  f.why(
                    average,
                    rank: rank.startsWith('cao nhất') ? rank : null,
                  ),
                  key: const Key('course-progress-why'),
                  style: theme.textTheme.bodyMedium?.copyWith(height: 1.35),
                ),
                const SizedBox(height: 12),
                _row('Hoạt động có chấm điểm', '${f.trackedActivities}'),
                _row('Hoàn thành tất cả', '${f.allDone} sinh viên'),
                _row('Từ 50% trở lên', '${f.atLeastHalf} sinh viên'),
                _row('Dưới 50%', '${f.belowHalf} sinh viên'),
              ],
            );
          },
        ),
        const SizedBox(height: 16),
        Text(
          'Nộp bài theo từng bài tập và bài kiểm tra',
          style: theme.textTheme.titleSmall?.copyWith(
            fontWeight: FontWeight.bold,
          ),
        ),
        const SizedBox(height: 6),
        FutureBuilder<List<MonitoredActivity>>(
          future: _activities,
          builder: (context, snap) {
            if (snap.connectionState != ConnectionState.done) {
              return const Padding(
                padding: EdgeInsets.all(12),
                child: Center(child: CircularProgressIndicator()),
              );
            }
            final list = snap.data ?? const <MonitoredActivity>[];
            if (list.isEmpty) {
              return Text(
                'Khóa không có bài tập hay bài kiểm tra.',
                style: muted,
              );
            }
            return Column(
              children: [
                for (final a in list)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 4),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: Text(
                            a.title,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Text(
                          '${a.done ?? 0}/${a.total ?? 0} sinh viên',
                          style: const TextStyle(fontWeight: FontWeight.w600),
                        ),
                      ],
                    ),
                  ),
              ],
            );
          },
        ),
        const SizedBox(height: 16),
        FilledButton.icon(
          key: const Key('course-progress-open'),
          onPressed: widget.onOpenAnalytics,
          icon: const Icon(Icons.insights_outlined),
          label: const Text('Mở phân tích khóa học'),
        ),
      ],
    );
  }

  Widget _row(String label, String value) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 3),
    child: Row(
      children: [
        Expanded(child: Text(label)),
        Text(value, style: const TextStyle(fontWeight: FontWeight.w600)),
      ],
    ),
  );
}
