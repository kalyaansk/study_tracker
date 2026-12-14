import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../app/theme/app_theme.dart';
import '../../app/theme/glass_container.dart';
import '../../app/theme/glass_dialog.dart';
import '../../app/theme/glass_pill_button.dart';
import '../../app/theme/glass_tokens.dart';
import '../../app/theme/group_dot.dart';
import '../../core/models/study_group.dart';
import '../../core/models/study_subject.dart';
import '../../core/providers/app_providers.dart';
import '../../core/services/duration_formatter.dart';

/// Frosted Liquid Glass grouped Subject Picker modal (triggered by Subject Pill,
/// "Switch Subject" button, or keyboard shortcut `S`).
Future<StudySubject?> showGlassSubjectPicker(
  BuildContext context, {
  required bool isDarkGlass,
  String? currentSubjectId,
  bool isTimerActive = false,
}) {
  return showAnimatedGlassDialog<StudySubject>(
    context: context,
    barrierAlpha: 0.34,
    builder: (context) => _SubjectPickerDialog(
      isDarkGlass: isDarkGlass,
      currentSubjectId: currentSubjectId,
      isTimerActive: isTimerActive,
    ),
  );
}

class _SubjectPickerDialog extends ConsumerStatefulWidget {
  const _SubjectPickerDialog({
    required this.isDarkGlass,
    required this.currentSubjectId,
    required this.isTimerActive,
  });

  final bool isDarkGlass;
  final String? currentSubjectId;
  final bool isTimerActive;

  @override
  ConsumerState<_SubjectPickerDialog> createState() =>
      _SubjectPickerDialogState();
}

class _SubjectPickerDialogState extends ConsumerState<_SubjectPickerDialog> {
  String _query = '';

  @override
  Widget build(BuildContext context) {
    final groups = ref
        .watch(groupsProvider)
        .where((g) => !g.isArchived)
        .toList();
    final subjects = ref
        .watch(subjectsProvider)
        .where((s) => !s.isArchived)
        .toList();
    final todayBySubject = ref.watch(todaySecondsBySubjectProvider);

    final lowerQuery = _query.trim().toLowerCase();

    return Dialog(
      backgroundColor: Colors.transparent,
      elevation: 0,
      insetPadding: const EdgeInsets.all(24),
      child: GlassContainer(
        preset: GlassSurfacePreset.modal,
        isDarkGlass: widget.isDarkGlass,
        width: 460,
        constraints: const BoxConstraints(maxHeight: 560),
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        widget.isTimerActive
                            ? 'Switch Subject'
                            : 'Select Subject',
                        style: AppTypography.headlineMd,
                      ),
                      const SizedBox(height: 4),
                      Text(
                        widget.isTimerActive
                            ? 'Current progress saves automatically (≥ 1 min) before switching.'
                            : 'Choose a subject to track your next focus session.',
                        style: AppTypography.bodySm,
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 12),
                GlassIconButton(
                  icon: Symbols.close,
                  size: 36,
                  iconSize: 18,
                  isDarkGlass: widget.isDarkGlass,
                  onPressed: () => Navigator.of(context).pop(),
                ),
              ],
            ),
            const SizedBox(height: 16),

            // Search Input
            GlassContainer(
              preset: GlassSurfacePreset.input,
              isDarkGlass: widget.isDarkGlass,
              enableBlur: false,
              borderRadius: GlassTokens.radiusPill,
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 2),
              child: TextField(
                autofocus: true,
                onChanged: (v) => setState(() => _query = v),
                style: AppTypography.bodyMd,
                decoration: InputDecoration(
                  border: InputBorder.none,
                  isDense: true,
                  contentPadding: const EdgeInsets.symmetric(vertical: 10),
                  icon: Icon(
                    Symbols.search,
                    size: 18,
                    color: GlassTokens.textSecondary,
                  ),
                  hintText: 'Filter subjects or groups...',
                  hintStyle: AppTypography.bodyMd.copyWith(
                    color: GlassTokens.textMuted,
                  ),
                ),
              ),
            ),
            const SizedBox(height: 16),

            // Grouped Subjects List
            Flexible(
              child: SingleChildScrollView(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    for (final group in groups)
                      ..._buildGroupSection(
                        group,
                        subjects.where((s) => s.groupId == group.id).toList(),
                        todayBySubject,
                        lowerQuery,
                      ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  List<Widget> _buildGroupSection(
    StudyGroup group,
    List<StudySubject> groupSubjects,
    Map<String, int> todayBySubject,
    String query,
  ) {
    final matching = query.isEmpty
        ? groupSubjects
        : groupSubjects.where((s) {
            return s.name.toLowerCase().contains(query) ||
                group.name.toLowerCase().contains(query);
          }).toList();

    if (matching.isEmpty) return const [];

    return [
      Padding(
        padding: const EdgeInsets.only(left: 6, top: 6, bottom: 6),
        child: Row(
          children: [
            GroupDot(color: group.color, size: 9),
            const SizedBox(width: 8),
            Text(
              group.name.toUpperCase(),
              style: AppTypography.labelSm.copyWith(letterSpacing: 0.8),
            ),
          ],
        ),
      ),
      for (final subject in matching)
        _SubjectPickerRow(
          subject: subject,
          group: group,
          isSelected: subject.id == widget.currentSubjectId,
          todayLabel: DurationFormatter.formatHuman(
            todayBySubject[subject.id] ?? 0,
          ),
          onTap: () => Navigator.of(context).pop(subject),
        ),
      const SizedBox(height: 8),
    ];
  }
}

class _SubjectPickerRow extends StatefulWidget {
  const _SubjectPickerRow({
    required this.subject,
    required this.group,
    required this.isSelected,
    required this.todayLabel,
    required this.onTap,
  });

  final StudySubject subject;
  final StudyGroup group;
  final bool isSelected;
  final String todayLabel;
  final VoidCallback onTap;

  @override
  State<_SubjectPickerRow> createState() => _SubjectPickerRowState();
}

class _SubjectPickerRowState extends State<_SubjectPickerRow> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final shade = widget.subject.resolvedColor(widget.group);

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2.5),
      child: MouseRegion(
        cursor: SystemMouseCursors.click,
        onEnter: (_) => setState(() => _hovered = true),
        onExit: (_) => setState(() => _hovered = false),
        child: GestureDetector(
          onTap: widget.onTap,
          child: AnimatedContainer(
            duration: GlassTokens.durationStateChange,
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(GlassTokens.radiusDefault),
              color: widget.isSelected
                  ? Colors.white.withValues(alpha: 0.20)
                  : (_hovered
                      ? Colors.white.withValues(alpha: 0.11)
                      : Colors.white.withValues(alpha: 0.04)),
              border: Border.all(
                color: widget.isSelected
                    ? Colors.white.withValues(alpha: 0.56)
                    : Colors.white.withValues(alpha: _hovered ? 0.30 : 0.14),
              ),
            ),
            child: Row(
              children: [
                GroupDot(color: shade, size: 10),
                const SizedBox(width: 10),
                Icon(
                  widget.subject.icon,
                  size: 18,
                  color: GlassTokens.textPrimary,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    widget.subject.name,
                    style: AppTypography.titleMd.copyWith(
                      fontWeight:
                          widget.isSelected ? FontWeight.w600 : FontWeight.w500,
                    ),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                Text(
                  widget.todayLabel,
                  style: AppTypography.labelMd.tabular.copyWith(
                    color: GlassTokens.textSecondary,
                  ),
                ),
                if (widget.isSelected) ...[
                  const SizedBox(width: 8),
                  const Icon(
                    Symbols.check_circle,
                    size: 17,
                    color: GlassTokens.textPrimary,
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
