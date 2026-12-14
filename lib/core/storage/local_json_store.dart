import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../models/active_timer_state.dart';
import '../models/study_group.dart';
import '../models/study_session.dart';
import '../models/study_subject.dart';
import '../models/user_preferences.dart';
import '../repositories/repositories.dart';

/// Local browser persistence layer backed by SharedPreferences (`window.localStorage` on Web).
/// Stores clean Firestore-shaped JSON documents under versioned keys.
class LocalJsonStore {
  LocalJsonStore(this._prefs);

  static const int currentSchemaVersion = 1;

  static const String keyGroups = 'st_v1_groups';
  static const String keySubjects = 'st_v1_subjects';
  static const String keySessions = 'st_v1_sessions';
  static const String keyActiveTimer = 'st_v1_active_timer';
  static const String keyPreferences = 'st_v1_preferences';
  static const String keyMeta = 'st_v1_meta';

  final SharedPreferences _prefs;

  List<Map<String, dynamic>> readJsonList(String key) {
    final raw = _prefs.getString(key);
    if (raw == null || raw.isEmpty) return const [];
    try {
      final decoded = jsonDecode(raw);
      if (decoded is List) {
        return decoded.whereType<Map<String, dynamic>>().toList();
      }
    } catch (_) {
      // Fall back gracefully if malformed.
    }
    return const [];
  }

  Future<void> writeJsonList(
    String key,
    List<Map<String, dynamic>> items,
  ) async {
    await _prefs.setString(key, jsonEncode(items));
    await _touchMetaTimestamp();
  }

  Map<String, dynamic>? readJsonMap(String key) {
    final raw = _prefs.getString(key);
    if (raw == null || raw.isEmpty) return null;
    try {
      final decoded = jsonDecode(raw);
      if (decoded is Map<String, dynamic>) return decoded;
    } catch (_) {
      return null;
    }
    return null;
  }

  Future<void> writeJsonMap(String key, Map<String, dynamic> map) async {
    await _prefs.setString(key, jsonEncode(map));
    if (key != keyMeta) {
      await _touchMetaTimestamp();
    }
  }

  Future<void> remove(String key) async {
    await _prefs.remove(key);
  }

  bool get hasInitialized => _prefs.containsKey(keyMeta);

  Future<void> markInitialized({required bool seededDemoData}) async {
    await writeJsonMap(keyMeta, {
      'schemaVersion': currentSchemaVersion,
      'seededDemoData': seededDemoData,
      'lastSavedAtUtc': DateTime.now().toUtc().toIso8601String(),
    });
  }

  Future<void> _touchMetaTimestamp() async {
    final existing = readJsonMap(keyMeta) ?? {};
    await _prefs.setString(
      keyMeta,
      jsonEncode({
        'schemaVersion': currentSchemaVersion,
        'seededDemoData': existing['seededDemoData'] ?? false,
        'lastSavedAtUtc': DateTime.now().toUtc().toIso8601String(),
      }),
    );
  }

  Future<String> exportBackupJson() async {
    final envelope = {
      'app': 'study_tracker',
      'schemaVersion': currentSchemaVersion,
      'exportedAtUtc': DateTime.now().toUtc().toIso8601String(),
      'groups': readJsonList(keyGroups),
      'subjects': readJsonList(keySubjects),
      'sessions': readJsonList(keySessions),
      'preferences':
          readJsonMap(keyPreferences) ?? const UserPreferences().toJson(),
    };
    return const JsonEncoder.withIndent('  ').convert(envelope);
  }

  Future<BackupSummary> importBackupJson(String rawJson) async {
    final decoded = jsonDecode(rawJson);
    if (decoded is! Map<String, dynamic>) {
      throw const FormatException('Backup file must be a JSON object.');
    }
    if (decoded['app'] != 'study_tracker') {
      throw const FormatException(
        'Invalid backup file: missing study_tracker app identifier.',
      );
    }
    final version = (decoded['schemaVersion'] as num?)?.toInt();
    if (version == null || version > currentSchemaVersion) {
      throw FormatException(
        'Unsupported backup schema version: ${version ?? 'unknown'}.',
      );
    }

    final rawGroups = (decoded['groups'] as List<dynamic>?) ?? const [];
    final rawSubjects = (decoded['subjects'] as List<dynamic>?) ?? const [];
    final rawSessions = (decoded['sessions'] as List<dynamic>?) ?? const [];
    final rawPrefs = decoded['preferences'];

    // Validate by round-tripping through strongly typed models before writing.
    final groups = rawGroups
        .map((e) => StudyGroup.fromJson(Map<String, dynamic>.from(e as Map)))
        .toList();
    final subjects = rawSubjects
        .map((e) => StudySubject.fromJson(Map<String, dynamic>.from(e as Map)))
        .toList();
    final sessions = rawSessions
        .map((e) => StudySession.fromJson(Map<String, dynamic>.from(e as Map)))
        .toList();
    final prefs = rawPrefs is Map
        ? UserPreferences.fromJson(Map<String, dynamic>.from(rawPrefs))
        : const UserPreferences();

    await writeJsonList(keyGroups, groups.map((e) => e.toJson()).toList());
    await writeJsonList(keySubjects, subjects.map((e) => e.toJson()).toList());
    await writeJsonList(keySessions, sessions.map((e) => e.toJson()).toList());
    await writeJsonMap(keyPreferences, prefs.toJson());
    await remove(keyActiveTimer);
    await markInitialized(seededDemoData: false);

    return BackupSummary(
      groupCount: groups.length,
      subjectCount: subjects.length,
      sessionCount: sessions.length,
      exportedAtUtc: decoded['exportedAtUtc'] is String
          ? DateTime.tryParse(decoded['exportedAtUtc'] as String)?.toUtc()
          : null,
    );
  }

  Future<void> clearAllData() async {
    await writeJsonList(keyGroups, const []);
    await writeJsonList(keySubjects, const []);
    await writeJsonList(keySessions, const []);
    await remove(keyActiveTimer);
    await markInitialized(seededDemoData: false);
  }

  ActiveTimerState? readActiveTimer() {
    final map = readJsonMap(keyActiveTimer);
    if (map == null) return null;
    return ActiveTimerState.fromJson(map);
  }
}
