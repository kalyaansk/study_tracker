import '../models/active_timer_state.dart';
import '../models/study_group.dart';
import '../models/study_session.dart';
import '../models/study_subject.dart';
import '../models/user_preferences.dart';
import '../repositories/repositories.dart';
import 'local_json_store.dart';

class LocalStudyGroupRepository implements StudyGroupRepository {
  LocalStudyGroupRepository(this._store);

  final LocalJsonStore _store;

  @override
  Future<List<StudyGroup>> loadAll() async {
    final list = _store.readJsonList(LocalJsonStore.keyGroups);
    final groups = list.map(StudyGroup.fromJson).toList()
      ..sort((a, b) => a.sortOrder.compareTo(b.sortOrder));
    return groups;
  }

  @override
  Future<void> saveAll(List<StudyGroup> groups) async {
    await _store.writeJsonList(
      LocalJsonStore.keyGroups,
      groups.map((e) => e.toJson()).toList(),
    );
  }
}

class LocalSubjectRepository implements SubjectRepository {
  LocalSubjectRepository(this._store);

  final LocalJsonStore _store;

  @override
  Future<List<StudySubject>> loadAll() async {
    final list = _store.readJsonList(LocalJsonStore.keySubjects);
    final subjects = list.map(StudySubject.fromJson).toList()
      ..sort((a, b) => a.sortOrder.compareTo(b.sortOrder));
    return subjects;
  }

  @override
  Future<void> saveAll(List<StudySubject> subjects) async {
    await _store.writeJsonList(
      LocalJsonStore.keySubjects,
      subjects.map((e) => e.toJson()).toList(),
    );
  }
}

class LocalSessionRepository implements SessionRepository {
  LocalSessionRepository(this._store);

  final LocalJsonStore _store;

  @override
  Future<List<StudySession>> loadAll() async {
    final list = _store.readJsonList(LocalJsonStore.keySessions);
    final sessions = list.map(StudySession.fromJson).toList()
      ..sort((a, b) => b.startTimeUtc.compareTo(a.startTimeUtc));
    return sessions;
  }

  @override
  Future<void> saveAll(List<StudySession> sessions) async {
    await _store.writeJsonList(
      LocalJsonStore.keySessions,
      sessions.map((e) => e.toJson()).toList(),
    );
  }
}

class LocalActiveTimerRepository implements ActiveTimerRepository {
  LocalActiveTimerRepository(this._store);

  final LocalJsonStore _store;

  @override
  Future<ActiveTimerState?> load() async {
    return _store.readActiveTimer();
  }

  @override
  Future<void> save(ActiveTimerState state) async {
    await _store.writeJsonMap(LocalJsonStore.keyActiveTimer, state.toJson());
  }

  @override
  Future<void> clear() async {
    await _store.remove(LocalJsonStore.keyActiveTimer);
  }
}

class LocalPreferencesRepository implements PreferencesRepository {
  LocalPreferencesRepository(this._store);

  final LocalJsonStore _store;

  @override
  Future<UserPreferences> load() async {
    final map = _store.readJsonMap(LocalJsonStore.keyPreferences);
    if (map == null) return const UserPreferences();
    return UserPreferences.fromJson(map);
  }

  @override
  Future<void> save(UserPreferences prefs) async {
    await _store.writeJsonMap(LocalJsonStore.keyPreferences, prefs.toJson());
  }
}

class LocalBackupRepository implements BackupRepository {
  LocalBackupRepository(this._store);

  final LocalJsonStore _store;

  @override
  Future<String> exportBackupJson() => _store.exportBackupJson();

  @override
  Future<BackupSummary> importBackupJson(String rawJson) =>
      _store.importBackupJson(rawJson);

  @override
  Future<void> clearAllData() => _store.clearAllData();

  @override
  Future<bool> hasInitializedStorage() async => _store.hasInitialized;

  @override
  Future<void> markInitialized({required bool seededDemoData}) =>
      _store.markInitialized(seededDemoData: seededDemoData);
}
