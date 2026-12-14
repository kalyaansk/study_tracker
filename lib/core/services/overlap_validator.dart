import '../models/study_session.dart';

/// Detects overlapping study session intervals for manual logging & editing (Business Rule #5).
abstract final class OverlapValidator {
  /// Returns the first existing session that overlaps `[proposedStartUtc, proposedEndUtc)`,
  /// or `null` if no conflict exists. Adjacent boundaries (`end == start`) are allowed.
  static StudySession? findOverlap({
    required DateTime proposedStartUtc,
    required DateTime proposedEndUtc,
    required List<StudySession> existingSessions,
    String? ignoreSessionId,
  }) {
    final start = proposedStartUtc.toUtc();
    final end = proposedEndUtc.toUtc();
    if (!end.isAfter(start)) return null;

    for (final session in existingSessions) {
      if (ignoreSessionId != null && session.id == ignoreSessionId) continue;
      final existingStart = session.startTimeUtc.toUtc();
      final existingEnd = session.endTimeUtc.toUtc();
      // Overlap exists iff start < existingEnd && end > existingStart
      if (start.isBefore(existingEnd) && end.isAfter(existingStart)) {
        return session;
      }
    }
    return null;
  }
}
