import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../app/theme/app_theme.dart';
import '../../app/theme/glass_container.dart';
import '../../app/theme/glass_pill_button.dart';
import '../../app/theme/glass_segmented_control.dart';
import '../../app/theme/glass_tokens.dart';
import '../../app/theme/group_dot.dart';
import '../../core/models/study_group.dart';
import '../../core/models/study_subject.dart';
import '../../core/providers/app_providers.dart';
import '../../core/services/analytics_aggregator.dart';
import '../../core/services/duration_formatter.dart';
import 'group_subject_dialogs.dart';

enum _SubjectsTab { active, archived }

/// Screen 5: Groups, Subjects & Goals Manager synced directly to
/// `design-references/approved/05_groups_subjects.png`.
class SubjectsScreen extends ConsumerStatefulWidget {
  const SubjectsScreen({super.key});

  @override
  ConsumerState<SubjectsScreen> createState() => _SubjectsScreenState();
}

class _SubjectsScreenState extends ConsumerState<SubjectsScreen> {
  _SubjectsTab _tab = _SubjectsTab.active;

  bool _isDarkGlass(BuildContext context, AppGlassThemeMode mode) {
    final platformDark =
        MediaQuery.platformBrightnessOf(context) == Brightness.dark;
    return switch (mode) {
      AppGlassThemeMode.luminousGlass => false,
      AppGlassThemeMode.deepDarkGlass => true,
      AppGlassThemeMode.system => platformDark,
    };
  }

  Future<void> _createGroup(bool isDarkGlass) async {
    final res = await showGroupFormDialog(context, isDarkGlass: isDarkGlass);
    if (res == null) return;
    await ref.read(groupsProvider.notifier).createGroup(
          name: res.name,
          colorHex: res.colorHex,
          weeklyTargetMinutes: res.weeklyTargetMinutes,
        );
  }

  Future<void> _editGroup(StudyGroup group, bool isDarkGlass) async {
    final res = await showGroupFormDialog(
      context,
      isDarkGlass: isDarkGlass,
      existing: group,
    );
    if (res == null) return;
    await ref.read(groupsProvider.notifier).updateGroup(
          group.copyWith(
            name: res.name,
            colorHex: res.colorHex,
            weeklyTargetMinutes: res.weeklyTargetMinutes,
          ),
        );
  }

  Future<void> _archiveGroup(StudyGroup group, bool isDarkGlass) async {
    final confirmed = await showArchiveGroupConfirmDialog(
      context,
      isDarkGlass: isDarkGlass,
      group: group,
    );
    if (!confirmed) return;
    await ref
        .read(workspaceCoordinatorProvider)
        .archiveGroupWithSubjects(group.id, archived: true);
  }

  Future<void> _restoreGroup(StudyGroup group) async {
    await ref
        .read(workspaceCoordinatorProvider)
        .archiveGroupWithSubjects(group.id, archived: false);
  }

  Future<void> _createSubject(
    bool isDarkGlass, {
    String? preselectedGroupId,
  }) async {
    final activeGroups =
        ref.read(groupsProvider).where((g) => !g.isArchived).toList();
    if (activeGroups.isEmpty) {
      await _createGroup(isDarkGlass);
      return;
    }
    final res = await showSubjectFormDialog(
      context,
      isDarkGlass: isDarkGlass,
      availableGroups: activeGroups,
      preselectedGroupId: preselectedGroupId,
    );
    if (res == null) return;
    await ref.read(subjectsProvider.notifier).createSubject(
          groupId: res.groupId,
          name: res.name,
          iconKey: res.iconKey,
          weeklyTargetMinutes: res.weeklyTargetMinutes,
          colorHexOverride: res.colorHexOverride,
        );
  }

  Future<void> _editSubject(StudySubject subject, bool isDarkGlass) async {
    final groups = ref.read(groupsProvider);
    if (groups.isEmpty) return;
    final res = await showSubjectFormDialog(
      context,
      isDarkGlass: isDarkGlass,
      availableGroups: groups,
      existing: subject,
    );
    if (res == null) return;
    if (res.toggleArchive) {
      await ref
          .read(subjectsProvider.notifier)
          .setArchived(subject.id, archived: !subject.isArchived);
      return;
    }
    await ref.read(subjectsProvider.notifier).updateSubject(
          subject.copyWith(
            groupId: res.groupId,
            name: res.name,
            iconKey: res.iconKey,
            weeklyTargetMinutes: res.weeklyTargetMinutes,
            colorHexOverride: res.colorHexOverride,
            clearColorOverride: res.colorHexOverride == null,
          ),
        );
  }

  @override
  Widget build(BuildContext context) {
    final allGroups = ref.watch(groupsProvider);
    final allSubjects = ref.watch(subjectsProvider);
    final weekBySubject = ref.watch(weekSecondsBySubjectProvider);
    final weekByGroup = ref.watch(weekSecondsByGroupProvider);
    final themeMode = ref.watch(resolvedThemeModeProvider);
    final isDarkGlass = _isDarkGlass(context, themeMode);

    final activeGroups = allGroups.where((g) => !g.isArchived).toList();
    final archivedGroups = allGroups.where((g) => g.isArchived).toList();
    final activeGroupIds = activeGroups.map((g) => g.id).toSet();
    final individuallyArchivedSubjects = allSubjects
        .where((s) => s.isArchived && activeGroupIds.contains(s.groupId))
        .toList();

    final archivedCount =
        archivedGroups.length + (individuallyArchivedSubjects.isEmpty ? 0 : 1);

    final visibleGroups =
        _tab == _SubjectsTab.active ? activeGroups : archivedGroups;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Top Header: Title + Active/Archived Switcher + New Subject / New Group Pills
        Padding(
          padding: const EdgeInsets.only(top: 2, bottom: 20),
          child: Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 16,
            runSpacing: 12,
            children: [
              Wrap(
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: 16,
                runSpacing: 10,
                children: [
                  Text('Groups & Subjects', style: AppTypography.headlineLg),
                  GlassSegmentedControl<_SubjectsTab>(
                    isDarkGlass: isDarkGlass,
                    compact: true,
                    selectedValue: _tab,
                    onChanged: (next) => setState(() => _tab = next),
                    items: [
                      GlassSegmentItem(
                        value: _SubjectsTab.active,
                        label: 'Active (${activeGroups.length})',
                      ),
                      GlassSegmentItem(
                        value: _SubjectsTab.archived,
                        label: 'Archived ($archivedCount)',
                      ),
                    ],
                  ),
                ],
              ),
              Wrap(
                spacing: 12,
                runSpacing: 10,
                children: [
                  GlassPillButton(
                    label: 'New Subject',
                    icon: Symbols.add,
                    variant: GlassButtonVariant.secondary,
                    isDarkGlass: isDarkGlass,
                    onPressed: activeGroups.isEmpty
                        ? null
                        : () => _createSubject(isDarkGlass),
                  ),
                  GlassPillButton(
                    label: 'New Group',
                    icon: Symbols.create_new_folder,
                    variant: GlassButtonVariant.primary,
                    isDarkGlass: isDarkGlass,
                    onPressed: () => _createGroup(isDarkGlass),
                  ),
                ],
              ),
            ],
          ),
        ),

        // Main 2-Column Responsive Grid of Frosted Group Cards
        Expanded(
          child: _buildBody(
            visibleGroups: visibleGroups,
            allGroups: allGroups,
            allSubjects: allSubjects,
            individuallyArchivedSubjects: individuallyArchivedSubjects,
            weekBySubject: weekBySubject,
            weekByGroup: weekByGroup,
            isDarkGlass: isDarkGlass,
          ),
        ),
      ],
    );
  }

  Widget _buildBody({
    required List<StudyGroup> visibleGroups,
    required List<StudyGroup> allGroups,
    required List<StudySubject> allSubjects,
    required List<StudySubject> individuallyArchivedSubjects,
    required Map<String, int> weekBySubject,
    required Map<String, int> weekByGroup,
    required bool isDarkGlass,
  }) {
    final isArchivedTab = _tab == _SubjectsTab.archived;

    if (!isArchivedTab && visibleGroups.isEmpty) {
      return Center(
        child: GlassContainer(
          preset: GlassSurfacePreset.card,
          isDarkGlass: isDarkGlass,
          width: 460,
          padding: const EdgeInsets.all(32),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                Symbols.create_new_folder,
                size: 40,
                color: GlassTokens.textSecondary,
              ),
              const SizedBox(height: 14),
              Text('No study groups yet', style: AppTypography.headlineMd),
              const SizedBox(height: 8),
              Text(
                'Create groups like College, Placements, or GATE to organize subjects and track weekly targets cleanly.',
                textAlign: TextAlign.center,
                style: AppTypography.bodySm,
              ),
              const SizedBox(height: 20),
              GlassPillButton(
                label: 'New Group',
                icon: Symbols.create_new_folder,
                variant: GlassButtonVariant.primary,
                isDarkGlass: isDarkGlass,
                onPressed: () => _createGroup(isDarkGlass),
              ),
            ],
          ),
        ),
      );
    }

    if (isArchivedTab &&
        visibleGroups.isEmpty &&
        individuallyArchivedSubjects.isEmpty) {
      return Center(
        child: GlassContainer(
          preset: GlassSurfacePreset.card,
          isDarkGlass: isDarkGlass,
          width: 440,
          padding: const EdgeInsets.all(32),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                Symbols.inventory_2,
                size: 38,
                color: GlassTokens.textSecondary,
              ),
              const SizedBox(height: 12),
              Text(
                'No archived groups or subjects yet.',
                textAlign: TextAlign.center,
                style: AppTypography.titleLg,
              ),
              const SizedBox(height: 6),
              Text(
                'Completed semesters or paused courses can be archived anytime without losing historical analytics.',
                textAlign: TextAlign.center,
                style: AppTypography.bodySm,
              ),
            ],
          ),
        ),
      );
    }

    final cards = <Widget>[
      for (final group in visibleGroups)
        _GroupGlassCard(
          group: group,
          subjects: allSubjects
              .where((s) =>
                  s.groupId == group.id &&
                  (isArchivedTab ? true : !s.isArchived))
              .toList(),
          weekBySubject: weekBySubject,
          weekLoggedSeconds: weekByGroup[group.id] ?? 0,
          isDarkGlass: isDarkGlass,
          isArchivedView: isArchivedTab,
          onEditGroup: () => _editGroup(group, isDarkGlass),
          onArchiveOrRestoreGroup: () => isArchivedTab
              ? _restoreGroup(group)
              : _archiveGroup(group, isDarkGlass),
          onAddSubject: () => _createSubject(
            isDarkGlass,
            preselectedGroupId: group.id,
          ),
          onEditSubject: (subject) => _editSubject(subject, isDarkGlass),
        ),
      if (isArchivedTab && individuallyArchivedSubjects.isNotEmpty)
        _ArchivedSubjectsCard(
          subjects: individuallyArchivedSubjects,
          groupsById: {for (final g in allGroups) g.id: g},
          weekBySubject: weekBySubject,
          isDarkGlass: isDarkGlass,
          onRestoreSubject: (sub) => ref
              .read(subjectsProvider.notifier)
              .setArchived(sub.id, archived: false),
        ),
    ];

    return LayoutBuilder(
      builder: (context, constraints) {
        final columns = constraints.maxWidth >= 820 ? 2 : 1;
        const gap = 20.0;

        if (columns == 1) {
          return ListView.separated(
            padding: const EdgeInsets.only(bottom: 16),
            itemCount: cards.length,
            separatorBuilder: (_, _) => const SizedBox(height: gap),
            itemBuilder: (_, index) => cards[index],
          );
        }

        // Pair cards into 2-column rows so cards in the same row match heights naturally
        final rows = <Widget>[];
        for (var i = 0; i < cards.length; i += 2) {
          final hasSecond = i + 1 < cards.length;
          rows.add(
            IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Expanded(child: cards[i]),
                  const SizedBox(width: gap),
                  Expanded(
                    child: hasSecond ? cards[i + 1] : const SizedBox.shrink(),
                  ),
                ],
              ),
            ),
          );
          if (i + 2 < cards.length) {
            rows.add(const SizedBox(height: gap));
          }
        }

        return SingleChildScrollView(
          padding: const EdgeInsets.only(bottom: 16),
          child: Column(children: rows),
        );
      },
    );
  }
}

class _GroupGlassCard extends StatelessWidget {
  const _GroupGlassCard({
    required this.group,
    required this.subjects,
    required this.weekBySubject,
    required this.weekLoggedSeconds,
    required this.isDarkGlass,
    required this.isArchivedView,
    required this.onEditGroup,
    required this.onArchiveOrRestoreGroup,
    required this.onAddSubject,
    required this.onEditSubject,
  });

  final StudyGroup group;
  final List<StudySubject> subjects;
  final Map<String, int> weekBySubject;
  final int weekLoggedSeconds;
  final bool isDarkGlass;
  final bool isArchivedView;
  final VoidCallback onEditGroup;
  final VoidCallback onArchiveOrRestoreGroup;
  final VoidCallback onAddSubject;
  final ValueChanged<StudySubject> onEditSubject;

  @override
  Widget build(BuildContext context) {
    final targetMinutes = AnalyticsAggregator.effectiveGroupWeeklyTargetMinutes(
      group,
      subjects,
    );

    return GlassContainer(
      preset: GlassSurfacePreset.card,
      isDarkGlass: isDarkGlass,
      borderRadius: GlassTokens.radiusSidebar,
      padding: const EdgeInsets.all(24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Group Header
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            GroupDot(color: group.color, size: 12),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Text(
                                group.name,
                                style: AppTypography.headlineMd,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        Wrap(
                          crossAxisAlignment: WrapCrossAlignment.center,
                          spacing: 10,
                          runSpacing: 6,
                          children: [
                            _TargetGlassPill(
                              label:
                                  'Target: ${DurationFormatter.formatWeeklyTarget(targetMinutes)}',
                            ),
                            Text(
                              '${DurationFormatter.formatHuman(weekLoggedSeconds)} logged',
                              style: AppTypography.bodySm.tabular.copyWith(
                                color: GlassTokens.textPrimary
                                    .withValues(alpha: 0.90),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  PopupMenuButton<String>(
                    tooltip: '${group.name} options',
                    color: GlassTokens.glassTealMid.withValues(alpha: 0.96),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16),
                      side: BorderSide(
                        color: Colors.white.withValues(alpha: 0.34),
                      ),
                    ),
                    icon: const Icon(
                      Symbols.more_horiz,
                      size: 20,
                      color: GlassTokens.textPrimary,
                    ),
                    onSelected: (value) {
                      if (value == 'edit') onEditGroup();
                      if (value == 'archive') onArchiveOrRestoreGroup();
                    },
                    itemBuilder: (_) => [
                      PopupMenuItem(
                        value: 'edit',
                        child: Row(
                          children: [
                            const Icon(Symbols.edit, size: 17),
                            const SizedBox(width: 10),
                            Text('Edit Group', style: AppTypography.bodyMd),
                          ],
                        ),
                      ),
                      PopupMenuItem(
                        value: 'archive',
                        child: Row(
                          children: [
                            Icon(
                              isArchivedView
                                  ? Symbols.unarchive
                                  : Symbols.archive,
                              size: 17,
                            ),
                            const SizedBox(width: 10),
                            Text(
                              isArchivedView
                                  ? 'Restore Group'
                                  : 'Archive Group',
                              style: AppTypography.bodyMd,
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ],
              ),
              const SizedBox(height: 16),

              // Nested Translucent Subject Rows
              if (subjects.isEmpty)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  child: Text(
                    'No subjects in this group yet.',
                    style: AppTypography.bodySm.copyWith(
                      color: GlassTokens.textMuted,
                    ),
                  ),
                )
              else
                for (var i = 0; i < subjects.length; i++) ...[
                  _NestedSubjectRow(
                    subject: subjects[i],
                    group: group,
                    weekLoggedSeconds: weekBySubject[subjects[i].id] ?? 0,
                    onTap: () => onEditSubject(subjects[i]),
                  ),
                  if (i < subjects.length - 1) const SizedBox(height: 10),
                ],
            ],
          ),

          // Full-width bottom action pill
          Padding(
            padding: const EdgeInsets.only(top: 18),
            child: _FullWidthGlassRowButton(
              icon: isArchivedView ? Symbols.unarchive : Symbols.add,
              label: isArchivedView
                  ? 'Restore ${group.name} & Subjects'
                  : 'Add subject to ${group.name}',
              onPressed:
                  isArchivedView ? onArchiveOrRestoreGroup : onAddSubject,
            ),
          ),
        ],
      ),
    );
  }
}

class _NestedSubjectRow extends StatefulWidget {
  const _NestedSubjectRow({
    required this.subject,
    required this.group,
    required this.weekLoggedSeconds,
    required this.onTap,
  });

  final StudySubject subject;
  final StudyGroup group;
  final int weekLoggedSeconds;
  final VoidCallback onTap;

  @override
  State<_NestedSubjectRow> createState() => _NestedSubjectRowState();
}

class _NestedSubjectRowState extends State<_NestedSubjectRow> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final shade = widget.subject.resolvedColor(widget.group);

    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: GestureDetector(
        onTap: widget.onTap,
        child: AnimatedContainer(
          duration: GlassTokens.durationStateChange,
          curve: GlassTokens.curveStandard,
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(GlassTokens.radiusMd),
            color: _hovered
                ? GlassTokens.glassTealMid.withValues(alpha: 0.56)
                : GlassTokens.glassTealMid.withValues(alpha: 0.36),
            border: Border.all(
              color: Colors.white.withValues(alpha: _hovered ? 0.44 : 0.24),
              width: 1,
            ),
          ),
          child: Row(
            children: [
              GroupDot(color: shade, size: 10),
              const SizedBox(width: 12),
              Icon(
                widget.subject.icon,
                size: 18,
                color: GlassTokens.textPrimary,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  widget.subject.name,
                  style: AppTypography.titleMd,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              const SizedBox(width: 10),
              if (widget.subject.weeklyTargetMinutes > 0) ...[
                _TargetGlassPill(
                  label:
                      'Target: ${DurationFormatter.formatWeeklyTarget(widget.subject.weeklyTargetMinutes)}',
                ),
                const SizedBox(width: 12),
              ],
              SizedBox(
                width: 60,
                child: Text(
                  DurationFormatter.formatHuman(widget.weekLoggedSeconds),
                  textAlign: TextAlign.right,
                  style: AppTypography.titleMd.tabular,
                ),
              ),
              if (_hovered) ...[
                const SizedBox(width: 8),
                Icon(
                  Symbols.edit,
                  size: 15,
                  color: GlassTokens.textSecondary,
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _ArchivedSubjectsCard extends StatelessWidget {
  const _ArchivedSubjectsCard({
    required this.subjects,
    required this.groupsById,
    required this.weekBySubject,
    required this.isDarkGlass,
    required this.onRestoreSubject,
  });

  final List<StudySubject> subjects;
  final Map<String, StudyGroup> groupsById;
  final Map<String, int> weekBySubject;
  final bool isDarkGlass;
  final ValueChanged<StudySubject> onRestoreSubject;

  @override
  Widget build(BuildContext context) {
    return GlassContainer(
      preset: GlassSurfacePreset.card,
      isDarkGlass: isDarkGlass,
      borderRadius: GlassTokens.radiusSidebar,
      padding: const EdgeInsets.all(24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('Archived Subjects', style: AppTypography.headlineMd),
          const SizedBox(height: 6),
          Text(
            'Individual subjects archived inside active groups.',
            style: AppTypography.bodySm,
          ),
          const SizedBox(height: 16),
          for (final subject in subjects) ...[
            Container(
              margin: const EdgeInsets.only(bottom: 10),
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 11),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(GlassTokens.radiusMd),
                color: GlassTokens.glassTealMid.withValues(alpha: 0.36),
                border: Border.all(
                  color: Colors.white.withValues(alpha: 0.24),
                ),
              ),
              child: Row(
                children: [
                  GroupDot(
                    color: subject.resolvedColor(groupsById[subject.groupId]),
                    size: 10,
                  ),
                  const SizedBox(width: 10),
                  Icon(subject.icon, size: 17, color: GlassTokens.textPrimary),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      '${subject.name} · ${groupsById[subject.groupId]?.name ?? ''}',
                      style: AppTypography.titleMd,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  GlassPillButton(
                    label: 'Restore',
                    icon: Symbols.unarchive,
                    variant: GlassButtonVariant.secondary,
                    isDarkGlass: isDarkGlass,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 6,
                    ),
                    onPressed: () => onRestoreSubject(subject),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _TargetGlassPill extends StatelessWidget {
  const _TargetGlassPill({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(GlassTokens.radiusPill),
        color: GlassTokens.glassTealMid.withValues(alpha: 0.48),
        border: Border.all(
          color: Colors.white.withValues(alpha: 0.36),
          width: 1,
        ),
      ),
      child: Text(
        label,
        style: AppTypography.labelMd.tabular.copyWith(
          color: GlassTokens.textPrimary,
        ),
      ),
    );
  }
}

class _FullWidthGlassRowButton extends StatefulWidget {
  const _FullWidthGlassRowButton({
    required this.icon,
    required this.label,
    required this.onPressed,
  });

  final IconData icon;
  final String label;
  final VoidCallback onPressed;

  @override
  State<_FullWidthGlassRowButton> createState() =>
      _FullWidthGlassRowButtonState();
}

class _FullWidthGlassRowButtonState extends State<_FullWidthGlassRowButton> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: GestureDetector(
        onTap: widget.onPressed,
        child: AnimatedContainer(
          duration: GlassTokens.durationStateChange,
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 11),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(GlassTokens.radiusPill),
            color: _hovered
                ? GlassTokens.glassTealMid.withValues(alpha: 0.62)
                : GlassTokens.glassTealMid.withValues(alpha: 0.42),
            border: Border.all(
              color: Colors.white.withValues(alpha: _hovered ? 0.56 : 0.32),
              width: 1,
            ),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(widget.icon, size: 16, color: GlassTokens.textPrimary),
              const SizedBox(width: 8),
              Text(widget.label, style: AppTypography.labelMd.copyWith(
                color: GlassTokens.textPrimary,
              )),
            ],
          ),
        ),
      ),
    );
  }
}
