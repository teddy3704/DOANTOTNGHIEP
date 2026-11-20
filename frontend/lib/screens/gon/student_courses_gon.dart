import 'package:flutter/material.dart';

import '../../core/display_text.dart';
import '../../models/student_course.dart';
import '../../models/student_terms.dart';
import '../../services/api_exception.dart';
import '../../services/api_service.dart';
import '../../widgets/learning_widgets.dart';
import '../student/student_course_detail_screen.dart';
import '../student/student_task_center_screen.dart';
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

/// Nhóm học phần theo học kỳ (thuần, có test): học kỳ có đánh dấu hiện tại trước, rồi theo thứ tự máy chủ
/// (mới → cũ); học phần không thuộc học kỳ nào ở nhóm "Chưa xác định học kỳ" cuối. Mỗi học phần một lần.
List<CourseTermGroup> groupCoursesByTerm(
  List<StudentCourse> courses,
  StudentTerms? terms,
) {
  final byId = {for (final c in courses) c.courseId: c};
  final used = <int>{};
  final out = <CourseTermGroup>[];
  for (final t in terms?.terms ?? const <StudyTerm>[]) {
    final list = <StudentCourse>[];
    for (final tc in t.courses) {
      final id = tc.lmsCourseId;
      if (id != null && byId.containsKey(id) && used.add(id)) {
        list.add(byId[id]!);
      }
    }
    if (list.isNotEmpty) {
      out.add(CourseTermGroup(t.key, t.label, t.current, list));
    }
  }
  final rest = [
    for (final c in courses)
      if (!used.contains(c.courseId)) c,
  ];
  if (rest.isNotEmpty) {
    out.add(CourseTermGroup('_none', 'Chưa xác định học kỳ', false, rest));
  }
  out.sort((a, b) => (b.current ? 1 : 0).compareTo(a.current ? 1 : 0));
  return out;
}

class CoursesGonTab extends StatefulWidget {
  final ApiService api;
  final UnreadCounter unread;
  const CoursesGonTab({super.key, required this.api, required this.unread});

  @override
  State<CoursesGonTab> createState() => _CoursesGonTabState();
}

class _CoursesGonTabState extends State<CoursesGonTab> {
  late Future<(List<StudentCourse>, StudentTerms?)> _future = _load();

  Future<(List<StudentCourse>, StudentTerms?)> _load() async {
    final courses = await widget.api.getStudentCourses();
    StudentTerms? terms;
    try {
      terms = await widget.api.getStudentTerms();
    } catch (e) {
      // Học kỳ là phụ: lỗi thì vẫn hiện danh sách học phần (nhóm "Chưa xác định học kỳ").
      debugPrint('Học phần: học kỳ không tải được: $e');
    }
    return (courses, terms);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      leading: StudentAccountScope.button(context),
      title: const Text('Học phần'),
      actions: [NotificationBell(counter: widget.unread)],
    ),
    body: FutureBuilder<(List<StudentCourse>, StudentTerms?)>(
      future: _future,
      builder: (context, snap) {
        if (snap.connectionState != ConnectionState.done) {
          return const Center(child: CircularProgressIndicator());
        }
        if (snap.hasError) {
          return Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(apiErrorMessage(snap.error!)),
                const SizedBox(height: 8),
                OutlinedButton(
                  onPressed: () => setState(() {
                    _future = _load();
                  }),
                  child: const Text('Thử lại'),
                ),
              ],
            ),
          );
        }
        final (courses, terms) = snap.data!;
        if (courses.isEmpty) {
          return const Center(
            child: EmptyState('Bạn chưa có học phần trên LMS'),
          );
        }
        final groups = groupCoursesByTerm(courses, terms);
        return RefreshIndicator(
          onRefresh: () async {
            setState(() {
              _future = _load();
            });
            await _future;
          },
          child: ListView.builder(
            key: const PageStorageKey('student-courses'),
            itemCount: groups.length,
            itemBuilder: (context, i) {
              final g = groups[i];
              return ExpansionTile(
                key: PageStorageKey('term-${g.key}'),
                initiallyExpanded: g.current || i == 0,
                title: Text(g.current ? '${g.label} · đang học' : g.label),
                subtitle: Text('${g.courses.length} học phần'),
                children: [
                  for (final c in g.courses)
                    ListTile(
                      key: Key('student-course-${c.courseId}'),
                      title: Text(
                        DemoDisplayNames.course(c.courseName),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                      subtitle: Text(
                        [
                          if (c.progressPercentage != null)
                            'Tiến độ ${c.progressPercentage!.round()}%',
                          if ((c.overdueTasks ?? 0) > 0)
                            '${c.overdueTasks} bài quá hạn',
                          if ((c.pendingTasks ?? 0) > 0)
                            '${c.pendingTasks} việc chưa đến hạn',
                        ].join(' · '),
                      ),
                      trailing: const Icon(Icons.chevron_right),
                      onTap: () => Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => StudentCourseDetailScreen(
                            course: c,
                            apiService: widget.api,
                          ),
                        ),
                      ),
                    ),
                ],
              );
            },
          ),
        );
      },
    ),
  );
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
