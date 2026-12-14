import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/providers/app_providers.dart';
import '../../core/services/duration_formatter.dart';

/// Live view model for the persistent sidebar GROUPS tree, backed by Phase 1 repositories.
class SidebarSubjectItem {
  const SidebarSubjectItem({
    required this.id,
    required this.name,
    required this.groupName,
    required this.color,
    required this.todayDurationLabel,
  });

  final String id;
  final String name;
  final String groupName;
  final Color color;
  final String todayDurationLabel;
}

class SidebarGroupSection {
  const SidebarGroupSection({
    required this.id,
    required this.name,
    required this.color,
    required this.subjects,
  });

  final String id;
  final String name;
  final Color color;
  final List<SidebarSubjectItem> subjects;
}

/// Collapsed group IDs in the sidebar tree (defaults to all groups expanded).
final collapsedSidebarGroupsProvider = StateProvider<Set<String>>(
  (ref) => const {},
);

/// Active groups & subjects with live today's logged durations for the floating sidebar.
final sidebarGroupsProvider = Provider<List<SidebarGroupSection>>((ref) {
  final groups =
      ref.watch(groupsProvider).where((g) => !g.isArchived).toList();
  final subjects =
      ref.watch(subjectsProvider).where((s) => !s.isArchived).toList();
  final todayBySubject = ref.watch(todaySecondsBySubjectProvider);

  return groups.map((group) {
    final groupSubjects =
        subjects.where((s) => s.groupId == group.id).map((subject) {
      final secs = todayBySubject[subject.id] ?? 0;
      return SidebarSubjectItem(
        id: subject.id,
        name: subject.name,
        groupName: group.name,
        color: subject.resolvedColor(group),
        todayDurationLabel: DurationFormatter.formatHuman(secs),
      );
    }).toList();

    return SidebarGroupSection(
      id: group.id,
      name: group.name,
      color: group.color,
      subjects: groupSubjects,
    );
  }).toList();
});
