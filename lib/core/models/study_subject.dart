import 'package:flutter/material.dart';

import 'study_group.dart';
import 'subject_icons.dart';

class StudySubject {
  const StudySubject({
    required this.id,
    required this.groupId,
    required this.name,
    this.colorHexOverride,
    this.shadeIndex = 0,
    this.iconKey = 'menu_book',
    this.weeklyTargetMinutes = 0,
    this.sortOrder = 0,
    this.isArchived = false,
    required this.createdAtUtc,
    required this.updatedAtUtc,
  });

  final String id;
  final String groupId;
  final String name;
  final String? colorHexOverride;
  final int shadeIndex;
  final String iconKey;
  final int weeklyTargetMinutes;
  final int sortOrder;
  final bool isArchived;
  final DateTime createdAtUtc;
  final DateTime updatedAtUtc;

  IconData get icon => resolveSubjectIcon(iconKey);

  Color resolvedColor(StudyGroup? parentGroup) {
    if (colorHexOverride != null && colorHexOverride!.isNotEmpty) {
      return parseHexColor(colorHexOverride!);
    }
    final base = parentGroup?.color ?? const Color(0xFF38BDF8);
    return deriveSubjectShade(base, shadeIndex);
  }

  StudySubject copyWith({
    String? id,
    String? groupId,
    String? name,
    String? colorHexOverride,
    bool clearColorOverride = false,
    int? shadeIndex,
    String? iconKey,
    int? weeklyTargetMinutes,
    int? sortOrder,
    bool? isArchived,
    DateTime? createdAtUtc,
    DateTime? updatedAtUtc,
  }) {
    return StudySubject(
      id: id ?? this.id,
      groupId: groupId ?? this.groupId,
      name: name ?? this.name,
      colorHexOverride: clearColorOverride
          ? null
          : (colorHexOverride ?? this.colorHexOverride),
      shadeIndex: shadeIndex ?? this.shadeIndex,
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
        'groupId': groupId,
        'name': name,
        'colorHexOverride': colorHexOverride,
        'shadeIndex': shadeIndex,
        'iconKey': iconKey,
        'weeklyTargetMinutes': weeklyTargetMinutes,
        'sortOrder': sortOrder,
        'isArchived': isArchived,
        'createdAtUtc': createdAtUtc.toUtc().toIso8601String(),
        'updatedAtUtc': updatedAtUtc.toUtc().toIso8601String(),
      };

  factory StudySubject.fromJson(Map<String, dynamic> json) {
    final now = DateTime.now().toUtc();
    return StudySubject(
      id: json['id'] as String,
      groupId: json['groupId'] as String,
      name: json['name'] as String,
      colorHexOverride: json['colorHexOverride'] as String?,
      shadeIndex: (json['shadeIndex'] as num?)?.toInt() ?? 0,
      iconKey: (json['iconKey'] as String?) ?? 'menu_book',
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
