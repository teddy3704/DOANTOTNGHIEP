// 21/11 — "Lớp tôi dạy" và điểm danh hai nguồn (LMS chỉ đọc / trên ứng dụng).

int _i(Object? v) => v is num ? v.toInt() : 0;
int? _io(Object? v) => v is num ? v.toInt() : null;
double? _d(Object? v) => v is num ? v.toDouble() : null;
String? _s(Object? v) => v?.toString();
List<Map<String, dynamic>> _maps(Object? v) =>
    v is List ? v.whereType<Map<String, dynamic>>().toList() : const [];
List<String> _strings(Object? v) =>
    v is List ? v.map((e) => e.toString()).toList() : const [];

/// Một lớp học phần (đơn vị luôn là courseId).
class TeachingClass {
  final int courseId, studentCount, coTeachers;
  final String name;
  final String? shortname, code, termKey, termSource, startDate, endDate;
  final String termLabel, dataScope;
  final bool termEstimated, inProgress;
  final List<String> roles;

  const TeachingClass({
    required this.courseId,
    required this.name,
    this.shortname,
    this.code,
    this.termKey,
    this.termLabel = 'Chưa xác định học kỳ',
    this.termSource,
    this.termEstimated = false,
    this.startDate,
    this.endDate,
    this.dataScope = 'DAY_DU',
    this.inProgress = false,
    this.roles = const [],
    this.studentCount = 0,
    this.coTeachers = 0,
  });

  factory TeachingClass.fromJson(Map<String, dynamic> j) => TeachingClass(
    courseId: _i(j['courseId']),
    name: _s(j['courseName']) ?? 'Lớp học phần',
    shortname: _s(j['courseShortname']),
    code: _s(j['courseCode']),
    termKey: _s(j['termKey']),
    termLabel: _s(j['termLabel']) ?? 'Chưa xác định học kỳ',
    termSource: _s(j['termSource']),
    termEstimated: j['termEstimated'] == true,
    startDate: _s(j['startDate']),
    endDate: _s(j['endDate']),
    dataScope: _s(j['dataScope']) ?? 'DAY_DU',
    inProgress: j['inProgress'] == true,
    roles: _strings(j['roles']),
    studentCount: _i(j['studentCount']),
    coTeachers: _i(j['coTeachers']),
  );

  /// Lớp ngoài bản xuất đầy đủ: chỉ có thông tin lớp, phân công và ghi danh.
  bool get rosterOnly => dataScope == 'CHI_GHI_DANH';

  String get termText =>
      termEstimated ? '$termLabel (ước theo ngày bắt đầu)' : termLabel;
}

class ClassGroup {
  final String key, label;
  final int classes, enrolments, uniqueStudents, rosterOnly;
  final bool estimatedTerm;
  const ClassGroup({
    required this.key,
    required this.label,
    this.classes = 0,
    this.enrolments = 0,
    this.uniqueStudents = 0,
    this.rosterOnly = 0,
    this.estimatedTerm = false,
  });
  factory ClassGroup.fromJson(Map<String, dynamic> j) => ClassGroup(
    key: _s(j['key']) ?? '',
    label: _s(j['label']) ?? '',
    classes: _i(j['classes']),
    enrolments: _i(j['enrolments']),
    uniqueStudents: _i(j['uniqueStudents']),
    rosterOnly: _i(j['rosterOnly']),
    estimatedTerm: j['estimatedTerm'] == true,
  );
}

class TermChip {
  final String key, label;
  final int classes;
  const TermChip(this.key, this.label, this.classes);
}

class ClassSummary {
  final String groupBy;
  final int classes,
      enrolments,
      uniqueStudents,
      fullData,
      rosterOnly,
      allClasses;
  final List<TermChip> terms;
  final List<ClassGroup> groups;
  const ClassSummary({
    this.groupBy = 'term',
    this.classes = 0,
    this.enrolments = 0,
    this.uniqueStudents = 0,
    this.fullData = 0,
    this.rosterOnly = 0,
    this.allClasses = 0,
    this.terms = const [],
    this.groups = const [],
  });
  factory ClassSummary.fromJson(Map<String, dynamic> j) {
    final t = j['totals'] is Map<String, dynamic>
        ? j['totals'] as Map<String, dynamic>
        : const <String, dynamic>{};
    return ClassSummary(
      groupBy: _s(j['groupBy']) ?? 'term',
      classes: _i(t['classes']),
      enrolments: _i(t['enrolments']),
      uniqueStudents: _i(t['uniqueStudents']),
      fullData: _i(t['fullData']),
      rosterOnly: _i(t['rosterOnly']),
      allClasses: _i(t['allClasses']),
      terms: [
        for (final m in _maps(j['terms']))
          TermChip(_s(m['key']) ?? '', _s(m['label']) ?? '', _i(m['classes'])),
      ],
      groups: _maps(j['groups']).map(ClassGroup.fromJson).toList(),
    );
  }
}

class ClassPage {
  final int total, offset;
  final List<TeachingClass> items;
  const ClassPage({
    required this.total,
    required this.offset,
    required this.items,
  });
  factory ClassPage.fromJson(Map<String, dynamic> j) => ClassPage(
    total: _i(j['total']),
    offset: _i(j['offset']),
    items: _maps(j['items']).map(TeachingClass.fromJson).toList(),
  );
  bool get hasMore => offset + items.length < total;
}

class RosterGroup {
  final String key, label;
  final int students;
  const RosterGroup(this.key, this.label, this.students);
}

class RosterStudent {
  final int userId;
  final String code;
  final List<String> enrolMethods;
  final String? level, topReason;
  final int? overdueTasks;
  final double? progress;
  const RosterStudent({
    required this.userId,
    required this.code,
    this.enrolMethods = const [],
    this.level,
    this.topReason,
    this.overdueTasks,
    this.progress,
  });
  factory RosterStudent.fromJson(Map<String, dynamic> j) => RosterStudent(
    userId: _i(j['userId']),
    code: _s(j['student_code']) ?? noStudentCode(_i(j['userId'])),
    enrolMethods: _strings(j['enrolMethods']),
    level: _s(j['level']),
    topReason: _s(j['topReason']),
    overdueTasks: _io(j['overdueTasks']),
    progress: _d(j['progress']),
  );
}

class RosterPage {
  final int classTotal, total, offset;
  final bool levelsComputed, searchDisabled;

  /// 27/11 (C5): học phần có nhóm sinh viên trên LMS (cho phép nhóm danh sách theo nhóm).
  final bool lmsGroups;
  final List<RosterGroup> groups;
  final List<RosterStudent> items;
  const RosterPage({
    this.classTotal = 0,
    this.total = 0,
    this.offset = 0,
    this.levelsComputed = false,
    this.searchDisabled = false,
    this.lmsGroups = false,
    this.groups = const [],
    this.items = const [],
  });
  factory RosterPage.fromJson(Map<String, dynamic> j) => RosterPage(
    classTotal: _i(j['classTotal']),
    total: _i(j['total']),
    offset: _i(j['offset']),
    levelsComputed: j['levelsComputed'] == true,
    searchDisabled: j['searchDisabled'] == true,
    lmsGroups: j['lmsGroups'] == true,
    groups: [
      for (final g in _maps(j['groups']))
        RosterGroup(
          _s(g['key']) ?? '',
          _s(g['label']) ?? '',
          _i(g['students']),
        ),
    ],
    items: _maps(j['items']).map(RosterStudent.fromJson).toList(),
  );
}

/// Điểm danh trên LMS (chỉ đọc). Bản xuất thật chỉ có điểm của mục điểm danh, không có buổi.
class LmsAttendance {
  final String kind; // SESSIONS | GRADE_ONLY | NONE
  final int studentsWithGrade, lmsSessions;
  final double? meanPercent;
  final String source;
  const LmsAttendance({
    this.kind = 'NONE',
    this.studentsWithGrade = 0,
    this.lmsSessions = 0,
    this.meanPercent,
    this.source = '',
  });
  factory LmsAttendance.fromJson(Object? v) {
    if (v is! Map<String, dynamic>) return const LmsAttendance();
    return LmsAttendance(
      kind: _s(v['kind']) ?? 'NONE',
      studentsWithGrade: _i(v['studentsWithGrade']),
      lmsSessions: _i(v['lmsSessions']),
      meanPercent: _d(v['meanPercent']),
      source: _s(v['source']) ?? '',
    );
  }
}

enum AttendanceStatus {
  present('PRESENT', 'Có mặt', 'C'),
  late('LATE', 'Đi trễ', 'T'),
  excused('EXCUSED', 'Vắng có phép', 'P'),
  absent('ABSENT', 'Vắng', 'V');

  final String code, label, short;
  const AttendanceStatus(this.code, this.label, this.short);

  static AttendanceStatus? parse(Object? v) {
    for (final s in values) {
      if (s.code == v) return s;
    }
    return null;
  }
}

class AttendanceCounts {
  final int total, present, late, excused, absent, unmarked;
  const AttendanceCounts({
    this.total = 0,
    this.present = 0,
    this.late = 0,
    this.excused = 0,
    this.absent = 0,
    this.unmarked = 0,
  });
  factory AttendanceCounts.fromJson(Object? v) {
    if (v is! Map<String, dynamic>) return const AttendanceCounts();
    return AttendanceCounts(
      total: _i(v['total']),
      present: _i(v['present']),
      late: _i(v['late']),
      excused: _i(v['excused']),
      absent: _i(v['absent']),
      unmarked: _i(v['unmarked']),
    );
  }
}

/// Tỷ lệ có mặt = (Có mặt + Đi trễ) / (Có mặt + Đi trễ + Vắng); null khi chưa có lượt tính được.
class AttendanceStats {
  final int countedSessions, present, late, excused, absent, unmarked;
  final int numerator, denominator;
  final double? rate;
  const AttendanceStats({
    this.countedSessions = 0,
    this.present = 0,
    this.late = 0,
    this.excused = 0,
    this.absent = 0,
    this.unmarked = 0,
    this.numerator = 0,
    this.denominator = 0,
    this.rate,
  });
  factory AttendanceStats.fromJson(Object? v) {
    if (v is! Map<String, dynamic>) return const AttendanceStats();
    return AttendanceStats(
      countedSessions: _i(v['countedSessions']),
      present: _i(v['present']),
      late: _i(v['late']),
      excused: _i(v['excused']),
      absent: _i(v['absent']),
      unmarked: _i(v['unmarked']),
      numerator: _i(v['rateNumerator']),
      denominator: _i(v['rateDenominator']),
      rate: _d(v['attendanceRate']),
    );
  }
}

class AppAttendanceSession {
  final int sessionId, courseId, version, roster, marked, unmarked;
  final int present, late, excused, absent;
  final String? title, startTime, cancelReason;
  final String date, status, timezone;
  final bool isTest, future, createdByMe;
  const AppAttendanceSession({
    required this.sessionId,
    required this.courseId,
    required this.date,
    required this.status,
    this.version = 1,
    this.title,
    this.startTime,
    this.timezone = 'Asia/Ho_Chi_Minh',
    this.present = 0,
    this.late = 0,
    this.excused = 0,
    this.absent = 0,
    this.isTest = false,
    this.future = false,
    this.createdByMe = false,
    this.cancelReason,
    this.roster = 0,
    this.marked = 0,
    this.unmarked = 0,
  });
  factory AppAttendanceSession.fromJson(Map<String, dynamic> j) =>
      AppAttendanceSession(
        sessionId: _i(j['sessionId']),
        courseId: _i(j['courseId']),
        date: _s(j['date']) ?? '',
        status: _s(j['status']) ?? 'DRAFT',
        version: _i(j['version']),
        title: _s(j['title']),
        startTime: _s(j['startTime']),
        timezone: _s(j['timezone']) ?? 'Asia/Ho_Chi_Minh',
        isTest: j['isTest'] == true,
        future: j['future'] == true,
        createdByMe: j['createdByMe'] == true,
        cancelReason: _s(j['cancelReason']),
        roster: _i(j['roster']),
        marked: _i(j['marked']),
        unmarked: _i(j['unmarked']),
        present: _i(j['present']),
        late: _i(j['late']),
        excused: _i(j['excused']),
        absent: _i(j['absent']),
      );

  bool get draft => status == 'DRAFT';
  bool get finalised => status == 'FINAL';
  bool get cancelled => status == 'CANCELLED';
  String get statusLabel => switch (status) {
    'FINAL' => 'Đã chốt',
    'CANCELLED' => 'Đã hủy',
    _ => 'Nháp',
  };
}

class ClassAttendance {
  final LmsAttendance lms;
  final bool appAvailable, testData;
  final List<AppAttendanceSession> sessions;
  final AttendanceStats stats;
  const ClassAttendance({
    this.lms = const LmsAttendance(),
    this.appAvailable = false,
    this.testData = false,
    this.sessions = const [],
    this.stats = const AttendanceStats(),
  });
  factory ClassAttendance.fromJson(Map<String, dynamic> j) {
    final app = j['app'] is Map<String, dynamic>
        ? j['app'] as Map<String, dynamic>
        : const <String, dynamic>{};
    return ClassAttendance(
      lms: LmsAttendance.fromJson(j['lms']),
      appAvailable: app['available'] == true,
      testData: app['testData'] == true,
      sessions: _maps(
        app['sessions'],
      ).map(AppAttendanceSession.fromJson).toList(),
      stats: AttendanceStats.fromJson(app['stats']),
    );
  }
}

/// 01/12 — tổng hợp chuyên cần từng sinh viên của lớp (dữ liệu điểm danh từ Portal đào tạo, chỉ xem).
enum AttendanceGroup {
  frequentAbsent('FREQUENT_ABSENT', 'Vắng nhiều'),
  normal('NORMAL', 'Bình thường'),
  regular('REGULAR', 'Đi học đều'),
  noData('NO_DATA', 'Chưa có buổi');

  final String code, label;
  const AttendanceGroup(this.code, this.label);
  static AttendanceGroup parse(Object? v) =>
      values.firstWhere((g) => g.code == v, orElse: () => noData);
}

class AttendanceSummaryRow {
  final int userId;
  final String code;
  final AttendanceStats stats;
  final AttendanceGroup group;
  const AttendanceSummaryRow({
    required this.userId,
    required this.code,
    required this.stats,
    required this.group,
  });
  factory AttendanceSummaryRow.fromJson(Map<String, dynamic> j) =>
      AttendanceSummaryRow(
        userId: _i(j['userId']),
        code: _s(j['student_code']) ?? noStudentCode(_i(j['userId'])),
        stats: AttendanceStats.fromJson(j),
        group: AttendanceGroup.parse(j['group']),
      );
}

class AttendanceSummary {
  final int countedSessions;
  final double regularMinRate, frequentAbsentMaxRate;
  final int regularMaxAbsent, frequentAbsentMin;
  final Map<AttendanceGroup, int> groups;
  final List<AttendanceSummaryRow> students;
  const AttendanceSummary({
    this.countedSessions = 0,
    this.regularMinRate = 90,
    this.frequentAbsentMaxRate = 80,
    this.regularMaxAbsent = 1,
    this.frequentAbsentMin = 3,
    this.groups = const {},
    this.students = const [],
  });
  factory AttendanceSummary.fromJson(Map<String, dynamic> j) {
    final g = j['groups'] is Map ? j['groups'] as Map : const {};
    return AttendanceSummary(
      countedSessions: _i(j['countedSessions']),
      regularMinRate: _d(j['regularMinRate']) ?? 90,
      frequentAbsentMaxRate: _d(j['frequentAbsentMaxRate']) ?? 80,
      regularMaxAbsent: _i(j['regularMaxAbsent']),
      frequentAbsentMin: _i(j['frequentAbsentMin']),
      groups: {for (final x in AttendanceGroup.values) x: _i(g[x.code])},
      students: [
        for (final r
            in (j['students'] is List ? j['students'] as List : const []))
          if (r is Map<String, dynamic>) AttendanceSummaryRow.fromJson(r),
      ],
    );
  }
}

class AttendanceRecord {
  final int userId;
  final String code;
  final AttendanceStatus? status;
  const AttendanceRecord({
    required this.userId,
    required this.code,
    this.status,
  });
  factory AttendanceRecord.fromJson(Map<String, dynamic> j) => AttendanceRecord(
    userId: _i(j['userId']),
    code: _s(j['student_code']) ?? noStudentCode(_i(j['userId'])),
    status: AttendanceStatus.parse(j['status']),
  );
}

class SessionPage {
  final AppAttendanceSession session;
  final AttendanceCounts counts;
  final int total, offset, rosterAdded, rosterRemoved;
  final bool searchDisabled;
  final List<AttendanceRecord> items;
  const SessionPage({
    required this.session,
    this.counts = const AttendanceCounts(),
    this.total = 0,
    this.offset = 0,
    this.rosterAdded = 0,
    this.rosterRemoved = 0,
    this.searchDisabled = false,
    this.items = const [],
  });
  factory SessionPage.fromJson(Map<String, dynamic> j) {
    final drift = j['rosterDrift'] is Map<String, dynamic>
        ? j['rosterDrift'] as Map<String, dynamic>
        : const <String, dynamic>{};
    return SessionPage(
      session: AppAttendanceSession.fromJson(
        j['session'] is Map<String, dynamic>
            ? j['session'] as Map<String, dynamic>
            : const <String, dynamic>{},
      ),
      counts: AttendanceCounts.fromJson(j['counts']),
      total: _i(j['total']),
      offset: _i(j['offset']),
      rosterAdded: _i(drift['added']),
      rosterRemoved: _i(drift['removed']),
      searchDisabled: j['searchDisabled'] == true,
      items: _maps(j['items']).map(AttendanceRecord.fromJson).toList(),
    );
  }
}

/// Kết quả một lệnh ghi (lưu, chốt, hủy, đánh dấu hàng loạt).
class AttendanceWrite {
  final AppAttendanceSession session;
  final AttendanceCounts counts;
  final int changed;
  final bool replayed;
  const AttendanceWrite({
    required this.session,
    this.counts = const AttendanceCounts(),
    this.changed = 0,
    this.replayed = false,
  });
  factory AttendanceWrite.fromJson(Map<String, dynamic> j) => AttendanceWrite(
    session: AppAttendanceSession.fromJson(
      j['session'] is Map<String, dynamic>
          ? j['session'] as Map<String, dynamic>
          : const <String, dynamic>{},
    ),
    counts: AttendanceCounts.fromJson(j['counts']),
    changed: _i(j['changed']),
    replayed: j['replayed'] == true,
  );
}

class AuditEntry {
  final String action, at;
  final String? reason;
  final bool byMe;
  final List<({String code, String? before, String? after})> changes;
  const AuditEntry({
    required this.action,
    required this.at,
    this.reason,
    this.byMe = false,
    this.changes = const [],
  });
  factory AuditEntry.fromJson(Map<String, dynamic> j) => AuditEntry(
    action: _s(j['action']) ?? '',
    at: _s(j['at']) ?? '',
    reason: _s(j['reason']),
    byMe: j['byMe'] == true,
    changes: [
      for (final c in _maps(j['changes']))
        (
          code:
              _s(c['student_code']) ??
              (c['userId'] == null
                  ? 'Không có MSSV'
                  : noStudentCode(_i(c['userId']))),
          before: _s(c['before']),
          after: _s(c['after']),
        ),
    ],
  );

  String get actionLabel => switch (action) {
    'CREATE' => 'Tạo buổi',
    'SAVE' => 'Lưu nháp',
    'BULK' => 'Đánh dấu hàng loạt',
    'FINALIZE' => 'Chốt buổi',
    'EDIT_FINAL' => 'Sửa sau khi chốt',
    'CANCEL' => 'Hủy buổi',
    _ => action,
  };
}

/// Điểm danh của chính sinh viên ở một lớp.
class MyCourseAttendance {
  final int courseId;
  final String courseName;
  final LmsGradeAttendance? lms;
  final AttendanceStats? stats;
  final List<MySession> sessions;
  const MyCourseAttendance({
    required this.courseId,
    required this.courseName,
    this.lms,
    this.stats,
    this.sessions = const [],
  });
  factory MyCourseAttendance.fromJson(Map<String, dynamic> j) =>
      MyCourseAttendance(
        courseId: _i(j['courseId']),
        courseName: _s(j['courseName']) ?? 'Học phần',
        lms: j['lms'] is Map<String, dynamic>
            ? LmsGradeAttendance.fromJson(j['lms'] as Map<String, dynamic>)
            : null,
        stats: j['stats'] is Map<String, dynamic>
            ? AttendanceStats.fromJson(j['stats'])
            : null,
        sessions: _maps(j['sessions']).map(MySession.fromJson).toList(),
      );
}

class LmsGradeAttendance {
  final String? itemName;
  final double? percent;
  final String source;
  const LmsGradeAttendance({this.itemName, this.percent, this.source = ''});
  factory LmsGradeAttendance.fromJson(Map<String, dynamic> j) =>
      LmsGradeAttendance(
        itemName: _s(j['itemName']),
        percent: _d(j['percent']),
        source: _s(j['source']) ?? '',
      );
}

class MySession {
  final int sessionId;
  final String date;
  final String? title, startTime;
  final AttendanceStatus? status;
  final bool counted;
  const MySession({
    required this.sessionId,
    required this.date,
    this.title,
    this.startTime,
    this.status,
    this.counted = true,
  });
  factory MySession.fromJson(Map<String, dynamic> j) => MySession(
    sessionId: _i(j['sessionId']),
    date: _s(j['date']) ?? '',
    title: _s(j['title']),
    startTime: _s(j['startTime']),
    status: AttendanceStatus.parse(j['status']),
    counted: j['counted'] != false,
  );
}

class MyAttendance {
  final bool appAvailable, testData;
  final List<MyCourseAttendance> courses;
  const MyAttendance({
    this.appAvailable = false,
    this.testData = false,
    this.courses = const [],
  });
  factory MyAttendance.fromJson(Map<String, dynamic> j) => MyAttendance(
    appAvailable: j['appAvailable'] == true,
    testData: j['testData'] == true,
    courses: _maps(j['courses']).map(MyCourseAttendance.fromJson).toList(),
  );

  MyCourseAttendance? forCourse(int courseId) {
    for (final c in courses) {
      if (c.courseId == courseId) return c;
    }
    return null;
  }
}

/// Nhãn cho sinh viên mà dữ liệu nguồn không có MSSV: kèm ID tài khoản LMS để các dòng vẫn phân biệt được.
/// Không tạo hay đoán mã (tên đăng nhập không phải dạng mã số).
String noStudentCode(int userId) => 'Không có MSSV · ID LMS $userId';

/// "dd/MM/yyyy" từ "yyyy-MM-dd" (không đổi múi giờ: ngày buổi là ngày lịch ở Việt Nam).
String viDate(String iso) {
  final p = iso.split('-');
  return p.length == 3 ? '${p[2]}/${p[1]}/${p[0]}' : iso;
}
