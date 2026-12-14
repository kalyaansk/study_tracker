import '../models/active_timer_state.dart';
import '../models/study_session.dart';

/// Pure timestamp-based timer math engine (immune to browser throttling, sleep, or tab reloads).
abstract final class TimerEngine {
  /// Minimum duration required for a stopped timer session to be saved (Business Rule #3).
  static const int minValidSessionSeconds = 60;

  /// Sleep-gap threshold (>95s exceeds Chrome's 60s background-tab timer throttle).
  static const Duration sleepGapThreshold = Duration(seconds: 95);

  /// True when the gap between the last awake heartbeat and [nowUtc] indicates
  /// the laptop slept or froze rather than normal background-tab throttling.
  static bool isSleepGapExceeded(DateTime? lastHeartbeatUtc, DateTime nowUtc) {
    if (lastHeartbeatUtc == null) return false;
    return nowUtc.toUtc().difference(lastHeartbeatUtc.toUtc()) >
        sleepGapThreshold;
  }

  /// Pauses a running timer and rolls its effective pause timestamp back to
  /// [rollbackAtUtc] so sleep duration is never counted toward study time.
  static ActiveTimerState pauseWithRollback(
    ActiveTimerState state,
    DateTime rollbackAtUtc,
  ) {
    final targetUtc = rollbackAtUtc.toUtc();
    final effectivePauseUtc = (state.startedAtUtc != null &&
            targetUtc.isBefore(state.startedAtUtc!.toUtc()))
        ? state.startedAtUtc!.toUtc()
        : targetUtc;

    return state.copyWith(
      isRunning: false,
      isPaused: true,
      pausedAtUtc: effectivePauseUtc,
      lastHeartbeatUtc: effectivePauseUtc,
    );
  }

  /// Computes exact elapsed active focus seconds from persisted UTC timestamps.
  static int computeElapsedSeconds(ActiveTimerState state, DateTime nowUtc) {
    if (!state.hasActiveSession || state.startedAtUtc == null) {
      return 0;
    }

    final referenceUtc =
        (state.isPaused && state.pausedAtUtc != null) ? state.pausedAtUtc! : nowUtc.toUtc();

    final rawDiff = referenceUtc.difference(state.startedAtUtc!.toUtc()).inSeconds;
    final net = rawDiff - state.accumulatedPausedSeconds;
    return net < 0 ? 0 : net;
  }

  /// Computes fractional elapsed seconds for smooth 60 FPS progress ring sweep.
  static double computeElapsedFractionalSeconds(
    ActiveTimerState state,
    DateTime nowUtc,
  ) {
    if (!state.hasActiveSession || state.startedAtUtc == null) {
      return 0.0;
    }
    final referenceUtc =
        (state.isPaused && state.pausedAtUtc != null) ? state.pausedAtUtc! : nowUtc.toUtc();
    final rawMs =
        referenceUtc.difference(state.startedAtUtc!.toUtc()).inMilliseconds;
    final netMs = rawMs - (state.accumulatedPausedSeconds * 1000);
    return netMs <= 0 ? 0.0 : netMs / 1000.0;
  }

  /// Display seconds shown on the hero clock:
  /// - Stopwatch: elapsed seconds counting upward
  /// - Pomodoro / Countdown: remaining seconds counting downward (or configured target when idle)
  static int computeDisplaySeconds(ActiveTimerState state, DateTime nowUtc) {
    if (!state.hasActiveSession) {
      return state.mode == TimerMode.stopwatch ? 0 : state.targetDurationSeconds;
    }

    final elapsed = computeElapsedSeconds(state, nowUtc);
    if (state.mode == TimerMode.stopwatch) {
      return elapsed;
    }
    final remaining = state.targetDurationSeconds - elapsed;
    return remaining < 0 ? 0 : remaining;
  }

  /// Progress fraction [0.0, 1.0] for the luminous circular progress ring.
  static double computeProgress(ActiveTimerState state, DateTime nowUtc) {
    if (!state.hasActiveSession) {
      return state.mode == TimerMode.stopwatch ? 0.0 : 1.0;
    }

    final elapsed = computeElapsedFractionalSeconds(state, nowUtc);
    if (state.mode == TimerMode.stopwatch) {
      // Smooth 60-minute ambient sweep in flow mode.
      return (elapsed % 3600.0) / 3600.0;
    }
    if (state.targetDurationSeconds <= 0) return 0.0;
    return (elapsed / state.targetDurationSeconds).clamp(0.0, 1.0);
  }

  /// True when a Pomodoro or Countdown interval has reached 00:00:00.
  static bool isIntervalCompleted(ActiveTimerState state, DateTime nowUtc) {
    if (!state.isRunning || state.mode == TimerMode.stopwatch) return false;
    return computeElapsedSeconds(state, nowUtc) >= state.targetDurationSeconds;
  }

  static bool isValidSessionDuration(int elapsedSeconds) {
    return elapsedSeconds >= minValidSessionSeconds;
  }
}
