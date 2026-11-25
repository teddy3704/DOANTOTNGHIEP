import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/study_session.dart';

/// 23/11 (C5): the focus session that is running or waiting to be saved, kept on the phone so that
/// leaving the screen, the app going to the background or Android killing the process never loses it.
///
/// Rules: a running session keeps counting while the screen is closed (time comes from timestamps);
/// pausing stops the count; a session whose time ran out while away is saved when the screen is
/// opened again, with the end it really had; a session whose save failed is resent with the same
/// start time, which the server treats as the same session (no duplicate).
class RunningFocus {
  /// Account the session belongs to ([ApiService.deviceOwnerKey]); another account never sees it.
  final String owner;
  final DateTime start;
  final FocusPreset preset;
  final int? courseId;
  final int? planItemId;
  final bool markDone;

  /// Total paused time so far (not counting a pause still running).
  final Duration paused;

  /// When the current pause started; null = counting.
  final DateTime? pausedAt;

  /// Set once the session ended and is being saved (or failed to save).
  final DateTime? end;

  const RunningFocus({
    required this.owner,
    required this.start,
    required this.preset,
    this.courseId,
    this.planItemId,
    this.markDone = false,
    this.paused = Duration.zero,
    this.pausedAt,
    this.end,
  });

  Map<String, dynamic> toJson() => {
    'owner': owner,
    'start': start.toUtc().toIso8601String(),
    'preset': preset.name,
    'courseId': courseId,
    'planItemId': planItemId,
    'markDone': markDone,
    'pausedMs': paused.inMilliseconds,
    if (pausedAt != null) 'pausedAt': pausedAt!.toUtc().toIso8601String(),
    if (end != null) 'end': end!.toUtc().toIso8601String(),
  };

  static RunningFocus? fromJson(Object? j) {
    if (j is! Map) return null;
    final start = DateTime.tryParse('${j['start']}');
    final owner = j['owner'];
    if (start == null || owner is! String) return null;
    final preset = FocusPreset.values.where((p) => p.name == j['preset']);
    return RunningFocus(
      owner: owner,
      start: start.toLocal(),
      preset: preset.isEmpty ? FocusPreset.short : preset.first,
      courseId: j['courseId'] is int ? j['courseId'] as int : null,
      planItemId: j['planItemId'] is int ? j['planItemId'] as int : null,
      markDone: j['markDone'] == true,
      paused: Duration(milliseconds: j['pausedMs'] is int ? j['pausedMs'] : 0),
      pausedAt: DateTime.tryParse('${j['pausedAt'] ?? ''}')?.toLocal(),
      end: DateTime.tryParse('${j['end'] ?? ''}')?.toLocal(),
    );
  }
}

abstract class FocusSessionStore {
  Future<RunningFocus?> read();
  Future<void> write(RunningFocus? session);
}

class SharedPrefsFocusStore implements FocusSessionStore {
  static const _key = 'focus_running_v1';

  @override
  Future<RunningFocus?> read() async {
    try {
      final raw = (await SharedPreferences.getInstance()).getString(_key);
      return raw == null ? null : RunningFocus.fromJson(jsonDecode(raw));
    } catch (e) {
      debugPrint('Focus store read: $e');
      return null;
    }
  }

  @override
  Future<void> write(RunningFocus? session) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      if (session == null) {
        await prefs.remove(_key);
      } else {
        await prefs.setString(_key, jsonEncode(session.toJson()));
      }
    } catch (e) {
      debugPrint('Focus store write: $e');
    }
  }
}

/// In-memory store (tests; also a safe fallback).
class MemoryFocusStore implements FocusSessionStore {
  RunningFocus? value;
  @override
  Future<RunningFocus?> read() async => value;
  @override
  Future<void> write(RunningFocus? session) async => value = session;
}
