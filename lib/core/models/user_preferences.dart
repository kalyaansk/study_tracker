import '../../app/theme/glass_tokens.dart';

class UserPreferences {
  const UserPreferences({
    this.themeMode = AppGlassThemeMode.luminousGlass,
    this.dailyGoalMinutes = 300,
    this.dailyStreakMinMinutes = 240,
    this.weeklyAllowedRestDays = 1,
    this.pomodoroFocusMinutes = 50,
    this.pomodoroShortBreakMinutes = 10,
    this.pomodoroLongBreakMinutes = 20,
    this.pomodoroCyclesBeforeLongBreak = 4,
    this.countdownDefaultMinutes = 45,
    this.autoStartBreaks = true,
    this.soundEnabled = true,
    this.autoPauseOnLockOrSleep = false,
    this.customTags = const [
      '#GATE',
      '#Placements',
      'Deep Focus',
      'Revision',
      'Practice',
    ],
  });

  final AppGlassThemeMode themeMode;
  final int dailyGoalMinutes;
  final int dailyStreakMinMinutes;
  final int weeklyAllowedRestDays;
  final int pomodoroFocusMinutes;
  final int pomodoroShortBreakMinutes;
  final int pomodoroLongBreakMinutes;
  final int pomodoroCyclesBeforeLongBreak;
  final int countdownDefaultMinutes;
  final bool autoStartBreaks;
  final bool soundEnabled;
  final bool autoPauseOnLockOrSleep;
  final List<String> customTags;

  UserPreferences copyWith({
    AppGlassThemeMode? themeMode,
    int? dailyGoalMinutes,
    int? dailyStreakMinMinutes,
    int? weeklyAllowedRestDays,
    int? pomodoroFocusMinutes,
    int? pomodoroShortBreakMinutes,
    int? pomodoroLongBreakMinutes,
    int? pomodoroCyclesBeforeLongBreak,
    int? countdownDefaultMinutes,
    bool? autoStartBreaks,
    bool? soundEnabled,
    bool? autoPauseOnLockOrSleep,
    List<String>? customTags,
  }) {
    return UserPreferences(
      themeMode: themeMode ?? this.themeMode,
      dailyGoalMinutes: dailyGoalMinutes ?? this.dailyGoalMinutes,
      dailyStreakMinMinutes:
          dailyStreakMinMinutes ?? this.dailyStreakMinMinutes,
      weeklyAllowedRestDays:
          weeklyAllowedRestDays ?? this.weeklyAllowedRestDays,
      pomodoroFocusMinutes: pomodoroFocusMinutes ?? this.pomodoroFocusMinutes,
      pomodoroShortBreakMinutes:
          pomodoroShortBreakMinutes ?? this.pomodoroShortBreakMinutes,
      pomodoroLongBreakMinutes:
          pomodoroLongBreakMinutes ?? this.pomodoroLongBreakMinutes,
      pomodoroCyclesBeforeLongBreak:
          pomodoroCyclesBeforeLongBreak ?? this.pomodoroCyclesBeforeLongBreak,
      countdownDefaultMinutes:
          countdownDefaultMinutes ?? this.countdownDefaultMinutes,
      autoStartBreaks: autoStartBreaks ?? this.autoStartBreaks,
      soundEnabled: soundEnabled ?? this.soundEnabled,
      autoPauseOnLockOrSleep:
          autoPauseOnLockOrSleep ?? this.autoPauseOnLockOrSleep,
      customTags: customTags ?? this.customTags,
    );
  }

  Map<String, dynamic> toJson() => {
        'themeMode': themeMode.name,
        'dailyGoalMinutes': dailyGoalMinutes,
        'dailyStreakMinMinutes': dailyStreakMinMinutes,
        'weeklyAllowedRestDays': weeklyAllowedRestDays,
        'pomodoroFocusMinutes': pomodoroFocusMinutes,
        'pomodoroShortBreakMinutes': pomodoroShortBreakMinutes,
        'pomodoroLongBreakMinutes': pomodoroLongBreakMinutes,
        'pomodoroCyclesBeforeLongBreak': pomodoroCyclesBeforeLongBreak,
        'countdownDefaultMinutes': countdownDefaultMinutes,
        'autoStartBreaks': autoStartBreaks,
        'soundEnabled': soundEnabled,
        'autoPauseOnLockOrSleep': autoPauseOnLockOrSleep,
        'customTags': customTags,
      };

  factory UserPreferences.fromJson(Map<String, dynamic> json) {
    return UserPreferences(
      themeMode: AppGlassThemeMode.values.firstWhere(
        (m) => m.name == json['themeMode'],
        orElse: () => AppGlassThemeMode.luminousGlass,
      ),
      dailyGoalMinutes: (json['dailyGoalMinutes'] as num?)?.toInt() ?? 300,
      dailyStreakMinMinutes:
          (json['dailyStreakMinMinutes'] as num?)?.toInt() ?? 240,
      weeklyAllowedRestDays:
          ((json['weeklyAllowedRestDays'] as num?)?.toInt() ?? 1).clamp(0, 3),
      pomodoroFocusMinutes:
          ((json['pomodoroFocusMinutes'] as num?)?.toInt() ?? 50).clamp(5, 180),
      pomodoroShortBreakMinutes:
          ((json['pomodoroShortBreakMinutes'] as num?)?.toInt() ?? 10)
              .clamp(1, 60),
      pomodoroLongBreakMinutes:
          ((json['pomodoroLongBreakMinutes'] as num?)?.toInt() ?? 20)
              .clamp(5, 90),
      pomodoroCyclesBeforeLongBreak:
          ((json['pomodoroCyclesBeforeLongBreak'] as num?)?.toInt() ?? 4)
              .clamp(2, 8),
      countdownDefaultMinutes:
          ((json['countdownDefaultMinutes'] as num?)?.toInt() ?? 45)
              .clamp(5, 240),
      autoStartBreaks: (json['autoStartBreaks'] as bool?) ?? true,
      soundEnabled: (json['soundEnabled'] as bool?) ?? true,
      autoPauseOnLockOrSleep:
          (json['autoPauseOnLockOrSleep'] as bool?) ?? false,
      customTags: (json['customTags'] as List<dynamic>?)
              ?.map((e) => e.toString())
              .toList() ??
          const ['#GATE', '#Placements', 'Deep Focus', 'Revision', 'Practice'],
    );
  }
}
