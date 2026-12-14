import '../models/active_timer_state.dart';
import '../models/study_group.dart';
import '../models/study_session.dart';
import '../models/study_subject.dart';
import '../models/user_preferences.dart';

/// Abstract repository contracts designed so V1 Local Storage can be swapped
/// cleanly for Firebase Cloud Firestore in V2 without changing UI or domain engines.
abstract interface class StudyGroupRepository {
  Future<List<StudyGroup>> loadAll();
  Future<void> saveAll(List<StudyGroup> groups);
}

abstract interface class SubjectRepository {
  Future<List<StudySubject>> loadAll();
  Future<void> saveAll(List<StudySubject> subjects);
}

abstract interface class SessionRepository {
  Future<List<StudySession>> loadAll();
  Future<void> saveAll(List<StudySession> sessions);
}

abstract interface class ActiveTimerRepository {
  Future<ActiveTimerState?> load();
  Future<void> save(ActiveTimerState state);
  Future<void> clear();
}

abstract interface class PreferencesRepository {
  Future<UserPreferences> load();
  Future<void> save(UserPreferences prefs);
}

class BackupSummary {
  const BackupSummary({
    required this.groupCount,
    required this.subjectCount,
    required this.sessionCount,
    required this.exportedAtUtc,
  });

  final int groupCount;
  final int subjectCount;
  final int sessionCount;
  final DateTime? exportedAtUtc;
}

abstract interface class BackupRepository {
  Future<String> exportBackupJson();
  Future<BackupSummary> importBackupJson(String rawJson);
  Future<void> clearAllData();
  Future<bool> hasInitializedStorage();
  Future<void> markInitialized({required bool seededDemoData});
}
