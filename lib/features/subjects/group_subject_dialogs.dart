import 'package:flutter/material.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../app/theme/app_theme.dart';
import '../../app/theme/glass_container.dart';
import '../../app/theme/glass_dialog.dart';
import '../../app/theme/glass_pill_button.dart';
import '../../app/theme/glass_tokens.dart';
import '../../app/theme/group_dot.dart';
import '../../core/models/study_group.dart';
import '../../core/models/study_subject.dart';
import '../../core/models/subject_icons.dart';
import '../../core/services/duration_formatter.dart';

class GroupFormResult {
  const GroupFormResult({
    required this.name,
    required this.colorHex,
    required this.weeklyTargetMinutes,
  });

  final String name;
  final String colorHex;
  final int weeklyTargetMinutes;
}

class SubjectFormResult {
  const SubjectFormResult({
    required this.groupId,
    required this.name,
    required this.iconKey,
    required this.weeklyTargetMinutes,
    this.colorHexOverride,
    this.toggleArchive = false,
  });

  final String groupId;
  final String name;
  final String iconKey;
  final int weeklyTargetMinutes;
  final String? colorHexOverride;
  final bool toggleArchive;
}

Future<GroupFormResult?> showGroupFormDialog(
  BuildContext context, {
  required bool isDarkGlass,
  StudyGroup? existing,
}) {
  return showAnimatedGlassDialog<GroupFormResult>(
    context: context,
    builder: (_) => _GroupFormDialog(
      isDarkGlass: isDarkGlass,
      existing: existing,
    ),
  );
}

Future<SubjectFormResult?> showSubjectFormDialog(
  BuildContext context, {
  required bool isDarkGlass,
  required List<StudyGroup> availableGroups,
  String? preselectedGroupId,
  StudySubject? existing,
}) {
  return showAnimatedGlassDialog<SubjectFormResult>(
    context: context,
    builder: (_) => _SubjectFormDialog(
      isDarkGlass: isDarkGlass,
      availableGroups: availableGroups,
      preselectedGroupId: preselectedGroupId,
      existing: existing,
    ),
  );
}

Future<bool> showArchiveGroupConfirmDialog(
  BuildContext context, {
  required bool isDarkGlass,
  required StudyGroup group,
}) async {
  final result = await showAnimatedGlassDialog<bool>(
    context: context,
    barrierAlpha: 0.38,
    builder: (ctx) => Dialog(
      backgroundColor: Colors.transparent,
      elevation: 0,
      child: GlassContainer(
        preset: GlassSurfacePreset.modal,
        isDarkGlass: isDarkGlass,
        width: 440,
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                GroupDot(color: group.color, size: 12),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'Archive "${group.name}"?',
                    style: AppTypography.headlineMd,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Text(
              'All subjects inside ${group.name} will be hidden from active timer pickers and goal trackers. All historical sessions remain preserved in Analytics and Calendar.',
              style: AppTypography.bodyMd.copyWith(
                color: GlassTokens.textSecondary,
              ),
            ),
            const SizedBox(height: 24),
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                GlassPillButton(
                  label: 'Cancel',
                  variant: GlassButtonVariant.secondary,
                  isDarkGlass: isDarkGlass,
                  onPressed: () => Navigator.of(ctx).pop(false),
                ),
                const SizedBox(width: 10),
                GlassPillButton(
                  label: 'Archive Group',
                  icon: Symbols.archive,
                  variant: GlassButtonVariant.primary,
                  isDarkGlass: isDarkGlass,
                  onPressed: () => Navigator.of(ctx).pop(true),
                ),
              ],
            ),
          ],
        ),
      ),
    ),
  );
  return result ?? false;
}

class _GroupFormDialog extends StatefulWidget {
  const _GroupFormDialog({
    required this.isDarkGlass,
    this.existing,
  });

  final bool isDarkGlass;
  final StudyGroup? existing;

  @override
  State<_GroupFormDialog> createState() => _GroupFormDialogState();
}

class _GroupFormDialogState extends State<_GroupFormDialog> {
  late final TextEditingController _nameController;
  late String _selectedColorHex;
  late int _weeklyTargetMinutes;
  String? _error;

  @override
  void initState() {
    super.initState();
    _nameController = TextEditingController(text: widget.existing?.name ?? '');
    _selectedColorHex = widget.existing?.colorHex ?? kGroupColorPalette.first;
    _weeklyTargetMinutes = widget.existing?.weeklyTargetMinutes ?? 360; // 6h/wk
  }

  @override
  void dispose() {
    _nameController.dispose();
    super.dispose();
  }

  void _submit() {
    final trimmed = _nameController.text.trim();
    if (trimmed.isEmpty) {
      setState(() => _error = 'Please enter a group name.');
      return;
    }
    Navigator.of(context).pop(
      GroupFormResult(
        name: trimmed,
        colorHex: _selectedColorHex,
        weeklyTargetMinutes: _weeklyTargetMinutes,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isEdit = widget.existing != null;
    return Dialog(
      backgroundColor: Colors.transparent,
      elevation: 0,
      child: GlassContainer(
        preset: GlassSurfacePreset.modal,
        isDarkGlass: widget.isDarkGlass,
        width: 460,
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    isEdit ? 'Edit Group' : 'New Group',
                    style: AppTypography.headlineMd,
                  ),
                ),
                GlassIconButton(
                  icon: Symbols.close,
                  size: 36,
                  iconSize: 18,
                  isDarkGlass: widget.isDarkGlass,
                  onPressed: () => Navigator.of(context).pop(),
                ),
              ],
            ),
            const SizedBox(height: 20),

            Text('Group Name', style: AppTypography.labelMd),
            const SizedBox(height: 8),
            GlassContainer(
              preset: GlassSurfacePreset.input,
              isDarkGlass: widget.isDarkGlass,
              enableBlur: false,
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 2),
              child: TextField(
                controller: _nameController,
                autofocus: true,
                onSubmitted: (_) => _submit(),
                style: AppTypography.bodyMd,
                decoration: InputDecoration(
                  border: InputBorder.none,
                  hintText: 'e.g. College, Placements, GATE',
                  hintStyle: AppTypography.bodyMd.copyWith(
                    color: GlassTokens.textMuted,
                  ),
                ),
              ),
            ),
            if (_error != null) ...[
              const SizedBox(height: 6),
              Text(
                _error!,
                style: AppTypography.labelMd.copyWith(color: GlassTokens.danger),
              ),
            ],
            const SizedBox(height: 20),

            Text('Color Family', style: AppTypography.labelMd),
            const SizedBox(height: 10),
            Wrap(
              spacing: 12,
              runSpacing: 12,
              children: [
                for (final hex in kGroupColorPalette)
                  _ColorSwatchButton(
                    color: parseHexColor(hex),
                    isSelected:
                        _selectedColorHex.toUpperCase() == hex.toUpperCase(),
                    onTap: () => setState(() => _selectedColorHex = hex),
                  ),
              ],
            ),
            const SizedBox(height: 20),

            Text('Weekly Target', style: AppTypography.labelMd),
            const SizedBox(height: 10),
            _WeeklyTargetStepper(
              minutes: _weeklyTargetMinutes,
              maxMinutes: 3600,
              isDarkGlass: widget.isDarkGlass,
              onChanged: (next) => setState(() => _weeklyTargetMinutes = next),
            ),
            const SizedBox(height: 26),

            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                GlassPillButton(
                  label: 'Cancel',
                  variant: GlassButtonVariant.secondary,
                  isDarkGlass: widget.isDarkGlass,
                  onPressed: () => Navigator.of(context).pop(),
                ),
                const SizedBox(width: 10),
                GlassPillButton(
                  label: isEdit ? 'Save Changes' : 'Create Group',
                  variant: GlassButtonVariant.primary,
                  isDarkGlass: widget.isDarkGlass,
                  onPressed: _submit,
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _SubjectFormDialog extends StatefulWidget {
  const _SubjectFormDialog({
    required this.isDarkGlass,
    required this.availableGroups,
    this.preselectedGroupId,
    this.existing,
  });

  final bool isDarkGlass;
  final List<StudyGroup> availableGroups;
  final String? preselectedGroupId;
  final StudySubject? existing;

  @override
  State<_SubjectFormDialog> createState() => _SubjectFormDialogState();
}

class _SubjectFormDialogState extends State<_SubjectFormDialog> {
  late final TextEditingController _nameController;
  late String _selectedGroupId;
  late String _selectedIconKey;
  late int _weeklyTargetMinutes;
  String? _colorHexOverride;
  String? _error;

  @override
  void initState() {
    super.initState();
    _nameController = TextEditingController(text: widget.existing?.name ?? '');
    _selectedGroupId = widget.existing?.groupId ??
        widget.preselectedGroupId ??
        widget.availableGroups.first.id;
    _selectedIconKey = widget.existing?.iconKey ?? 'code';
    _weeklyTargetMinutes = widget.existing?.weeklyTargetMinutes ?? 240; // 4h/wk
    _colorHexOverride = widget.existing?.colorHexOverride;
  }

  @override
  void dispose() {
    _nameController.dispose();
    super.dispose();
  }

  void _submit({bool toggleArchive = false}) {
    final trimmed = _nameController.text.trim();
    if (trimmed.isEmpty) {
      setState(() => _error = 'Please enter a subject name.');
      return;
    }
    Navigator.of(context).pop(
      SubjectFormResult(
        groupId: _selectedGroupId,
        name: trimmed,
        iconKey: _selectedIconKey,
        weeklyTargetMinutes: _weeklyTargetMinutes,
        colorHexOverride: _colorHexOverride,
        toggleArchive: toggleArchive,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isEdit = widget.existing != null;
    final parentGroup = widget.availableGroups
        .where((g) => g.id == _selectedGroupId)
        .firstOrNull;

    return Dialog(
      backgroundColor: Colors.transparent,
      elevation: 0,
      child: GlassContainer(
        preset: GlassSurfacePreset.modal,
        isDarkGlass: widget.isDarkGlass,
        width: 480,
        constraints: const BoxConstraints(maxHeight: 680),
        padding: const EdgeInsets.all(24),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      isEdit ? 'Edit Subject' : 'New Subject',
                      style: AppTypography.headlineMd,
                    ),
                  ),
                  GlassIconButton(
                    icon: Symbols.close,
                    size: 36,
                    iconSize: 18,
                    isDarkGlass: widget.isDarkGlass,
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                ],
              ),
              const SizedBox(height: 18),

              // Primary Group selector
              Text('Primary Group', style: AppTypography.labelMd),
              const SizedBox(height: 8),
              GlassContainer(
                preset: GlassSurfacePreset.input,
                isDarkGlass: widget.isDarkGlass,
                enableBlur: false,
                padding: const EdgeInsets.symmetric(horizontal: 14),
                child: DropdownButtonHideUnderline(
                  child: DropdownButton<String>(
                    value: _selectedGroupId,
                    isExpanded: true,
                    dropdownColor: GlassTokens.glassTealMid.withValues(alpha: 0.96),
                    icon: Icon(
                      Symbols.expand_more,
                      color: GlassTokens.textSecondary,
                    ),
                    items: widget.availableGroups.map((g) {
                      return DropdownMenuItem(
                        value: g.id,
                        child: Row(
                          children: [
                            GroupDot(color: g.color, size: 10),
                            const SizedBox(width: 10),
                            Text(g.name, style: AppTypography.bodyMd),
                          ],
                        ),
                      );
                    }).toList(),
                    onChanged: (val) {
                      if (val != null) setState(() => _selectedGroupId = val);
                    },
                  ),
                ),
              ),
              const SizedBox(height: 16),

              // Subject Name
              Text('Subject Name', style: AppTypography.labelMd),
              const SizedBox(height: 8),
              GlassContainer(
                preset: GlassSurfacePreset.input,
                isDarkGlass: widget.isDarkGlass,
                enableBlur: false,
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 2),
                child: TextField(
                  controller: _nameController,
                  autofocus: true,
                  onSubmitted: (_) => _submit(),
                  style: AppTypography.bodyMd,
                  decoration: InputDecoration(
                    border: InputBorder.none,
                    hintText: 'e.g. DSA, Linear Algebra, LeetCode',
                    hintStyle: AppTypography.bodyMd.copyWith(
                      color: GlassTokens.textMuted,
                    ),
                  ),
                ),
              ),
              if (_error != null) ...[
                const SizedBox(height: 6),
                Text(
                  _error!,
                  style:
                      AppTypography.labelMd.copyWith(color: GlassTokens.danger),
                ),
              ],
              const SizedBox(height: 16),

              // Icon Picker
              Text('Icon', style: AppTypography.labelMd),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final entry in kSubjectIcons.entries)
                    _IconChoiceChip(
                      icon: entry.value,
                      isSelected: _selectedIconKey == entry.key,
                      onTap: () => setState(() => _selectedIconKey = entry.key),
                    ),
                ],
              ),
              const SizedBox(height: 16),

              // Color Shade (Inherit or Override)
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text('Color Shade', style: AppTypography.labelMd),
                  if (_colorHexOverride != null)
                    GestureDetector(
                      onTap: () => setState(() => _colorHexOverride = null),
                      child: MouseRegion(
                        cursor: SystemMouseCursors.click,
                        child: Text(
                          'Reset to Group Shade',
                          style: AppTypography.labelMd.copyWith(
                            color: GlassTokens.meshAqua,
                          ),
                        ),
                      ),
                    )
                  else
                    Text(
                      'Inherits from ${parentGroup?.name ?? 'Group'}',
                      style: AppTypography.labelMd.copyWith(
                        color: GlassTokens.textMuted,
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 10,
                runSpacing: 10,
                children: [
                  for (final hex in kGroupColorPalette)
                    _ColorSwatchButton(
                      size: 26,
                      color: parseHexColor(hex),
                      isSelected: _colorHexOverride?.toUpperCase() ==
                          hex.toUpperCase(),
                      onTap: () => setState(() => _colorHexOverride = hex),
                    ),
                ],
              ),
              const SizedBox(height: 16),

              // Weekly Target
              Text('Weekly Target', style: AppTypography.labelMd),
              const SizedBox(height: 8),
              _WeeklyTargetStepper(
                minutes: _weeklyTargetMinutes,
                maxMinutes: 2400,
                isDarkGlass: widget.isDarkGlass,
                onChanged: (next) =>
                    setState(() => _weeklyTargetMinutes = next),
              ),
              const SizedBox(height: 24),

              Row(
                children: [
                  if (isEdit)
                    GlassPillButton(
                      label: widget.existing!.isArchived
                          ? 'Restore'
                          : 'Archive',
                      icon: widget.existing!.isArchived
                          ? Symbols.unarchive
                          : Symbols.archive,
                      variant: GlassButtonVariant.secondary,
                      isDarkGlass: widget.isDarkGlass,
                      onPressed: () => _submit(toggleArchive: true),
                    ),
                  const Spacer(),
                  GlassPillButton(
                    label: 'Cancel',
                    variant: GlassButtonVariant.secondary,
                    isDarkGlass: widget.isDarkGlass,
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                  const SizedBox(width: 10),
                  GlassPillButton(
                    label: isEdit ? 'Save' : 'Create Subject',
                    variant: GlassButtonVariant.primary,
                    isDarkGlass: widget.isDarkGlass,
                    onPressed: _submit,
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ColorSwatchButton extends StatelessWidget {
  const _ColorSwatchButton({
    required this.color,
    required this.isSelected,
    required this.onTap,
    this.size = 30,
  });

  final Color color;
  final bool isSelected;
  final VoidCallback onTap;
  final double size;

  @override
  Widget build(BuildContext context) {
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      child: GestureDetector(
        onTap: onTap,
        child: AnimatedContainer(
          duration: GlassTokens.durationStateChange,
          width: size,
          height: size,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: color,
            border: Border.all(
              color: isSelected
                  ? Colors.white
                  : Colors.white.withValues(alpha: 0.35),
              width: isSelected ? 2.5 : 1.2,
            ),
            boxShadow: [
              BoxShadow(
                color: color.withValues(alpha: isSelected ? 0.65 : 0.32),
                blurRadius: isSelected ? 12 : 6,
              ),
            ],
          ),
          child: isSelected
              ? const Icon(Symbols.check, size: 15, color: Colors.white)
              : null,
        ),
      ),
    );
  }
}

class _IconChoiceChip extends StatelessWidget {
  const _IconChoiceChip({
    required this.icon,
    required this.isSelected,
    required this.onTap,
  });

  final IconData icon;
  final bool isSelected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      child: GestureDetector(
        onTap: onTap,
        child: AnimatedContainer(
          duration: GlassTokens.durationStateChange,
          width: 38,
          height: 38,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            color: isSelected
                ? Colors.white.withValues(alpha: 0.24)
                : Colors.white.withValues(alpha: 0.06),
            border: Border.all(
              color: isSelected
                  ? Colors.white.withValues(alpha: 0.72)
                  : Colors.white.withValues(alpha: 0.18),
            ),
          ),
          child: Icon(icon, size: 18, color: GlassTokens.textPrimary),
        ),
      ),
    );
  }
}

class _WeeklyTargetStepper extends StatelessWidget {
  const _WeeklyTargetStepper({
    required this.minutes,
    required this.maxMinutes,
    required this.isDarkGlass,
    required this.onChanged,
  });

  final int minutes;
  final int maxMinutes;
  final bool isDarkGlass;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    return GlassContainer(
      preset: GlassSurfacePreset.input,
      isDarkGlass: isDarkGlass,
      enableBlur: false,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
      child: Row(
        children: [
          GlassIconButton(
            icon: Symbols.remove,
            size: 32,
            iconSize: 16,
            isDarkGlass: isDarkGlass,
            onPressed: minutes >= 60 ? () => onChanged(minutes - 60) : null,
          ),
          Expanded(
            child: Text(
              DurationFormatter.formatWeeklyTarget(minutes),
              textAlign: TextAlign.center,
              style: AppTypography.titleMd.tabular,
            ),
          ),
          GlassIconButton(
            icon: Symbols.add,
            size: 32,
            iconSize: 16,
            isDarkGlass: isDarkGlass,
            onPressed: minutes + 60 <= maxMinutes
                ? () => onChanged(minutes + 60)
                : null,
          ),
        ],
      ),
    );
  }
}
