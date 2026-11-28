int _i(Object? v) => v is num ? v.toInt() : 0;

List<Map<String, dynamic>> _maps(Object? v) =>
    v is List ? v.whereType<Map<String, dynamic>>().toList() : const [];

enum HealthLevel {
  red('Đỏ', 'Cần hỗ trợ'),
  yellow('Vàng', 'Cần chú ý'),
  green('Xanh', 'Ổn định');

  final String label, meaning;
  const HealthLevel(this.label, this.meaning);

  static HealthLevel? parse(Object? v) => switch (v) {
    'RED' => HealthLevel.red,
    'YELLOW' => HealthLevel.yellow,
    'GREEN' => HealthLevel.green,
    _ => null,
  };
}

/// One reason with the points it adds; identical to what the teacher sees for this student.
class HealthReason {
  final int points;
  final String label;
  final String? code;
  const HealthReason(this.points, this.label, this.code);
  factory HealthReason.fromJson(Map<String, dynamic> j) => HealthReason(
    _i(j['points']),
    j['label']?.toString() ?? '',
    j['code']?.toString(),
  );
}

enum HealthTarget { tasks, openLms, recommendations }

class HealthAction {
  final String title;
  final HealthTarget? target;
  final int scoreDrop;
  final int courseId;
  final String? moodlePath;
  final int? courseModuleId;

  const HealthAction({
    required this.title,
    required this.target,
    required this.scoreDrop,
    required this.courseId,
    this.moodlePath,
    this.courseModuleId,
  });

  factory HealthAction.fromJson(Map<String, dynamic> j) => HealthAction(
    title: j['title']?.toString() ?? '',
    target: switch (j['target']) {
      'TASKS' => HealthTarget.tasks,
      'OPEN_LMS' => HealthTarget.openLms,
      'RECOMMENDATIONS' => HealthTarget.recommendations,
      _ => null,
    },
    scoreDrop: _i(j['scoreDrop']),
    courseId: _i(j['courseId']),
    moodlePath: j['moodlePath']?.toString(),
    courseModuleId: j['courseModuleId'] is num
        ? (j['courseModuleId'] as num).toInt()
        : null,
  );
}

/// TINH-GON 3.1: một kịch bản lên mức tốt hơn, tính trên server bằng chính RiskScore.
class HealthImprovement {
  final String code, title, levelTo;

  /// 27/11 (C1): chỉ phần điều kiện ("Nộp 1 trong 3 bài quá hạn"); rỗng với máy chủ cũ.
  final String action;
  final int count, scoreFrom, scoreTo;
  const HealthImprovement({
    required this.code,
    required this.title,
    required this.levelTo,
    this.action = '',
    required this.count,
    required this.scoreFrom,
    required this.scoreTo,
  });
  factory HealthImprovement.fromJson(Map<String, dynamic> j) =>
      HealthImprovement(
        code: j['code']?.toString() ?? '',
        title: j['title']?.toString() ?? '',
        levelTo: j['levelTo']?.toString() ?? '',
        action: j['action']?.toString() ?? '',
        count: _i(j['count']),
        scoreFrom: _i(j['scoreFrom']),
        scoreTo: _i(j['scoreTo']),
      );
}

/// Ngưỡng của điểm theo dõi, gửi từ server (RiskScore.WATCH / NEEDS_SUPPORT).
class HealthThresholds {
  final int watch, needsSupport, max;
  const HealthThresholds({
    this.watch = 30,
    this.needsSupport = 60,
    this.max = 100,
  });
  factory HealthThresholds.fromJson(Object? v) {
    if (v is! Map) return const HealthThresholds();
    return HealthThresholds(
      watch: v['watch'] is num ? (v['watch'] as num).toInt() : 30,
      needsSupport: v['needsSupport'] is num
          ? (v['needsSupport'] as num).toInt()
          : 60,
      max: v['max'] is num ? (v['max'] as num).toInt() : 100,
    );
  }
}

/// Giá trị thật của từng dấu hiệu (bảng "Vì sao ở mức này").
class HealthMetrics {
  final int? daysSinceLast;
  final int overdue, eventsLast7Days, completed, total;
  final double? progress;
  final double? averageGrade;
  const HealthMetrics({
    this.daysSinceLast,
    this.overdue = 0,
    this.eventsLast7Days = 0,
    this.completed = 0,
    this.total = 0,
    this.progress,
    this.averageGrade,
  });
  factory HealthMetrics.fromJson(Object? v) {
    if (v is! Map) return const HealthMetrics();
    num? n(String k) => v[k] is num ? v[k] as num : null;
    return HealthMetrics(
      daysSinceLast: n('daysSinceLastActivity')?.toInt(),
      overdue: n('overdueTasks')?.toInt() ?? 0,
      eventsLast7Days: n('eventsLast7Days')?.toInt() ?? 0,
      completed: n('completedActivities')?.toInt() ?? 0,
      total: n('totalActivities')?.toInt() ?? 0,
      progress: n('progress')?.toDouble(),
      averageGrade: n('averageGrade')?.toDouble(),
    );
  }
}

class CourseHealth {
  final int courseId;
  final String courseName;
  final int score;
  final HealthLevel? level;
  final List<HealthReason> reasons;
  final List<HealthAction> actions;
  final List<HealthImprovement> improvements;
  final HealthThresholds thresholds;
  final HealthMetrics metrics;

  const CourseHealth({
    required this.courseId,
    required this.courseName,
    required this.score,
    required this.level,
    required this.reasons,
    required this.actions,
    this.improvements = const [],
    this.thresholds = const HealthThresholds(),
    this.metrics = const HealthMetrics(),
  });

  factory CourseHealth.fromJson(Map<String, dynamic> j) => CourseHealth(
    courseId: _i(j['courseId']),
    courseName: j['courseName']?.toString() ?? 'Học phần',
    score: _i(j['score']),
    level: HealthLevel.parse(j['level']),
    reasons: _maps(j['reasons']).map(HealthReason.fromJson).toList(),
    actions: _maps(j['actions']).map(HealthAction.fromJson).toList(),
    improvements: _maps(
      j['improvements'],
    ).map(HealthImprovement.fromJson).toList(),
    thresholds: HealthThresholds.fromJson(j['thresholds']),
    metrics: HealthMetrics.fromJson(j['metrics']),
  );
}

class LearningHealthOverview {
  final HealthLevel? level;
  final Map<HealthLevel, int> counts;
  final List<CourseHealth> courses;

  const LearningHealthOverview({
    required this.level,
    required this.counts,
    required this.courses,
  });

  factory LearningHealthOverview.fromJson(Map<String, dynamic> j) {
    final raw = j['counts'] is Map ? j['counts'] as Map : const {};
    return LearningHealthOverview(
      level: HealthLevel.parse(j['level']),
      counts: {
        HealthLevel.red: _i(raw['RED']),
        HealthLevel.yellow: _i(raw['YELLOW']),
        HealthLevel.green: _i(raw['GREEN']),
      },
      courses: _maps(j['courses']).map(CourseHealth.fromJson).toList(),
    );
  }

  /// "1 học phần Đỏ · 1 học phần Vàng · 1 học phần Xanh", skipping zero counts.
  String get summary {
    final parts = [
      for (final l in HealthLevel.values)
        if ((counts[l] ?? 0) > 0) '${counts[l]} học phần ${l.label}',
    ];
    return parts.isEmpty ? 'Chưa có học phần' : parts.join(' · ');
  }
}
