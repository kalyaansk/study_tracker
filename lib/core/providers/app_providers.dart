import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:uuid/uuid.dart';

import '../../app/theme/glass_tokens.dart';
import '../models/active_timer_state.dart';
import '../models/study_group.dart';
import '../models/study_session.dart';
import '../models/study_subject.dart';
import '../models/user_preferences.dart';
import '../repositories/repositories.dart';
import '../seed/demo_seed_data.dart';
import '../services/analytics_aggregator.dart';
import '../services/duration_formatter.dart';
import '../services/midnight_session_splitter.dart';
import '../services/overlap_validator.dart';
import '../services/streak_calculator.dart';
import '../services/system_presence_service.dart';
import '../services/timer_engine.dart';
import '../services/web_platform_service.dart';
import '../storage/local_json_store.dart';
import '../storage/local_repositories.dart';

const _uuid = Uuid();

// ============================================================================
// 1. Storage & Repository Providers (Swap here for Firebase Firestore in V2)
// ============================================================================

/// Must be overridden in `ProviderScope` at startup after `SharedPreferences.getInstance()`.
final sharedPreferencesProvider = Provider<SharedPreferences>((ref) {
  throw UnimplementedError('sharedPreferencesProvider must be overridden in main()');
});

final localJsonStoreProvider = Provider<LocalJsonStore>((ref) {
  return LocalJsonStore(ref.watch(sharedPreferencesProvider));
});

final groupRepositoryProvider = Provider<StudyGroupRepository>((ref) {
  return LocalStudyGroupRepository(ref.watch(localJsonStoreProvider));
});

final subjectRepositoryProvider = Provider<SubjectRepository>((ref) {
  return LocalSubjectRepository(ref.watch(localJsonStoreProvider));
});

final sessionRepositoryProvider = Provider<SessionRepository>((ref) {
  return LocalSessionRepository(ref.watch(localJsonStoreProvider));
});

final activeTimerRepositoryProvider = Provider<ActiveTimerRepository>((ref) {
  return LocalActiveTimerRepository(ref.watch(localJsonStoreProvider));
});

final preferencesRepositoryProvider = Provider<PreferencesRepository>((ref) {
  return LocalPreferencesRepository(ref.watch(localJsonStoreProvider));
});

final backupRepositoryProvider = Provider<BackupRepository>((ref) {
  return LocalBackupRepository(ref.watch(localJsonStoreProvider));
});

// ============================================================================
// 2. App Bootstrap (First-Launch Demo Seed + Initial Load)
// ============================================================================

/// Runs once at app launch: seeds realistic Stitch demo data on first visit,
/// never re-seeding after user clears data.
Future<void> ensureLocalStorageSeeded(SharedPreferences prefs) async {
  final store = LocalJsonStore(prefs);
  if (store.hasInitialized) return;

  final seed = buildStitchDemoSeed();
  await store.writeJsonList(
    LocalJsonStore.keyGroups,
    seed.groups.map((e) => e.toJson()).toList(),
  );
  await store.writeJsonList(
    LocalJsonStore.keySubjects,
    seed.subjects.map((e) => e.toJson()).toList(),
  );
  await store.writeJsonList(
    LocalJsonStore.keySessions,
    seed.sessions.map((e) => e.toJson()).toList(),
  );
  await store.writeJsonMap(
    LocalJsonStore.keyPreferences,
    const UserPreferences().toJson(),
  );
  await store.markInitialized(seededDemoData: true);
}

// ============================================================================
// 3. Domain State Notifiers
// ============================================================================

class GroupsNotifier extends StateNotifier<List<StudyGroup>> {
  GroupsNotifier(this._repo, List<StudyGroup> initial) : super(initial);

  final StudyGroupRepository _repo;

  Future<void> reload() async {
    state = await _repo.loadAll();
  }

  Future<StudyGroup> createGroup({
    required String name,
    required String colorHex,
    String iconKey = 'folder',
    int weeklyTargetMinutes = 0,
  }) async {
    final now = DateTime.now().toUtc();
    final group = StudyGroup(
      id: _uuid.v4(),
      name: name.trim(),
      colorHex: colorHex,
      iconKey: iconKey,
      weeklyTargetMinutes: weeklyTargetMinutes,
      sortOrder: state.length,
      createdAtUtc: now,
      updatedAtUtc: now,
    );
    state = [...state, group];
    await _repo.saveAll(state);
    return group;
  }

  Future<void> updateGroup(StudyGroup updated) async {
    final now = DateTime.now().toUtc();
    state = [
      for (final g in state)
        if (g.id == updated.id) updated.copyWith(updatedAtUtc: now) else g,
    ];
    await _repo.saveAll(state);
  }

  Future<void> setArchived(String groupId, {required bool archived}) async {
    final now = DateTime.now().toUtc();
    state = [
      for (final g in state)
        if (g.id == groupId)
          g.copyWith(isArchived: archived, updatedAtUtc: now)
        else
          g,
    ];
    await _repo.saveAll(state);
  }

  Future<void> deleteGroup(String groupId) async {
    state = state.where((g) => g.id != groupId).toList();
    await _repo.saveAll(state);
  }
}

class SubjectsNotifier extends StateNotifier<List<StudySubject>> {
  SubjectsNotifier(this._repo, List<StudySubject> initial) : super(initial);

  final SubjectRepository _repo;

  Future<void> reload() async {
    state = await _repo.loadAll();
  }

  Future<StudySubject> createSubject({
    required String groupId,
    required String name,
    String iconKey = 'menu_book',
    int weeklyTargetMinutes = 0,
    String? colorHexOverride,
  }) async {
    final now = DateTime.now().toUtc();
    final siblings = state.where((s) => s.groupId == groupId).toList();
    final subject = StudySubject(
      id: _uuid.v4(),
      groupId: groupId,
      name: name.trim(),
      colorHexOverride: colorHexOverride,
      shadeIndex: siblings.length,
      iconKey: iconKey,
      weeklyTargetMinutes: weeklyTargetMinutes,
      sortOrder: siblings.length,
      createdAtUtc: now,
      updatedAtUtc: now,
    );
    state = [...state, subject];
    await _repo.saveAll(state);
    return subject;
  }

  Future<void> updateSubject(StudySubject updated) async {
    final now = DateTime.now().toUtc();
    state = [
      for (final s in state)
        if (s.id == updated.id) updated.copyWith(updatedAtUtc: now) else s,
    ];
    await _repo.saveAll(state);
  }

  Future<void> setArchived(String subjectId, {required bool archived}) async {
    final now = DateTime.now().toUtc();
    state = [
      for (final s in state)
        if (s.id == subjectId)
          s.copyWith(isArchived: archived, updatedAtUtc: now)
        else
          s,
    ];
    await _repo.saveAll(state);
  }

  Future<void> setArchivedForGroup(
    String groupId, {
    required bool archived,
  }) async {
    final now = DateTime.now().toUtc();
    state = [
      for (final s in state)
        if (s.groupId == groupId)
          s.copyWith(isArchived: archived, updatedAtUtc: now)
        else
          s,
    ];
    await _repo.saveAll(state);
  }

  Future<void> deleteSubject(String subjectId) async {
    state = state.where((s) => s.id != subjectId).toList();
    await _repo.saveAll(state);
  }

  Future<void> deleteSubjectsForGroup(String groupId) async {
    state = state.where((s) => s.groupId != groupId).toList();
    await _repo.saveAll(state);
  }
}

class SessionsNotifier extends StateNotifier<List<StudySession>> {
  SessionsNotifier(this._repo, List<StudySession> initial) : super(initial);

  final SessionRepository _repo;

  Future<void> reload() async {
    state = await _repo.loadAll();
  }

  Future<void> addSession(StudySession session) async {
    final slices = MidnightSessionSplitter.splitIfCrossesMidnight(session);
    final updated = [...slices, ...state]
      ..sort((a, b) => b.startTimeUtc.compareTo(a.startTimeUtc));
    state = updated;
    await _repo.saveAll(state);
  }

  Future<void> updateSession(StudySession session) async {
    final now = DateTime.now().toUtc();
    final filtered = state.where((s) => s.id != session.id).toList();
    final slices = MidnightSessionSplitter.splitIfCrossesMidnight(
      session.copyWith(updatedAtUtc: now),
    );
    final updated = [...slices, ...filtered]
      ..sort((a, b) => b.startTimeUtc.compareTo(a.startTimeUtc));
    state = updated;
    await _repo.saveAll(state);
  }

  Future<void> deleteSession(String sessionId) async {
    state = state.where((s) => s.id != sessionId).toList();
    await _repo.saveAll(state);
  }

  StudySession? checkOverlap({
    required DateTime startUtc,
    required DateTime endUtc,
    String? ignoreSessionId,
  }) {
    return OverlapValidator.findOverlap(
      proposedStartUtc: startUtc,
      proposedEndUtc: endUtc,
      existingSessions: state,
      ignoreSessionId: ignoreSessionId,
    );
  }
}

class PreferencesNotifier extends StateNotifier<UserPreferences> {
  PreferencesNotifier(this._repo, UserPreferences initial) : super(initial);

  final PreferencesRepository _repo;

  Future<void> reload() async {
    state = await _repo.load();
  }

  Future<void> update(UserPreferences next) async {
    state = next;
    await _repo.save(next);
  }
}

final groupsProvider =
    StateNotifierProvider<GroupsNotifier, List<StudyGroup>>((ref) {
  final store = ref.watch(localJsonStoreProvider);
  final initial = store
      .readJsonList(LocalJsonStore.keyGroups)
      .map(StudyGroup.fromJson)
      .toList()
    ..sort((a, b) => a.sortOrder.compareTo(b.sortOrder));
  return GroupsNotifier(ref.watch(groupRepositoryProvider), initial);
});

final subjectsProvider =
    StateNotifierProvider<SubjectsNotifier, List<StudySubject>>((ref) {
  final store = ref.watch(localJsonStoreProvider);
  final initial = store
      .readJsonList(LocalJsonStore.keySubjects)
      .map(StudySubject.fromJson)
      .toList()
    ..sort((a, b) => a.sortOrder.compareTo(b.sortOrder));
  return SubjectsNotifier(ref.watch(subjectRepositoryProvider), initial);
});

final sessionsProvider =
    StateNotifierProvider<SessionsNotifier, List<StudySession>>((ref) {
  final store = ref.watch(localJsonStoreProvider);
  final initial = store
      .readJsonList(LocalJsonStore.keySessions)
      .map(StudySession.fromJson)
      .toList()
    ..sort((a, b) => b.startTimeUtc.compareTo(a.startTimeUtc));
  return SessionsNotifier(ref.watch(sessionRepositoryProvider), initial);
});

final preferencesProvider =
    StateNotifierProvider<PreferencesNotifier, UserPreferences>((ref) {
  final store = ref.watch(localJsonStoreProvider);
  final raw = store.readJsonMap(LocalJsonStore.keyPreferences);
  final initial =
      raw != null ? UserPreferences.fromJson(raw) : const UserPreferences();
  return PreferencesNotifier(ref.watch(preferencesRepositoryProvider), initial);
});

/// Resolved Glass Theme Mode derived from persisted UserPreferences.
final resolvedThemeModeProvider = Provider<AppGlassThemeMode>((ref) {
  return ref.watch(preferencesProvider.select((p) => p.themeMode));
});

// ============================================================================
// 4. Active Focus Timer Controller (Timestamp-Based, Zero Drift)
// ============================================================================

class TimerActionFeedback {
  const TimerActionFeedback({
    required this.message,
    this.isWarning = false,
  });

  final String message;
  final bool isWarning;
}

class TimerViewState {
  const TimerViewState({
    required this.timer,
    required this.nowUtc,
    this.lastFeedback,
    this.autoPauseNotice,
  });

  final ActiveTimerState timer;
  final DateTime nowUtc;
  final TimerActionFeedback? lastFeedback;
  final String? autoPauseNotice;

  int get elapsedSeconds => TimerEngine.computeElapsedSeconds(timer, nowUtc);
  int get displaySeconds => TimerEngine.computeDisplaySeconds(timer, nowUtc);
  double get progress => TimerEngine.computeProgress(timer, nowUtc);

  TimerViewState copyWith({
    ActiveTimerState? timer,
    DateTime? nowUtc,
    TimerActionFeedback? lastFeedback,
    bool clearFeedback = false,
    String? autoPauseNotice,
    bool clearAutoPauseNotice = false,
  }) {
    return TimerViewState(
      timer: timer ?? this.timer,
      nowUtc: nowUtc ?? this.nowUtc,
      lastFeedback:
          clearFeedback ? null : (lastFeedback ?? this.lastFeedback),
      autoPauseNotice: clearAutoPauseNotice
          ? null
          : (autoPauseNotice ?? this.autoPauseNotice),
    );
  }
}

class ActiveTimerController extends StateNotifier<TimerViewState> {
  ActiveTimerController(this._ref, ActiveTimerState initial)
      : super(TimerViewState(timer: initial, nowUtc: DateTime.now().toUtc())) {
    final now = DateTime.now().toUtc();
    if (_prefs.autoPauseOnLockOrSleep) {
      unawaited(syncSystemPresenceMonitor());
    }

    if (initial.isRunning) {
      // Cold-start sleep-gap check (e.g., if tab was unloaded/reloaded after laptop sleep).
      if (_prefs.autoPauseOnLockOrSleep &&
          TimerEngine.isSleepGapExceeded(initial.lastHeartbeatUtc, now)) {
        unawaited(
          autoPauseForLockOrSleep(rollbackToUtc: initial.lastHeartbeatUtc!),
        );
      } else {
        _lastHeartbeatUtc = now;
        _startTicker();
        _syncTabTitle();
      }
    }
  }

  static const String _autoPauseMessage =
      'Timer auto-paused while Mac was locked or asleep';

  final Ref _ref;
  final SystemPresenceService _presenceService = SystemPresenceService();
  Timer? _ticker;
  DateTime? _lastHeartbeatUtc;
  int _heartbeatTicksSincePersist = 0;

  ActiveTimerRepository get _repo => _ref.read(activeTimerRepositoryProvider);
  UserPreferences get _prefs => _ref.read(preferencesProvider);

  Future<IdlePermissionStatus> syncSystemPresenceMonitor() async {
    if (_prefs.autoPauseOnLockOrSleep) {
      return _presenceService.start(
        onLockDetected: () {
          unawaited(autoPauseForLockOrSleep());
        },
      );
    } else {
      _presenceService.dispose();
      return IdlePermissionStatus.unsupported;
    }
  }

  void _startTicker() {
    _ticker?.cancel();
    _lastHeartbeatUtc = DateTime.now().toUtc();
    _heartbeatTicksSincePersist = 0;
    _ticker = Timer.periodic(const Duration(seconds: 1), (_) {
      handleHeartbeatTick(DateTime.now().toUtc());
    });
  }

  /// Processes a single 1-second tick (or wake event), checking for >95s sleep gaps
  /// before evaluating Pomodoro/Countdown completion so sleep time is never logged.
  @visibleForTesting
  void handleHeartbeatTick(DateTime nowUtc) {
    if (!state.timer.isRunning) return;

    if (_prefs.autoPauseOnLockOrSleep &&
        TimerEngine.isSleepGapExceeded(_lastHeartbeatUtc, nowUtc)) {
      unawaited(autoPauseForLockOrSleep(rollbackToUtc: _lastHeartbeatUtc!));
      return;
    }

    _lastHeartbeatUtc = nowUtc;
    _heartbeatTicksSincePersist++;
    final updatedTimer = _heartbeatTicksSincePersist >= 15
        ? state.timer.copyWith(lastHeartbeatUtc: nowUtc)
        : state.timer;

    state = state.copyWith(timer: updatedTimer, nowUtc: nowUtc);

    if (_heartbeatTicksSincePersist >= 15) {
      _heartbeatTicksSincePersist = 0;
      unawaited(_repo.save(updatedTimer));
    }

    _syncTabTitle();
    if (TimerEngine.isIntervalCompleted(state.timer, nowUtc)) {
      unawaited(_handleIntervalCompleted(nowUtc));
    }
  }

  /// Pauses the running timer when OS screen lock, document freeze, or >95s sleep gap
  /// is detected, rolling elapsed time back to [rollbackToUtc] (last awake heartbeat).
  Future<void> autoPauseForLockOrSleep({DateTime? rollbackToUtc}) async {
    if (!state.timer.isRunning || !_prefs.autoPauseOnLockOrSleep) return;
    _stopTicker();

    final rollback =
        rollbackToUtc ?? _lastHeartbeatUtc ?? DateTime.now().toUtc();
    final paused = TimerEngine.pauseWithRollback(state.timer, rollback);
    _lastHeartbeatUtc = null;

    await _persist(
      paused,
      feedback: const TimerActionFeedback(
        message: _autoPauseMessage,
        isWarning: true,
      ),
      autoPauseNotice: _autoPauseMessage,
    );
  }

  void clearAutoPauseNotice() {
    if (state.autoPauseNotice != null) {
      state = state.copyWith(clearAutoPauseNotice: true);
    }
  }

  void _stopTicker() {
    _ticker?.cancel();
    _ticker = null;
  }

  void _syncTabTitle() {
    if (!state.timer.isRunning) {
      WebPlatformService.setDocumentTitle('Study Tracker');
      return;
    }
    final subjects = _ref.read(subjectsProvider);
    final subject = subjects
        .where((s) => s.id == state.timer.subjectId)
        .firstOrNull;
    final label = state.timer.pomodoroPhase == PomodoroPhase.focus
        ? (subject?.name ?? 'Focus')
        : 'Break';
    final clock = DurationFormatter.formatTabClock(state.displaySeconds);
    WebPlatformService.setDocumentTitle('$clock • $label');
  }

  Future<void> _persist(
    ActiveTimerState next, {
    TimerActionFeedback? feedback,
    String? autoPauseNotice,
    bool preserveAutoPauseNotice = false,
  }) async {
    final now = DateTime.now().toUtc();
    state = TimerViewState(
      timer: next,
      nowUtc: now,
      lastFeedback: feedback,
      autoPauseNotice: autoPauseNotice ??
          (preserveAutoPauseNotice ? state.autoPauseNotice : null),
    );
    await _repo.save(next);
    _syncTabTitle();
  }

  void clearFeedback() {
    if (state.lastFeedback != null) {
      state = state.copyWith(clearFeedback: true);
    }
  }

  /// Ensures a valid active subject is selected if available.
  String? _resolveSubjectId([String? preferred]) {
    final activeSubjects = _ref
        .read(subjectsProvider)
        .where((s) => !s.isArchived)
        .toList();
    if (activeSubjects.isEmpty) return null;
    if (preferred != null && activeSubjects.any((s) => s.id == preferred)) {
      return preferred;
    }
    if (state.timer.subjectId != null &&
        activeSubjects.any((s) => s.id == state.timer.subjectId)) {
      return state.timer.subjectId;
    }
    return activeSubjects.first.id;
  }

  int _defaultTargetForMode(TimerMode mode, {PomodoroPhase phase = PomodoroPhase.focus}) {
    switch (mode) {
      case TimerMode.stopwatch:
        return 0;
      case TimerMode.countdown:
        return _prefs.countdownDefaultMinutes * 60;
      case TimerMode.pomodoro:
        return switch (phase) {
          PomodoroPhase.focus => _prefs.pomodoroFocusMinutes * 60,
          PomodoroPhase.shortBreak => _prefs.pomodoroShortBreakMinutes * 60,
          PomodoroPhase.longBreak => _prefs.pomodoroLongBreakMinutes * 60,
        };
    }
  }

  Future<void> setMode(TimerMode mode) async {
    if (state.timer.mode == mode) return;
    if (state.timer.hasActiveSession) {
      // Save or discard current active run before switching timer mode cleanly.
      await stopAndSave();
    }
    final next = ActiveTimerState.idle(
      subjectId: _resolveSubjectId(),
      mode: mode,
      targetDurationSeconds: _defaultTargetForMode(mode),
    ).copyWith(
      draftNote: state.timer.draftNote,
      draftTags: state.timer.draftTags,
    );
    await _persist(next);
  }

  Future<void> setCountdownMinutes(int minutes) async {
    final clamped = minutes.clamp(5, 240);
    await _ref
        .read(preferencesProvider.notifier)
        .update(_prefs.copyWith(countdownDefaultMinutes: clamped));
    if (!state.timer.hasActiveSession && state.timer.mode == TimerMode.countdown) {
      await _persist(
        state.timer.copyWith(targetDurationSeconds: clamped * 60),
      );
    }
  }

  Future<void> startOrTogglePause() async {
    if (state.timer.isRunning) {
      await pause();
    } else if (state.timer.isPaused) {
      await resume();
    } else {
      await start();
    }
  }

  Future<void> start({String? subjectId}) async {
    final resolvedId = _resolveSubjectId(subjectId);
    if (resolvedId == null) {
      state = state.copyWith(
        lastFeedback: const TimerActionFeedback(
          message: 'Create a subject first to start a study session.',
          isWarning: true,
        ),
      );
      return;
    }

    final now = DateTime.now().toUtc();
    final target = state.timer.mode == TimerMode.stopwatch
        ? 0
        : (state.timer.targetDurationSeconds > 0
            ? state.timer.targetDurationSeconds
            : _defaultTargetForMode(state.timer.mode));

    final next = state.timer.copyWith(
      isRunning: true,
      isPaused: false,
      subjectId: resolvedId,
      startedAtUtc: now,
      clearPausedAtUtc: true,
      lastHeartbeatUtc: now,
      accumulatedPausedSeconds: 0,
      targetDurationSeconds: target,
    );
    _startTicker();
    await _persist(next);
  }

  Future<void> pause() async {
    if (!state.timer.isRunning) return;
    _stopTicker();
    final now = DateTime.now().toUtc();
    _lastHeartbeatUtc = null;
    final next = state.timer.copyWith(
      isRunning: false,
      isPaused: true,
      pausedAtUtc: now,
      lastHeartbeatUtc: now,
    );
    await _persist(next);
  }

  Future<void> resume() async {
    if (!state.timer.isPaused || state.timer.pausedAtUtc == null) return;
    final now = DateTime.now().toUtc();
    final pausedDelta =
        now.difference(state.timer.pausedAtUtc!).inSeconds.clamp(0, 86400 * 7);
    final next = state.timer.copyWith(
      isRunning: true,
      isPaused: false,
      clearPausedAtUtc: true,
      lastHeartbeatUtc: now,
      accumulatedPausedSeconds:
          state.timer.accumulatedPausedSeconds + pausedDelta,
    );
    _startTicker();
    await _persist(next);
  }

  /// Seamless mid-session subject switch (FR-03 / Journey 2):
  /// Saves active session (>= 60s) or discards (< 60s) and immediately starts the new subject.
  Future<void> selectOrSwitchSubject(String newSubjectId) async {
    if (newSubjectId == state.timer.subjectId) return;

    if (!state.timer.hasActiveSession) {
      await _persist(state.timer.copyWith(subjectId: newSubjectId));
      return;
    }

    final wasRunning = state.timer.isRunning;
    final saveMsg = await _finalizeActiveFocusIfEligible(DateTime.now().toUtc());
    _stopTicker();

    final now = DateTime.now().toUtc();
    final target = _defaultTargetForMode(state.timer.mode);
    final next = ActiveTimerState(
      isRunning: wasRunning,
      isPaused: !wasRunning,
      mode: state.timer.mode,
      subjectId: newSubjectId,
      startedAtUtc: now,
      pausedAtUtc: wasRunning ? null : now,
      accumulatedPausedSeconds: 0,
      targetDurationSeconds: target,
      pomodoroPhase: PomodoroPhase.focus,
      pomodoroCycleIndex: state.timer.pomodoroCycleIndex,
      draftNote: '',
      draftTags: state.timer.draftTags,
    );
    if (wasRunning) {
      _startTicker();
    }

    final newName = _ref
            .read(subjectsProvider)
            .where((s) => s.id == newSubjectId)
            .firstOrNull
            ?.name ??
        'Subject';

    await _persist(
      next,
      feedback: TimerActionFeedback(
        message: saveMsg != null
            ? '$saveMsg · Switched to $newName'
            : 'Switched to $newName',
      ),
    );
  }

  Future<void> stopAndSave() async {
    _stopTicker();
    if (!state.timer.hasActiveSession) return;

    final now = DateTime.now().toUtc();
    final isBreak = state.timer.mode == TimerMode.pomodoro &&
        state.timer.pomodoroPhase != PomodoroPhase.focus;

    TimerActionFeedback feedback;
    if (isBreak) {
      feedback = const TimerActionFeedback(message: 'Break ended — ready to focus');
    } else {
      final elapsed = TimerEngine.computeElapsedSeconds(state.timer, now);
      if (!TimerEngine.isValidSessionDuration(elapsed)) {
        feedback = const TimerActionFeedback(
          message: "Sessions under 1 min aren't saved",
          isWarning: true,
        );
      } else {
        await _saveSessionFromState(state.timer, elapsed, now);
        feedback = TimerActionFeedback(
          message:
              'Saved ${DurationFormatter.formatHuman(elapsed)} study session',
        );
      }
    }

    final resetState = ActiveTimerState.idle(
      subjectId: _resolveSubjectId(state.timer.subjectId),
      mode: state.timer.mode,
      targetDurationSeconds: _defaultTargetForMode(state.timer.mode),
    );
    await _persist(resetState, feedback: feedback);
  }

  Future<void> skipBreakToFocus() async {
    if (state.timer.pomodoroPhase == PomodoroPhase.focus) return;
    _stopTicker();
    final next = ActiveTimerState.idle(
      subjectId: _resolveSubjectId(state.timer.subjectId),
      mode: TimerMode.pomodoro,
      targetDurationSeconds: _defaultTargetForMode(TimerMode.pomodoro),
    ).copyWith(
      pomodoroCycleIndex: state.timer.pomodoroCycleIndex,
      draftTags: state.timer.draftTags,
    );
    await _persist(
      next,
      feedback: const TimerActionFeedback(message: 'Ready for next focus block'),
    );
  }

  Future<void> updateDraftNote(String note) async {
    final next = state.timer.copyWith(draftNote: note);
    state = state.copyWith(timer: next);
    await _repo.save(next);
  }

  Future<void> toggleDraftTag(String tag) async {
    final tags = List<String>.from(state.timer.draftTags);
    if (tags.contains(tag)) {
      tags.remove(tag);
    } else {
      tags.add(tag);
    }
    final next = state.timer.copyWith(draftTags: tags);
    await _persist(next);
  }

  Future<void> syncAfterStorageReset() async {
    _stopTicker();
    final next = ActiveTimerState.idle(
      subjectId: _resolveSubjectId(),
      mode: TimerMode.pomodoro,
      targetDurationSeconds: _defaultTargetForMode(TimerMode.pomodoro),
    );
    await _persist(next);
  }

  /// Updates the displayed target duration immediately when Pomodoro intervals change in Settings
  /// while the timer is idle.
  Future<void> syncIdleTargetWithPreferences() async {
    if (state.timer.hasActiveSession) return;
    final target = _defaultTargetForMode(
      state.timer.mode,
      phase: state.timer.pomodoroPhase,
    );
    if (state.timer.targetDurationSeconds != target) {
      await _persist(state.timer.copyWith(targetDurationSeconds: target));
    }
  }

  Future<void> _handleIntervalCompleted(DateTime nowUtc) async {
    _stopTicker();
    if (_prefs.soundEnabled) {
      WebPlatformService.playCompletionChime();
    }

    final current = state.timer;
    if (current.mode == TimerMode.countdown) {
      await _saveSessionFromState(current, current.targetDurationSeconds, nowUtc);
      final reset = ActiveTimerState.idle(
        subjectId: _resolveSubjectId(current.subjectId),
        mode: TimerMode.countdown,
        targetDurationSeconds: _defaultTargetForMode(TimerMode.countdown),
      );
      await _persist(
        reset,
        feedback: TimerActionFeedback(
          message:
              'Countdown complete! Saved ${DurationFormatter.formatHuman(current.targetDurationSeconds)}',
        ),
      );
      return;
    }

    // Pomodoro completion
    if (current.pomodoroPhase == PomodoroPhase.focus) {
      await _saveSessionFromState(current, current.targetDurationSeconds, nowUtc);
      final isLongBreak =
          current.pomodoroCycleIndex >= _prefs.pomodoroCyclesBeforeLongBreak;
      final nextPhase =
          isLongBreak ? PomodoroPhase.longBreak : PomodoroPhase.shortBreak;
      final breakSeconds = _defaultTargetForMode(
        TimerMode.pomodoro,
        phase: nextPhase,
      );

      final nextState = ActiveTimerState(
        isRunning: _prefs.autoStartBreaks,
        isPaused: false,
        mode: TimerMode.pomodoro,
        subjectId: current.subjectId,
        startedAtUtc: _prefs.autoStartBreaks ? nowUtc : null,
        targetDurationSeconds: breakSeconds,
        pomodoroPhase: nextPhase,
        pomodoroCycleIndex: current.pomodoroCycleIndex,
        draftNote: '',
        draftTags: current.draftTags,
      );
      if (_prefs.autoStartBreaks) {
        _startTicker();
      }
      await _persist(
        nextState,
        feedback: TimerActionFeedback(
          message: isLongBreak
              ? 'Focus complete! Time for a ${_prefs.pomodoroLongBreakMinutes}m long break.'
              : 'Focus complete! Time for a ${_prefs.pomodoroShortBreakMinutes}m break.',
        ),
      );
    } else {
      // Break finished -> prepare next focus cycle
      final nextCycle =
          current.pomodoroCycleIndex >= _prefs.pomodoroCyclesBeforeLongBreak
              ? 1
              : current.pomodoroCycleIndex + 1;
      final nextState = ActiveTimerState.idle(
        subjectId: _resolveSubjectId(current.subjectId),
        mode: TimerMode.pomodoro,
        targetDurationSeconds: _defaultTargetForMode(TimerMode.pomodoro),
      ).copyWith(
        pomodoroCycleIndex: nextCycle,
        draftTags: current.draftTags,
      );
      await _persist(
        nextState,
        feedback: const TimerActionFeedback(
          message: 'Break complete! Ready for your next focus session.',
        ),
      );
    }
  }

  Future<String?> _finalizeActiveFocusIfEligible(DateTime nowUtc) async {
    final current = state.timer;
    if (current.mode == TimerMode.pomodoro &&
        current.pomodoroPhase != PomodoroPhase.focus) {
      return null;
    }
    final elapsed = TimerEngine.computeElapsedSeconds(current, nowUtc);
    if (!TimerEngine.isValidSessionDuration(elapsed)) {
      return null;
    }
    await _saveSessionFromState(current, elapsed, nowUtc);
    final subjectName = _ref
            .read(subjectsProvider)
            .where((s) => s.id == current.subjectId)
            .firstOrNull
            ?.name ??
        'Session';
    return 'Saved ${DurationFormatter.formatHuman(elapsed)} of $subjectName';
  }

  Future<void> _saveSessionFromState(
    ActiveTimerState timer,
    int elapsedSeconds,
    DateTime endUtc,
  ) async {
    final subject = _ref
        .read(subjectsProvider)
        .where((s) => s.id == timer.subjectId)
        .firstOrNull;
    if (subject == null) return;

    final startUtc = endUtc.subtract(Duration(seconds: elapsedSeconds));
    final session = StudySession(
      id: _uuid.v4(),
      subjectId: subject.id,
      groupId: subject.groupId,
      startTimeUtc: startUtc,
      endTimeUtc: endUtc,
      durationSeconds: elapsedSeconds,
      mode: timer.mode,
      tags: List<String>.from(timer.draftTags),
      note: timer.draftNote.trim(),
      isManual: false,
      createdAtUtc: endUtc,
      updatedAtUtc: endUtc,
    );
    await _ref.read(sessionsProvider.notifier).addSession(session);
  }

  @override
  void dispose() {
    _stopTicker();
    _presenceService.dispose();
    super.dispose();
  }
}

final activeTimerProvider =
    StateNotifierProvider<ActiveTimerController, TimerViewState>((ref) {
  final store = ref.watch(localJsonStoreProvider);
  final saved = store.readActiveTimer();
  final subjects = ref.read(subjectsProvider).where((s) => !s.isArchived);
  final prefs = ref.read(preferencesProvider);

  final initial = saved ??
      ActiveTimerState.idle(
        subjectId: subjects.firstOrNull?.id,
        mode: TimerMode.pomodoro,
        targetDurationSeconds: prefs.pomodoroFocusMinutes * 60,
      );
  final controller = ActiveTimerController(ref, initial);

  ref.listen<bool>(
    preferencesProvider.select((p) => p.autoPauseOnLockOrSleep),
    (prev, next) {
      if (prev != next) {
        unawaited(controller.syncSystemPresenceMonitor());
      }
    },
  );

  return controller;
});

// ============================================================================
// 5. Derived Selectors (Sidebar, Today Goal, Weekly Rollups, Streak, Backup)
// ============================================================================

final todaySecondsBySubjectProvider = Provider<Map<String, int>>((ref) {
  final sessions = ref.watch(sessionsProvider);
  return AnalyticsAggregator.todaySecondsBySubject(sessions);
});

final todayTotalSecondsProvider = Provider<int>((ref) {
  final sessions = ref.watch(sessionsProvider);
  return AnalyticsAggregator.totalSecondsForDay(sessions, DateTime.now());
});

final weekSecondsBySubjectProvider = Provider<Map<String, int>>((ref) {
  final sessions = ref.watch(sessionsProvider);
  return AnalyticsAggregator.weekSecondsBySubject(sessions);
});

final weekSecondsByGroupProvider = Provider<Map<String, int>>((ref) {
  final sessions = ref.watch(sessionsProvider);
  final subjects = ref.watch(subjectsProvider);
  return AnalyticsAggregator.weekSecondsByGroup(sessions, subjects);
});

final streakSummaryProvider = Provider<StreakSummary>((ref) {
  final sessions = ref.watch(sessionsProvider);
  final prefs = ref.watch(preferencesProvider);
  return StreakCalculator.calculate(
    sessions: sessions,
    dailyStreakMinMinutes: prefs.dailyStreakMinMinutes,
    weeklyAllowedRestDays: prefs.weeklyAllowedRestDays,
  );
});

/// Coordinated mutations affecting multiple repositories (e.g., archive group + its subjects,
/// clear all data, restore demo seed, import JSON backup).
class WorkspaceCoordinator {
  WorkspaceCoordinator(this._ref);

  final Ref _ref;

  Future<void> archiveGroupWithSubjects(
    String groupId, {
    required bool archived,
  }) async {
    await _ref
        .read(groupsProvider.notifier)
        .setArchived(groupId, archived: archived);
    await _ref
        .read(subjectsProvider.notifier)
        .setArchivedForGroup(groupId, archived: archived);
  }

  Future<void> deleteGroupWithSubjects(String groupId) async {
    await _ref.read(groupsProvider.notifier).deleteGroup(groupId);
    await _ref.read(subjectsProvider.notifier).deleteSubjectsForGroup(groupId);
  }

  Future<void> clearAllAndStartFresh() async {
    await _ref.read(backupRepositoryProvider).clearAllData();
    await _reloadAll();
  }

  Future<void> restoreStarterDemoData() async {
    final store = _ref.read(localJsonStoreProvider);
    final seed = buildStitchDemoSeed();
    await store.writeJsonList(
      LocalJsonStore.keyGroups,
      seed.groups.map((e) => e.toJson()).toList(),
    );
    await store.writeJsonList(
      LocalJsonStore.keySubjects,
      seed.subjects.map((e) => e.toJson()).toList(),
    );
    await store.writeJsonList(
      LocalJsonStore.keySessions,
      seed.sessions.map((e) => e.toJson()).toList(),
    );
    await store.remove(LocalJsonStore.keyActiveTimer);
    await store.markInitialized(seededDemoData: true);
    await _reloadAll();
  }

  Future<String> exportBackup() {
    return _ref.read(backupRepositoryProvider).exportBackupJson();
  }

  Future<BackupSummary> importBackup(String rawJson) async {
    final summary =
        await _ref.read(backupRepositoryProvider).importBackupJson(rawJson);
    await _reloadAll();
    return summary;
  }

  Future<void> _reloadAll() async {
    await _ref.read(groupsProvider.notifier).reload();
    await _ref.read(subjectsProvider.notifier).reload();
    await _ref.read(sessionsProvider.notifier).reload();
    await _ref.read(preferencesProvider.notifier).reload();
    await _ref.read(activeTimerProvider.notifier).syncAfterStorageReset();
  }
}

final workspaceCoordinatorProvider = Provider<WorkspaceCoordinator>((ref) {
  return WorkspaceCoordinator(ref);
});

/// Helper to surface debug diagnostics if needed.
void debugLog(String message) {
  if (kDebugMode) {
    debugPrint('[StudyTracker] $message');
  }
}
