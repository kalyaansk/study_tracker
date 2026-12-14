import 'package:flutter/material.dart';

import 'subject_icons.dart';

class StudyGroup {
  const StudyGroup({
    required this.id,
    required this.name,
    required this.colorHex,
    this.iconKey = 'folder',
    this.weeklyTargetMinutes = 0,
    this.sortOrder = 0,
    this.isArchived = false,
    required this.createdAtUtc,
    required this.updatedAtUtc,
  });

  final String id;
  final String name;
  final String colorHex;
  final String iconKey;
  final int weeklyTargetMinutes;
  final int sortOrder;
  final bool isArchived;
  final DateTime createdAtUtc;
  final DateTime updatedAtUtc;

  Color get color => parseHexColor(colorHex);

  StudyGroup copyWith({
    String? id,
    String? name,
    String? colorHex,
    String? iconKey,
    int? weeklyTargetMinutes,
    int? sortOrder,
    bool? isArchived,
    DateTime? createdAtUtc,
    DateTime? updatedAtUtc,
  }) {
    return StudyGroup(
      id: id ?? this.id,
      name: name ?? this.name,
      colorHex: colorHex ?? this.colorHex,
      iconKey: iconKey ?? this.iconKey,
      weeklyTargetMinutes: weeklyTargetMinutes ?? this.weeklyTargetMinutes,
      sortOrder: sortOrder ?? this.sortOrder,
      isArchived: isArchived ?? this.isArchived,
      createdAtUtc: createdAtUtc ?? this.createdAtUtc,
      updatedAtUtc: updatedAtUtc ?? this.updatedAtUtc,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'colorHex': colorHex,
        'iconKey': iconKey,
        'weeklyTargetMinutes': weeklyTargetMinutes,
        'sortOrder': sortOrder,
        'isArchived': isArchived,
        'createdAtUtc': createdAtUtc.toUtc().toIso8601String(),
        'updatedAtUtc': updatedAtUtc.toUtc().toIso8601String(),
      };

  factory StudyGroup.fromJson(Map<String, dynamic> json) {
    final now = DateTime.now().toUtc();
    return StudyGroup(
      id: json['id'] as String,
      name: json['name'] as String,
      colorHex: (json['colorHex'] as String?) ?? '#38BDF8',
      iconKey: (json['iconKey'] as String?) ?? 'folder',
      weeklyTargetMinutes: (json['weeklyTargetMinutes'] as num?)?.toInt() ?? 0,
      sortOrder: (json['sortOrder'] as num?)?.toInt() ?? 0,
      isArchived: (json['isArchived'] as bool?) ?? false,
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
