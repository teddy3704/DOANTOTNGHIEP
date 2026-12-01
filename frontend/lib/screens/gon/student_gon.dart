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
import '../search_screen.dart';
import '../student/portal/conduct_tab.dart';
import '../student/portal/decisions_tab.dart';
import '../student/portal/gpa_simulation_tab.dart';
import '../student/portal/program_tab.dart';
import '../student/portal/transcript_tab.dart';
import '../student/reminder_settings_screen.dart';
import '../student/student_analytics_screen.dart';
import '../student/student_goals_screen.dart';
import '../student/study_plan_screen.dart';
import 'attendance_gon.dart';
import 'notification_bell.dart';
import 'student_courses_gon.dart';
import 'term_section.dart';
import '../../core/data_clock.dart';
import '../../widgets/data_as_of_text.dart';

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
    'Học vụ',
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
                      onTasks: () => _select(2),
                      reminders: widget.reminders,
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
            72 +
            20 *
                (MediaQuery.textScalerOf(context).scale(1) - 1).clamp(0.0, 1.0),
        // 23/11: luôn hiện nhãn — biểu tượng không chữ khó hiểu (quan sát trên emulator).
        labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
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
            label: 'Học vụ',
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
  final VoidCallback? onTasks;
  final void Function(int courseId) onForecast;

  /// Phone reminders (for the Nhắc nhở tool); null in tests that do not need it.
  final ReminderService? reminders;
  const StudentOverviewTab({
    super.key,
    required this.api,
    required this.unread,
    required this.onGpa,
    required this.onForecast,
    this.onTasks,
    this.reminders,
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

  /// Owned here (not by the card) so pull-to-refresh really sends a new request.
  late Future<AsyncSnapshot<PortalSummary?>> _gpa = _capture(_loadGpa());

  Future<PortalSummary?> _loadGpa() async {
    try {
      return await widget.api.getPortalSummary();
    } catch (e) {
      if (e is ApiException && (e.portalNotLinked || e.portalDisabled)) {
        return null;
      }
      rethrow;
    }
  }

  Future<void> _refresh() async {
    setState(() {
      _health = _capture(widget.api.getLearningHealth());
      _tasks = _capture(widget.api.getAllStudentTasks());
      _gpa = _capture(_loadGpa());
      _continue = _loadContinue();
    });
    widget.unread.refresh();
    await Future.wait([_health, _tasks, _gpa]);
  }

  /// "Tiếp tục học": optional; its failure never hides the rest of the overview.
  late Future<List<StudentLearningItem>> _continue = _loadContinue();

  Future<List<StudentLearningItem>> _loadContinue() => widget.api
      .getContinueLearning()
      .catchError((Object _) => <StudentLearningItem>[]);

  void _retryGpa() => setState(() {
    _gpa = _capture(_loadGpa());
  });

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
      actions: [
        IconButton(
          key: const Key('student-search'),
          tooltip: 'Tìm kiếm',
          icon: const Icon(Icons.search),
          onPressed: () => Navigator.push(
            context,
            MaterialPageRoute(builder: (_) => SearchScreen(api: widget.api)),
          ),
        ),
        NotificationBell(counter: widget.unread),
      ],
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
            key: const PageStorageKey('student-overview'),
            children: [
              if (health.hasError)
                CourseLoadError(onRetry: _refresh)
              else
                _warning(health.data!, tasks),
              SectionHeader(
                'Việc ưu tiên',
                action: tasksSnap.hasError || widget.onTasks == null
                    ? null
                    : 'Xem tất cả',
                onAction: tasksSnap.hasError ? null : widget.onTasks,
              ),
              if (tasksSnap.hasError)
                CourseLoadError(onRetry: _refresh)
              else
                ..._priority(tasks),
              FutureBuilder<List<StudentLearningItem>>(
                future: _continue,
                builder: (context, c) => _continueLearning(c.data ?? const []),
              ),
              // Kế hoạch hôm nay (same card and data as Kế hoạch tuần).
              TodayPlanCard(
                key: const Key('overview-today-plan'),
                api: widget.api,
              ),
              _toolsStrip(context),
              const SizedBox(height: 4),
              FutureBuilder<AsyncSnapshot<PortalSummary?>>(
                future: _gpa,
                builder: (context, gpa) => GpaHomeCard(
                  snapshot: gpa.data,
                  onOpen: widget.onGpa,
                  onRetry: _retryGpa,
                ),
              ),
            ],
          );
        },
      ),
    ),
  );

  /// Up to two "continue" items: the next activity of the most recent courses, opening Moodle directly.
  Widget _continueLearning(List<StudentLearningItem> items) {
    if (items.isEmpty) return const SizedBox.shrink();
    return Column(
      key: const Key('overview-continue'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SectionHeader('Tiếp tục học'),
        for (final item in items.take(2))
          ActivityCard(item, action: 'Tiếp tục'),
      ],
    );
  }

  /// Shortcuts to the most used study tools; "Tất cả" opens the full hub (same screens).
  Widget _toolsStrip(BuildContext context) {
    // Created only when a tool is opened (tests build the overview without a reminder service).
    ReminderService reminders() => widget.reminders ?? ReminderService();
    void open(Widget page) =>
        Navigator.push(context, MaterialPageRoute(builder: (_) => page));
    return Column(
      key: const Key('overview-tools'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SectionHeader(
          'Công cụ học tập',
          action: 'Tất cả',
          onAction: () =>
              open(StudyToolsScreen(api: widget.api, reminders: reminders())),
        ),
        // 23/11: lưới 2 cột bằng nhau (trước: nút rộng hẹp khác nhau, mép phải nham nhở).
        LayoutBuilder(
          builder: (context, box) {
            final w = (box.maxWidth - 8) / 2;
            return Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final key in StudyToolsScreen.quick)
                  () {
                    final e = StudyToolsScreen.entry(key);
                    return SizedBox(
                      width: w,
                      child: OutlinedButton.icon(
                        key: Key('quick-$key'),
                        style: OutlinedButton.styleFrom(
                          alignment: Alignment.centerLeft,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 12,
                          ),
                        ),
                        onPressed: () => open(
                          StudyToolsScreen.page(key, widget.api, reminders()),
                        ),
                        icon: Icon(e.$2, size: 18),
                        label: Text(
                          switch (key) {
                            'calendar' => 'Lịch hạn nộp',
                            _ => e.$3,
                          },
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    );
                  }(),
              ],
            );
          },
        ),
      ],
    );
  }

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
        summary: [
          'Hãy giữ nhịp nộp bài đúng hạn. ${data.summary}.',
          if (DataClock.label != null) '${DataClock.label}.',
        ].join(' '),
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
              DataAsOfText(color: fg),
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
    final now = DataClock.now();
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
    final now = DataClock.now();
    final pending = StudentTask.sorted(
      // 25/11: hạn trước ngày mở lớp không phải việc ưu tiên (xem ở Việc cần làm).
      tasks.where((t) => t.isPending && !t.isDueUnclear).toList(),
      now,
    ).take(3).toList();
    // 14/11 (emulator review): the up-to-3 tasks share ONE card, so the overview shows at most 3 cards before scrolling
    // (warning, priority tasks, GPA).
    final now2 = now;
    final undated = tasks
        .where((t) => !t.isDone && (!t.isPending || t.isDueUnclear))
        .length;
    return [
      if (tasks.isEmpty)
        const EmptyState('Chưa có việc cần làm trên LMS')
      else if (pending.isEmpty && undated == 0)
        EmptyState(
          'Không còn việc đang chờ',
          subtitle:
              'Đã xong ${tasks.where((t) => t.isDone).length} việc. Việc mới sẽ hiện khi được giao trên LMS.',
        )
      else if (pending.isEmpty)
        EmptyState(
          'Không có việc đến hạn',
          subtitle:
              '$undated việc chưa có hạn rõ ràng hoặc chưa rõ trạng thái. Xem trong Việc cần làm.',
        )
      else
        Card(
          key: const Key('priority-card'),
          margin: const EdgeInsets.symmetric(vertical: 3),
          child: Column(
            children: [
              for (var i = 0; i < pending.length; i++) ...[
                if (i > 0) const Divider(height: 1, indent: 12, endIndent: 12),
                CompactTaskTile(task: pending[i], now: now2),
              ],
            ],
          ),
        ),
    ];
  }
}

/// Thẻ GPA ở Tổng quan. Ba trường hợp khác nhau: chưa liên kết / chưa có bảng điểm, lỗi tải (có Thử lại), có GPA.
class GpaHomeCard extends StatelessWidget {
  /// null while loading.
  final AsyncSnapshot<PortalSummary?>? snapshot;
  final VoidCallback onOpen;
  final VoidCallback onRetry;
  const GpaHomeCard({
    super.key,
    required this.snapshot,
    required this.onOpen,
    required this.onRetry,
  });

  @override
  Widget build(BuildContext context) {
    final snap = snapshot;
    if (snap == null) {
      return const Card(
        key: Key('gpa-card-loading'),
        child: ListTile(
          leading: Icon(Icons.school_outlined),
          title: Text('GPA'),
          subtitle: LinearProgressIndicator(),
        ),
      );
    }
    if (snap.hasError) {
      return Card(
        key: const Key('gpa-card-error'),
        child: ListTile(
          leading: const Icon(Icons.cloud_off_outlined),
          title: const Text('GPA'),
          subtitle: const Text('Chưa tải được bảng điểm.'),
          trailing: TextButton(
            key: const Key('gpa-card-retry'),
            onPressed: onRetry,
            child: const Text('Thử lại'),
          ),
        ),
      );
    }
    final s = snap.data;
    if (s == null || s.cumulativeGpa4 == null) {
      return Card(
        key: const Key('gpa-card-missing'),
        child: ListTile(
          leading: const Icon(Icons.link_off),
          title: const Text('GPA'),
          subtitle: Text(
            s == null
                ? (DataProfile.isReal
                      ? DataProfile.portalNotLinked
                      : 'Tài khoản chưa liên kết bảng điểm Portal')
                : 'Chưa có GPA tích lũy',
          ),
          trailing: const Icon(Icons.chevron_right),
          onTap: onOpen,
        ),
      );
    }
    return Card(
      key: const Key('gpa-card'),
      child: ListTile(
        leading: const Icon(Icons.school_outlined),
        title: Text('GPA tích lũy ${vn(s.cumulativeGpa4)} / 4'),
        subtitle: Text(
          '${vn(s.cumulativeCredits, 0)} tín chỉ · xem GPA dự kiến và học vụ',
        ),
        trailing: const Icon(Icons.chevron_right),
        onTap: onOpen,
      ),
    );
  }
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
    final now = DataClock.now();
    final overdue = StudentTask.sorted(
      tasks.where((t) => t.isOverdue(now) && !t.isDone).toList(),
      now,
    );
    final soon = StudentTask.sorted(
      tasks
          .where((t) => t.isPending && !t.isDueUnclear && !t.isOverdue(now))
          .toList(),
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

class GpaTab extends StatefulWidget {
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
  State<GpaTab> createState() => _GpaTabState();
}

class _GpaTabState extends State<GpaTab> {
  final _reload = ValueNotifier<int>(0);

  @override
  void dispose() {
    _reload.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      leading: StudentAccountScope.button(context),
      title: const Text('Học vụ'),
      actions: [NotificationBell(counter: widget.unread)],
    ),
    body: RefreshIndicator(
      onRefresh: () async {
        _reload.value++;
      },
      child: ListView(
        key: const Key('gpa-tab-list'),
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(16),
        children: [
          AcademicRecordsSection(api: widget.api),
          const SectionHeader('Học kỳ'),
          TermSection(
            api: widget.api,
            onOpenCourse: widget.onForecast,
            reload: _reload,
          ),
          const SectionHeader('GPA dự kiến'),
          GpaSimulationTab(api: widget.api, embedded: true, reload: _reload),
        ],
      ),
    ),
  );
}

/// Học vụ: bốn mục (bảng điểm, chương trình đào tạo, rèn luyện, quyết định học vụ).
/// 01/12: mục nào máy chủ không có dữ liệu cho sinh viên này thì không hiện nút (không mở ra một màn trống).
class AcademicRecordsSection extends StatefulWidget {
  final ApiService api;
  const AcademicRecordsSection({super.key, required this.api});

  static const entries = [
    (
      'transcript',
      Icons.list_alt_outlined,
      'Bảng điểm',
      'Điểm từng học phần theo học kỳ',
    ),
    (
      'program',
      Icons.account_tree_outlined,
      'Chương trình đào tạo',
      'Học phần đã học, đang học, còn lại',
    ),
    (
      'conduct',
      Icons.emoji_events_outlined,
      'Rèn luyện',
      'Điểm rèn luyện theo học kỳ',
    ),
    (
      'decisions',
      Icons.gavel_outlined,
      'Quyết định học vụ',
      'Khen thưởng, cảnh báo, quyết định khác',
    ),
  ];

  @override
  State<AcademicRecordsSection> createState() => _AcademicRecordsSectionState();
}

class _AcademicRecordsSectionState extends State<AcademicRecordsSection> {
  ApiService get api => widget.api;

  /// Bảng điểm luôn có lối vào (màn đó tự báo khi chưa có); ba mục còn lại chỉ hiện khi tải được.
  final Set<String> _available = {'transcript'};

  @override
  void initState() {
    super.initState();
    _probe('program', () => api.getProgramProgress());
    _probe('conduct', () => api.getConduct());
    _probe('decisions', () => api.getDecisions());
  }

  Future<void> _probe(String id, Future<Object?> Function() load) async {
    try {
      await load();
      if (mounted) setState(() => _available.add(id));
    } catch (_) {
      // Không có nguồn dữ liệu cho mục này: ẩn nút.
    }
  }

  Widget _page(BuildContext context, String id) => switch (id) {
    'transcript' => TranscriptTab(api: api),
    'program' => ProgramTab(api: api),
    'conduct' => ConductTab(api: api),
    // GPA dự kiến sits on the screen this page was opened from.
    _ => DecisionsTab(api: api, onOpenSimulation: () => Navigator.pop(context)),
  };

  void _open(BuildContext context, (String, IconData, String, String) e) =>
      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => Scaffold(
            appBar: AppBar(title: Text(e.$3)),
            body: Builder(builder: (c) => _page(c, e.$1)),
          ),
        ),
      );

  /// Compact: four labelled buttons (wrap on narrow screens), so the term list stays near the top.
  @override
  Widget build(BuildContext context) => Padding(
    key: const Key('academic-records'),
    padding: const EdgeInsets.only(bottom: 4),
    child: Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        for (final e in AcademicRecordsSection.entries)
          if (_available.contains(e.$1))
            Tooltip(
              message: e.$4,
              child: OutlinedButton.icon(
                key: Key('academic-${e.$1}'),
                style: OutlinedButton.styleFrom(
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                ),
                onPressed: () => _open(context, e),
                icon: Icon(e.$2, size: 18),
                label: Text(e.$3),
              ),
            ),
      ],
    ),
  );
}

// ------------------------------------------------------------------ Cá nhân

/// Công cụ học tập (tầng 2): một màn chung cho mọi lối tắt (Tổng quan, Cá nhân). Mỗi mục mở đúng màn đã có.
class StudyToolsScreen extends StatelessWidget {
  final ApiService api;
  final ReminderService reminders;
  const StudyToolsScreen({
    super.key,
    required this.api,
    required this.reminders,
  });

  /// (group, [(key, icon, title, description)]). Every existing student tool keeps an entry here.
  static const groups = [
    (
      'Lập kế hoạch',
      [
        (
          'calendar',
          Icons.calendar_month_outlined,
          'Lịch hạn nộp và kế hoạch',
          'Hạn nộp, buổi điểm danh và kế hoạch theo ngày (không phải lịch học chính thức)',
        ),
        (
          'plan',
          Icons.view_week_outlined,
          'Kế hoạch tuần',
          'Chia việc học theo ngày, đánh dấu đã làm',
        ),
        (
          'goals',
          Icons.flag_outlined,
          'Mục tiêu học tập',
          'Đặt mục tiêu điểm/tiến độ và theo dõi',
        ),
        (
          'reminders',
          Icons.notifications_active_outlined,
          'Nhắc nhở',
          'Thời điểm nhắc hạn nộp trên điện thoại',
        ),
      ],
    ),
    (
      'Ôn tập và tập trung',
      [
        (
          'focus',
          Icons.timer_outlined,
          'Học tập trung',
          'Hẹn giờ cho một phiên học',
        ),
        (
          'flashcards',
          Icons.style_outlined,
          'Thẻ ôn tập',
          'Ôn lại thẻ đến lượt của mọi học phần',
        ),
      ],
    ),
    (
      'Tiến bộ của bạn',
      [
        (
          'analytics',
          Icons.insights_outlined,
          'Phân tích học tập',
          'Tiến độ và điểm theo học phần',
        ),
        (
          'achievements',
          Icons.military_tech_outlined,
          'Thành tích',
          'Huy hiệu và chuỗi ngày học',
        ),
        (
          'attendance',
          Icons.fact_check_outlined,
          'Điểm danh',
          'Chuyên cần LMS và điểm danh trên ứng dụng, mọi lớp',
        ),
      ],
    ),
  ];

  /// Quick shortcuts on Tổng quan (same screens as the hub).
  static const quick = ['calendar', 'plan', 'focus', 'flashcards'];

  static (String, IconData, String, String) entry(String key) => [
    for (final (_, items) in groups) ...items,
  ].firstWhere((e) => e.$1 == key);

  static Widget page(String key, ApiService api, ReminderService reminders) =>
      switch (key) {
        'calendar' => CalendarScreen(api: api),
        'plan' => StudyPlanScreen(api: api),
        'goals' => StudentGoalsScreen(api: api),
        'reminders' => ReminderSettingsScreen(api: api, reminders: reminders),
        'focus' => FocusTimerScreen(api: api),
        'flashcards' => FlashcardReviewScreen(api: api),
        'analytics' => StudentAnalyticsScreen(apiService: api),
        'achievements' => AchievementsScreen(api: api),
        _ => MyAttendanceScreen(api: api),
      };

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Công cụ học tập')),
    body: ListView(
      key: const Key('study-tools'),
      padding: EdgeInsets.fromLTRB(
        16,
        8,
        16,
        24 + MediaQuery.paddingOf(context).bottom,
      ),
      children: [
        for (final (title, items) in groups) ...[
          SectionHeader(title),
          Card(
            child: Column(
              children: [
                for (final (i, it) in items.indexed) ...[
                  if (i > 0) const Divider(indent: 56),
                  ListTile(
                    key: Key('tool-${it.$1}'),
                    leading: Icon(it.$2),
                    title: Text(it.$3),
                    subtitle: Text(it.$4),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () => Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => page(it.$1, api, reminders),
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ],
    ),
  );
}

/// Cá nhân (tầng 3): tài khoản, tùy chọn, trợ giúp. Công cụ học tập có màn riêng (lối tắt ở đây và ở Tổng quan).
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

  void _push(BuildContext context, Widget page) =>
      Navigator.push(context, MaterialPageRoute(builder: (_) => page));

  Widget _tile(
    BuildContext context,
    String key,
    IconData icon,
    String title,
    String subtitle,
    Widget Function() page,
  ) => ListTile(
    key: Key('personal-$key'),
    leading: Icon(icon),
    title: Text(title),
    subtitle: Text(subtitle),
    trailing: const Icon(Icons.chevron_right),
    onTap: () => _push(context, page()),
  );

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: const Text('Cá nhân'),
      actions: [NotificationBell(counter: unread)],
    ),
    body: ListView(
      padding: EdgeInsets.fromLTRB(
        16,
        8,
        16,
        24 + MediaQuery.paddingOf(context).bottom,
      ),
      children: [
        Card(
          child: _tile(
            context,
            'tools',
            Icons.handyman_outlined,
            'Công cụ học tập',
            'Lịch, kế hoạch, mục tiêu, học tập trung, thẻ ôn tập, phân tích, thành tích, điểm danh',
            () => StudyToolsScreen(api: api, reminders: reminders),
          ),
        ),
        const SectionHeader('Cài đặt'),
        Card(
          child: Column(
            children: [
              _tile(
                context,
                'reminders',
                Icons.notifications_active_outlined,
                'Nhắc nhở',
                'Thời điểm nhắc hạn nộp',
                () => ReminderSettingsScreen(api: api, reminders: reminders),
              ),
              const Divider(indent: 56),
              const _ThemeTile(),
            ],
          ),
        ),
        const SectionHeader('Trợ giúp'),
        Card(
          child: Column(
            children: [
              ListTile(
                key: const Key('personal-intro'),
                leading: const Icon(Icons.slideshow_outlined),
                title: const Text('Xem lại hướng dẫn'),
                subtitle: const Text('Ba bước làm quen với ứng dụng'),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => _push(context, const OnboardingScreen()),
              ),
            ],
          ),
        ),
        const SizedBox(height: 8),
        Card(
          child: ListTile(
            key: const Key('logout'),
            leading: Icon(
              Icons.logout,
              color: Theme.of(context).colorScheme.error,
            ),
            title: Text(
              'Đăng xuất',
              style: TextStyle(color: Theme.of(context).colorScheme.error),
            ),
            onTap: () => signOut(context),
          ),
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
        : task.deadline == null
        ? (Icons.event_busy_outlined, muted, 'Chưa có hạn')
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
