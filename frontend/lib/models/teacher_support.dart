import 'learning_health.dart';

int _i(Object? v) => v is num ? v.toInt() : 0;
List<Map<String, dynamic>> _maps(Object? v) =>
    v is List ? v.whereType<Map<String, dynamic>>().toList() : const [];

/// Một bài chưa xong đang ảnh hưởng đến mức cảnh báo.
class SupportTask {
  final String title, type;
  final int? dueTime, overdueDays;
  final bool overdue;
  const SupportTask({
    required this.title,
    required this.type,
    this.dueTime,
    this.overdueDays,
    this.overdue = false,
  });
  factory SupportTask.fromJson(Map<String, dynamic> j) => SupportTask(
    title: j['title']?.toString() ?? 'Bài',
    type: j['type']?.toString() ?? '',
    dueTime: j['dueTime'] is num ? (j['dueTime'] as num).toInt() : null,
    overdueDays: j['overdueDays'] is num
        ? (j['overdueDays'] as num).toInt()
        : null,
    overdue: j['status'] == 'OVERDUE',
  );
}

/// TINH-GON 2.3: một sinh viên cần theo dõi (tên đã ẩn danh trên dữ liệu thật) ở một khóa.
class SupportStudent {
  final int userId, courseId, score, courseCount;
  final String name, courseName;
  final String? courseShortname;
  final List<SupportTask> tasks;
  final List<String> suggestions;

  /// Mọi khóa sinh viên này có nguy cơ, khóa nặng nhất đầu tiên (chỉ có ở dòng đã gộp).
  final List<SupportStudent> courseDetails;
  final HealthLevel? level;
  final List<HealthReason> reasons;
  final HealthMetrics metrics;
  final List<HealthImprovement> improvements;

  const SupportStudent({
    required this.userId,
    required this.courseId,
    required this.score,
    required this.name,
    required this.courseName,
    required this.level,
    this.courseShortname,
    this.courseCount = 1,
    this.tasks = const [],
    this.suggestions = const [],
    this.courseDetails = const [],
    this.reasons = const [],
    this.metrics = const HealthMetrics(),
    this.improvements = const [],
  });

  factory SupportStudent.fromJson(Map<String, dynamic> j) => SupportStudent(
    userId: _i(j['userid']),
    courseId: _i(j['courseId']),
    score: _i(j['score']),
    name: j['fullname']?.toString() ?? 'Sinh viên',
    courseName: j['courseName']?.toString() ?? 'Học phần',
    level: HealthLevel.parse(j['level']),
    courseShortname: j['courseShortname']?.toString(),
    courseCount: j['courseCount'] is num
        ? (j['courseCount'] as num).toInt()
        : 1,
    tasks: _maps(j['tasks']).map(SupportTask.fromJson).toList(),
    suggestions: [
      for (final s in _maps(j['suggestions']))
        if (s['text'] != null) s['text'].toString(),
    ],
    courseDetails: _maps(
      j['courseDetails'],
    ).map(SupportStudent.fromJson).toList(),
    reasons: _maps(j['reasons']).map(HealthReason.fromJson).toList(),
    metrics: HealthMetrics.fromJson(j['metrics']),
    improvements: _maps(
      j['improvements'],
    ).map(HealthImprovement.fromJson).toList(),
  );

  /// Nhãn hiển thị: MSSV, "SV nn" (trình chiếu) hoặc "Thiếu MSSV" — đã do máy chủ quyết định.
  String get label => name;

  /// Tên học phần cho một dòng danh sách. 14/11: dùng tên đầy đủ như ở màn chi tiết (tên ngắn trên LMS như "DPctk47"
  /// khó hiểu); tên ngắn chỉ dùng khi thiếu tên.
  String get courseLabel =>
      courseName.trim().isNotEmpty ? courseName : (courseShortname ?? '');

  /// Lý do nặng nhất, để hiện một dòng trong danh sách.
  String get topReason {
    if (reasons.isEmpty) return 'Không có dấu hiệu';
    final sorted = [...reasons]..sort((a, b) => b.points.compareTo(a.points));
    return sorted.first.label;
  }
}

class SupportCourse {
  final int courseId, studentCount, flagged;
  final String courseName;
  final String? shortname;
  const SupportCourse({
    required this.courseId,
    required this.courseName,
    required this.studentCount,
    required this.flagged,
    this.shortname,
  });
  factory SupportCourse.fromJson(Map<String, dynamic> j) => SupportCourse(
    courseId: _i(j['courseId']),
    courseName: j['courseName']?.toString() ?? 'Học phần',
    shortname: j['courseShortname']?.toString(),
    studentCount: _i(j['studentCount']),
    flagged: _i(j['flagged']),
  );
}

class TeacherSupport {
  final HealthThresholds thresholds;
  final List<SupportCourse> courses;
  final List<SupportStudent> students;

  /// 21/11 (lọc ở máy chủ): ALL = mức tổng hợp xuyên lớp, COURSE = mức của đúng một lớp; null = phản hồi cũ.
  final String? scope;

  /// Tổng của phạm vi (không phải của trang): sinh viên, Đỏ, Vàng, số lớp có sinh viên cần hỗ trợ.
  final SupportTotals? totals;

  /// Số dòng của tập đã lọc (mức, MSSV); students chỉ là một trang của tập này.
  final int? total;
  const TeacherSupport({
    required this.thresholds,
    required this.courses,
    required this.students,
    this.scope,
    this.totals,
    this.total,
  });
  factory TeacherSupport.fromJson(Map<String, dynamic> j) => TeacherSupport(
    thresholds: HealthThresholds.fromJson(j['thresholds']),
    courses: _maps(j['courses']).map(SupportCourse.fromJson).toList(),
    students: _maps(j['students']).map(SupportStudent.fromJson).toList(),
    scope: j['scope']?.toString(),
    totals: j['totals'] is Map<String, dynamic>
        ? SupportTotals.fromJson(j['totals'] as Map<String, dynamic>)
        : null,
    total: j['total'] is num ? (j['total'] as num).toInt() : null,
  );
}

class SupportTotals {
  final int students, red, yellow, courses;
  const SupportTotals({
    this.students = 0,
    this.red = 0,
    this.yellow = 0,
    this.courses = 0,
  });
  factory SupportTotals.fromJson(Map<String, dynamic> j) => SupportTotals(
    students: _i(j['students']),
    red: _i(j['red']),
    yellow: _i(j['yellow']),
    courses: _i(j['courses']),
  );
}
