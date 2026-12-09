// Copyright 2026 Xernai. All rights reserved.
// Use of this source code is governed by the PolyForm Shield 1.0.0
// license that can be found in the LICENSE file.

import 'break_kind.dart';

/// Engine configuration. Immutable; times of day are minutes since midnight
/// so `core/` stays free of Flutter types.
class BreakConfig {
  static const int defaultWorkStartMinutes = 0;
  static const int defaultWorkEndMinutes = 24 * 60;
  static const Object _unset = Object();

  const BreakConfig({
    this.microInterval = const Duration(minutes: 20),
    this.microDuration = const Duration(seconds: 20),
    this.longInterval = const Duration(minutes: 50),
    this.longDuration = const Duration(minutes: 5),
    this.warningLead = const Duration(seconds: 30),
    this.snoozeBudget = 3,
    this.snoozeLength = const Duration(minutes: 2),
    this.skipBudget = 2,
    this.deferRecheck = const Duration(minutes: 5),
    this.deferCap,
    this.idleFireThreshold = const Duration(minutes: 2),
    this.workStartMinutes = defaultWorkStartMinutes,
    this.workEndMinutes = defaultWorkEndMinutes,
    this.workDays = const {1, 2, 3, 4, 5, 6, 7},
    this.strictMode = true,
  }) : assert(snoozeBudget >= 0),
       assert(skipBudget >= 0),
       assert(workStartMinutes >= 0 && workStartMinutes <= 24 * 60),
       assert(workEndMinutes >= 0 && workEndMinutes <= 24 * 60);

  final Duration microInterval;
  final Duration microDuration;
  final Duration longInterval;
  final Duration longDuration;

  /// Heads-up notification lead time before a break takes over.
  final Duration warningLead;

  /// Snoozes allowed per break before strict mode engages.
  final int snoozeBudget;
  final Duration snoozeLength;

  /// Consecutive breaks that may be skipped from the warning notification.
  /// The counter resets whenever a break is completed or credited.
  final int skipBudget;

  /// While busy (call/DND), re-check at this interval...
  final Duration deferRecheck;

  /// ...and optionally force the break after this much total deferral.
  /// Null means wait for the entire meeting duration.
  final Duration? deferCap;

  /// Breaks don't fire while the user is already away at least this long;
  /// the away span is credited on return instead.
  final Duration idleFireThreshold;

  /// Work window (minutes since midnight). Outside it the engine pauses.
  final int workStartMinutes;
  final int workEndMinutes;

  /// ISO weekday numbers (1 = Monday ... 7 = Sunday) the engine runs on.
  final Set<int> workDays;

  final bool strictMode;

  Duration interval(BreakKind kind) =>
      kind == BreakKind.micro ? microInterval : longInterval;

  Duration breakDuration(BreakKind kind) =>
      kind == BreakKind.micro ? microDuration : longDuration;

  bool get isAllDay =>
      workStartMinutes % (24 * 60) == workEndMinutes % (24 * 60);

  /// Whether [now] falls inside the configured work window.
  bool isWithinWorkHours(DateTime now) {
    if (!workDays.contains(now.weekday)) return false;
    if (isAllDay) return true;
    final minutes = now.hour * 60 + now.minute;
    if (workStartMinutes <= workEndMinutes) {
      return minutes >= workStartMinutes && minutes < workEndMinutes;
    }
    // Overnight window (e.g. 22:00 – 06:00).
    return minutes >= workStartMinutes || minutes < workEndMinutes;
  }

  Map<String, Object?> toJson() => {
    'microIntervalMs': microInterval.inMilliseconds,
    'microDurationMs': microDuration.inMilliseconds,
    'longIntervalMs': longInterval.inMilliseconds,
    'longDurationMs': longDuration.inMilliseconds,
    'warningLeadMs': warningLead.inMilliseconds,
    'snoozeBudget': snoozeBudget,
    'snoozeLengthMs': snoozeLength.inMilliseconds,
    'skipBudget': skipBudget,
    'deferRecheckMs': deferRecheck.inMilliseconds,
    'meetingDeferCapMs': deferCap?.inMilliseconds,
    'idleFireThresholdMs': idleFireThreshold.inMilliseconds,
    'workStartMinutes': workStartMinutes,
    'workEndMinutes': workEndMinutes,
    'workDays': workDays.toList()..sort(),
    'strictMode': strictMode,
  };

  /// Tolerant deserialization: any missing/invalid field falls back to its
  /// default, so config survives app upgrades that add fields.
  factory BreakConfig.fromJson(Map<String, Object?> json) {
    const defaults = BreakConfig();
    Duration ms(String key, Duration fallback) {
      final v = json[key];
      return v is int && v > 0 ? Duration(milliseconds: v) : fallback;
    }

    // `meetingDeferCapMs` replaces the old hardcoded-15m `deferCapMs` so
    // upgrading users get full-meeting deferral by default unless they pick a
    // cap in Settings.
    Duration? parseDeferCap() {
      if (!json.containsKey('meetingDeferCapMs')) return defaults.deferCap;
      final v = json['meetingDeferCapMs'];
      return v is int && v > 0 ? Duration(milliseconds: v) : null;
    }

    final days = json['workDays'];
    return BreakConfig(
      microInterval: ms('microIntervalMs', defaults.microInterval),
      microDuration: ms('microDurationMs', defaults.microDuration),
      longInterval: ms('longIntervalMs', defaults.longInterval),
      longDuration: ms('longDurationMs', defaults.longDuration),
      warningLead: ms('warningLeadMs', defaults.warningLead),
      snoozeBudget: switch (json['snoozeBudget']) {
        final int v when v >= 0 => v,
        _ => defaults.snoozeBudget,
      },
      snoozeLength: ms('snoozeLengthMs', defaults.snoozeLength),
      skipBudget: switch (json['skipBudget']) {
        final int v when v >= 0 => v,
        _ => defaults.skipBudget,
      },
      deferRecheck: ms('deferRecheckMs', defaults.deferRecheck),
      deferCap: parseDeferCap(),
      idleFireThreshold: ms('idleFireThresholdMs', defaults.idleFireThreshold),
      workStartMinutes: switch (json['workStartMinutes']) {
        final int v when v >= 0 && v <= 24 * 60 => v,
        _ => defaults.workStartMinutes,
      },
      workEndMinutes: switch (json['workEndMinutes']) {
        final int v when v >= 0 && v <= 24 * 60 => v,
        _ => defaults.workEndMinutes,
      },
      workDays: days is List
          ? days.whereType<int>().where((d) => d >= 1 && d <= 7).toSet()
          : defaults.workDays,
      strictMode: json['strictMode'] is bool
          ? json['strictMode']! as bool
          : defaults.strictMode,
    );
  }

  BreakConfig copyWith({
    Duration? microInterval,
    Duration? microDuration,
    Duration? longInterval,
    Duration? longDuration,
    Duration? warningLead,
    int? snoozeBudget,
    Duration? snoozeLength,
    int? skipBudget,
    Duration? deferRecheck,
    Object? deferCap = _unset,
    Duration? idleFireThreshold,
    int? workStartMinutes,
    int? workEndMinutes,
    Set<int>? workDays,
    bool? strictMode,
  }) {
    return BreakConfig(
      microInterval: microInterval ?? this.microInterval,
      microDuration: microDuration ?? this.microDuration,
      longInterval: longInterval ?? this.longInterval,
      longDuration: longDuration ?? this.longDuration,
      warningLead: warningLead ?? this.warningLead,
      snoozeBudget: snoozeBudget ?? this.snoozeBudget,
      snoozeLength: snoozeLength ?? this.snoozeLength,
      skipBudget: skipBudget ?? this.skipBudget,
      deferRecheck: deferRecheck ?? this.deferRecheck,
      deferCap: identical(deferCap, _unset)
          ? this.deferCap
          : deferCap as Duration?,
      idleFireThreshold: idleFireThreshold ?? this.idleFireThreshold,
      workStartMinutes: workStartMinutes ?? this.workStartMinutes,
      workEndMinutes: workEndMinutes ?? this.workEndMinutes,
      workDays: workDays ?? this.workDays,
      strictMode: strictMode ?? this.strictMode,
    );
  }
}
