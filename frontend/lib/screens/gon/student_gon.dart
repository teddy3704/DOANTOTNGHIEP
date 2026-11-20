import 'package:flutter/material.dart';

import '../../core/app_features.dart';
import '../../core/app_settings.dart';
import '../../core/data_profile.dart';
import '../../core/display_text.dart';
import '../../models/learning_health.dart';
import '../../models/portal.dart';
import '../../models/student_course_detail.dart';
import '../../services/api_exception.dart';
import '../../services/api_service.dart';
import '../../services/reminder_service.dart';
import '../../widgets/learning_health_widgets.dart';
import '../../widgets/async_tab.dart';
import '../../widgets/learning_widgets.dart';
import '../../widgets/logout_button.dart';
import '../../widgets/moodle_button.dart';
import '../../widgets/offline_banner.dart';
import '../../widgets/screen_intro.dart';
import '../../widgets/why_level.dart';
import '../onboarding_screen.dart';
import '../student/achievements_screen.dart';
import '../student/calendar_screen.dart';
import '../student/flashcard_review_screen.dart';
import '../student/focus_timer_screen.dart';
import '../student/grade_forecast_screen.dart';
import '../student/portal/conduct_tab.dart';
import '../student/portal/gpa_simulation_tab.dart';
import '../student/portal/transcript_tab.dart';
import '../student/reminder_settings_screen.dart';
import '../student/student_analytics_screen.dart';
import '../student/student_courses_screen.dart';
import '../student/student_goals_screen.dart';
import '../student/student_task_center_screen.dart';
import '../student/study_plan_screen.dart';
import 'notification_bell.dart';
import 'student_courses_gon.dart';
import 'term_section.dart';

/// TINH-GON A1 + 21/11: bản gọn của sinh viên, 5 tab: Tổng quan (nguy cơ gì, làm gì), Học phần (theo học kỳ),
/// Việc cần làm, Điểm cần đạt, GPA dự kiến. Cá nhân (tài khoản, tiện ích phụ) ở nút trên thanh tiêu đề.
class StudentGonShell extends StatefulWidget {
  final ApiService api;
  final ReminderService reminders;
  const StudentGonShell({
    super.key,
    required this.api,
    required this.reminders,
  });

  static const tabs = [
    'Tổng quan',
    'Học phần',
    'Việc cần làm',
    'Điểm cần đạt',
    'GPA dự kiến',
  ];

  @override
  State<StudentGonShell> createState() => _StudentGonShellState();
}

class _StudentGonShellState extends State<StudentGonShell> {
  int _index = 0;
  final _visited = <int>{0};
  late final UnreadCounter _unread = UnreadCounter(widget.api)..refresh();

  /// Khóa được chọn sẵn khi chuyển sang "Điểm cần đạt" từ một cảnh báo.
  final ValueNotifier<int?> _forecastCourse = ValueNotifier(null);

  void _select(int i) => setState(() {
    _index = i;
    _visited.add(i);
  });

  @override
  void dispose() {
    _unread.dispose();
    _forecastCourse.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: false,
    onPopInvokedWithResult: (didPop, _) {
      if (!didPop && _index != 0) _select(0);
    },
    child: Scaffold(
      body: Column(
        children: [
          OfflineBanner(api: widget.api),
          Expanded(
            child: ValueListenableBuilder<DateTime?>(
              valueListenable: widget.api.offlineSince,
              builder: (context, offline, child) => MediaQuery.removePadding(
                context: context,
                removeTop: offline != null,
                child: child!,
              ),
              child: StudentAccountScope(
                openPersonal: () => Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => PersonalTab(
                      api: widget.api,
                      unread: _unread,
                      reminders: widget.reminders,
                    ),
                  ),
                ),
                child: IndexedStack(
                  index: _index,
                  children: [
                    StudentOverviewTab(
                      api: widget.api,
                      unread: _unread,
                      onGpa: () => _select(4),
                      onForecast: (courseId) {
                        _forecastCourse.value = courseId;
                        _select(3);
                      },
                    ),
                    if (_visited.contains(1))
                      CoursesGonTab(api: widget.api, unread: _unread)
                    else
                      const SizedBox.shrink(),
                    if (_visited.contains(2))
                      TasksGonTab(api: widget.api, unread: _unread)
                    else
                      const SizedBox.shrink(),
                    if (_visited.contains(3))
                      GradeTargetTab(
                        api: widget.api,
                        unread: _unread,
                        selected: _forecastCourse,
                      )
                    else
                      const SizedBox.shrink(),
                    if (_visited.contains(4))
                      GpaTab(
                        api: widget.api,
                        unread: _unread,
                        onForecast: (courseId) {
                          _forecastCourse.value = courseId;
                          _select(3);
                        },
                      )
                    else
                      const SizedBox.shrink(),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
      bottomNavigationBar: NavigationBar(
        key: const Key('gon-student-nav'),
        selectedIndex: _index,
        onDestinationSelected: _select,
        height:
            64 +
            16 *
                (MediaQuery.textScalerOf(context).scale(1) - 1).clamp(0.0, 1.0),
        labelBehavior: NavigationDestinationLabelBehavior.onlyShowSelected,
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.monitor_heart_outlined),
            selectedIcon: Icon(Icons.monitor_heart),
            label: 'Tổng quan',
          ),
          NavigationDestination(
            key: Key('nav-courses'),
            icon: Icon(Icons.menu_book_outlined),
            selectedIcon: Icon(Icons.menu_book),
            label: 'Học phần',
          ),
          NavigationDestination(
            key: Key('nav-tasks'),
            icon: Icon(Icons.checklist_outlined),
            selectedIcon: Icon(Icons.checklist),
            label: 'Việc cần làm',
          ),
          NavigationDestination(
            icon: Icon(Icons.calculate_outlined),
            selectedIcon: Icon(Icons.calculate),
            label: 'Điểm cần đạt',
          ),
          NavigationDestination(
            icon: Icon(Icons.school_outlined),
            selectedIcon: Icon(Icons.school),
            label: 'GPA dự kiến',
          ),
        ],
      ),
    ),
  );
}

// ------------------------------------------------------------------ Tổng quan

Future<AsyncSnapshot<T>> _capture<T>(Future<T> request) async {
  try {
    return AsyncSnapshot.withData(ConnectionState.done, await request);
  } catch (error, stack) {
    debugPrint('Tổng quan: $error');
    return AsyncSnapshot.withError(ConnectionState.done, error, stack);
  }
}

/// Nguyên nhân cụ thể của một khóa, ví dụ "3 bài quá hạn · 20 ngày chưa nộp bài".
String healthCause(CourseHealth h) {
  final m = h.metrics;
  final real = DataProfile.isReal;
  final parts = <String>[
    if (m.overdue > 0) '${m.overdue} bài quá hạn',
    if (h.reasons.any((r) => r.code == 'INACTIVE'))
      m.daysSinceLast == null
          ? (real ? 'chưa từng nộp bài' : 'chưa từng vào lớp trên LMS')
          : real
          ? '${m.daysSinceLast} ngày chưa nộp bài'
          : '${m.daysSinceLast} ngày không vào lớp trên LMS',
    if (h.reasons.any((r) => r.code == 'LOW_PROGRESS') && m.progress != null)
      'tiến độ ${formatPercentageVi(m.progress)}',
  ];
  if (parts.isEmpty && h.reasons.isNotEmpty) return h.reasons.first.label;
  return parts.isEmpty ? 'Không có dấu hiệu cần chú ý' : parts.join(' · ');
}

class StudentOverviewTab extends StatefulWidget {
  final ApiService api;
  final UnreadCounter unread;
  final VoidCallback onGpa;
  final void Function(int courseId) onForecast;
  const StudentOverviewTab({
    super.key,
    required this.api,
    required this.unread,
    required this.onGpa,
    required this.onForecast,
  });

  @override
  State<StudentOverviewTab> createState() => _StudentOverviewTabState();
}

class _StudentOverviewTabState extends State<StudentOverviewTab> {
  late Future<AsyncSnapshot<LearningHealthOverview>> _health = _capture(
    widget.api.getLearningHealth(),
  );
  late Future<AsyncSnapshot<List<StudentTask>>> _tasks = _capture(
    widget.api.getAllStudentTasks(),
  );

  Future<void> _refresh() async {
    setState(() {
      _health = _capture(widget.api.getLearningHealth());
      _tasks = _capture(widget.api.getAllStudentTasks());
    });
    widget.unread.refresh();
    await Future.wait([_health, _tasks]);
  }

  void _open(CourseHealth h, List<StudentTask> tasks) => Navigator.push(
    context,
    MaterialPageRoute(
      builder: (_) => CourseStatusScreen(
        health: h,
        tasks: tasks.where((t) => t.courseId == h.courseId).toList(),
        onForecast: () {
          Navigator.pop(context);
          widget.onForecast(h.courseId);
        },
      ),
    ),
  );

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      leading: StudentAccountScope.button(context),
      title: const Text('Tổng quan'),
      actions: [NotificationBell(counter: widget.unread)],
    ),
    body: RefreshIndicator(
      onRefresh: _refresh,
      child: FutureBuilder<List<Object>>(
        future: Future.wait<Object>([_health, _tasks]),
        builder: (context, snap) {
          if (snap.connectionState != ConnectionState.done) {
            return const Center(child: CircularProgressIndicator());
          }
          final health = snap.data![0] as AsyncSnapshot<LearningHealthOverview>;
          final tasksSnap = snap.data![1] as AsyncSnapshot<List<StudentTask>>;
          final tasks = tasksSnap.data ?? const <StudentTask>[];
          return CourseTabList(
            children: [
              Intros.overview,
              if (health.hasError)
                CourseLoadError(onRetry: _refresh)
              else
                _warning(health.data!, tasks),
              SectionHeader(
                'Việc ưu tiên'
                '${tasks.any((t) => t.isDone) ? ' · đã xong ${tasks.where((t) => t.isDone).length}' : ''}',
              ),
              if (tasksSnap.hasError)
                CourseLoadError(onRetry: _refresh)
              else
                ..._priority(tasks),
              const SizedBox(height: 4),
              GpaHomeCard(api: widget.api, onOpen: widget.onGpa),
            ],
          );
        },
      ),
    ),
  );

  Widget _warning(LearningHealthOverview data, List<StudentTask> tasks) {
    if (data.courses.isEmpty) {
      return const EmptyState(
        'Chưa có học phần nào trên LMS trong học kỳ này',
        subtitle:
            'Cảnh báo sẽ xuất hiện khi học phần có bài được giao trên LMS.',
      );
    }
    final warned = data.courses
        .where(
          (c) => c.level == HealthLevel.red || c.level == HealthLevel.yellow,
        )
        .toList();
    final theme = Theme.of(context);
    if (warned.isEmpty) {
      return HealthSummaryTile(
        key: const Key('overview-all-green'),
        level: HealthLevel.green,
        title: 'Tất cả học phần đang ở mức Xanh',
        summary: 'Hãy giữ nhịp nộp bài đúng hạn. ${data.summary}.',
      );
    }
    final top = warned.first;
    final (bg, fg) = healthColors(context, top.level);
    final next = top.improvements.isEmpty ? null : top.improvements.first;
    return Card(
      key: const Key('overview-top-warning'),
      color: bg,
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => _open(top, tasks),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      'Cảnh báo cao nhất · mức ${top.level!.label}',
                      style: theme.textTheme.labelLarge?.copyWith(color: fg),
                    ),
                  ),
                  Icon(
                    Icons.chevron_right,
                    color: fg,
                    semanticLabel: 'Xem vì sao',
                  ),
                ],
              ),
              const SizedBox(height: 4),
              Text(
                '${DemoDisplayNames.course(top.courseName)}: ${healthCause(top)}',
                key: const Key('overview-top-cause'),
                style: theme.textTheme.titleMedium?.copyWith(color: fg),
              ),
              if (next != null) ...[
                const SizedBox(height: 6),
                Text(
                  improvementFact(next),
                  key: const Key('overview-next-step'),
                  style: theme.textTheme.bodyMedium?.copyWith(color: fg),
                ),
              ],
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 4,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  _primaryAction(top, tasks),
                  if (warned.length > 1)
                    TextButton(
                      key: const Key('overview-other-warnings'),
                      onPressed: () => _others(warned.skip(1).toList(), tasks),
                      child: Text(
                        'Còn ${warned.length - 1} học phần khác cần chú ý',
                        style: TextStyle(color: fg),
                      ),
                    ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// GỌN 4.4: đúng một nút hành động chính cho cảnh báo — mở bài quá hạn sớm nhất trên LMS, nếu không thì xem điểm cần đạt.
  Widget _primaryAction(CourseHealth top, List<StudentTask> tasks) {
    final now = DateTime.now();
    final overdue = StudentTask.sorted(
      tasks
          .where(
            (t) =>
                t.courseId == top.courseId &&
                t.isOverdue(now) &&
                !t.isDone &&
                moodleActivityUri(t.moodlePath, t.courseModuleId) != null,
          )
          .toList(),
      now,
    );
    if (overdue.isNotEmpty) {
      final t = overdue.first;
      return FilledButton.icon(
        key: const Key('overview-primary-action'),
        onPressed: () => openMoodle(context, t.moodlePath, t.courseModuleId),
        icon: const Icon(Icons.open_in_new, size: 18),
        label: const Text('Mở bài trên LMS'),
      );
    }
    return FilledButton.icon(
      key: const Key('overview-primary-action'),
      onPressed: () => widget.onForecast(top.courseId),
      icon: const Icon(Icons.calculate_outlined, size: 18),
      label: const Text('Xem điểm cần đạt'),
    );
  }

  void _others(
    List<CourseHealth> others,
    List<StudentTask> tasks,
  ) => showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (sheet) => ListView(
      shrinkWrap: true,
      padding: const EdgeInsets.fromLTRB(12, 0, 12, 24),
      children: [
        for (final h in others)
          HealthSummaryTile(
            level: h.level,
            title:
                '${DemoDisplayNames.course(h.courseName)} · ${h.level?.label ?? ''}',
            summary: healthCause(h),
            onTap: () {
              Navigator.pop(sheet);
              _open(h, tasks);
            },
          ),
      ],
    ),
  );

  List<Widget> _priority(List<StudentTask> tasks) {
    final now = DateTime.now();
    final pending = StudentTask.sorted(
      tasks.where((t) => t.isPending).toList(),
      now,
    ).take(3).toList();
    // 14/11 (emulator review): the up-to-3 tasks share ONE card, so the overview shows at most 3 cards before scrolling
    // (warning, priority tasks, GPA).
    return [
      if (pending.isEmpty)
        const EmptyState('Bạn đã hoàn thành tất cả việc cần làm')
      else
        Card(
          key: const Key('priority-card'),
          margin: const EdgeInsets.symmetric(vertical: 3),
          child: Column(
            children: [
              for (var i = 0; i < pending.length; i++) ...[
                if (i > 0) const Divider(height: 1, indent: 12, endIndent: 12),
                CompactTaskTile(task: pending[i], now: now),
              ],
            ],
          ),
        ),
    ];
  }
}

/// Thẻ GPA ở Tổng quan: chỉ khi có bảng điểm Portal hợp lệ.
class GpaHomeCard extends StatefulWidget {
  final ApiService api;
  final VoidCallback onOpen;
  const GpaHomeCard({super.key, required this.api, required this.onOpen});

  @override
  State<GpaHomeCard> createState() => _GpaHomeCardState();
}

class _GpaHomeCardState extends State<GpaHomeCard> {
  late final Future<PortalSummary?> _future = () async {
    try {
      return await widget.api.getPortalSummary();
    } catch (e) {
      if (e is ApiException && e.portalNotLinked) return null;
      rethrow;
    }
  }();

  @override
  Widget build(BuildContext context) => FutureBuilder<PortalSummary?>(
    future: _future,
    builder: (context, snap) {
      if (snap.connectionState != ConnectionState.done) {
        return const SizedBox(height: 4);
      }
      final s = snap.data;
      if (snap.hasError || s == null || s.cumulativeGpa4 == null) {
        return Card(
          key: const Key('gpa-card-missing'),
          child: ListTile(
            leading: const Icon(Icons.school_outlined),
            title: const Text('GPA'),
            subtitle: Text(
              snap.hasError
                  ? 'Chưa tải được bảng điểm Portal. Kéo xuống để thử lại.'
                  : 'Chưa nhập bảng điểm Portal',
            ),
          ),
        );
      }
      return Card(
        key: const Key('gpa-card'),
        child: ListTile(
          leading: const Icon(Icons.school_outlined),
          title: Text('GPA tích lũy ${vn(s.cumulativeGpa4)} / 4'),
          subtitle: Text(
            '${vn(s.cumulativeCredits, 0)} tín chỉ · xem GPA dự kiến',
          ),
          trailing: const Icon(Icons.chevron_right),
          onTap: widget.onOpen,
        ),
      );
    },
  );
}

/// TINH-GON 3.1: chi tiết cảnh báo của một khóa: vì sao, làm gì để lên mức tốt hơn, việc cần làm ngay.
class CourseStatusScreen extends StatelessWidget {
  final CourseHealth health;
  final List<StudentTask> tasks;
  final VoidCallback? onForecast;
  const CourseStatusScreen({
    super.key,
    required this.health,
    required this.tasks,
    this.onForecast,
  });

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final overdue = StudentTask.sorted(
      tasks.where((t) => t.isOverdue(now) && !t.isDone).toList(),
      now,
    );
    final soon = StudentTask.sorted(
      tasks.where((t) => t.isPending && !t.isOverdue(now)).toList(),
      now,
    ).take(2).toList();
    final lms = health.actions
        .where((a) => a.moodlePath != null || a.courseModuleId != null)
        .toList();
    return Scaffold(
      appBar: AppBar(
        title: Text(
          DemoDisplayNames.course(health.courseName),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
      ),
      body: SafeArea(
        child: CourseTabList(
          children: [
            HealthSummaryTile(
              level: health.level,
              title:
                  'Mức ${health.level?.label ?? 'chưa rõ'} · ${health.level?.meaning ?? ''}',
              summary: healthCause(health),
            ),
            WhyLevelTable(
              score: health.score,
              level: health.level,
              reasons: health.reasons,
              metrics: health.metrics,
              thresholds: health.thresholds,
            ),
            ImprovementList(items: health.improvements),
            if (overdue.isNotEmpty || soon.isNotEmpty || lms.isNotEmpty) ...[
              const SectionHeader('Việc cần làm ngay'),
              ...overdue.map((t) => TaskCard(t, showCourse: false)),
              ...soon.map((t) => TaskCard(t, showCourse: false)),
              for (final a in lms)
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(12),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(a.title),
                        MoodleButton(
                          path: a.moodlePath,
                          courseModuleId: a.courseModuleId,
                          compact: true,
                        ),
                      ],
                    ),
                  ),
                ),
            ],
            if (onForecast != null)
              OutlinedButton.icon(
                key: const Key('status-open-forecast'),
                onPressed: onForecast,
                icon: const Icon(Icons.calculate_outlined),
                label: const Text('Xem điểm cần đạt'),
              ),
            if (AppFeatures.showConfidence)
              Padding(
                padding: const EdgeInsets.only(top: 12),
                child: Text(
                  AppFeatures.confidenceText,
                  key: const Key('confidence-line'),
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ),
          ],
        ),
      ),
    );
  }
}

// ------------------------------------------------------------------ Điểm cần đạt

class GradeTargetTab extends StatefulWidget {
  final ApiService api;
  final UnreadCounter unread;
  final ValueNotifier<int?> selected;
  const GradeTargetTab({
    super.key,
    required this.api,
    required this.unread,
    required this.selected,
  });

  @override
  State<GradeTargetTab> createState() => _GradeTargetTabState();
}

/// Một khóa LMS trong danh sách chọn, kèm học kỳ của nó.
typedef PickCourse = ({int id, String name, String term});

class _GradeTargetTabState extends State<GradeTargetTab> {
  late Future<List<PickCourse>> _courses = _load();

  /// Khóa LMS nhóm theo học kỳ (mới nhất trước, học kỳ hiện tại đầu tiên). Không có API học kỳ thì dùng
  /// danh sách khóa của LMS, khóa đang có cảnh báo lên trước.
  Future<List<PickCourse>> _load() async {
    try {
      final t = await widget.api.getStudentTerms();
      final ordered = [
        ...t.terms.where((x) => x.current),
        ...t.terms.where((x) => !x.current),
      ];
      final out = <PickCourse>[];
      final seen = <int>{};
      for (final term in ordered) {
        for (final c in term.courses) {
          final id = c.lmsCourseId;
          if (id == null || !seen.add(id)) continue;
          out.add((id: id, name: c.name, term: term.label));
        }
      }
      if (out.isNotEmpty) return out;
    } catch (_) {
      /* dùng danh sách khóa bên dưới */
    }
    final all = await widget.api.getStudentCourses();
    return [
      for (final c in all)
        (id: c.courseId, name: c.courseName, term: 'Học phần trên LMS'),
    ];
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      leading: StudentAccountScope.button(context),
      title: const Text('Điểm cần đạt'),
      actions: [NotificationBell(counter: widget.unread)],
    ),
    body: FutureBuilder<List<PickCourse>>(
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
                  _courses = _load();
                }),
              ),
            ],
          );
        }
        final courses = snap.data!;
        if (courses.isEmpty) {
          return const CourseTabList(
            children: [
              EmptyState(
                'Bạn chưa có lớp nào trên LMS',
                subtitle: 'Điểm cần đạt tính từ điểm các bài trên LMS.',
              ),
            ],
          );
        }
        return ValueListenableBuilder<int?>(
          valueListenable: widget.selected,
          builder: (context, chosen, _) {
            final course = courses.firstWhere(
              (c) => c.id == chosen,
              orElse: () => courses.first,
            );
            final items = <DropdownMenuItem<int>>[];
            String? group;
            var header = -1;
            for (final c in courses) {
              if (c.term != group) {
                group = c.term;
                items.add(
                  DropdownMenuItem<int>(
                    value: header--,
                    enabled: false,
                    child: Text(
                      c.term,
                      style: Theme.of(context).textTheme.labelLarge,
                    ),
                  ),
                );
              }
              items.add(
                DropdownMenuItem<int>(
                  value: c.id,
                  child: Text(
                    DemoDisplayNames.course(c.name),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              );
            }
            return Column(
              children: [
                const Padding(
                  padding: EdgeInsets.fromLTRB(16, 8, 16, 0),
                  child: Intros.target,
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 0),
                  child: DropdownButtonFormField<int>(
                    key: const Key('forecast-course-picker'),
                    initialValue: course.id,
                    isExpanded: true,
                    decoration: InputDecoration(
                      labelText: 'Học phần · ${course.term}',
                      border: const OutlineInputBorder(),
                    ),
                    items: items,
                    onChanged: (id) {
                      if (id != null && id > 0) widget.selected.value = id;
                    },
                  ),
                ),
                Expanded(
                  child: GradeForecastScreen(
                    key: ValueKey(course.id),
                    api: widget.api,
                    courseId: course.id,
                    courseName: course.name,
                    embedded: true,
                  ),
                ),
              ],
            );
          },
        );
      },
    ),
  );
}

// ------------------------------------------------------------------ GPA dự kiến

class GpaTab extends StatelessWidget {
  final ApiService api;
  final UnreadCounter unread;
  final void Function(int courseId)? onForecast;
  const GpaTab({
    super.key,
    required this.api,
    required this.unread,
    this.onForecast,
  });

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      leading: StudentAccountScope.button(context),
      title: const Text('GPA dự kiến'),
      actions: [
        IconButton(
          key: const Key('open-transcript'),
          tooltip: 'Bảng điểm Portal',
          icon: const Icon(Icons.list_alt_outlined),
          onPressed: () => Navigator.push(
            context,
            MaterialPageRoute(
              builder: (_) => Scaffold(
                appBar: AppBar(title: const Text('Bảng điểm Portal')),
                body: TranscriptTab(api: api),
              ),
            ),
          ),
        ),
        NotificationBell(counter: unread),
      ],
    ),
    body: ListView(
      key: const Key('gpa-tab-list'),
      padding: const EdgeInsets.all(16),
      children: [
        Intros.gpa,
        const SectionHeader('Học kỳ'),
        TermSection(api: api, onOpenCourse: onForecast),
        const SectionHeader('GPA dự kiến'),
        GpaSimulationTab(api: api, embedded: true),
      ],
    ),
  );
}

// ------------------------------------------------------------------ Cá nhân

class PersonalTab extends StatelessWidget {
  final ApiService api;
  final UnreadCounter unread;
  final ReminderService reminders;
  const PersonalTab({
    super.key,
    required this.api,
    required this.unread,
    required this.reminders,
  });

  static const otherTools = [
    'Phân tích học tập',
    'Mục tiêu học tập',
    'Học tập trung',
    'Thành tích',
    'Kế hoạch tuần',
    'Lịch học',
  ];

  Widget _page(String title) => switch (title) {
    'Phân tích học tập' => StudentAnalyticsScreen(apiService: api),
    'Mục tiêu học tập' => StudentGoalsScreen(api: api),
    'Học tập trung' => FocusTimerScreen(api: api),
    'Thành tích' => AchievementsScreen(api: api),
    'Kế hoạch tuần' => StudyPlanScreen(api: api),
    'Lịch học' => CalendarScreen(api: api),
    'Tất cả việc cần làm' => StudentTaskCenterScreen(api: api),
    _ => StudentCoursesScreen(apiService: api),
  };

  void _push(BuildContext context, Widget page) =>
      Navigator.push(context, MaterialPageRoute(builder: (_) => page));

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: const Text('Cá nhân'),
      actions: [NotificationBell(counter: unread)],
    ),
    body: ListView(
      padding: const EdgeInsets.symmetric(vertical: 8),
      children: [
        ListTile(
          key: const Key('personal-conduct'),
          leading: const Icon(Icons.emoji_events_outlined),
          title: const Text('Rèn luyện'),
          subtitle: const Text('Điểm rèn luyện theo học kỳ'),
          trailing: const Icon(Icons.chevron_right),
          onTap: () => _push(
            context,
            Scaffold(
              appBar: AppBar(title: const Text('Rèn luyện')),
              body: ConductTab(api: api),
            ),
          ),
        ),
        ListTile(
          key: const Key('personal-flashcards'),
          leading: const Icon(Icons.style_outlined),
          title: const Text('Thẻ ôn tập'),
          trailing: const Icon(Icons.chevron_right),
          onTap: () => _push(context, FlashcardReviewScreen(api: api)),
        ),
        ListTile(
          key: const Key('personal-reminders'),
          leading: const Icon(Icons.notifications_active_outlined),
          title: const Text('Cài đặt nhắc nhở'),
          trailing: const Icon(Icons.chevron_right),
          onTap: () => _push(
            context,
            ReminderSettingsScreen(api: api, reminders: reminders),
          ),
        ),
        const _ThemeTile(),
        const Divider(),
        const ListTile(dense: true, title: Text('Cài đặt')),
        ValueListenableBuilder<bool>(
          valueListenable: AppSettings.showLmsDiff,
          builder: (context, on, _) => SwitchListTile(
            key: const Key('setting-lms-diff'),
            secondary: const Icon(Icons.info_outline),
            title: const Text('Hiện dòng "Khác LMS"'),
            subtitle: const Text('Dòng ngắn dưới câu hỏi của mỗi màn chính'),
            value: on,
            onChanged: AppSettings.setShowLmsDiff,
          ),
        ),
        ListTile(
          key: const Key('personal-intro'),
          leading: const Icon(Icons.slideshow_outlined),
          title: const Text('Xem lại giới thiệu'),
          subtitle: const Text('Ứng dụng làm gì mà LMS và Portal chưa có'),
          trailing: const Icon(Icons.chevron_right),
          onTap: () => _push(context, const OnboardingScreen()),
        ),
        ExpansionTile(
          key: const Key('personal-other-tools'),
          leading: const Icon(Icons.apps_outlined),
          title: const Text('Tiện ích khác'),
          children: [
            for (final t in otherTools)
              ListTile(
                key: Key('tool-$t'),
                contentPadding: const EdgeInsets.only(left: 72, right: 16),
                title: Text(t),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => _push(context, _page(t)),
              ),
          ],
        ),
        const Divider(),
        ListTile(
          key: const Key('logout'),
          leading: const Icon(Icons.logout),
          title: const Text('Đăng xuất'),
          onTap: () => signOut(context),
        ),
      ],
    ),
  );
}

/// Sáng, tối hoặc theo máy, trong trang tài khoản.
class _ThemeTile extends StatelessWidget {
  const _ThemeTile();

  @override
  Widget build(BuildContext context) => ValueListenableBuilder<ThemeMode>(
    valueListenable: AppSettings.themeMode,
    builder: (context, mode, _) => ListTile(
      leading: const Icon(Icons.brightness_6_outlined),
      title: const Text('Giao diện'),
      subtitle: Padding(
        padding: const EdgeInsets.only(top: 8),
        child: SegmentedButton<ThemeMode>(
          showSelectedIcon: false,
          segments: const [
            ButtonSegment(value: ThemeMode.system, label: Text('Theo máy')),
            ButtonSegment(value: ThemeMode.light, label: Text('Sáng')),
            ButtonSegment(value: ThemeMode.dark, label: Text('Tối')),
          ],
          selected: {mode},
          onSelectionChanged: (s) => AppSettings.setThemeMode(s.first),
        ),
      ),
    ),
  );
}

/// Một dòng việc gọn cho Tổng quan: trạng thái (quá hạn, sắp đến hạn, chưa đến hạn), hạn, khóa, nút mở LMS.
class CompactTaskTile extends StatelessWidget {
  final StudentTask task;
  final DateTime now;
  const CompactTaskTile({super.key, required this.task, required this.now});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final overdue = task.isOverdue(now) && !task.isDone;
    final soon = !overdue && task.isDueSoon(now);
    // GỌN 4.2: Xanh, Vàng, Đỏ chỉ dành cho mức cảnh báo; trạng thái việc dùng biểu tượng và chữ.
    final muted = theme.colorScheme.onSurfaceVariant;
    final (icon, color, status) = task.isDone
        ? (Icons.check_circle_outline, muted, 'Đã xong')
        : overdue
        ? (Icons.error_outline, theme.colorScheme.onSurface, 'Quá hạn')
        : soon
        ? (Icons.schedule, muted, 'Sắp đến hạn')
        : (Icons.radio_button_unchecked, muted, 'Chưa đến hạn');
    final link =
        moodleActivityUri(task.moodlePath, task.courseModuleId) != null;
    return KeyedSubtree(
      key: Key('compact-task-${task.sourceId ?? task.title}'),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 4, 4, 4),
        child: Row(
          children: [
            Icon(icon, color: color, size: 22),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    DemoDisplayNames.activity(task.title),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.titleSmall,
                  ),
                  Text(
                    [
                      status,
                      if (task.deadline != null) formatDeadline(task.deadline),
                      if (task.courseName != null)
                        DemoDisplayNames.course(task.courseName!),
                    ].join(' · '),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.bodySmall?.copyWith(
                      fontWeight: overdue ? FontWeight.w600 : null,
                    ),
                  ),
                ],
              ),
            ),
            if (link)
              IconButton(
                tooltip: 'Mở trên LMS',
                icon: const Icon(Icons.open_in_new),
                onPressed: () =>
                    openMoodle(context, task.moodlePath, task.courseModuleId),
              ),
          ],
        ),
      ),
    );
  }
}
