import '../../core/display_text.dart';
import '../../core/data_profile.dart';

import 'package:flutter/material.dart';
import '../../widgets/lms_activity_widgets.dart';

import '../../models/student_course.dart';
import '../../models/student_course_detail.dart';
import '../../models/teaching.dart';
import '../../services/api_service.dart';
import '../../widgets/async_tab.dart';
import '../../widgets/learning_widgets.dart';
import 'student_reflection_screen.dart';
import 'student_flashcard_screen.dart';
import 'grade_forecast_screen.dart';
import 'learning_health_screen.dart';
import '../../widgets/study_recommendation_widgets.dart';
import '../../widgets/peer_comparison_widgets.dart';
import '../../core/data_clock.dart';

class StudentCourseDetailScreen extends StatefulWidget {
  final StudentCourse course;
  final ApiService? apiService;
  final int initialTab;
  const StudentCourseDetailScreen({
    super.key,
    required this.course,
    this.apiService,
    this.initialTab = 0,
  });

  @override
  State<StudentCourseDetailScreen> createState() =>
      _StudentCourseDetailScreenState();
}

class _StudentCourseDetailScreenState extends State<StudentCourseDetailScreen> {
  late final ApiService _api = widget.apiService ?? ApiService();
  StudentCourse get course => widget.course;

  @override
  void dispose() {
    if (widget.apiService == null) _api.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => DefaultTabController(
    length: 5,
    initialIndex: widget.initialTab,
    child: Scaffold(
      appBar: AppBar(
        title: Text(
          DemoDisplayNames.course(course.courseName),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
        bottom: CourseTabBar(
          labels: const [
            'Tổng quan',
            'Nội dung',
            'Việc cần làm',
            'Điểm',
            'Chuyên cần',
          ],
          textScale: MediaQuery.textScalerOf(context).scale(14) / 14,
        ),
      ),
      body: SafeArea(
        child: TabBarView(
          children: [
            _overview(),
            AsyncTab<List<StudentLearningItem>>(
              load: () =>
                  _api.getStudentLearningItems(courseId: course.courseId),
              children: _learningItems,
            ),
            AsyncTab<List<StudentTask>>(
              load: () => _api.getStudentTasks(courseId: course.courseId),
              children: _tasks,
            ),
            AsyncTab<
              ({
                List<StudentGrade> grades,
                List<StudentGradeCategory> categories,
              })
            >(
              load: () async {
                final results = await Future.wait<Object>([
                  _api.getStudentGrades(courseId: course.courseId),
                  _api.getStudentGradeCategories(courseId: course.courseId),
                ]);
                return (
                  grades: results[0] as List<StudentGrade>,
                  categories: results[1] as List<StudentGradeCategory>,
                );
              },
              children: (data) => _grades(data.grades, data.categories),
            ),
            _CourseAttendanceTab(api: _api, courseId: course.courseId),
          ],
        ),
      ),
    ),
  );

  Widget _overview() => AsyncTab<List<Object>>(
    load: () => Future.wait<Object>([
      _api.getStudentTasks(courseId: course.courseId),
      // "Tiếp tục học" is optional: its failure must not hide the tasks and the rest of the overview.
      _api
          .getContinueLearning(courseId: course.courseId)
          .catchError((Object _) => <StudentLearningItem>[]),
    ]),
    leading: [
      Builder(
        builder: (context) => CourseHealthTile(
          api: _api,
          courseId: course.courseId,
          // Health actions jump to this course's own tabs instead of stacking a new screen.
          onAction: (a) => DefaultTabController.of(
            context,
          ).animateTo(healthActionTab[a.target] ?? 0),
        ),
      ),
      // 27/11 (C3): lần cuối vào học phần (từ nhật ký LMS, tham khảo); không có dữ liệu thì không hiện.
      StudentLmsActivityLine(api: _api, courseId: course.courseId),
      DetailCard(
        title: DemoDisplayNames.course(course.courseName),
        children: [
          DetailLine(
            'Mã học phần',
            course.courseShortname ?? 'Chưa có dữ liệu',
          ),
          DetailLine(
            DataProfile.progress,
            detailValue(course.progressPercentage, suffix: '%'),
          ),
          if (course.progressPercentage != null)
            LinearProgressIndicator(
              value: (course.progressPercentage! / 100).clamp(0, 1),
            ),
          DetailLine(
            'Hoạt động đã hoàn thành',
            '${detailValue(course.completedTasks)} / ${detailValue(course.totalTasks)}',
          ),
          if (course.attendancePercentage != null)
            DetailLine(
              DataProfile.attendance,
              detailValue(course.attendancePercentage, suffix: '%'),
            ),
        ],
      ),
    ],
    children: (data) {
      final tasks = data[0] as List<StudentTask>;
      final suggestions = (data[1] as List<StudentLearningItem>).where(
        (item) => item.courseId == course.courseId,
      );
      final now = DataClock.now();
      final pending = tasks.where((task) => task.isPending).length;
      final overdue = tasks.where((task) => task.isOverdue(now)).length;
      return [
        const SizedBox(height: 16),
        const SectionHeader('Học tập cá nhân'),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            OutlinedButton.icon(
                onPressed: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => StudentReflectionScreen(
                        api: _api,
                        courseId: course.courseId,
                        courseName: course.courseName,
                      ),
                    ),
                  );
                },
                icon: const Icon(Icons.book),
                label: const Text('Nhật ký học tập'),
            ),
            FilledButton.tonalIcon(
                onPressed: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => StudentFlashcardScreen(
                        api: _api,
                        courseId: course.courseId,
                        courseName: course.courseName,
                      ),
                    ),
                  );
                },
                icon: const Icon(Icons.style),
                label: const Text('Thẻ ôn tập'),
            ),
          ],
        ),
        if (suggestions.isNotEmpty) ...[
          const SectionHeader('Tiếp tục học'),
          ...suggestions.map(
            (item) => Builder(
              builder: (context) => ActivityCard(
                item,
                action: 'Tiếp tục',
                onFallback: () => DefaultTabController.of(context).animateTo(1),
              ),
            ),
          ),
        ],
        const SectionHeader('Việc sắp tới'),
        ...StudentTask.sorted(
          tasks.where((task) => task.isPending).toList(),
          now,
        ).take(2).map((task) => TaskCard(task, showCourse: false)),
        DetailCard(
          title: 'Việc cần làm tiếp theo',
          children: [
            DetailLine('Chưa hoàn thành', '$pending'),
            DetailLine('Đã quá hạn', '$overdue'),
            if (pending == 0)
              const Text('Bạn không có việc đang chờ trong học phần này.'),
            Builder(
              builder: (context) => FilledButton.icon(
                onPressed: () => DefaultTabController.of(context).animateTo(2),
                icon: const Icon(Icons.checklist),
                label: const Text('Xem việc cần làm'),
              ),
            ),
          ],
        ),
        StudyRecommendationsSection(
          api: _api,
          courseId: course.courseId,
          courseName: course.courseName,
        ),
        PeerComparisonCard(api: _api, courseId: course.courseId),
      ];
    },
  );

  List<Widget> _learningItems(List<StudentLearningItem> items) {
    if (items.isEmpty) {
      return [const EmptyState('Học phần chưa có nội dung trên LMS')];
    }
    final groups = <(int?, String?), List<StudentLearningItem>>{};
    // Stable: same section keeps the server order (List.sort is not stable).
    final indexed = items.indexed.toList()
      ..sort((a, b) {
        final bySection = (a.$2.sectionNumber ?? 2147483647).compareTo(
          b.$2.sectionNumber ?? 2147483647,
        );
        return bySection != 0 ? bySection : a.$1.compareTo(b.$1);
      });
    final ordered = [for (final e in indexed) e.$2];
    for (final item in ordered) {
      groups
          .putIfAbsent((item.sectionNumber, item.sectionName), () => [])
          .add(item);
    }
    return [
      for (final (i, entry) in groups.entries.indexed)
        _CourseSection(
          key: PageStorageKey('content-${course.courseId}-${entry.key}'),
          title: entry.value.first.sectionTitle,
          summary: '${entry.value.length} hoạt động',
          initiallyExpanded: i == 0,
          children: [
            for (final item in entry.value)
              ActivityCard(item, showCourse: false),
          ],
        ),
    ];
  }

  List<Widget> _tasks(List<StudentTask> tasks) {
    if (tasks.isEmpty) {
      return [const EmptyState('Học phần chưa có việc cần làm')];
    }
    final now = DataClock.now();
    final ordered = StudentTask.sorted(tasks, now);
    final groups = <String, List<StudentTask>>{
      'Đã quá hạn': ordered.where((t) => t.isOverdue(now)).toList(),
      'Sắp đến hạn': ordered.where((t) => t.isDueSoon(now)).toList(),
      'Việc khác cần làm': ordered
          .where((t) => t.isPending && !t.isOverdue(now) && !t.isDueSoon(now))
          .toList(),
      'Chưa có trạng thái': ordered
          .where((t) => !t.isPending && !t.isDone && !t.isOverdue(now))
          .toList(),
      'Đã hoàn thành': ordered.where((t) => t.isDone).toList(),
    };
    return [
      for (final group in groups.entries)
        if (group.value.isNotEmpty)
          _CourseSection(
            key: PageStorageKey('tasks-${course.courseId}-${group.key}'),
            title: group.key,
            summary: '${group.value.length} việc',
            initiallyExpanded: group.key != 'Đã hoàn thành',
            children: group.value
                .map((task) => TaskCard(task, showCourse: false))
                .toList(),
          ),
    ];
  }

  List<Widget> _grades(
    List<StudentGrade> grades,
    List<StudentGradeCategory> categories,
  ) {
    if (grades.isEmpty && categories.isEmpty) {
      return [const DetailCard(title: 'Khóa học chưa có dữ liệu điểm')];
    }
    final forecastButton = Align(
      alignment: Alignment.centerLeft,
      child: FilledButton.tonalIcon(
        key: const Key('open-grade-forecast'),
        icon: const Icon(Icons.calculate_outlined),
        label: const Text('Mô phỏng điểm'),
        onPressed: () => Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) => GradeForecastScreen(
              api: _api,
              courseId: course.courseId,
              courseName: course.courseName,
            ),
          ),
        ),
      ),
    );
    final groups = <int?, List<StudentGrade>>{};
    final categoryMap = {
      for (final category in categories) category.id: category,
    };
    for (final grade in grades) {
      groups.putIfAbsent(grade.categoryId, () => []).add(grade);
    }
    for (final category in categories) {
      groups.putIfAbsent(category.id, () => []);
    }
    return [
      if (grades.isNotEmpty)
        DetailCard(
          title: 'Tổng quan điểm',
          children: [
            DetailLine(
              'Hoạt động đã chấm',
              '${grades.where((g) => g.isGraded).length} / ${grades.length}',
            ),
            forecastButton,
          ],
        ),
      ...groups.entries.map((entry) {
        final category = categoryMap[entry.key];
        final title =
            category?.name ??
            (entry.value.isNotEmpty ? entry.value.first.categoryName : null) ??
            'Điểm hoạt động';
        final details = <Widget>[
          if (category?.averagePercentage != null) ...[
            Text(
              'Trung bình các hoạt động đã chấm',
              style: Theme.of(context).textTheme.bodySmall,
            ),
            const SizedBox(height: 4),
            Text(
              formatPercentageVi(category!.averagePercentage),
              style: Theme.of(context).textTheme.titleLarge,
            ),
          ],
          if (category?.gradedCount != null && category?.totalCount != null)
            DetailLine(
              'Hoạt động đã chấm',
              '${category!.gradedCount} / ${category.totalCount}',
            ),
          if (entry.value.isEmpty) const Text('Chưa có điểm từng hoạt động'),
          for (final grade in entry.value) ...[
            const Divider(height: 24),
            Text(
              DemoDisplayNames.activity(grade.name),
              style: Theme.of(context).textTheme.titleSmall,
            ),
            const SizedBox(height: 8),
            Text(
              grade.scoreLabel,
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: 4),
            Wrap(children: [StatusChip(grade.gradingStatus)]),
            if (grade.feedback?.trim().isNotEmpty == true)
              DetailLine('Nhận xét', grade.feedback!),
          ],
        ];
        return _CourseSection(
          key: PageStorageKey('grades-${course.courseId}-${entry.key}'),
          title: gradeCategoryLabel(title),
          summary: '${entry.value.where((grade) => grade.isGraded).length}'
              ' / ${entry.value.length} hoạt động đã có điểm',
          initiallyExpanded: groups.length == 1 && entry.value.length <= 5,
          children: [
            Card(
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: details,
                ),
              ),
            ),
          ],
        );
      }),
    ];
  }

}

/// Collapsing a section keeps its contents reachable without a long mobile page.
class _CourseSection extends StatelessWidget {
  final String title, summary;
  final bool initiallyExpanded;
  final List<Widget> children;
  const _CourseSection({
    super.key,
    required this.title,
    required this.summary,
    required this.children,
    this.initiallyExpanded = false,
  });

  /// A section heading row (no outer card) so item cards are not nested in another frame.
  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      ExpansionTile(
        title: Text(
          title,
          style: Theme.of(context).textTheme.titleMedium,
        ),
        subtitle: Text(summary),
        initiallyExpanded: initiallyExpanded,
        tilePadding: const EdgeInsets.symmetric(horizontal: 4),
        expandedCrossAxisAlignment: CrossAxisAlignment.stretch,
        childrenPadding: const EdgeInsets.only(bottom: 8),
        children: children,
      ),
      const Divider(),
    ],
  );
}

class _CourseAttendanceTab extends StatefulWidget {
  final ApiService api;
  final int courseId;
  const _CourseAttendanceTab({required this.api, required this.courseId});

  @override
  State<_CourseAttendanceTab> createState() => _CourseAttendanceTabState();
}

class _CourseAttendanceTabState extends State<_CourseAttendanceTab>
    with AutomaticKeepAliveClientMixin {
  late Future<StudentAttendance?> _lms;
  late Future<MyAttendance> _app;

  @override
  bool get wantKeepAlive => true;

  @override
  void initState() {
    super.initState();
    _lms = widget.api.getStudentAttendance(courseId: widget.courseId);
    _app = widget.api.getMyAttendance();
  }

  Future<void> _refresh({bool lms = true, bool app = true}) async {
    setState(() {
      if (lms) _lms = widget.api.getStudentAttendance(courseId: widget.courseId);
      if (app) _app = widget.api.getMyAttendance();
    });
    // Each FutureBuilder reports its own error; the other source remains usable.
    await Future.wait([
      if (lms) _lms.then<void>((_) {}, onError: (Object _) {}),
      if (app) _app.then<void>((_) {}, onError: (Object _) {}),
    ]);
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    return RefreshIndicator(
      onRefresh: _refresh,
      child: CourseTabList(
        children: [
          _source<StudentAttendance?>(
            id: 'lms',
            title: 'Chuyên cần trên LMS',
            future: _lms,
            refresh: () => _refresh(app: false),
            children: _lmsAttendance,
          ),
          _source<MyAttendance>(
            id: 'app',
            title: 'Điểm danh trên ứng dụng',
            future: _app,
            refresh: () => _refresh(lms: false),
            children: _appAttendance,
          ),
        ],
      ),
    );
  }

  Widget _source<T>({
    required String id,
    required String title,
    required Future<T> future,
    required VoidCallback refresh,
    required List<Widget> Function(T) children,
  }) => FutureBuilder<T>(
    future: future,
    builder: (context, snapshot) {
      final loading = snapshot.connectionState != ConnectionState.done;
      return DetailCard(
        key: Key('attendance-source-$id'),
        title: title,
        trailing: IconButton(
          key: Key('attendance-refresh-$id'),
          tooltip: 'Cập nhật $title',
          onPressed: loading ? null : refresh,
          icon: const Icon(Icons.refresh),
        ),
        children: [
          if (loading)
            const Padding(
              padding: EdgeInsets.all(16),
              child: Center(child: CircularProgressIndicator()),
            )
          else if (snapshot.hasError) ...[
            Text('Chưa tải được ${title.toLowerCase()}. Vui lòng thử lại.'),
            Align(
              alignment: Alignment.centerLeft,
              child: OutlinedButton.icon(
                key: Key('attendance-retry-$id'),
                onPressed: refresh,
                icon: const Icon(Icons.refresh),
                label: const Text('Thử lại'),
              ),
            ),
          ] else
            ...children(snapshot.data as T),
        ],
      );
    },
  );

  List<Widget> _lmsAttendance(StudentAttendance? data) => data == null
      ? [Text(DataProfile.noAttendanceForCourse)]
      : [
              DetailLine(
                DataProfile.attendanceRate,
                detailValue(data.percentage, suffix: '%'),
              ),
              if (DataProfile.isReal)
                const Text('Điểm chuyên cần từ LMS; không phải tỷ lệ có mặt theo buổi.'),
              // Real export: no session tables, so no per-session breakdown is shown.
              if (!DataProfile.isReal) ...[
                DetailLine('Tổng số buổi', detailValue(data.totalSessions)),
                DetailLine('Có mặt', detailValue(data.present)),
                DetailLine('Đi trễ', detailValue(data.late)),
                if (data.excused != null)
                  DetailLine('Có phép', detailValue(data.excused)),
                DetailLine('Vắng', detailValue(data.absent)),
              ],
        ];

  List<Widget> _appAttendance(MyAttendance data) {
    if (!data.appAvailable) {
      return [const Text('Điểm danh trên ứng dụng hiện chưa khả dụng.')];
    }
    final courseAttendance = data.forCourse(widget.courseId);
    final stats = courseAttendance?.stats;
    final sessions = courseAttendance?.sessions ?? const <MySession>[];
    return [
      if (data.testData)
        const Text('Dữ liệu điểm danh thử nghiệm, chưa dùng để đánh giá.'),
      Container(
        key: const Key('my-attendance-app'),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (sessions.isEmpty)
              const Text('Chưa có buổi đã chốt cho học phần này.')
            else if (stats == null)
              const Text('Chưa có thống kê chuyên cần. Bạn vẫn có thể xem từng buổi bên dưới.')
            else ...[
              DetailLine('Tỷ lệ có mặt', detailValue(stats.rate, suffix: '%')),
              DetailLine('Buổi đã chốt được tính', '${stats.countedSessions}'),
              Text('Có mặt ${stats.present} · Đi trễ ${stats.late} · '
                  'Vắng có phép ${stats.excused} · Vắng ${stats.absent} · '
                  'Chưa ghi nhận ${stats.unmarked}'),
              const SizedBox(height: 8),
              const Text('Tỷ lệ tính từ lượt có mặt và đi trễ trên tổng lượt có mặt, đi trễ và vắng. Buổi chưa tới không được tính.'),
            ],
          ],
        ),
      ),
      if (sessions.isNotEmpty)
        _CourseSection(
          key: PageStorageKey('attendance-sessions-${widget.courseId}'),
          title: 'Lịch sử điểm danh',
          summary: '${sessions.length} buổi',
          initiallyExpanded: sessions.length <= 5,
          children: [
            for (final session in sessions)
              ListTile(
                key: Key('my-session-${session.sessionId}'),
                title: Text([
                  viDate(session.date),
                  ?session.startTime,
                  ?session.title,
                ].join(' · ')),
                subtitle: Text([
                  session.status?.label ?? 'Chưa ghi nhận',
                  if (!session.counted) 'Buổi chưa tới, chưa tính',
                ].join(' · ')),
              ),
          ],
        ),
    ];
  }
}
