// Copyright 2026 Xernai. All rights reserved.
// Use of this source code is governed by the PolyForm Shield 1.0.0
// license that can be found in the LICENSE file.

import 'dart:async';

import '../clock.dart';
import '../models/break_config.dart';
import '../models/break_kind.dart';
import 'events.dart';
import 'phase.dart';
import 'snapshot.dart';

/// Platform state sampled once per tick (~1 Hz).
class TickInput {
  const TickInput({
    this.idle = Duration.zero,
    this.locked = false,
    this.busy = false,
    this.presenting = false,
    this.presentingApp,
    this.breakFocused = true,
  });

  /// Time since the last user input.
  final Duration idle;

  /// Session locked or system suspended.
  final bool locked;

  /// Microphone/camera in use, or Do Not Disturb enabled.
  final bool busy;

  /// Something on screen must not be interrupted — a fullscreen video, a
  /// presentation, a game. Distinct from [busy]: [busy] *defers* a break by
  /// up to `deferCap`, while this *pauses* scheduling outright, because a
  /// film runs far longer than any sane deferral cap.
  final bool presenting;

  /// Which app is presenting, when the desktop tells us.
  final String? presentingApp;

  /// Whether the break window currently holds keyboard focus. Only consulted
  /// during a break; defaults to true so every other caller is unaffected.
  final bool breakFocused;
}

/// Deterministic break scheduler. Pure Dart: no timers, no I/O — the caller
/// drives it with [tick] and it reacts through [phase]/[phases]/[events].
///
/// Scheduling uses the monotonic clock only; wall time is used solely for
/// work-hours checks and event timestamps.
class BreakEngine {
  BreakEngine({
    required this._clock,
    required this._config,
    EngineSnapshot? restoreFrom,
  }) {
    final now = _clock.elapsed();
    // Budgets are per-cycle and deliberately not persisted, so they must be
    // seeded on *every* construction path. Leaving them at zero on restore
    // made the first break after each login strict (and stripped Snooze from
    // its notification), because `_strictNow = _snoozesLeft <= 0 && strict`.
    _refillSnoozes();
    _consecutiveSkips = 0;
    if (restoreFrom != null) {
      final gap = _clock.now().difference(restoreFrom.savedAt);
      if (gap >= _config.longDuration) {
        // The app was gone long enough to count as a full break.
        _resetDue(BreakKind.micro, from: now);
        _resetDue(BreakKind.long, from: now);
      } else {
        _microDue = now + restoreFrom.microRemaining - gap;
        _longDue = now + restoreFrom.longRemaining - gap;
      }
    } else {
      _resetDue(BreakKind.micro, from: now);
      _resetDue(BreakKind.long, from: now);
    }
  }

  /// Lead time for the (re-)warning after a deferral or an away return.
  static const Duration _shortLead = Duration(seconds: 15);

  /// Most the break clock may be held back by a single tick. Ticks stop
  /// while the machine is suspended, so an unclamped hold would hand back
  /// the whole suspend as break time owed.
  static const Duration _maxHoldStep = Duration(seconds: 5);

  final Clock _clock;
  BreakConfig _config;

  final _phaseController = StreamController<EnginePhase>.broadcast(sync: true);
  final _eventController = StreamController<EngineEvent>.broadcast(sync: true);

  _Mode _mode = _Mode.monitoring;
  late Duration _microDue;
  late Duration _longDue;

  BreakKind _activeKind = BreakKind.micro;
  Duration _breakEndsAt = Duration.zero;

  /// The tick that last advanced the break clock, and the moment the clock
  /// was put on hold (null while it is running). A break the user has walked
  /// away from — alt-tabbed to another window, or clicked one — is not rest,
  /// so its countdown stops until they come back. Without this the clock ran
  /// on wall time and credited a break the user spent working.
  Duration _lastBreakTick = Duration.zero;
  Duration? _heldSince;

  /// Whether the current break window has ever held focus. A break that
  /// never appeared in front of the user (for example, opened behind a
  /// fullscreen video) must never auto-complete in the background from idle.
  bool _breakEverFocused = false;

  /// Snoozes left, tracked **per break kind**.
  ///
  /// The two kinds run independent, interleavable cycles: snoozing a long
  /// break pushes it past the merge window, letting an already-due micro
  /// break fire in the gap. With one shared counter, that micro cycle's
  /// completion refilled the budget the pending long break had already been
  /// spending — so a 3-snooze budget could be stretched to 5.
  final Map<BreakKind, int> _snoozesLeft = {};
  int _consecutiveSkips = 0;
  bool _strictNow = false;

  /// When the current cycle's break actually fires (moves on re-warns).
  Duration _fireAt = Duration.zero;

  /// The cycle's original due time — fixed until the cycle ends, so total
  /// deferral can be measured against it for the defer cap.
  Duration _cycleDue = Duration.zero;

  Duration _deferRecheckAt = Duration.zero;

  Duration? _awayBegan;
  bool _awayWasLocked = false;

  /// Wall-clock moment a timed pause lapses, or null for an open-ended one.
  /// Wall clock, not monotonic, because it must survive suspend and restart:
  /// "pause for 2 hours" means two hours of the user's life, not of uptime.
  DateTime? _pausedUntil;

  /// An away span may never be backdated before this point — the moment the
  /// last break (or pause) ended. Guards against re-crediting time the user
  /// has already been given credit for.
  Duration _awayFloor = Duration.zero;
  bool _pausedByUser = false;
  bool _lockedOut = false;
  bool _pausedByHours = false;
  bool _pausedByMedia = false;
  String? _presentingApp;

  BreakConfig get config => _config;
  Stream<EnginePhase> get phases => _phaseController.stream;
  Stream<EngineEvent> get events => _eventController.stream;

  /// Whether the break cycle currently in play still has snoozes left.
  bool get canSnooze => _snoozesLeftFor(_activeKind) > 0;

  int _snoozesLeftFor(BreakKind kind) =>
      _snoozesLeft[kind] ?? _config.snoozeBudget;

  /// Restores every kind's budget. Used at construction and wherever a
  /// genuinely fresh scheduling epoch begins (resume, config change) — never
  /// as a side effect of merely rescheduling a timer.
  void _refillSnoozes() {
    for (final kind in BreakKind.values) {
      _snoozesLeft[kind] = _config.snoozeBudget;
    }
  }

  /// Whether the consecutive-skip budget still allows skipping a break.
  bool get canSkip => _consecutiveSkips < _config.skipBudget;

  EnginePhase get phase {
    // Order is precedence: an explicit user pause outranks the automatic
    // reasons, and work hours outrank media (no point reporting "video
    // playing" at 2 a.m. on a Sunday when the engine is off anyway).
    if (_lockedOut) return const Paused(reason: PauseReason.trialEnded);
    if (_pausedByUser) {
      return Paused(reason: PauseReason.user, until: _pausedUntil);
    }
    if (_pausedByHours) return const Paused(reason: PauseReason.workHours);
    if (_pausedByMedia) {
      return Paused(reason: PauseReason.media, byApp: _presentingApp);
    }
    final now = _clock.elapsed();
    return switch (_mode) {
      _Mode.monitoring => Monitoring(
        nextBreakIn: _clampZero(_nextDue() - now),
        nextBreakKind: _nextKind(),
        microIn: _clampZero(_microDue - now),
        longIn: _clampZero(_longDue - now),
      ),
      _Mode.warning => Warning(
        kind: _activeKind,
        startsIn: _clampZero(_fireAt - now),
      ),
      _Mode.inBreak => InBreak(
        kind: _activeKind,
        remaining: _clampZero(_breakEndsAt - now),
        snoozesLeft: _snoozesLeftFor(_activeKind),
        strict: _strictNow,
        held: _heldSince != null,
        heldFor: _heldSince == null
            ? Duration.zero
            : _clampZero(now - _heldSince!),
      ),
      _Mode.deferred => Deferred(
        kind: _activeKind,
        recheckIn: _clampZero(_deferRecheckAt - now),
      ),
    };
  }

  /// Advances the state machine. Call ~once per second.
  void tick(TickInput input) {
    // The phase is published on every tick, even while paused: consumers
    // (the window takeover above all) re-derive their state from it, so a
    // silent engine would let them drift out of sync.
    if (_lockedOut ||
        _updateUserPause() ||
        _updateWorkHoursPause() ||
        _updateMediaPause(input)) {
      _publishPhase();
      return;
    }

    final now = _clock.elapsed();
    _trackAway(input, now);

    switch (_mode) {
      case _Mode.monitoring:
        if (_isAway(input)) break; // never schedule against an absent user
        final due = _nextDue();
        if (now >= due - _config.warningLead) {
          _activeKind = _nextKind();
          _cycleDue = due;
          _fireAt = due;
          if (input.busy) {
            _defer(now);
          } else {
            _mode = _Mode.warning;
            _emit(
              WarningIssued(_clock.now(), _activeKind, _clampZero(due - now)),
            );
          }
        }

      case _Mode.warning:
        if (_isAway(input)) break; // resolved by away credit on return
        if (now >= _fireAt) {
          // Optional cap overrides busy if the user configured a ceiling.
          if (input.busy && !_deferCapReached(now)) {
            _defer(now);
          } else {
            _startBreak(now);
          }
        }

      case _Mode.deferred:
        if (_isAway(input)) break;
        if (!input.busy || _deferCapReached(now)) {
          // If a long break also became due during a long meeting, absorb the
          // pending micro break so the user gets one movement break, not both.
          _activeKind = _dueKind(now);
          _rewarn(now); // busy ended (or cap hit) — brief heads-up, then break
        } else if (now >= _deferRecheckAt) {
          _defer(now); // still busy: log continued deferral, keep waiting
        }

      case _Mode.inBreak:
        if (input.breakFocused) _breakEverFocused = true;
        final sinceLastTick = now - _lastBreakTick;
        _lastBreakTick = now;
        if (!_isAttending(input)) {
          _breakEndsAt += sinceLastTick < _maxHoldStep
              ? sinceLastTick
              : _maxHoldStep;
          _heldSince ??= now;
          break;
        }
        _heldSince = null;
        if (now >= _breakEndsAt) {
          _emit(BreakCompleted(_clock.now(), _activeKind));
          _consecutiveSkips = 0;
          _finishCycle(_activeKind, now);
        }
    }
    _publishPhase();
  }

  /// User snoozes from the warning notification or the break overlay.
  /// Returns false when the budget is exhausted (strict mode holds).
  bool snooze() {
    if (_mode != _Mode.warning && _mode != _Mode.inBreak) return false;
    final left = _snoozesLeftFor(_activeKind);
    if (left <= 0) return false;
    _snoozesLeft[_activeKind] = left - 1;
    final now = _clock.elapsed();
    _setDue(_activeKind, now + _config.snoozeLength);
    _mode = _Mode.monitoring;
    _emit(BreakSnoozed(_clock.now(), _activeKind, snoozesLeft: left - 1));
    _publishPhase();
    return true;
  }

  /// Emergency escape (long-press) — always available, always logged.
  void escape() {
    if (_mode != _Mode.inBreak) return;
    _emit(BreakEscaped(_clock.now(), _activeKind));
    _finishCycle(_activeKind, _clock.elapsed());
    _publishPhase();
  }

  /// User starts the due break immediately from the warning.
  void startNow() {
    if (_mode != _Mode.warning) return;
    _startBreak(_clock.elapsed());
    _publishPhase();
  }

  /// User skips the pending break entirely from the warning notification.
  /// Returns false when [BreakConfig.skipBudget] consecutive skips are
  /// already spent; the counter resets on a completed or credited break.
  bool skip() {
    if (_mode != _Mode.warning && _mode != _Mode.deferred) return false;
    if (!canSkip) return false;
    _consecutiveSkips += 1;
    _emit(
      BreakSkipped(
        _clock.now(),
        _activeKind,
        skipsLeft: _config.skipBudget - _consecutiveSkips,
      ),
    );
    _finishCycle(_activeKind, _clock.elapsed());
    _publishPhase();
    return true;
  }

  /// Pauses breaks. [until] is a wall-clock deadline after which the engine
  /// resumes on its own; null pauses open-endedly.
  ///
  /// A pause that never lapses is how a break reminder quietly dies: silenced
  /// before a meeting, forgotten, never resumed. Timed pauses are the default
  /// in the UI for exactly that reason.
  void setPausedByUser(bool paused, {DateTime? until}) {
    if (paused) _abandonBreak();
    _pausedByUser = paused;
    _pausedUntil = paused ? until : null;
    if (!paused) {
      final now = _clock.elapsed();
      _resetDue(BreakKind.micro, from: now);
      _resetDue(BreakKind.long, from: now);
      _refillSnoozes();
      _mode = _Mode.monitoring;
      // Time spent paused is not rest to be credited.
      _awayFloor = now;
      _awayBegan = null;
      _awayWasLocked = false;
      _emit(EngineResumed(_clock.now()));
    }
    _publishPhase();
  }

  /// Holds all scheduling because the trial is over, above every other pause
  /// and out of reach of the user's own pause toggle. Lifting it starts a
  /// fresh schedule, exactly like resuming from a user pause.
  void setLockedOut(bool lockedOut) {
    if (lockedOut == _lockedOut) return;
    if (lockedOut) _abandonBreak();
    _lockedOut = lockedOut;
    if (!lockedOut) {
      final now = _clock.elapsed();
      _resetDue(BreakKind.micro, from: now);
      _resetDue(BreakKind.long, from: now);
      _refillSnoozes();
      _mode = _Mode.monitoring;
      _awayFloor = now;
      _awayBegan = null;
      _awayWasLocked = false;
      _emit(EngineResumed(_clock.now()));
    }
    _publishPhase();
  }

  /// When the current timed pause lapses, or null if there is no deadline.
  DateTime? get pausedUntil => _pausedUntil;

  /// Resumes if a timed pause has run its course. Returns true while the
  /// engine remains paused by the user.
  bool _updateUserPause() {
    if (!_pausedByUser) return false;
    final until = _pausedUntil;
    if (until == null || _clock.now().isBefore(until)) return true;
    setPausedByUser(false);
    return false;
  }

  /// Applies new settings. Timers restart from now — predictable and simple.
  void updateConfig(BreakConfig config) {
    _config = config;
    final now = _clock.elapsed();
    _resetDue(BreakKind.micro, from: now);
    _resetDue(BreakKind.long, from: now);
    // New settings may raise or lower snoozeBudget; restart both budgets so
    // the counters can never exceed the freshly-configured ceiling.
    _refillSnoozes();
    if (_mode != _Mode.inBreak) _mode = _Mode.monitoring;
    _publishPhase();
  }

  EngineSnapshot snapshot() {
    final now = _clock.elapsed();
    return EngineSnapshot(
      savedAt: _clock.now(),
      microRemaining: _clampZero(_microDue - now),
      longRemaining: _clampZero(_longDue - now),
    );
  }

  void dispose() {
    _phaseController.close();
    _eventController.close();
  }

  // ---- internals -----------------------------------------------------------

  bool _deferCapReached(Duration now) =>
      _config.deferCap != null && now - _cycleDue >= _config.deferCap!;

  BreakKind _dueKind(Duration now) =>
      now >= _longDue - _mergeWindow ? BreakKind.long : _nextKind();

  bool _isAway(TickInput input) =>
      input.locked || input.idle >= _config.idleFireThreshold;

  /// Short heads-up before a break that was delayed (deferral or absence).
  void _rewarn(Duration now) {
    _fireAt = now + _shortLead;
    _mode = _Mode.warning;
    _emit(WarningIssued(_clock.now(), _activeKind, _shortLead));
  }

  void _trackAway(TickInput input, Duration now) {
    // A break *is* the rest, so being away during one is the whole point —
    // it is not a separate away span. Tracking it here used to credit the
    // same rest twice and, far worse, end the cycle from *inside* the break:
    // `_resolveAwaySpan` finished the cycle, so the `inBreak` case below
    // never ran, `BreakCompleted` never fired, and nothing ever told the
    // window to leave full-screen — trapping the user in an undecorated,
    // always-on-top window they could not close.
    if (_mode == _Mode.inBreak) {
      _awayBegan = null;
      _awayWasLocked = false;
      return;
    }
    if (_isAway(input)) {
      // Idle time started accumulating before it crossed the threshold —
      // backdate the span start for input-idle (but not for lock).
      //
      // Clamped to _awayFloor: the reported idle time runs straight through
      // any break the user just sat out, so an unclamped backdate would
      // measure the break itself as a fresh away span and credit a second
      // break the moment they touched the keyboard again.
      _awayBegan ??= input.locked
          ? now
          : _laterOf(now - input.idle, _awayFloor);
      _awayWasLocked = _awayWasLocked || input.locked;
      return;
    }
    final began = _awayBegan;
    if (began == null) return;
    final wasLocked = _awayWasLocked;
    _awayBegan = null;
    _awayWasLocked = false;
    _resolveAwaySpan(now - began, now, wasLocked: wasLocked);
  }

  void _resolveAwaySpan(
    Duration span,
    Duration now, {
    required bool wasLocked,
  }) {
    final outcome = wasLocked
        ? BreakOutcome.creditedLock
        : BreakOutcome.creditedIdle;
    if (span >= _config.longDuration) {
      _emit(BreakCredited(_clock.now(), BreakKind.long, outcome, span));
      _consecutiveSkips = 0;
      _finishCycle(BreakKind.long, now);
      return;
    }
    if (span >= _config.idleFireThreshold) {
      _emit(BreakCredited(_clock.now(), BreakKind.micro, outcome, span));
      _consecutiveSkips = 0;
      _finishCycle(BreakKind.micro, now);
      return;
    }
    // Span too short to credit. If a break came due during the absence,
    // give a short warning on return instead of seizing the screen cold.
    final cyclePending = _mode == _Mode.warning || _mode == _Mode.deferred;
    if (cyclePending && now >= _fireAt) {
      _rewarn(now);
    } else if (_mode == _Mode.monitoring && now >= _nextDue()) {
      _setDue(_nextKind(), now + _shortLead);
    }
  }

  /// Ends a break that is on screen when the engine stops running it
  /// (user pause, work window closing). Without this the mode would stay
  /// `inBreak` while `tick` returns early, so no completion event would ever
  /// fire and the break overlay would never be told to stand down.
  void _abandonBreak() {
    if (_mode != _Mode.inBreak) return;
    _emit(BreakEscaped(_clock.now(), _activeKind));
    _finishCycle(_activeKind, _clock.elapsed());
  }

  /// Holds all scheduling while something on screen must not be interrupted.
  ///
  /// Unlike the busy/deferral path this has no cap: a film is two hours, and
  /// a cap would simply guarantee the interruption it exists to prevent.
  bool _updateMediaPause(TickInput input) {
    if (input.presenting && !_pausedByMedia) {
      if (_mode == _Mode.inBreak) {
        // A break already seen on screen is left to finish (abandoning it
        // would log a BreakEscaped the user did not earn). If the break never
        // took focus, the video is in front of it, so stand down cleanly.
        if (_breakEverFocused) return false;
        _mode = _Mode.monitoring;
        _strictNow = false;
        _heldSince = null;
      }
      _pausedByMedia = true;
      _presentingApp = input.presentingApp;
      _emit(EnginePausedByMedia(_clock.now(), byApp: input.presentingApp));
    } else if (!input.presenting && _pausedByMedia) {
      _pausedByMedia = false;
      _presentingApp = null;
      final now = _clock.elapsed();
      // Timers are deliberately NOT reset. Two hours of fullscreen video is
      // still two hours of screen time; restarting the interval would mean a
      // long film buys the user zero breaks. The schedule simply resumes
      // where it left off.
      //
      // Sitting through a film is not rest either, so nothing before this
      // moment may be credited as an away span.
      _awayFloor = now;
      _awayBegan = null;
      _awayWasLocked = false;
      final due = _nextDue();
      if (now >= due - _config.warningLead) {
        // Already due (usually well past it). Give the short heads-up rather
        // than seizing the screen the instant the credits roll.
        _activeKind = _dueKind(now);
        _cycleDue = due;
        _rewarn(now);
      } else {
        _mode = _Mode.monitoring;
      }
      _emit(EngineResumed(_clock.now()));
    } else if (_pausedByMedia && input.presentingApp != _presentingApp) {
      _presentingApp = input.presentingApp; // one player handed off to another
    }
    return _pausedByMedia;
  }

  /// Which app is currently holding breaks back, when the desktop says.
  String? get presentingApp => _presentingApp;

  bool _updateWorkHoursPause() {
    final within = _config.isWithinWorkHours(_clock.now());
    if (!within && !_pausedByHours) {
      _abandonBreak();
      _pausedByHours = true;
      _emit(EnginePausedByWorkHours(_clock.now()));
      _publishPhase();
    } else if (within && _pausedByHours) {
      _pausedByHours = false;
      final now = _clock.elapsed();
      _resetDue(BreakKind.micro, from: now);
      _resetDue(BreakKind.long, from: now);
      _refillSnoozes();
      _mode = _Mode.monitoring;
      // Time spent paused is not rest to be credited.
      _awayFloor = now;
      _awayBegan = null;
      _awayWasLocked = false;
      _emit(EngineResumed(_clock.now()));
      _publishPhase();
    }
    return _pausedByHours;
  }

  /// Whether the break on screen is actually being taken.
  ///
  /// Focus is the direct evidence, but two other states are rest just as
  /// honestly: a locked session, and a user who has not touched the machine
  /// for [BreakConfig.idleFireThreshold] — the same span the engine already
  /// credits as a break elsewhere. The idle case also keeps a break from
  /// hanging forever when someone alt-tabs away and then leaves the desk.
  bool _isAttending(TickInput input) =>
      input.breakFocused ||
      input.locked ||
      (_breakEverFocused &&
          !input.presenting &&
          input.idle >= _config.idleFireThreshold);

  void _startBreak(Duration now) {
    _mode = _Mode.inBreak;
    _breakEndsAt = now + _config.breakDuration(_activeKind);
    _lastBreakTick = now;
    _heldSince = null;
    _breakEverFocused = false;
    _strictNow = _snoozesLeftFor(_activeKind) <= 0 && _config.strictMode;
    _emit(BreakStarted(_clock.now(), _activeKind, strict: _strictNow));
  }

  void _defer(Duration now) {
    _mode = _Mode.deferred;
    _deferRecheckAt = now + _config.deferRecheck;
    _emit(
      BreakDeferred(
        _clock.now(),
        _activeKind,
        totalDeferral: _clampZero(now - _cycleDue),
      ),
    );
  }

  /// Ends the current break cycle for [kind] and reschedules.
  /// A long break always resets the micro timer too.
  void _finishCycle(BreakKind kind, Duration now) {
    _resetDue(kind, from: now);
    _snoozesLeft[kind] = _config.snoozeBudget;
    // A long break rests the eyes too, so it restarts the micro cycle — and
    // a restarted cycle gets its budget back. Only *this* path may refill the
    // micro budget; a micro cycle finishing must never touch the long one's,
    // which may be mid-snooze while its break sits pending.
    if (kind == BreakKind.long) {
      _resetDue(BreakKind.micro, from: now);
      _snoozesLeft[BreakKind.micro] = _config.snoozeBudget;
    }
    _mode = _Mode.monitoring;
    _strictNow = false;
    // Rest up to this point is settled; nothing before it may be credited
    // again.
    _awayFloor = now;
    _awayBegan = null;
    _awayWasLocked = false;
  }

  static Duration _laterOf(Duration a, Duration b) => a > b ? a : b;

  /// If both breaks fall due within this window, the long one absorbs the
  /// micro one (nobody wants an eye break two minutes before a long break).
  static const Duration _mergeWindow = Duration(minutes: 2);

  BreakKind _nextKind() =>
      _longDue <= _microDue + _mergeWindow ? BreakKind.long : BreakKind.micro;

  Duration _nextDue() => _nextKind() == BreakKind.long ? _longDue : _microDue;

  /// Reschedules [kind]'s timer. Deliberately free of side effects: this used
  /// to refill the snooze budget, which meant any micro reschedule silently
  /// rearmed a pending long break's snoozes. Budget changes now live only at
  /// real cycle boundaries.
  void _resetDue(BreakKind kind, {required Duration from}) {
    _setDue(kind, from + _config.interval(kind));
  }

  void _setDue(BreakKind kind, Duration due) {
    if (kind == BreakKind.micro) {
      _microDue = due;
    } else {
      _longDue = due;
    }
  }

  void _emit(EngineEvent event) {
    if (!_eventController.isClosed) _eventController.add(event);
  }

  void _publishPhase() {
    if (!_phaseController.isClosed) _phaseController.add(phase);
  }

  static Duration _clampZero(Duration d) => d.isNegative ? Duration.zero : d;
}

enum _Mode { monitoring, warning, deferred, inBreak }
