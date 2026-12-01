import 'package:flutter/material.dart';

import '../../core/app_settings.dart';
import '../../core/display_text.dart';
import '../../models/class_insights.dart';
import '../../models/teacher_course.dart';
import '../../services/api_service.dart';
import '../../widgets/async_tab.dart';
import '../../widgets/learning_widgets.dart';
import '../../widgets/screen_intro.dart';
import '../teacher/quiz_insights_section.dart';
import '../teacher/teacher_analytics_screen.dart';
import '../teacher/teacher_analytics_widgets.dart';
import '../teacher/teacher_monitoring_screens.dart';
import '../teacher/teacher_notes_screen.dart';
import 'notification_bell.dart';
import 'teacher_gon.dart' show TeacherAccountButton;

/// 17/11 (owner): phân tích lớp của giảng viên trở lại bản gọn, trình bày như bên sinh viên: một câu hỏi, vài thẻ số,
/// chạm thẻ để xem danh sách sinh viên; trang phân tích đầy đủ cũ vẫn mở được ở cuối tab.
class AnalyticsTab extends StatefulWidget {
  final ApiService api;
  final UnreadCounter unread;

  /// 21/11: lớp đang chọn chung với "Lớp tôi dạy" / "Cần hỗ trợ" (chỉ trong phiên của giảng viên này).
  final ValueNotifier<int?>? scope;
  const AnalyticsTab({
    super.key,
    required this.api,
    required this.unread,
    this.scope,
  });

  @override
  State<AnalyticsTab> createState() => _AnalyticsTabState();
}

class _AnalyticsTabState extends State<AnalyticsTab> {
  late Future<List<TeacherCourse>> _courses = _loadCourses();
  int? _course;
  int _version = 0;

  Future<List<TeacherCourse>> _loadCourses() async {
    final all = await widget.api.getTeacherCourses();
    return [...all]..sort(
      (a, b) => (b.currentTerm == true ? 1 : 0).compareTo(
        a.currentTerm == true ? 1 : 0,
      ),
    );
  }

  @override
  void initState() {
    super.initState();
    _course = widget.scope?.value;
    AppSettings.presentationMode.addListener(_bump);
    widget.scope?.addListener(_scopeChanged);
  }

  @override
  void dispose() {
    AppSettings.presentationMode.removeListener(_bump);
    widget.scope?.removeListener(_scopeChanged);
    super.dispose();
  }

  void _scopeChanged() {
    final v = widget.scope?.value;
    if (mounted && v != null && v != _course) setState(() => _course = v);
  }

  void _bump() {
    if (mounted) setState(() => _version++);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      leading: const TeacherAccountButton(),
      title: const Text('Phân tích lớp'),
      actions: [NotificationBell(counter: widget.unread)],
    ),
    body: FutureBuilder<List<TeacherCourse>>(
      future: _courses,
      builder: (context, snap) {
        if (snap.connectionState != ConnectionState.done) {
          return const Center(child: CircularProgressIndicator());
        }
        if (snap.hasError) {
          return CourseTabList(
            children: [
              CourseLoadError(
                onRetry: () => setState(() {
                  _courses = _loadCourses();
                }),
              ),
            ],
          );
        }
        final courses = snap.data!;
        if (courses.isEmpty) {
          return const CourseTabList(
            children: [EmptyState('Chưa có học phần được phân công')],
          );
        }
        final course = courses.firstWhere(
          (c) => c.courseId == _course,
          orElse: () => courses.first,
        );
        return CourseTabList(
          children: [
            Intros.analytics,
            DropdownButtonFormField<int>(
              key: ValueKey('teacher-analytics-course-${course.courseId}'),
              initialValue: course.courseId,
              isExpanded: true,
              decoration: const InputDecoration(
                labelText: 'Học phần',
                border: OutlineInputBorder(),
              ),
              items: [
                for (final c in courses)
                  DropdownMenuItem(
                    value: c.courseId,
                    child: Text(
                      DemoDisplayNames.course(c.courseName),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
              ],
              onChanged: (v) {
                setState(() => _course = v);
                if (v != null) widget.scope?.value = v;
              },
            ),
            const SizedBox(height: 12),
            ClassAnalyticsBody(
              key: ValueKey('${course.courseId}-$_version'),
              api: widget.api,
              courseId: course.courseId,
              courseName: DemoDisplayNames.course(course.courseName),
            ),
          ],
        );
      },
    ),
  );
}

/// Các thẻ phân tích của một học phần (tải `class-insights` một lần).
class ClassAnalyticsBody extends StatefulWidget {
  final ApiService api;
  final int courseId;
  final String courseName;
  const ClassAnalyticsBody({
    super.key,
    required this.api,
    required this.courseId,
    required this.courseName,
  });

  @override
  State<ClassAnalyticsBody> createState() => _ClassAnalyticsBodyState();
}

class _ClassAnalyticsBodyState extends State<ClassAnalyticsBody> {
  late Future<ClassInsights> _future = _load();

  Future<ClassInsights> _load() =>
      widget.api.getClassInsights(courseId: widget.courseId);

  void _openStudents(String title, List<InsightStudent> students) =>
      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => Scaffold(
            appBar: AppBar(title: Text(title)),
            body: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                StudentDrilldownList(
                  students: students,
                  onDetail: (s) => Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => StudentMonitoringDetailScreen(
                        api: widget.api,
                        courseId: widget.courseId,
                        userId: s.id,
                        name: s.name,
                      ),
                    ),
                  ),
                  onNote: (s) => Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => TeacherNotesScreen(
                        api: widget.api,
                        studentId: s.id,
                        studentName: s.name,
                        courseId: widget.courseId,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      );

  void _openFull() => Navigator.push(
    context,
    MaterialPageRoute(
      builder: (_) => Scaffold(
        appBar: AppBar(title: Text(widget.courseName)),
        body: TeacherAnalyticsTab(
          courseId: widget.courseId,
          courseName: widget.courseName,
          api: widget.api,
        ),
      ),
    ),
  );

  @override
  Widget build(BuildContext context) => FutureBuilder<ClassInsights>(
    future: _future,
    builder: (context, snap) {
      if (snap.connectionState != ConnectionState.done) {
        return const Padding(
          padding: EdgeInsets.symmetric(vertical: 32),
          child: Center(child: CircularProgressIndicator()),
        );
      }
      if (snap.hasError) {
        return CourseLoadError(
          onRetry: () => setState(() {
            _future = _load();
          }),
        );
      }
      final d = snap.data!;
      if (d.studentCount == 0) {
        return const EmptyState('Học phần chưa có sinh viên ghi danh');
      }
      final overdue = [
        for (final s in d.students)
          if (s.overdue > 0) s,
      ]..sort((a, b) => b.overdue.compareTo(a.overdue));
      final low = [...d.lowActivities]
        ..sort((a, b) => (a.rate ?? 101).compareTo(b.rate ?? 101));
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _LevelCard(
            data: d,
            onOpen: (g) => _openStudents(
              '${_levelName(g)} · ${g.count(d.groups)} sinh viên',
              [
                for (final s in d.students)
                  if (s.group == g) s,
              ],
            ),
          ),
          const SizedBox(height: 12),
          _FactCard(
            key: const Key('analytics-progress'),
            icon: Icons.trending_up,
            title: 'Tiến độ và điểm',
            lines: [
              // 28/11 (P3.4): lớp chưa có số liệu tiến độ nói rõ vì sao, không hiện 0%.
              d.averageProgress == null
                  ? 'Tiến độ trung bình: chưa có — lớp chưa có hoạt động có chấm điểm hoặc chưa sinh viên nào có số liệu'
                  : 'Tiến độ trung bình: ${formatPercentageVi(d.averageProgress)}'
                        ' hoạt động đã hoàn thành',
              d.averageGrade == null
                  ? 'Điểm trung bình: chưa có bài nào được chấm'
                  : 'Điểm trung bình: ${formatPercentageVi(d.averageGrade)}'
                        ' (${vietnameseDecimal(d.averageGrade! / 10)} / 10)'
                        '${d.gradedStudentCount != null ? ', ${d.gradedStudentCount} sinh viên có điểm' : ''}',
              if (d.averageAttendance != null)
                'Chuyên cần trung bình: ${formatPercentageVi(d.averageAttendance)}',
            ],
          ),
          const SizedBox(height: 12),
          _FactCard(
            key: const Key('analytics-tasks'),
            icon: Icons.assignment_outlined,
            title: 'Bài tập và bài kiểm tra',
            lines: [
              'Đã nộp ${d.tasks.completed} / ${d.tasks.total} lượt'
                  ' (${percentOf(d.tasks.completed, d.tasks.total)})',
              'Chưa đến hạn: ${d.tasks.pending} lượt',
              'Quá hạn chưa nộp: ${d.tasks.overdue} lượt, ${overdue.length} sinh viên',
              if (d.tasks.dueUnclear > 0)
                'Hạn trên LMS trước ngày mở lớp: ${d.tasks.dueUnclear} lượt (không tính quá hạn; nên cập nhật hạn trên LMS)',
            ],
            action: overdue.isEmpty ? null : 'Xem sinh viên có bài quá hạn',
            onTap: overdue.isEmpty
                ? null
                : () => _openStudents(
                    'Có bài quá hạn · ${overdue.length} sinh viên',
                    overdue,
                  ),
          ),
          if (low.isNotEmpty) ...[
            const SizedBox(height: 12),
            _FactCard(
              key: const Key('analytics-low'),
              icon: Icons.low_priority,
              title: 'Hoạt động ít sinh viên hoàn thành',
              lines: [
                for (final a in low.take(3))
                  '${DemoDisplayNames.activity(a.title)}: ${a.doneCount} / ${a.studentCount} sinh viên'
                      '${a.duePassed ? ' (đã qua hạn)' : ''}',
              ],
            ),
          ],
          if (d.weeklyChange != null) ...[
            const SizedBox(height: 12),
            _FactCard(
              key: const Key('analytics-week'),
              icon: Icons.compare_arrows,
              title: 'So với tuần trước',
              lines: [
                '${d.weeklyChange!.worsened.length} sinh viên xuống mức kém hơn,'
                    ' ${d.weeklyChange!.improved.length} sinh viên lên mức tốt hơn',
                // 01/12: máy chủ đếm SINH VIÊN có bài quá hạn (overdue_students), không phải số lượt.
                'Sinh viên có bài quá hạn: ${d.weeklyChange!.overdueBefore} → ${d.weeklyChange!.overdueNow}',
              ],
            ),
          ],
          const SizedBox(height: 20),
          Text(
            'Bài kiểm tra',
            style: Theme.of(
              context,
            ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 8),
          QuizInsightsSection(
            api: widget.api,
            courseId: widget.courseId,
            students: d.students,
          ),
          const SizedBox(height: 16),
          OutlinedButton.icon(
            key: const Key('analytics-open-full'),
            onPressed: _openFull,
            icon: const Icon(Icons.insights),
            label: const Text('Xem biểu đồ chi tiết của học phần'),
          ),
          const SizedBox(height: 24),
        ],
      );
    },
  );
}

String _levelName(WatchGroup g) => switch (g) {
  WatchGroup.needsSupport => 'Mức Đỏ',
  WatchGroup.watch => 'Mức Vàng',
  WatchGroup.onTrack => 'Mức Xanh',
  WatchGroup.unknown => 'Chưa đủ dữ liệu',
};

/// Thẻ đầu: lớp chia theo mức cảnh báo, một thanh màu và bốn dòng chạm được.
class _LevelCard extends StatelessWidget {
  final ClassInsights data;
  final void Function(WatchGroup) onOpen;
  const _LevelCard({required this.data, required this.onOpen});

  static const _order = [
    WatchGroup.needsSupport,
    WatchGroup.watch,
    WatchGroup.onTrack,
    WatchGroup.unknown,
  ];

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final g = data.groups;
    final total = g.total;
    return Card(
      key: const Key('analytics-levels'),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              '${data.studentCount} sinh viên · ${data.watchCount} cần chú ý',
              style: theme.textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 10),
            if (total > 0)
              ClipRRect(
                borderRadius: BorderRadius.circular(6),
                child: SizedBox(
                  height: 14,
                  child: Row(
                    children: [
                      for (final w in _order)
                        if (w.count(g) > 0)
                          Expanded(
                            flex: w.count(g),
                            child: ColoredBox(color: watchGroupColor(w)),
                          ),
                    ],
                  ),
                ),
              ),
            const SizedBox(height: 6),
            for (final w in _order)
              ListTile(
                key: Key('analytics-level-${w.key}'),
                dense: true,
                contentPadding: EdgeInsets.zero,
                enabled: w.count(g) > 0,
                leading: Icon(
                  Icons.circle,
                  size: 14,
                  color: watchGroupColor(w),
                ),
                title: Text(
                  '${_levelName(w)}: ${w.count(g)} sinh viên (${percentOf(w.count(g), total)})',
                ),
                subtitle: Text(watchGroupMeaning(w)),
                trailing: w.count(g) > 0
                    ? const Icon(Icons.chevron_right)
                    : null,
                onTap: w.count(g) > 0 ? () => onOpen(w) : null,
              ),
          ],
        ),
      ),
    );
  }
}

/// Thẻ số liệu: tiêu đề, vài dòng có đơn vị, tùy chọn một hành động.
class _FactCard extends StatelessWidget {
  final IconData icon;
  final String title;
  final List<String> lines;
  final String? action;
  final VoidCallback? onTap;
  const _FactCard({
    super.key,
    required this.icon,
    required this.title,
    required this.lines,
    this.action,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(icon, color: theme.colorScheme.primary),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      title,
                      style: theme.textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                  if (onTap != null) const Icon(Icons.chevron_right),
                ],
              ),
              const SizedBox(height: 8),
              for (final l in lines)
                Padding(
                  padding: const EdgeInsets.only(bottom: 4),
                  child: Text(l),
                ),
              if (action != null)
                Text(
                  action!,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: theme.colorScheme.primary,
                    fontWeight: FontWeight.w600,
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
