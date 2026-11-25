/// 23/11 (E): progress of a teacher's classes in one scope, kept in three coverage groups
/// (GET /dev/teachers/{id}/classes/comparison).
library;

int _i(Object? v) => v is num ? v.toInt() : 0;

class ComparisonOption {
  final String key, label;
  final int classes;
  const ComparisonOption(this.key, this.label, this.classes);

  static List<ComparisonOption> list(Object? v) => [
    if (v is List)
      for (final e in v.whereType<Map>())
        ComparisonOption('${e['key']}', '${e['label']}', _i(e['classes'])),
  ];
}

class ClassProgressRow {
  final int courseId;
  final String name;
  final String? code;
  final String termLabel;
  final bool termEstimated;
  final String dataScope;
  final int roster, withProgress, trackedActivities;

  /// Null for classes without progress data (never shown as 0).
  final double? averageProgress, coverage;
  final int allDone, atLeastHalf, belowHalf;

  /// ROSTER_ONLY · NO_GRADED_ACTIVITY · NO_STUDENT_DATA (noData group only).
  final String? reason;

  const ClassProgressRow({
    required this.courseId,
    required this.name,
    required this.termLabel,
    required this.dataScope,
    required this.roster,
    required this.withProgress,
    required this.trackedActivities,
    this.code,
    this.termEstimated = false,
    this.averageProgress,
    this.coverage,
    this.allDone = 0,
    this.atLeastHalf = 0,
    this.belowHalf = 0,
    this.reason,
  });

  factory ClassProgressRow.fromJson(Map<String, dynamic> j) => ClassProgressRow(
    courseId: _i(j['courseId']),
    name: j['courseName']?.toString() ?? 'Lớp ${j['courseId']}',
    code: j['courseCode']?.toString(),
    termLabel: j['termLabel']?.toString() ?? 'Chưa xác định học kỳ',
    termEstimated: j['termEstimated'] == true,
    dataScope: j['dataScope']?.toString() ?? 'DAY_DU',
    roster: _i(j['roster']),
    withProgress: _i(j['withProgress']),
    trackedActivities: _i(j['trackedActivities']),
    averageProgress: (j['averageProgress'] as num?)?.toDouble(),
    coverage: (j['coverage'] as num?)?.toDouble(),
    allDone: _i(j['allDone']),
    atLeastHalf: _i(j['atLeastHalf']),
    belowHalf: _i(j['belowHalf']),
    reason: j['reason']?.toString(),
  );

  String get reasonLabel => switch (reason) {
    'ROSTER_ONLY' => 'Chỉ có danh sách ghi danh, không có hoạt động',
    'NO_GRADED_ACTIVITY' => 'Không có hoạt động có chấm điểm',
    'NO_STUDENT_DATA' => 'Chưa sinh viên nào có số liệu',
    _ => 'Chưa có dữ liệu tiến độ',
  };
}

class ClassComparison {
  final String term, subject;
  final List<ComparisonOption> terms, subjects;
  final int minCoverage;
  final DateTime? dataAsOf;
  final String basis;
  final List<ClassProgressRow> comparable, lowCoverage, noData;

  const ClassComparison({
    required this.term,
    required this.subject,
    required this.terms,
    required this.subjects,
    required this.minCoverage,
    required this.basis,
    required this.comparable,
    required this.lowCoverage,
    required this.noData,
    this.dataAsOf,
  });

  int get total => comparable.length + lowCoverage.length + noData.length;

  factory ClassComparison.fromJson(Map<String, dynamic> j) {
    List<ClassProgressRow> rows(Object? v) => [
      if (v is List)
        for (final e in v.whereType<Map<String, dynamic>>())
          ClassProgressRow.fromJson(e),
    ];
    final asOf = j['dataAsOf'];
    return ClassComparison(
      term: j['term']?.toString() ?? 'all',
      subject: j['subject']?.toString() ?? 'all',
      terms: ComparisonOption.list(j['terms']),
      subjects: ComparisonOption.list(j['subjects']),
      minCoverage: j['minCoverage'] is num ? _i(j['minCoverage']) : 50,
      dataAsOf: asOf is num
          ? DateTime.fromMillisecondsSinceEpoch(asOf.toInt() * 1000)
          : null,
      basis: j['basis']?.toString() ?? '',
      comparable: rows(j['comparable']),
      lowCoverage: rows(j['lowCoverage']),
      noData: rows(j['noData']),
    );
  }
}
