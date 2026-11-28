import 'package:flutter/material.dart';
import '../../core/data_profile.dart';
import '../../core/text_search.dart';
import '../../models/student_course_detail.dart';
import '../../models/study_plan.dart';
import '../../services/api_service.dart';
import '../../widgets/plan_item_sheet.dart';
import 'study_plan_screen.dart';
import '../../widgets/async_tab.dart';
import '../../widgets/learning_widgets.dart';
import '../../core/data_clock.dart';

enum TaskFilter { all, pending, soon, overdue, done }

enum TaskGrouping { deadline, course }

String taskCourseKey(StudentTask task) => task.courseId != null
    ? 'id:${task.courseId}'
    : 'name:${task.courseName?.trim() ?? ''}';

List<StudentTask> filterTasks(
  List<StudentTask> tasks,
  TaskFilter filter,
  DateTime now, {
  String query = '',
  String? courseKey,
}) {
  return StudentTask.sorted(
    tasks.where((task) {
      if (courseKey != null && taskCourseKey(task) != courseKey) return false;
      if (!matchesSearch(query, [task.title, task.courseName])) return false;
      return switch (filter) {
        TaskFilter.all => true,
        TaskFilter.pending => task.isPending,
        TaskFilter.soon => task.isDueSoon(now),
        TaskFilter.overdue => task.isOverdue(now),
        TaskFilter.done => task.isDone,
      };
    }).toList(),
    now,
  );
}

/// 24/11: tasks whose LMS deadline is earlier than the course start (see StudentTask.isDueUnclear).
const dueUnclearGroup = 'Hạn trên LMS trước ngày mở lớp';

class StudentTaskGroup {
  final String title;
  final List<StudentTask> tasks;
  const StudentTaskGroup(this.title, this.tasks);
}

/// Each task belongs to exactly one section, including undated/unknown-status work.
List<StudentTaskGroup> groupStudentTasks(
  List<StudentTask> tasks,
  DateTime now, {
  TaskGrouping grouping = TaskGrouping.deadline,
}) {
  final groups = <String, List<StudentTask>>{};
  final titles = <String, String>{};
  if (grouping == TaskGrouping.deadline) {
    for (final title in [
      'Quá hạn',
      'Hôm nay',
      '48 giờ tới',
      '7 ngày tới',
      'Sắp tới',
      'Chưa có hạn',
      dueUnclearGroup,
      'Chưa rõ trạng thái',
      'Đã hoàn thành',
    ]) {
      groups[title] = [];
      titles[title] = title;
    }
  }
  for (final task in StudentTask.sorted(tasks, now)) {
    String key;
    if (grouping == TaskGrouping.course) {
      key = taskCourseKey(task);
      titles[key] = task.courseName?.trim().isNotEmpty == true
          ? task.courseName!.trim()
          : 'Chưa có tên môn học';
    } else {
      final due = task.deadline;
      key = task.isDone
          ? 'Đã hoàn thành'
          : task.isDueUnclear
          ? dueUnclearGroup
          : task.isOverdue(now)
          ? 'Quá hạn'
          // Neither pending nor done on LMS: never guessed as upcoming.
          : !task.isPending
          ? 'Chưa rõ trạng thái'
          : due == null
          ? 'Chưa có hạn'
          : DateUtils.isSameDay(due, now)
          ? 'Hôm nay'
          : !due.isBefore(now) &&
                due.difference(now) <= const Duration(hours: 48)
          ? '48 giờ tới'
          : !due.isBefore(now) && due.difference(now) <= const Duration(days: 7)
          ? '7 ngày tới'
          : 'Sắp tới';
    }
    (groups[key] ??= []).add(task);
  }
  return [
    for (final entry in groups.entries)
      if (entry.value.isNotEmpty)
        StudentTaskGroup(titles[entry.key]!, entry.value),
  ];
}

class StudentTaskCenterScreen extends StatefulWidget {
  final ApiService api;
  final bool reminders;
  final Widget? leading;
  final List<Widget>? actions;
  const StudentTaskCenterScreen({
    super.key,
    required this.api,
    this.reminders = false,
    this.leading,
    this.actions,
  });
  @override
  State<StudentTaskCenterScreen> createState() =>
      _StudentTaskCenterScreenState();
}

class _StudentTaskCenterScreenState extends State<StudentTaskCenterScreen>
    with AutomaticKeepAliveClientMixin {
  TaskFilter _filter = TaskFilter.all;
  TaskGrouping _grouping = TaskGrouping.deadline;
  String? _courseKey;
  final _search = TextEditingController();
  late Future<List<StudentTask>> _future;

  @override
  bool get wantKeepAlive => true;

  /// "type:sourceId" → first day the task is planned on (open manual items, today on). Best effort:
  /// a failed plan load only hides the hint, the tasks still show.
  Map<String, DateTime> _planned = {};

  @override
  void initState() {
    super.initState();
    _future = widget.api.getAllStudentTasks();
    _loadPlanned();
  }

  Future<void> _loadPlanned() async {
    try {
      final w = await widget.api.getStudyPlan();
      final map = <String, DateTime>{};
      for (final d in w.days) {
        for (final i in d.items) {
          if (!i.manual ||
              i.status != PlanStatus.planned ||
              i.sourceId == null) {
            continue;
          }
          final k = '${i.sourceType}:${i.sourceId}';
          final prev = map[k];
          if (prev == null || i.date.isBefore(prev)) map[k] = i.date;
        }
      }
      if (mounted) setState(() => _planned = map);
    } catch (e) {
      debugPrint('Task center plan: $e');
    }
  }

  @override
  void didUpdateWidget(covariant StudentTaskCenterScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.api != widget.api) {
      _future = widget.api.getAllStudentTasks();
    }
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  Future<void> _refresh() async {
    setState(() {
      _future = widget.api.getAllStudentTasks();
    });
    _loadPlanned();
    try {
      await _future;
    } catch (_) {
      // FutureBuilder keeps the retry action visible.
    }
  }

  /// 23/11 (D3): task → plan (day, minutes, note) → saved; "Xem" opens the plan on that day.
  Future<void> _addToPlan(StudentTask task) async {
    final saved = await showPlanItemSheet(context, api: widget.api, task: task);
    if (saved == null || !mounted) return;
    setState(() {
      final k = '${saved.sourceType}:${saved.sourceId}';
      final prev = _planned[k];
      if (prev == null || saved.date.isBefore(prev)) _planned[k] = saved.date;
    });
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          'Đã thêm vào kế hoạch: ${planDayLabel(saved.date, DateTime.now())}',
        ),
        // 25/11: có nút hành động thì Flutter mặc định giữ mãi (persist) — thông báo còn lại
        // sang màn khác, cả sau khi đăng xuất. Tự tắt như thông báo thường.
        persist: false,
        duration: const Duration(seconds: 6),
        action: SnackBarAction(
          label: 'Xem',
          onPressed: () => Navigator.push(
            context,
            MaterialPageRoute(
              builder: (_) =>
                  StudyPlanScreen(api: widget.api, initialDate: saved.date),
            ),
          ).then((_) => _loadPlanned()),
        ),
      ),
    );
  }

  void _clearFilters() => setState(() {
    _search.clear();
    _courseKey = null;
    _filter = TaskFilter.all;
  });

  Widget _tasks(List<StudentTask> tasks) {
    final now = DataClock.now();
    final courses = <String, String>{};
    for (final task in tasks) {
      courses[taskCourseKey(task)] = task.courseName?.trim().isNotEmpty == true
          ? task.courseName!.trim()
          : 'Chưa có tên môn học';
    }
    // A course removed by refresh must not leave an invisible, stale filter.
    final courseKey = courses.containsKey(_courseKey) ? _courseKey : null;
    final matching = filterTasks(
      tasks,
      widget.reminders ? TaskFilter.all : _filter,
      now,
      query: _search.text,
      courseKey: courseKey,
    );
    final visible = widget.reminders
        ? matching.where((t) => t.isOverdue(now) || t.isDueSoon(now)).toList()
        : matching;
    final groups = groupStudentTasks(visible, now, grouping: _grouping);
    final rows = <Object>[
      for (final group in groups) ...[group, ...group.tasks],
    ];
    final hasFilters =
        _search.text.trim().isNotEmpty ||
        courseKey != null ||
        (!widget.reminders && _filter != TaskFilter.all);
    final courseOptions = courses.entries.toList()
      ..sort((a, b) => a.value.compareTo(b.value));

    return ListView.builder(
      key: const PageStorageKey('student-task-list'),
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.all(16),
      itemCount: 1 + (rows.isEmpty ? 1 : rows.length),
      itemBuilder: (context, index) {
        if (index == 0) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (widget.reminders)
                const Padding(
                  padding: EdgeInsets.only(bottom: 12),
                  child: Text('Các việc quá hạn và đến hạn trong 48 giờ tới.'),
                ),
              TextField(
                key: const Key('task-search'),
                controller: _search,
                onChanged: (_) => setState(() {}),
                decoration: InputDecoration(
                  labelText: 'Tìm việc hoặc môn học',
                  prefixIcon: const Icon(Icons.search),
                  suffixIcon: _search.text.isEmpty
                      ? null
                      : IconButton(
                          tooltip: 'Xóa tìm kiếm',
                          icon: const Icon(Icons.close),
                          onPressed: () => setState(_search.clear),
                        ),
                  border: const OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 8),
              // One row: course filter + grouping, so the list starts higher on a phone.
              Row(
                children: [
                  Expanded(
                    child: DropdownButtonFormField<String>(
                      key: ValueKey('task-course-$courseKey'),
                      initialValue: courseKey,
                      isExpanded: true,
                      decoration: const InputDecoration(
                        labelText: 'Môn học',
                        isDense: true,
                      ),
                      items: [
                        const DropdownMenuItem(
                          value: null,
                          child: Text('Tất cả môn học'),
                        ),
                        for (final entry in courseOptions)
                          DropdownMenuItem(
                            value: entry.key,
                            child: Text(
                              entry.value,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                      ],
                      onChanged: (value) => setState(() => _courseKey = value),
                    ),
                  ),
                  const SizedBox(width: 8),
                  PopupMenuButton<TaskGrouping>(
                    key: const Key('task-grouping'),
                    tooltip: 'Cách nhóm công việc',
                    initialValue: _grouping,
                    onSelected: (value) => setState(() => _grouping = value),
                    itemBuilder: (_) => const [
                      PopupMenuItem(
                        value: TaskGrouping.deadline,
                        child: Text('Nhóm theo hạn'),
                      ),
                      PopupMenuItem(
                        value: TaskGrouping.course,
                        child: Text('Nhóm theo môn'),
                      ),
                    ],
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(minHeight: 48),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(Icons.sort, size: 20),
                          const SizedBox(width: 4),
                          Text(
                            _grouping == TaskGrouping.deadline
                                ? 'Theo hạn'
                                : 'Theo môn',
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
              if (!widget.reminders) ...[
                const SizedBox(height: 4),
                // All chips stay visible (wrap): no filter hidden at the end of a sideways strip.
                LearningFilterBar(
                  wrap: true,
                  children: [
                    for (final (filter, label) in [
                      (TaskFilter.all, 'Tất cả'),
                      (TaskFilter.pending, 'Chưa làm'),
                      (TaskFilter.soon, 'Sắp hạn'),
                      (TaskFilter.overdue, 'Quá hạn'),
                      (TaskFilter.done, 'Đã xong'),
                    ])
                      // 25/11: không dấu tích, đệm ngang nhỏ: 5 chip vừa một dòng ở chữ 1,0 (390–430 dp);
                      // chữ lớn vẫn xuống dòng, cỡ chữ giữ nguyên. Chip đang chọn vẫn tô màu.
                      ChoiceChip(
                        label: Text(label),
                        showCheckmark: false,
                        labelPadding: const EdgeInsets.symmetric(horizontal: 4),
                        selected: _filter == filter,
                        onSelected: (_) => setState(() => _filter = filter),
                      ),
                  ],
                ),
              ],
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        [
                          hasFilters
                              ? '${visible.length} / ${tasks.length} việc'
                              : '${visible.length} việc',
                          if (DataProfile.tasksScope != null)
                            DataProfile.tasksScope!,
                        ].join(' · '),
                        key: const Key('task-count'),
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    ),
                    if (hasFilters)
                      TextButton(
                        key: const Key('task-clear-filters'),
                        onPressed: _clearFilters,
                        child: const Text('Xóa bộ lọc'),
                      ),
                  ],
                ),
              ),
            ],
          );
        }
        if (rows.isEmpty) {
          return Column(
            children: [
              EmptyState(
                tasks.isEmpty
                    ? 'Chưa có việc cần làm'
                    : hasFilters
                    ? 'Không tìm thấy việc phù hợp'
                    : widget.reminders
                    ? 'Chưa có việc sắp hạn hoặc quá hạn'
                    : 'Chưa có việc cần làm',
              ),
              if (hasFilters)
                TextButton(
                  onPressed: _clearFilters,
                  child: const Text('Xóa bộ lọc'),
                ),
            ],
          );
        }
        final row = rows[index - 1];
        return row is StudentTaskGroup
            ? SectionHeader('${row.title} (${row.tasks.length})')
            : TaskCard(
                row as StudentTask,
                onAddToPlan: planSourceType(row) == null
                    ? null
                    : () => _addToPlan(row),
                plannedLabel: () {
                  final d =
                      _planned['${planSourceType(row)}:${(row).sourceId}'];
                  return d == null ? null : planDayLabel(d, DateTime.now());
                }(),
              );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    return Scaffold(
      appBar: AppBar(
        leading: widget.leading,
        title: Text(
          widget.reminders ? 'Nhắc hạn học tập' : DataProfile.tasksTitle,
        ),
        actions: widget.actions,
      ),
      body: Align(
        alignment: Alignment.topCenter,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 900),
          child: FutureBuilder<List<StudentTask>>(
            future: _future,
            builder: (context, snapshot) => RefreshIndicator(
              onRefresh: _refresh,
              child:
                  snapshot.connectionState == ConnectionState.done &&
                      !snapshot.hasError
                  ? _tasks(snapshot.data ?? [])
                  : ListView(
                      physics: const AlwaysScrollableScrollPhysics(),
                      children: [
                        if (snapshot.hasError)
                          CourseLoadError(onRetry: _refresh)
                        else
                          const Padding(
                            padding: EdgeInsets.all(32),
                            child: Center(child: CircularProgressIndicator()),
                          ),
                      ],
                    ),
            ),
          ),
        ),
      ),
    );
  }
}
