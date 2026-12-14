import '../models/study_group.dart';
import '../models/study_session.dart';
import '../models/study_subject.dart';

/// Pure Dart analytics & rollup engine used across Sidebar, Focus, Subjects, and Analytics.
abstract final class AnalyticsAggregator {
  static DateTime startOfLocalDay(DateTime local) =>
      DateTime(local.year, local.month, local.day);

  /// Monday 00:00 of the week containing [local].
  static DateTime startOfLocalWeek(DateTime local) {
    final day = startOfLocalDay(local);
    return day.subtract(Duration(days: day.weekday - DateTime.monday));
  }

  /// Total seconds logged on [dayLocal] across all sessions (optionally filtered).
  static int totalSecondsForDay(
    List<StudySession> sessions,
    DateTime dayLocal, {
    String? subjectId,
    String? groupId,
  }) {
    final target = startOfLocalDay(dayLocal);
    var total = 0;
    for (final s in sessions) {
      if (subjectId != null && s.subjectId != subjectId) continue;
      if (groupId != null && s.groupId != groupId) continue;
      final d = startOfLocalDay(s.startLocal);
      if (d == target) {
        total += s.durationSeconds;
      }
    }
    return total;
  }

  /// Map of `subjectId -> totalSeconds` for today.
  static Map<String, int> todaySecondsBySubject(
    List<StudySession> sessions, {
    DateTime? nowLocal,
  }) {
    final today = startOfLocalDay(nowLocal ?? DateTime.now());
    final map = <String, int>{};
    for (final s in sessions) {
      if (startOfLocalDay(s.startLocal) == today) {
        map[s.subjectId] = (map[s.subjectId] ?? 0) + s.durationSeconds;
      }
    }
    return map;
  }

  /// Map of `subjectId -> totalSeconds` for the current Monday–Sunday week.
  static Map<String, int> weekSecondsBySubject(
    List<StudySession> sessions, {
    DateTime? nowLocal,
  }) {
    final weekStart = startOfLocalWeek(nowLocal ?? DateTime.now());
    final weekEnd = weekStart.add(const Duration(days: 7));
    final map = <String, int>{};
    for (final s in sessions) {
      final local = s.startLocal;
      if (!local.isBefore(weekStart) && local.isBefore(weekEnd)) {
        map[s.subjectId] = (map[s.subjectId] ?? 0) + s.durationSeconds;
      }
    }
    return map;
  }

  /// Map of `groupId -> totalSeconds` rolled up strictly from member subjects (no double-counting).
  static Map<String, int> weekSecondsByGroup(
    List<StudySession> sessions,
    List<StudySubject> subjects, {
    DateTime? nowLocal,
  }) {
    final bySubject = weekSecondsBySubject(sessions, nowLocal: nowLocal);
    final subjectToGroup = {for (final sub in subjects) sub.id: sub.groupId};
    final map = <String, int>{};
    for (final entry in bySubject.entries) {
      final groupId = subjectToGroup[entry.key];
      if (groupId != null) {
        map[groupId] = (map[groupId] ?? 0) + entry.value;
      }
    }
    return map;
  }

  /// Computes rolled-up weekly target minutes for a group:
  /// uses the explicit `group.weeklyTargetMinutes` if set, otherwise sums active member targets.
  static int effectiveGroupWeeklyTargetMinutes(
    StudyGroup group,
    List<StudySubject> groupSubjects,
  ) {
    if (group.weeklyTargetMinutes > 0) return group.weeklyTargetMinutes;
    return groupSubjects
        .where((s) => !s.isArchived)
        .fold(0, (sum, s) => sum + s.weeklyTargetMinutes);
  }
}
