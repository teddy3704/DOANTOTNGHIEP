double? _d(Object? v) => v is num ? v.toDouble() : null;
int _i(Object? v) => v is num ? v.toInt() : 0;

/// Pass-forecast bands; thresholds are documented in docs/FEATURES_V2.md.
enum PassBand {
  notFeasible('NOT_FEASIBLE', 'Không còn khả thi'),
  highRisk('HIGH_RISK', 'Nguy cơ cao'),
  effort('EFFORT', 'Cần cố gắng'),
  safe('SAFE', 'An toàn'),
  surePass('SURE_PASS', 'Đã chắc qua'),
  noData('NO_DATA', 'Chưa có điểm');

  final String code, label;
  const PassBand(this.code, this.label);

  static PassBand parse(Object? v) =>
      PassBand.values.firstWhere((b) => b.code == v, orElse: () => noData);

  /// One line explaining the band with the student's own number.
  String explain(double? need) => switch (this) {
    PassBand.surePass => 'Đã đủ điểm qua môn kể cả khi các bài còn lại được 0',
    PassBand.notFeasible => 'Kể cả 100% các bài còn lại vẫn chưa đủ qua môn',
    PassBand.noData => 'Chưa có bài nào được chấm nên chưa dự báo',
    _ =>
      need == null
          ? label
          : 'Cần trung bình ${need.toStringAsFixed(1).replaceAll('.', ',')}% ở các bài còn lại',
  };
}

class StudentPassForecast {
  final int userId;
  final String name;
  final String? studentCode;
  final PassBand band;
  final double? current, need, bestCase, worstCase;
  final int gradedCount, remainingCount;

  const StudentPassForecast({
    required this.userId,
    required this.name,
    required this.band,
    this.studentCode,
    this.current,
    this.need,
    this.bestCase,
    this.worstCase,
    this.gradedCount = 0,
    this.remainingCount = 0,
  });

  factory StudentPassForecast.fromJson(Map<String, dynamic> j) =>
      StudentPassForecast(
        userId: _i(j['userid']),
        name: j['fullname']?.toString() ?? 'Sinh viên',
        studentCode: j['student_code']?.toString(),
        band: PassBand.parse(j['band']),
        current: _d(j['current']),
        need: _d(j['need']),
        bestCase: _d(j['bestCase']),
        worstCase: _d(j['worstCase']),
        gradedCount: _i(j['gradedCount']),
        remainingCount: _i(j['remainingCount']),
      );
}

class ClassForecast {
  final double passPercent;
  final Map<PassBand, int> counts;
  final List<StudentPassForecast> students;

  /// Ngưỡng "điểm cần ở các bài còn lại" của từng nhóm, gửi từ server (SAFE 60, EFFORT 85, HIGH_RISK 100).
  final int safeMax, effortMax, highRiskMax;

  const ClassForecast({
    required this.passPercent,
    required this.counts,
    required this.students,
    this.safeMax = 60,
    this.effortMax = 85,
    this.highRiskMax = 100,
  });

  /// Định nghĩa ngắn của từng nhóm, đúng công thức đang chạy (GradeForecastService.passBand).
  String definition(PassBand b) {
    final pass = passPercent.toStringAsFixed(1).replaceAll('.', ',');
    return switch (b) {
      PassBand.surePass =>
        'Điểm đã có nhân trọng số đạt ngưỡng qua $pass%, kể cả khi các bài còn lại được 0.',
      PassBand.safe =>
        'Cần trung bình từ $safeMax% trở xuống ở các bài còn lại để qua môn.',
      PassBand.effort =>
        'Cần trung bình trên $safeMax% đến $effortMax% ở các bài còn lại.',
      PassBand.highRisk =>
        'Cần trung bình trên $effortMax% đến $highRiskMax% ở các bài còn lại.',
      PassBand.notFeasible =>
        'Cần trên $highRiskMax% ở các bài còn lại, hoặc đã chấm hết mà chưa đạt $pass%.',
      PassBand.noData => 'Sinh viên chưa có bài nào được chấm trên sổ điểm nên chưa dự báo được.',
    };
  }

  factory ClassForecast.fromJson(Map<String, dynamic> j) {
    final raw = j['counts'] is Map ? j['counts'] as Map : const {};
    final t = j['thresholds'] is Map ? j['thresholds'] as Map : const {};
    return ClassForecast(
      safeMax: t['SAFE'] is num ? (t['SAFE'] as num).toInt() : 60,
      effortMax: t['EFFORT'] is num ? (t['EFFORT'] as num).toInt() : 85,
      highRiskMax: t['HIGH_RISK'] is num ? (t['HIGH_RISK'] as num).toInt() : 100,
      passPercent: _d(j['passPercent']) ?? 50,
      counts: {for (final b in PassBand.values) b: _i(raw[b.code])},
      students: (j['students'] is List ? j['students'] as List : const [])
          .whereType<Map<String, dynamic>>()
          .map(StudentPassForecast.fromJson)
          .toList(),
    );
  }
}
