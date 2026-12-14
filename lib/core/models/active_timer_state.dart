import 'study_session.dart';

enum PomodoroPhase {
  focus,
  shortBreak,
  longBreak,
}

/// Persisted timestamp-based timer state so browser reloads or tab throttling never cause drift.
class ActiveTimerState {
  const ActiveTimerState({
    required this.isRunning,
    required this.isPaused,
    required this.mode,
    required this.subjectId,
    this.startedAtUtc,
    this.pausedAtUtc,
    this.lastHeartbeatUtc,
    this.accumulatedPausedSeconds = 0,
    this.targetDurationSeconds = 3000,
    this.pomodoroPhase = PomodoroPhase.focus,
    this.pomodoroCycleIndex = 1,
    this.draftNote = '',
    this.draftTags = const [],
  });

  final bool isRunning;
  final bool isPaused;
  final TimerMode mode;
  final String? subjectId;
  final DateTime? startedAtUtc;
  final DateTime? pausedAtUtc;
  final DateTime? lastHeartbeatUtc;
  final int accumulatedPausedSeconds;
  final int targetDurationSeconds;
  final PomodoroPhase pomodoroPhase;
  final int pomodoroCycleIndex;
  final String draftNote;
  final List<String> draftTags;

  bool get hasActiveSession => isRunning || isPaused;

  factory ActiveTimerState.idle({
    String? subjectId,
    TimerMode mode = TimerMode.pomodoro,
    int targetDurationSeconds = 3000,
  }) {
    return ActiveTimerState(
      isRunning: false,
      isPaused: false,
      mode: mode,
      subjectId: subjectId,
      targetDurationSeconds: targetDurationSeconds,
      pomodoroPhase: PomodoroPhase.focus,
      pomodoroCycleIndex: 1,
    );
  }

  ActiveTimerState copyWith({
    bool? isRunning,
    bool? isPaused,
    TimerMode? mode,
    String? subjectId,
    bool clearSubjectId = false,
    DateTime? startedAtUtc,
    bool clearStartedAtUtc = false,
    DateTime? pausedAtUtc,
    bool clearPausedAtUtc = false,
    DateTime? lastHeartbeatUtc,
    bool clearLastHeartbeatUtc = false,
    int? accumulatedPausedSeconds,
    int? targetDurationSeconds,
    PomodoroPhase? pomodoroPhase,
    int? pomodoroCycleIndex,
    String? draftNote,
    List<String>? draftTags,
  }) {
    return ActiveTimerState(
      isRunning: isRunning ?? this.isRunning,
      isPaused: isPaused ?? this.isPaused,
      mode: mode ?? this.mode,
      subjectId: clearSubjectId ? null : (subjectId ?? this.subjectId),
      startedAtUtc:
          clearStartedAtUtc ? null : (startedAtUtc ?? this.startedAtUtc),
      pausedAtUtc: clearPausedAtUtc ? null : (pausedAtUtc ?? this.pausedAtUtc),
      lastHeartbeatUtc: clearLastHeartbeatUtc
          ? null
          : (lastHeartbeatUtc ?? this.lastHeartbeatUtc),
      accumulatedPausedSeconds:
          accumulatedPausedSeconds ?? this.accumulatedPausedSeconds,
      targetDurationSeconds:
          targetDurationSeconds ?? this.targetDurationSeconds,
      pomodoroPhase: pomodoroPhase ?? this.pomodoroPhase,
      pomodoroCycleIndex: pomodoroCycleIndex ?? this.pomodoroCycleIndex,
      draftNote: draftNote ?? this.draftNote,
      draftTags: draftTags ?? this.draftTags,
    );
  }

  Map<String, dynamic> toJson() => {
        'isRunning': isRunning,
        'isPaused': isPaused,
        'mode': mode.name,
        'subjectId': subjectId,
        'startedAtUtc': startedAtUtc?.toUtc().toIso8601String(),
        'pausedAtUtc': pausedAtUtc?.toUtc().toIso8601String(),
        'lastHeartbeatUtc': lastHeartbeatUtc?.toUtc().toIso8601String(),
        'accumulatedPausedSeconds': accumulatedPausedSeconds,
        'targetDurationSeconds': targetDurationSeconds,
        'pomodoroPhase': pomodoroPhase.name,
        'pomodoroCycleIndex': pomodoroCycleIndex,
        'draftNote': draftNote,
        'draftTags': draftTags,
      };

  factory ActiveTimerState.fromJson(Map<String, dynamic> json) {
    return ActiveTimerState(
      isRunning: (json['isRunning'] as bool?) ?? false,
      isPaused: (json['isPaused'] as bool?) ?? false,
      mode: TimerMode.values.firstWhere(
        (m) => m.name == json['mode'],
        orElse: () => TimerMode.pomodoro,
      ),
      subjectId: json['subjectId'] as String?,
      startedAtUtc: json['startedAtUtc'] is String
          ? DateTime.tryParse(json['startedAtUtc'] as String)?.toUtc()
          : null,
      pausedAtUtc: json['pausedAtUtc'] is String
          ? DateTime.tryParse(json['pausedAtUtc'] as String)?.toUtc()
          : null,
      lastHeartbeatUtc: json['lastHeartbeatUtc'] is String
          ? DateTime.tryParse(json['lastHeartbeatUtc'] as String)?.toUtc()
          : null,
      accumulatedPausedSeconds:
          (json['accumulatedPausedSeconds'] as num?)?.toInt() ?? 0,
      targetDurationSeconds:
          (json['targetDurationSeconds'] as num?)?.toInt() ?? 3000,
      pomodoroPhase: PomodoroPhase.values.firstWhere(
        (p) => p.name == json['pomodoroPhase'],
        orElse: () => PomodoroPhase.focus,
      ),
      pomodoroCycleIndex: (json['pomodoroCycleIndex'] as num?)?.toInt() ?? 1,
      draftNote: (json['draftNote'] as String?) ?? '',
      draftTags:
          (json['draftTags'] as List<dynamic>?)?.map((e) => e.toString()).toList() ??
              const [],
    );
  }
}
