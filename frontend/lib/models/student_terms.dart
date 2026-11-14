import 'learning_health.dart';

int? _i(Object? v) => v is num ? v.toInt() : null;
double? _d(Object? v) => v is num ? v.toDouble() : null;
List<Map<String, dynamic>> _maps(Object? v) =>
    v is List ? v.whereType<Map<String, dynamic>>().toList() : const [];

/// HỌC KỲ: nguồn của một dòng học phần (ghép ở máy chủ).
enum TermSource { both, portalOnly, lmsOnly }

/// HỌC KỲ: trạng thái của một học phần trong học kỳ.
enum TermCourseStatus {
  inProgress,
  scored,
  failed,
  notGpa,
  lmsOnly,
  lmsNoGrades,
}

class TermCourse {
  final String? code;
  final String name;
  final int? credits;
  final TermCourseStatus status;
  final double? score10, score4;
  final String? letter;
  final TermSource source;
  final bool notInPortal;

  /// Lớp của khoa khác (chỉ có thông tin lớp và ghi danh, chưa có điểm trong dữ liệu): không mở Điểm cần đạt.
  final bool lmsNoGrades;

  /// Học kỳ của lớp này suy từ ngày bắt đầu (lớp khoa khác, bản xuất không có danh mục).
  final bool termFromStartDate;
  final int? lmsCourseId;
  final HealthLevel? level;
  final String? reason;

  const TermCourse({
    required this.name,
    required this.status,
    required this.source,
    this.code,
    this.credits,
    this.score10,
    this.score4,
    this.letter,
    this.notInPortal = false,
    this.lmsNoGrades = false,
    this.termFromStartDate = false,
    this.lmsCourseId,
    this.level,
    this.reason,
  });

  factory TermCourse.fromJson(Map<String, dynamic> j) => TermCourse(
    code: j['code']?.toString(),
    name: j['name']?.toString() ?? 'Học phần',
    credits: _i(j['credits']),
    status: switch (j['status']) {
      'IN_PROGRESS' => TermCourseStatus.inProgress,
      'FAILED' => TermCourseStatus.failed,
      'NOT_GPA' => TermCourseStatus.notGpa,
      'LMS_ONLY' => TermCourseStatus.lmsOnly,
      'LMS_NO_GRADES' => TermCourseStatus.lmsNoGrades,
      _ => TermCourseStatus.scored,
    },
    score10: _d(j['score10']),
    score4: _d(j['score4']),
    letter: j['letter']?.toString(),
    source: switch (j['source']) {
      'BOTH' => TermSource.both,
      'LMS_ONLY' => TermSource.lmsOnly,
      _ => TermSource.portalOnly,
    },
    notInPortal: j['notInPortal'] == true,
    lmsNoGrades: j['lmsNoGrades'] == true,
    termFromStartDate: j['termFromStartDate'] == true,
    lmsCourseId: j['lmsNoGrades'] == true ? null : _i(j['lmsCourseId']),
    level: HealthLevel.parse(j['level']),
    reason: j['reason']?.toString(),
  );

  bool get hasLms => lmsCourseId != null;
}

class TermSummary {
  final int courses, credits, inProgress, lmsOnly;
  final double? gpa4, gpa10;
  const TermSummary({
    this.courses = 0,
    this.credits = 0,
    this.inProgress = 0,
    this.lmsOnly = 0,
    this.gpa4,
    this.gpa10,
  });
  factory TermSummary.fromJson(Object? v) {
    if (v is! Map) return const TermSummary();
    return TermSummary(
      courses: _i(v['courses']) ?? 0,
      credits: _i(v['credits']) ?? 0,
      inProgress: _i(v['inProgress']) ?? 0,
      lmsOnly: _i(v['lmsOnly']) ?? 0,
      gpa4: _d(v['gpa4']),
      gpa10: _d(v['gpa10']),
    );
  }
}

class StudyTerm {
  final String key, label;
  final bool current;
  final TermSummary summary;
  final List<TermCourse> courses;
  const StudyTerm({
    required this.key,
    required this.label,
    required this.current,
    required this.summary,
    required this.courses,
  });
  factory StudyTerm.fromJson(Map<String, dynamic> j) => StudyTerm(
    key: j['key']?.toString() ?? '',
    label: j['label']?.toString() ?? '',
    current: j['current'] == true,
    summary: TermSummary.fromJson(j['summary']),
    courses: _maps(j['courses']).map(TermCourse.fromJson).toList(),
  );
}

class StudentTerms {
  final bool complete;
  final String? note, currentTerm;
  final List<StudyTerm> terms;
  const StudentTerms({
    required this.complete,
    required this.terms,
    this.note,
    this.currentTerm,
  });
  factory StudentTerms.fromJson(Map<String, dynamic> j) => StudentTerms(
    complete: j['complete'] == true,
    note: j['note']?.toString(),
    currentTerm: j['currentTerm']?.toString(),
    terms: _maps(j['terms']).map(StudyTerm.fromJson).toList(),
  );

  /// Học kỳ mặc định: học kỳ hiện tại, nếu không có thì học kỳ mới nhất.
  StudyTerm? get defaultTerm {
    if (terms.isEmpty) return null;
    return terms.firstWhere((t) => t.current, orElse: () => terms.first);
  }
}
