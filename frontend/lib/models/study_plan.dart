/// V2-N6 weekly study plan (GET/POST /dev/students/{id}/study-plan).
library;

int _i(Object? v, [int fallback = 0]) => v is num ? v.toInt() : fallback;

List<Map<String, dynamic>> _list(Object? v) => v is List
    ? v.whereType<Map<String, dynamic>>().toList()
    : const <Map<String, dynamic>>[];

enum PlanStatus {
  planned,
  done,
  skipped;

  static PlanStatus parse(Object? v) => switch (v) {
    'done' => done,
    'skipped' => skipped,
    _ => planned,
  };
}

/// 23/11 (D3): the LMS task a plan item comes from, as it is NOW on the LMS (due may have moved).
class PlanLmsLink {
  final DateTime? due;

  /// Submitted / finished on Moodle. Independent of the plan item's own "done" (studied).
  final bool done;
  final int? courseModuleId;
  final String? moodlePath;

  /// LMS deadline earlier than the course start (task status due_unclear).
  final bool dueUnclear;
  const PlanLmsLink({
    this.due,
    this.done = false,
    this.dueUnclear = false,
    this.courseModuleId,
    this.moodlePath,
  });

  static PlanLmsLink? fromJson(Object? j) {
    if (j is! Map) return null;
    final due = j['due'];
    return PlanLmsLink(
      due: due is num
          ? DateTime.fromMillisecondsSinceEpoch(due.toInt() * 1000)
          : null,
      done: j['done'] == true,
      courseModuleId: j['courseModuleId'] is num
          ? (j['courseModuleId'] as num).toInt()
          : null,
      moodlePath: j['moodlePath']?.toString(),
      dueUnclear: j['taskStatus'] == 'due_unclear',
    );
  }
}

class PlanItem {
  final int id;
  final DateTime date;
  final int? courseId;
  final String sourceType;
  final int? sourceId;
  final String title;
  final int minutes;
  final PlanStatus status;

  /// 'manual' = added or edited by the student (kept by "Lập kế hoạch tự động"); 'auto' = generated.
  final String origin;
  final String? note;

  /// Link to the LMS task (assign/quiz with a source id); null = no link or no longer in the LMS list.
  final PlanLmsLink? lms;

  /// The item names an LMS task that is no longer in the student's task list.
  final bool lmsMissing;

  const PlanItem({
    required this.id,
    required this.date,
    required this.sourceType,
    required this.title,
    required this.minutes,
    required this.status,
    this.courseId,
    this.sourceId,
    this.origin = 'auto',
    this.note,
    this.lms,
    this.lmsMissing = false,
  });

  bool get manual => origin == 'manual';
  bool get personal => sourceType == 'custom';

  factory PlanItem.fromJson(Map<String, dynamic> j) => PlanItem(
    id: _i(j['id']),
    date: DateTime.tryParse(j['date']?.toString() ?? '') ?? DateTime(1970),
    courseId: j['courseId'] is num ? (j['courseId'] as num).toInt() : null,
    sourceType: j['sourceType']?.toString() ?? 'custom',
    sourceId: j['sourceId'] is num ? (j['sourceId'] as num).toInt() : null,
    title: j['title']?.toString() ?? 'Việc học',
    minutes: _i(j['minutes']),
    status: PlanStatus.parse(j['status']),
    origin: j['origin']?.toString() == 'manual' ? 'manual' : 'auto',
    note: j['note']?.toString(),
    lms: PlanLmsLink.fromJson(j['lms']),
    lmsMissing: j['lmsLinked'] == false,
  );

  PlanItem withStatus(PlanStatus s) => PlanItem(
    id: id,
    date: date,
    courseId: courseId,
    sourceType: sourceType,
    sourceId: sourceId,
    title: title,
    minutes: minutes,
    status: s,
    origin: origin,
    note: note,
    lms: lms,
    lmsMissing: lmsMissing,
  );

  String get typeLabel => switch (sourceType) {
    'assign' => 'Bài tập',
    'quiz' => 'Quiz',
    'resource' => 'Ôn tập',
    'flashcards' => 'Thẻ ghi nhớ',
    'custom' => 'Việc học của bạn',
    _ => 'Việc học',
  };
}

class PlanDay {
  final DateTime date;
  final List<PlanItem> items;
  const PlanDay(this.date, this.items);

  int get plannedMinutes => items
      .where((i) => i.status != PlanStatus.skipped)
      .fold(0, (s, i) => s + i.minutes);
  int get doneMinutes => items
      .where((i) => i.status == PlanStatus.done)
      .fold(0, (s, i) => s + i.minutes);
  int get openCount =>
      items.where((i) => i.status == PlanStatus.planned).length;
}

class OverloadItem {
  final String title;
  final DateTime? due;
  final int minutes;
  const OverloadItem(this.title, this.due, this.minutes);
}

class StudyPlanWeek {
  final DateTime today;
  final int dailyMinutes;
  final List<PlanDay> days;
  final List<OverloadItem> overloaded;
  final int deferred;

  /// The server can store the student's own items (migration 2026-11-23 applied).
  final bool personalItems;

  const StudyPlanWeek({
    required this.today,
    required this.dailyMinutes,
    required this.days,
    this.overloaded = const [],
    this.deferred = 0,
    this.personalItems = false,
  });

  factory StudyPlanWeek.fromJson(Map<String, dynamic> j) {
    final days = j['days'];
    if (days is! List) throw const FormatException('Expected days');
    return StudyPlanWeek(
      today: DateTime.tryParse(j['today']?.toString() ?? '') ?? DateTime.now(),
      dailyMinutes: _i(j['dailyMinutes'], 60),
      days: _list(days)
          .map(
            (d) => PlanDay(
              DateTime.tryParse(d['date']?.toString() ?? '') ?? DateTime(1970),
              _list(d['items']).map(PlanItem.fromJson).toList(),
            ),
          )
          .toList(),
      overloaded: _list(j['overloaded'])
          .map(
            (o) => OverloadItem(
              o['title']?.toString() ?? 'Việc học',
              DateTime.tryParse(o['due']?.toString() ?? ''),
              _i(o['minutes']),
            ),
          )
          .toList(),
      deferred: _i(j['deferred']),
      personalItems: j['personalItems'] == true,
    );
  }

  PlanDay? dayOf(DateTime d) {
    for (final day in days) {
      if (day.date.year == d.year &&
          day.date.month == d.month &&
          day.date.day == d.day) {
        return day;
      }
    }
    return null;
  }

  bool get isEmpty => days.every((d) => d.items.isEmpty);

  PlanItem? itemById(int id) {
    for (final d in days) {
      for (final i in d.items) {
        if (i.id == id) return i;
      }
    }
    return null;
  }

  StudyPlanWeek replace(PlanItem item) => StudyPlanWeek(
    today: today,
    dailyMinutes: dailyMinutes,
    overloaded: overloaded,
    deferred: deferred,
    personalItems: personalItems,
    days: [
      for (final d in days)
        PlanDay(d.date, [for (final i in d.items) i.id == item.id ? item : i]),
    ],
  );
}
