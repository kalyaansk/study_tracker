import '../models/study_session.dart';

class StreakSummary {
  const StreakSummary({
    required this.currentStreakDays,
    required this.restDaysUsedThisWeek,
    required this.restDaysRemainingThisWeek,
    required this.todayMetMinimum,
  });

  final int currentStreakDays;
  final int restDaysUsedThisWeek;
  final int restDaysRemainingThisWeek;
  final bool todayMetMinimum;
}

/// Computes study consistency streak with weekly allowed rest days resetting every Monday
/// (Business Rule #6).
abstract final class StreakCalculator {
  static StreakSummary calculate({
    required List<StudySession> sessions,
    required int dailyStreakMinMinutes,
    required int weeklyAllowedRestDays,
    DateTime? nowLocal,
  }) {
    final now = nowLocal ?? DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final minSeconds = (dailyStreakMinMinutes <= 0 ? 30 : dailyStreakMinMinutes) * 60;
    final allowedRest = weeklyAllowedRestDays.clamp(0, 3);

    // Bucket total logged seconds by local calendar date.
    final dailySeconds = <DateTime, int>{};
    for (final session in sessions) {
      final local = session.startLocal;
      final day = DateTime(local.year, local.month, local.day);
      dailySeconds[day] = (dailySeconds[day] ?? 0) + session.durationSeconds;
    }

    final todaySeconds = dailySeconds[today] ?? 0;
    final todayMet = todaySeconds >= minSeconds;
    final currentWeekMonday = _mondayOf(today);

    // Walk backward day by day to compute active streak.
    // If today has not met the target yet, the streak stays alive from yesterday onward.
    var cursor = todayMet ? today : today.subtract(const Duration(days: 1));
    var streak = 0;
    final restUsedPerWeek = <DateTime, int>{};

    // Guard cap: 1095 days (3 years)
    for (var steps = 0; steps < 1095; steps++) {
      final secs = dailySeconds[cursor] ?? 0;
      if (secs >= minSeconds) {
        streak++;
      } else {
        final weekKey = _mondayOf(cursor);
        final used = restUsedPerWeek[weekKey] ?? 0;
        if (used < allowedRest) {
          restUsedPerWeek[weekKey] = used + 1;
          // Rest day preserves streak continuity without incrementing active study days.
        } else {
          break;
        }
      }
      cursor = cursor.subtract(const Duration(days: 1));
    }

    final restUsedThisWeek = restUsedPerWeek[currentWeekMonday] ?? 0;
    final restRemainingThisWeek =
        (allowedRest - restUsedThisWeek).clamp(0, allowedRest);

    return StreakSummary(
      currentStreakDays: streak,
      restDaysUsedThisWeek: restUsedThisWeek,
      restDaysRemainingThisWeek: restRemainingThisWeek,
      todayMetMinimum: todayMet,
    );
  }

  static DateTime _mondayOf(DateTime date) {
    final normalized = DateTime(date.year, date.month, date.day);
    return normalized.subtract(Duration(days: normalized.weekday - DateTime.monday));
  }
}
