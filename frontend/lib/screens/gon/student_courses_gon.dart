import 'package:flutter/material.dart';

import '../../core/display_text.dart';
import '../../core/text_search.dart';
import '../../models/student_course.dart';
import '../../models/student_terms.dart';
import '../../services/api_exception.dart';
import '../../services/api_service.dart';
import '../../widgets/learning_widgets.dart';
import '../student/student_course_detail_screen.dart';
import '../student/student_task_center_screen.dart';
import 'attendance_gon.dart';
import 'notification_bell.dart';

/// 21/11 — nút "Cá nhân" (tài khoản) trên thanh tiêu đề mọi tab của bản gọn sinh viên; trang Cá nhân mở như một màn.
class StudentAccountScope extends InheritedWidget {
  final VoidCallback openPersonal;
  const StudentAccountScope({
    super.key,
    required this.openPersonal,
    required super.child,
  });

  static Widget? button(BuildContext context) {
    final s = context.dependOnInheritedWidgetOfExactType<StudentAccountScope>();
    if (s == null) return null;
    return IconButton(
      key: const Key('student-account'),
      tooltip: 'Cá nhân',
      icon: const Icon(Icons.account_circle_outlined),
      onPressed: s.openPersonal,
    );
  }

  @override
  bool updateShouldNotify(StudentAccountScope old) => false;
}

/// Một nhóm học kỳ của tab Học phần.
class CourseTermGroup {
  final String key, label;
  final bool current;
  final List<StudentCourse> courses;
  const CourseTermGroup(this.key, this.label, this.current, this.courses);
}

/// Nhóm học phần theo học kỳ (thuần, có test): học kỳ hiện tại trước, rồi theo thứ tự máy chủ (mới → cũ);
/// học phần không thuộc học kỳ nào ở nhóm "Chưa xác định học kỳ" cuối. Mỗi học phần đúng một lần (trùng id bị
/// bỏ), thứ tự ổn định giữa các lần tải.
List<CourseTermGroup> groupCoursesByTerm(
  List<StudentCourse> courses,
  StudentTerms? terms,
) {
  final unique = <int, StudentCourse>{};
  for (final c in courses) {
    unique.putIfAbsent(c.courseId, () => c);
  }
  final used = <int>{};
  final current = <CourseTermGroup>[];
  final others = <CourseTermGroup>[];
  for (final t in terms?.terms ?? const <StudyTerm>[]) {
    final list = <StudentCourse>[];
    for (final tc in t.courses) {
      final id = tc.lmsCourseId;
      if (id != null && unique.containsKey(id) && used.add(id)) {
        list.add(unique[id]!);
      }
    }
    if (list.isNotEmpty) {
      (t.current ? current : others).add(
        CourseTermGroup(t.key, t.label, t.current, list),
      );
    }
  }
  final rest = [
    for (final c in unique.values)
      if (!used.contains(c.courseId)) c,
  ];
  return [
    ...current,
    ...others,
    if (rest.isNotEmpty)
      CourseTermGroup('_none', 'Chưa xác định học kỳ', false, rest),
  ];
}

enum CourseFilter { all, overdue, pending }

/// Lọc học phần theo từ khóa (tên, mã; không dấu) và trạng thái việc.
List<CourseTermGroup> filterCourseGroups(
  List<CourseTermGroup> groups,
  String query,
  CourseFilter filter,
) => [
  for (final g in groups)
    () {
      final list = [
        for (final c in g.courses)
          if (matchesSearch(query, [c.courseName, c.courseShortname]) &&
              switch (filter) {
                CourseFilter.all => true,
                CourseFilter.overdue => (c.overdueTasks ?? 0) > 0,
                CourseFilter.pending =>
                  (c.overdueTasks ?? 0) + (c.pendingTasks ?? 0) > 0,
              })
            c,
      ];
      return CourseTermGroup(g.key, g.label, g.current, list);
    }(),
].where((g) => g.courses.isNotEmpty).toList();

class CoursesGonTab extends StatefulWidget {
  final ApiService api;
  final UnreadCounter unread;
  const CoursesGonTab({super.key, required this.api, required this.unread});

  @override
  State<CoursesGonTab> createState() => _CoursesGonTabState();
}

class _CoursesGonTabState extends State<CoursesGonTab>
    with AutomaticKeepAliveClientMixin {
  late Future<(List<StudentCourse>, StudentTerms?)> _future = _load();
  final _search = TextEditingController();
  CourseFilter _filter = CourseFilter.all;

  /// Group open/closed state survives reloads and returning from a course.
  final Map<String, bool> _open = {};

  @override
  bool get wantKeepAlive => true;

  Future<(List<StudentCourse>, StudentTerms?)> _load() async {
    final courses = await widget.api.getStudentCourses();
    StudentTerms? terms;
    try {
      terms = await widget.api.getStudentTerms();
    } catch (e) {
      // Học kỳ là phụ: lỗi thì vẫn hiện danh sách học phần (nhóm "Chưa xác định học kỳ").
      debugPrint('Học phần: học kỳ không tải được');
    }
    return (courses, terms);
  }

  Future<void> _refresh() async {
    setState(() {
      _future = _load();
    });
    try {
      await _future;
    } catch (_) {
      // The builder shows the error with a retry button.
    }
  }

  void _clear() => setState(() {
    _search.clear();
    _filter = CourseFilter.all;
  });

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    return Scaffold(
      appBar: AppBar(
        leading: StudentAccountScope.button(context),
        title: const Text('Học phần'),
        actions: [
          IconButton(
            key: const Key('courses-attendance'),
            tooltip: 'Điểm danh',
            icon: const Icon(Icons.fact_check_outlined),
            onPressed: () => Navigator.push(
              context,
              MaterialPageRoute(
                builder: (_) => MyAttendanceScreen(api: widget.api),
              ),
            ),
          ),
          NotificationBell(counter: widget.unread),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: _refresh,
        child: FutureBuilder<(List<StudentCourse>, StudentTerms?)>(
          future: _future,
          builder: (context, snap) {
            if (snap.connectionState != ConnectionState.done) {
              return const Center(child: CircularProgressIndicator());
            }
            if (snap.hasError) {
              return ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.all(16),
                children: [
                  EmptyState(
                    apiErrorMessage(snap.error!),
                    icon: Icons.cloud_off_outlined,
                  ),
                  Center(
                    child: OutlinedButton.icon(
                      key: const Key('courses-retry'),
                      onPressed: _refresh,
                      icon: const Icon(Icons.refresh),
                      label: const Text('Thử lại'),
                    ),
                  ),
                ],
              );
            }
            final (courses, terms) = snap.data!;
            return _list(courses, groupCoursesByTerm(courses, terms));
          },
        ),
      ),
    );
  }

  Widget _list(List<StudentCourse> courses, List<CourseTermGroup> all) {
    final groups = filterCourseGroups(all, _search.text, _filter);
    final shown = groups.fold<int>(0, (n, g) => n + g.courses.length);
    final total = all.fold<int>(0, (n, g) => n + g.courses.length);
    final filtering =
        _search.text.trim().isNotEmpty || _filter != CourseFilter.all;
    final theme = Theme.of(context);
    // Rows: header, then per group a header row and (when open) one row per course.
    final rows = <Object>[];
    for (var i = 0; i < groups.length; i++) {
      final g = groups[i];
      rows.add(g);
      final open = filtering || (_open[g.key] ?? (g.current || i == 0));
      if (open) rows.addAll(g.courses);
    }
    return ListView.builder(
      key: const PageStorageKey('student-courses'),
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
      itemCount: rows.length + 1 + (rows.isEmpty ? 1 : 0),
      itemBuilder: (context, index) {
        if (index == 0) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              TextField(
                key: const Key('course-search'),
                controller: _search,
                textInputAction: TextInputAction.search,
                onChanged: (_) => setState(() {}),
                decoration: InputDecoration(
                  hintText: 'Tìm theo tên hoặc mã học phần',
                  prefixIcon: const Icon(Icons.search),
                  suffixIcon: _search.text.isEmpty
                      ? null
                      : IconButton(
                          tooltip: 'Xóa tìm kiếm',
                          icon: const Icon(Icons.close),
                          onPressed: () => setState(_search.clear),
                        ),
                ),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 4,
                children: [
                  for (final (f, label) in [
                    (CourseFilter.all, 'Tất cả'),
                    (CourseFilter.pending, 'Còn việc'),
                    (CourseFilter.overdue, 'Có bài quá hạn'),
                  ])
                    ChoiceChip(
                      key: Key('course-filter-${f.name}'),
                      label: Text(label),
                      selected: _filter == f,
                      onSelected: (_) => setState(() => _filter = f),
                    ),
                ],
              ),
              Padding(
                padding: const EdgeInsets.only(top: 8, bottom: 4),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        filtering
                            ? '$shown / $total học phần'
                            : '$total học phần',
                        key: const Key('course-count'),
                        style: theme.textTheme.bodySmall,
                      ),
                    ),
                    if (filtering)
                      TextButton(
                        key: const Key('course-clear-filters'),
                        onPressed: _clear,
                        child: const Text('Xóa bộ lọc'),
                      ),
                  ],
                ),
              ),
            ],
          );
        }
        if (rows.isEmpty) {
          return courses.isEmpty
              ? const EmptyState(
                  'Bạn chưa có học phần trên LMS',
                  subtitle: 'Học phần hiện khi bạn được ghi danh vào lớp.',
                  icon: Icons.menu_book_outlined,
                )
              : EmptyState(
                  'Không tìm thấy học phần phù hợp',
                  subtitle: 'Thử từ khóa khác hoặc xóa bộ lọc.',
                  icon: Icons.search_off,
                );
        }
        final row = rows[index - 1];
        if (row is CourseTermGroup) {
          final i = groups.indexOf(row);
          final open = filtering || (_open[row.key] ?? (row.current || i == 0));
          return _GroupHeader(
            key: Key('term-group-${row.key}'),
            title: row.label,
            current: row.current,
            count: row.courses.length,
            open: open,
            onTap: filtering
                ? null
                : () => setState(() => _open[row.key] = !open),
          );
        }
        return _CourseRow(course: row as StudentCourse, api: widget.api);
      },
    );
  }
}

class _GroupHeader extends StatelessWidget {
  final String title;
  final bool current, open;
  final int count;
  final VoidCallback? onTap;
  const _GroupHeader({
    super.key,
    required this.title,
    required this.current,
    required this.count,
    required this.open,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Semantics(
      button: onTap != null,
      expanded: open,
      child: InkWell(
        borderRadius: BorderRadius.circular(10),
        onTap: onTap,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 48),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(4, 12, 4, 6),
            child: Row(
              children: [
                Expanded(
                  child: Wrap(
                    spacing: 8,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      Text(title, style: theme.textTheme.titleMedium),
                      if (current)
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: theme.colorScheme.primaryContainer,
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Text(
                            'Học kỳ hiện tại',
                            style: theme.textTheme.labelMedium?.copyWith(
                              color: theme.colorScheme.onPrimaryContainer,
                            ),
                          ),
                        ),
                      Text(
                        '$count học phần',
                        style: theme.textTheme.bodySmall,
                      ),
                    ],
                  ),
                ),
                if (onTap != null)
                  Icon(
                    open ? Icons.expand_less : Icons.expand_more,
                    semanticLabel: open ? 'Thu gọn' : 'Mở rộng',
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _CourseRow extends StatelessWidget {
  final StudentCourse course;
  final ApiService api;
  const _CourseRow({required this.course, required this.api});

  @override
  Widget build(BuildContext context) {
    final c = course;
    final theme = Theme.of(context);
    final overdue = c.overdueTasks ?? 0;
    final pending = c.pendingTasks ?? 0;
    final progress = c.progressPercentage;
    return Card(
      key: Key('student-course-${c.courseId}'),
      child: InkWell(
        onTap: () => Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) =>
                StudentCourseDetailScreen(course: c, apiService: api),
          ),
        ),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 12, 8, 12),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      DemoDisplayNames.course(c.courseName),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.titleSmall,
                    ),
                    // Code line only when it adds information (some LMS names equal the short code).
                    if (c.courseShortname?.trim().isNotEmpty == true &&
                        c.courseShortname!.trim().toLowerCase() !=
                            c.courseName.trim().toLowerCase())
                      Text(
                        c.courseShortname!,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.bodySmall,
                      ),
                    const SizedBox(height: 6),
                    Wrap(
                      spacing: 12,
                      runSpacing: 4,
                      children: [
                        if (overdue > 0)
                          _Fact(
                            Icons.error_outline,
                            '$overdue bài quá hạn',
                            color: theme.colorScheme.error,
                          ),
                        if (pending > 0)
                          _Fact(Icons.schedule, '$pending việc chưa xong'),
                        if (overdue == 0 && pending == 0 &&
                            c.pendingTasks != null)
                          const _Fact(
                            Icons.check_circle_outline,
                            'Không còn việc đang chờ',
                          ),
                        if (progress != null)
                          _Fact(
                            Icons.donut_large_outlined,
                            'Tiến độ ${progress.round()}%',
                          ),
                      ],
                    ),
                  ],
                ),
              ),
              const Icon(Icons.chevron_right),
            ],
          ),
        ),
      ),
    );
  }
}

class _Fact extends StatelessWidget {
  final IconData icon;
  final String text;
  final Color? color;
  const _Fact(this.icon, this.text, {this.color});

  @override
  Widget build(BuildContext context) {
    final style = Theme.of(context).textTheme.bodySmall?.copyWith(
      color: color,
      fontWeight: color != null ? FontWeight.w600 : null,
    );
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 16, color: color ?? style?.color),
        const SizedBox(width: 4),
        Flexible(child: Text(text, style: style)),
      ],
    );
  }
}

/// Tab "Việc cần làm": màn việc cần làm đầy đủ (lọc quá hạn / sắp đến hạn / đã xong) với nút Cá nhân và chuông.
class TasksGonTab extends StatelessWidget {
  final ApiService api;
  final UnreadCounter unread;
  const TasksGonTab({super.key, required this.api, required this.unread});

  @override
  Widget build(BuildContext context) => StudentTaskCenterScreen(
    api: api,
    leading: StudentAccountScope.button(context),
    actions: [NotificationBell(counter: unread)],
  );
}
