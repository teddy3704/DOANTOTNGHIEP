import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:timezone/data/latest.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

import '../core/reminder_schedule.dart';
import '../models/study_plan.dart';
import 'api_service.dart';

/// Thin seam over the notification plugin so the scheduling logic can be tested without it.
abstract class NotificationGateway {
  Future<void> init();

  /// Android 13+ runtime permission; true when notifications may be shown.
  /// Shows the system dialog when it has not been answered yet.
  Future<bool> requestPermission();

  /// Current permission without asking.
  Future<bool> isPermitted();

  /// Opens this app's notification settings (after the user said no).
  Future<void> openSettings();
  Future<void> cancelAll();

  /// Cancels one pending reminder (no-op when it is not scheduled).
  Future<void> cancel(int id);

  /// Schedules [r]; a pending reminder with the same id is replaced, never duplicated.
  Future<void> schedule(PlannedReminder r);
  Future<void> showNow(String title, String body);
}

/// Device-only settings (the daily reminder time) and the last schedule snapshot.
abstract class ReminderDeviceStore {
  Future<int?> dailyMinute();
  Future<void> setDailyMinute(int minute);

  /// JSON of [ReminderSnapshot] (owner, scheduled ids, last good input per source); null = none.
  Future<String?> snapshot();
  Future<void> setSnapshot(String? json);
}

class SharedPrefsReminderStore implements ReminderDeviceStore {
  static const _key = 'reminder_daily_minute';
  static const _snapshotKey = 'reminder_snapshot_v1';
  @override
  Future<int?> dailyMinute() async =>
      (await SharedPreferences.getInstance()).getInt(_key);
  @override
  Future<void> setDailyMinute(int minute) async =>
      (await SharedPreferences.getInstance()).setInt(_key, minute);
  @override
  Future<String?> snapshot() async =>
      (await SharedPreferences.getInstance()).getString(_snapshotKey);
  @override
  Future<void> setSnapshot(String? json) async {
    final prefs = await SharedPreferences.getInstance();
    if (json == null) {
      await prefs.remove(_snapshotKey);
    } else {
      await prefs.setString(_snapshotKey, json);
    }
  }
}

/// The three inputs of the reminder plan. Each is loaded on its own.
enum ReminderSource { tasks, flashcards, studyPlan }

extension ReminderSourceLabel on ReminderSource {
  String get label => switch (this) {
    ReminderSource.tasks => 'hạn nộp bài',
    ReminderSource.flashcards => 'thẻ ôn tập',
    ReminderSource.studyPlan => 'kế hoạch học',
  };
}

/// A source that could not be loaded this time. [lastLoaded] = when the input still in use was
/// loaded; null = never loaded on this phone for this account (nothing from it is scheduled).
class ReminderSourceIssue {
  final ReminderSource source;
  final DateTime? lastLoaded;
  const ReminderSourceIssue(this.source, this.lastLoaded);
}

/// What was scheduled last time, for whom, and the last successfully loaded input of each source.
/// Lets a failed source keep its previous reminders instead of being treated as "no work".
class ReminderSnapshot {
  final String owner;
  final Set<int> scheduledIds;
  final List<DeadlineInput>? deadlines;
  final DateTime? deadlinesAt;
  final int? dueCards;
  final DateTime? dueCardsAt;
  final List<PlanDayInput>? planDays;
  final DateTime? planDaysAt;

  const ReminderSnapshot({
    required this.owner,
    this.scheduledIds = const {},
    this.deadlines,
    this.deadlinesAt,
    this.dueCards,
    this.dueCardsAt,
    this.planDays,
    this.planDaysAt,
  });

  static DateTime? _at(Object? v) =>
      v is int ? DateTime.fromMillisecondsSinceEpoch(v) : null;

  static List<T>? _list<T>(Object? v, T? Function(Object?) f) {
    if (v is! List) return null;
    final out = <T>[];
    for (final e in v) {
      final x = f(e);
      if (x != null) out.add(x);
    }
    return out;
  }

  static ReminderSnapshot? decode(String? raw) {
    if (raw == null || raw.isEmpty) return null;
    try {
      final j = jsonDecode(raw);
      if (j is! Map || j['owner'] is! String) return null;
      return ReminderSnapshot(
        owner: j['owner'] as String,
        scheduledIds: {
          for (final e in (j['ids'] as List? ?? const []))
            if (e is int) e,
        },
        deadlines: _list(j['deadlines'], DeadlineInput.fromJson),
        deadlinesAt: _at(j['deadlinesAt']),
        dueCards: j['cards'] is int ? j['cards'] as int : null,
        dueCardsAt: _at(j['cardsAt']),
        planDays: _list(j['plan'], PlanDayInput.fromJson),
        planDaysAt: _at(j['planAt']),
      );
    } catch (_) {
      return null;
    }
  }

  String encode() => jsonEncode({
    'owner': owner,
    'ids': scheduledIds.toList(),
    if (deadlines != null)
      'deadlines': [for (final d in deadlines!) d.toJson()],
    if (deadlinesAt != null) 'deadlinesAt': deadlinesAt!.millisecondsSinceEpoch,
    if (dueCards != null) 'cards': dueCards,
    if (dueCardsAt != null) 'cardsAt': dueCardsAt!.millisecondsSinceEpoch,
    if (planDays != null) 'plan': [for (final d in planDays!) d.toJson()],
    if (planDaysAt != null) 'planAt': planDaysAt!.millisecondsSinceEpoch,
  });
}

/// flutter_local_notifications with inexact scheduling (no exact-alarm permission), Asia/Ho_Chi_Minh.
class LocalNotificationGateway implements NotificationGateway {
  final _plugin = FlutterLocalNotificationsPlugin();
  tz.Location? _zone;
  bool _ready = false;

  static const _details = NotificationDetails(
    android: AndroidNotificationDetails(
      'study_reminders',
      'Nhắc học',
      channelDescription: 'Nhắc hạn nộp, ôn thẻ và kế hoạch học',
      importance: Importance.high,
      priority: Priority.high,
    ),
  );

  @override
  Future<void> init() async {
    if (_ready) return;
    tzdata.initializeTimeZones();
    _zone = tz.getLocation('Asia/Ho_Chi_Minh');
    await _plugin.initialize(
      settings: const InitializationSettings(
        android: AndroidInitializationSettings('@mipmap/ic_launcher'),
      ),
    );
    _ready = true;
  }

  AndroidFlutterLocalNotificationsPlugin? get _android => _plugin
      .resolvePlatformSpecificImplementation<
        AndroidFlutterLocalNotificationsPlugin
      >();

  @override
  Future<bool> requestPermission() async {
    final android = _android;
    if (android == null) return true;
    if (await android.areNotificationsEnabled() == true) return true;
    return await android.requestNotificationsPermission() ?? false;
  }

  @override
  Future<bool> isPermitted() async =>
      await _android?.areNotificationsEnabled() ?? true;

  static const _settings = MethodChannel('dlu.lms/settings');

  @override
  Future<void> openSettings() =>
      _settings.invokeMethod<void>('openNotificationSettings');

  @override
  Future<void> cancelAll() => _plugin.cancelAll();

  @override
  Future<void> cancel(int id) => _plugin.cancel(id: id);

  @override
  Future<void> schedule(PlannedReminder r) => _plugin.zonedSchedule(
    id: r.id,
    scheduledDate: tz.TZDateTime.from(r.when, _zone!),
    notificationDetails: _details,
    androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
    title: r.title,
    body: r.body,
  );

  @override
  Future<void> showNow(String title, String body) => _plugin.show(
    id: 1,
    title: title,
    body: body,
    notificationDetails: _details,
  );
}

/// Result of a (re)schedule; the settings screen lists it.
class ReminderStatus {
  final ReminderPrefs prefs;
  final ReminderPlan plan;
  final bool permitted;

  /// Sources not refreshed this time (partial update). Empty = everything is current.
  final List<ReminderSourceIssue> issues;
  const ReminderStatus(
    this.prefs,
    this.plan,
    this.permitted, [
    this.issues = const [],
  ]);

  bool get partial => issues.isNotEmpty;
}

class ReminderService {
  final NotificationGateway gateway;
  final ReminderDeviceStore store;
  final DateTime Function() clock;

  ReminderService({
    NotificationGateway? gateway,
    ReminderDeviceStore? store,
    DateTime Function()? clock,
  }) : gateway = gateway ?? LocalNotificationGateway(),
       store = store ?? SharedPrefsReminderStore(),
       clock = clock ?? DateTime.now;

  Future<ReminderPrefs> loadPrefs(ApiService api) async {
    final json = await api.getNotificationPreferences();
    final minute = await _dailyMinute();
    return ReminderPrefs.fromJson(json, dailyMinute: minute);
  }

  Future<int> _dailyMinute() async {
    try {
      return await store.dailyMinute() ?? ReminderPrefs.defaultDailyMinute;
    } catch (e) {
      debugPrint('Reminder store: $e');
      return ReminderPrefs.defaultDailyMinute;
    }
  }

  /// Saves server fields (PUT) and the device daily time, then reschedules.
  Future<ReminderStatus> save(ApiService api, ReminderPrefs prefs) async {
    final saved = ReminderPrefs.fromJson(
      await api.putNotificationPreferences(prefs.toJson()),
      dailyMinute: prefs.dailyMinute,
    );
    await store.setDailyMinute(prefs.dailyMinute);
    return reschedule(api, prefs: saved);
  }

  /// Reloads each source on its own and updates the phone's reminders.
  ///
  /// * A source that loads (even with nothing in it) replaces its previous input.
  /// * A source that fails keeps the input it last loaded for this account, so a server error never
  ///   wipes valid reminders; the failure is reported in [ReminderStatus.issues].
  /// * Ids are stable (task key / calendar day): rescheduling replaces, never duplicates. Reminders
  ///   scheduled last time and absent from the new plan are cancelled one by one.
  /// * Another account on this phone: everything of the previous owner is cancelled first.
  Future<ReminderStatus> reschedule(
    ApiService api, {
    ReminderPrefs? prefs,
    bool askPermission = true,
  }) async {
    await gateway.init();
    final p = prefs ?? await loadPrefs(api);
    final now = clock();
    final owner = api.deviceOwnerKey();
    var snap = await _readSnapshot();
    if (snap != null && snap.owner != owner) {
      // The previous account's reminders must not stay on the phone.
      await gateway.cancelAll();
      snap = null;
    }
    final previousIds = snap?.scheduledIds ?? const <int>{};
    var deadlines = snap?.deadlines;
    var deadlinesAt = snap?.deadlinesAt;
    var cards = snap?.dueCards;
    var cardsAt = snap?.dueCardsAt;
    var days = snap?.planDays;
    var daysAt = snap?.planDaysAt;
    final issues = <ReminderSourceIssue>[];
    if (p.pushEnabled) {
      try {
        final fresh = <DeadlineInput>[];
        for (final t in await api.getAllStudentTasks()) {
          final due = t.deadline;
          if (t.isDone || due == null) continue;
          fresh.add(
            DeadlineInput(
              key: '${t.type}:${t.sourceId ?? t.courseModuleId ?? t.title}',
              title: t.title,
              courseName: t.courseName,
              due: due,
              isQuiz: t.type == 'quiz',
            ),
          );
        }
        deadlines = fresh;
        deadlinesAt = now;
      } catch (e) {
        debugPrint('Reminder tasks: $e');
        issues.add(ReminderSourceIssue(ReminderSource.tasks, deadlinesAt));
      }
      if (p.learningReminder) {
        try {
          cards = (await api.getDueFlashcards()).total;
          cardsAt = now;
        } catch (e) {
          debugPrint('Reminder cards: $e');
          issues.add(ReminderSourceIssue(ReminderSource.flashcards, cardsAt));
        }
        try {
          final fresh = <PlanDayInput>[];
          for (final d in (await api.getStudyPlan()).days) {
            final open = d.items.where((i) => i.status == PlanStatus.planned);
            fresh.add(
              PlanDayInput(
                d.date,
                open.length,
                open.fold(0, (s, i) => s + i.minutes),
              ),
            );
          }
          days = fresh;
          daysAt = now;
        } catch (e) {
          debugPrint('Reminder plan: $e');
          issues.add(ReminderSourceIssue(ReminderSource.studyPlan, daysAt));
        }
      }
    }
    final plan = planReminders(
      now: now,
      prefs: p,
      deadlines: deadlines ?? const [],
      // A due-card count is only true on the day it was loaded.
      dueCards: cardsAt != null && _sameDay(cardsAt, now) ? cards ?? 0 : 0,
      planDays: days ?? const [],
    );
    final permitted =
        !p.pushEnabled ||
        (askPermission
            ? await gateway.requestPermission()
            : await gateway.isPermitted());
    final wanted = permitted ? {for (final r in plan.reminders) r.id} : <int>{};
    for (final id in previousIds.difference(wanted)) {
      await gateway.cancel(id);
    }
    if (permitted) {
      for (final r in plan.reminders) {
        await gateway.schedule(r);
      }
    }
    if (owner != null) {
      await _writeSnapshot(
        ReminderSnapshot(
          owner: owner,
          scheduledIds: wanted,
          deadlines: deadlines,
          deadlinesAt: deadlinesAt,
          dueCards: cards,
          dueCardsAt: cardsAt,
          planDays: days,
          planDaysAt: daysAt,
        ),
      );
    }
    return ReminderStatus(p, plan, permitted, issues);
  }

  static bool _sameDay(DateTime a, DateTime b) =>
      a.year == b.year && a.month == b.month && a.day == b.day;

  Future<ReminderSnapshot?> _readSnapshot() async {
    try {
      return ReminderSnapshot.decode(await store.snapshot());
    } catch (e) {
      debugPrint('Reminder snapshot read: $e');
      return null;
    }
  }

  Future<void> _writeSnapshot(ReminderSnapshot? s) async {
    try {
      await store.setSnapshot(s?.encode());
    } catch (e) {
      debugPrint('Reminder snapshot write: $e');
    }
  }

  /// Asks for permission first; false (nothing shown) when the user refused.
  Future<bool> sendTest() async {
    await gateway.init();
    if (!await gateway.requestPermission()) return false;
    await gateway.showNow(
      'Thông báo thử',
      'Nhắc học trên điện thoại đang hoạt động.',
    );
    return true;
  }

  Future<void> openSettings() => gateway.openSettings();

  /// Sign-out: the phone must not keep reminding about the previous account. Never throws.
  Future<void> clearAll() async {
    try {
      await gateway.init();
      await gateway.cancelAll();
    } catch (e) {
      debugPrint('Reminder clear: $e');
    }
    // The previous account's last-loaded tasks must not seed the next account's reminders.
    await _writeSnapshot(null);
  }

  /// Best-effort background refresh (app start); never throws and never shows the permission
  /// dialog: that is only asked when the user turns reminders on or sends a test.
  Future<void> refreshQuietly(ApiService api) async {
    try {
      await reschedule(api, askPermission: false);
    } catch (e) {
      debugPrint('Reminder reschedule: $e');
    }
  }
}
