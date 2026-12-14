enum TimerMode {
  stopwatch,
  pomodoro,
  countdown,
}

class StudySession {
  const StudySession({
    required this.id,
    required this.subjectId,
    required this.groupId,
    required this.startTimeUtc,
    required this.endTimeUtc,
    required this.durationSeconds,
    this.mode = TimerMode.pomodoro,
    this.tags = const [],
    this.note = '',
    this.isManual = false,
    this.splitParentId,
    required this.createdAtUtc,
    required this.updatedAtUtc,
  });

  final String id;
  final String subjectId;
  final String groupId;
  final DateTime startTimeUtc;
  final DateTime endTimeUtc;
  final int durationSeconds;
  final TimerMode mode;
  final List<String> tags;
  final String note;
  final bool isManual;
  final String? splitParentId;
  final DateTime createdAtUtc;
  final DateTime updatedAtUtc;

  DateTime get startLocal => startTimeUtc.toLocal();
  DateTime get endLocal => endTimeUtc.toLocal();

  StudySession copyWith({
    String? id,
    String? subjectId,
    String? groupId,
    DateTime? startTimeUtc,
    DateTime? endTimeUtc,
    int? durationSeconds,
    TimerMode? mode,
    List<String>? tags,
    String? note,
    bool? isManual,
    String? splitParentId,
    DateTime? createdAtUtc,
    DateTime? updatedAtUtc,
  }) {
    return StudySession(
      id: id ?? this.id,
      subjectId: subjectId ?? this.subjectId,
      groupId: groupId ?? this.groupId,
      startTimeUtc: startTimeUtc ?? this.startTimeUtc,
      endTimeUtc: endTimeUtc ?? this.endTimeUtc,
      durationSeconds: durationSeconds ?? this.durationSeconds,
      mode: mode ?? this.mode,
      tags: tags ?? this.tags,
      note: note ?? this.note,
      isManual: isManual ?? this.isManual,
      splitParentId: splitParentId ?? this.splitParentId,
      createdAtUtc: createdAtUtc ?? this.createdAtUtc,
      updatedAtUtc: updatedAtUtc ?? this.updatedAtUtc,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'subjectId': subjectId,
        'groupId': groupId,
        'startTimeUtc': startTimeUtc.toUtc().toIso8601String(),
        'endTimeUtc': endTimeUtc.toUtc().toIso8601String(),
        'durationSeconds': durationSeconds,
        'mode': mode.name,
        'tags': tags,
        'note': note,
        'isManual': isManual,
        'splitParentId': splitParentId,
        'createdAtUtc': createdAtUtc.toUtc().toIso8601String(),
        'updatedAtUtc': updatedAtUtc.toUtc().toIso8601String(),
      };

  factory StudySession.fromJson(Map<String, dynamic> json) {
    final now = DateTime.now().toUtc();
    final start = _parseUtc(json['startTimeUtc'], now);
    final end = _parseUtc(json['endTimeUtc'], start);
    final rawDuration = (json['durationSeconds'] as num?)?.toInt();
    return StudySession(
      id: json['id'] as String,
      subjectId: json['subjectId'] as String,
      groupId: json['groupId'] as String,
      startTimeUtc: start,
      endTimeUtc: end,
      durationSeconds: rawDuration ?? end.difference(start).inSeconds.clamp(0, 86400),
      mode: TimerMode.values.firstWhere(
        (m) => m.name == json['mode'],
        orElse: () => TimerMode.pomodoro,
      ),
      tags: (json['tags'] as List<dynamic>?)?.map((e) => e.toString()).toList() ??
          const [],
      note: (json['note'] as String?) ?? '',
      isManual: (json['isManual'] as bool?) ?? false,
      splitParentId: json['splitParentId'] as String?,
      createdAtUtc: _parseUtc(json['createdAtUtc'], now),
      updatedAtUtc: _parseUtc(json['updatedAtUtc'], now),
    );
  }
}

DateTime _parseUtc(Object? raw, DateTime fallback) {
  if (raw is String) {
    return DateTime.tryParse(raw)?.toUtc() ?? fallback;
  }
  return fallback;
}
