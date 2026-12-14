import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:uuid/uuid.dart';

import '../../app/theme/app_theme.dart';
import '../../app/theme/glass_container.dart';
import '../../app/theme/glass_pill_button.dart';
import '../../app/theme/glass_tokens.dart';
import '../../app/theme/group_dot.dart';
import '../../core/models/study_session.dart';
import '../../core/models/study_subject.dart';
import '../../core/providers/app_providers.dart';
import '../../core/services/duration_formatter.dart';
import '../../core/services/timer_engine.dart';

const _uuid = Uuid();

/// Shared elevated Liquid Glass modal for logging a new manual study session
/// or editing an existing session (used by both Session History and Calendar).
/// Synced directly with `design-references/approved/04_session_history.png`.
Future<bool> showSessionFormDialog(
  BuildContext context, {
  required bool isDarkGlass,
  StudySession? existing,
  DateTime? initialDateLocal,
  TimeOfDay? initialStartTime,
  TimeOfDay? initialEndTime,
  String? initialSubjectId,
}) async {
  final saved = await showGeneralDialog<bool>(
    context: context,
    barrierDismissible: true,
    barrierLabel: 'Close session dialog',
    barrierColor: Colors.black.withValues(alpha: 0.28),
    transitionDuration: GlassTokens.durationSurfaceEnter,
    pageBuilder: (context, animation, secondaryAnimation) {
      return BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 8, sigmaY: 8),
        child: Center(
          child: _SessionFormDialog(
            isDarkGlass: isDarkGlass,
            existing: existing,
            initialDateLocal: initialDateLocal,
            initialStartTime: initialStartTime,
            initialEndTime: initialEndTime,
            initialSubjectId: initialSubjectId,
          ),
        ),
      );
    },
    transitionBuilder: (context, animation, secondaryAnimation, child) {
      final curved = CurvedAnimation(
        parent: animation,
        curve: GlassTokens.curveStandard,
      );
      return FadeTransition(
        opacity: curved,
        child: ScaleTransition(
          scale: Tween<double>(begin: 0.96, end: 1.0).animate(curved),
          child: child,
        ),
      );
    },
  );
  return saved ?? false;
}

class _SessionFormDialog extends ConsumerStatefulWidget {
  const _SessionFormDialog({
    required this.isDarkGlass,
    this.existing,
    this.initialDateLocal,
    this.initialStartTime,
    this.initialEndTime,
    this.initialSubjectId,
  });

  final bool isDarkGlass;
  final StudySession? existing;
  final DateTime? initialDateLocal;
  final TimeOfDay? initialStartTime;
  final TimeOfDay? initialEndTime;
  final String? initialSubjectId;

  @override
  ConsumerState<_SessionFormDialog> createState() => _SessionFormDialogState();
}

class _SessionFormDialogState extends ConsumerState<_SessionFormDialog> {
  late String? _selectedSubjectId;
  late DateTime _selectedDate;
  late TimeOfDay _startTime;
  late TimeOfDay _endTime;
  late bool _endsNextDay;
  late Set<String> _selectedTags;
  late final TextEditingController _noteController;

  @override
  void initState() {
    super.initState();
    final existing = widget.existing;
    final now = DateTime.now();

    if (existing != null) {
      final startLocal = existing.startLocal;
      final endLocal = existing.endLocal;
      _selectedSubjectId = existing.subjectId;
      _selectedDate = DateTime(startLocal.year, startLocal.month, startLocal.day);
      _startTime = TimeOfDay(hour: startLocal.hour, minute: startLocal.minute);
      _endTime = TimeOfDay(hour: endLocal.hour, minute: endLocal.minute);
      _endsNextDay = DateTime(endLocal.year, endLocal.month, endLocal.day)
          .isAfter(_selectedDate);
      _selectedTags = Set<String>.from(existing.tags);
      _noteController = TextEditingController(text: existing.note);
    } else {
      final subjects =
          ref.read(subjectsProvider).where((s) => !s.isArchived).toList();
      _selectedSubjectId = widget.initialSubjectId ??
          ref.read(activeTimerProvider).timer.subjectId ??
          subjects.firstOrNull?.id;

      final baseDate = widget.initialDateLocal ?? now;
      _selectedDate = DateTime(baseDate.year, baseDate.month, baseDate.day);
      _endsNextDay = false;

      if (widget.initialStartTime != null) {
        _startTime = widget.initialStartTime!;
        if (widget.initialEndTime != null) {
          _endTime = widget.initialEndTime!;
        } else {
          final endTotalMins = (_startTime.hour * 60 + _startTime.minute) + 60;
          _endsNextDay = endTotalMins >= 24 * 60;
          final wrapped = endTotalMins % (24 * 60);
          _endTime = TimeOfDay(hour: wrapped ~/ 60, minute: wrapped % 60);
        }
      } else {
        // Default to a clean recent 1-hour slot on today
        final startHour = (now.hour - 1).clamp(6, 22);
        _startTime = TimeOfDay(hour: startHour, minute: 0);
        _endTime = TimeOfDay(hour: (startHour + 1).clamp(7, 23), minute: 0);
      }

      _selectedTags = {};
      _noteController = TextEditingController();
    }
  }

  @override
  void dispose() {
    _noteController.dispose();
    super.dispose();
  }

  DateTime get _startDateTimeLocal => DateTime(
        _selectedDate.year,
        _selectedDate.month,
        _selectedDate.day,
        _startTime.hour,
        _startTime.minute,
      );

  DateTime get _endDateTimeLocal {
    final endDay =
        _endsNextDay ? _selectedDate.add(const Duration(days: 1)) : _selectedDate;
    return DateTime(
      endDay.year,
      endDay.month,
      endDay.day,
      _endTime.hour,
      _endTime.minute,
    );
  }

  int get _durationSeconds =>
      _endDateTimeLocal.difference(_startDateTimeLocal).inSeconds;

  String? _validateRangeAndDuration() {
    if (_selectedSubjectId == null) {
      return 'Please create and select a subject first.';
    }
    if (!_endDateTimeLocal.isAfter(_startDateTimeLocal)) {
      return 'End time must be after start time (enable "Ends next day" for past-midnight sessions).';
    }
    if (_durationSeconds < TimerEngine.minValidSessionSeconds) {
      return 'Sessions must be at least 1 minute long.';
    }
    if (_durationSeconds > 16 * 3600) {
      return 'Single study session cannot exceed 16 hours.';
    }
    return null;
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _selectedDate,
      firstDate: DateTime(2020),
      lastDate: DateTime.now().add(const Duration(days: 365)),
      builder: (context, child) {
        return Theme(
          data: Theme.of(context).copyWith(
            colorScheme: ColorScheme.dark(
              primary: GlassTokens.meshAqua,
              onPrimary: const Color(0xFF08333C),
              surface: GlassTokens.glassTealMid,
              onSurface: GlassTokens.textPrimary,
            ),
          ),
          child: child!,
        );
      },
    );
    if (picked != null) {
      setState(() {
        _selectedDate = DateTime(picked.year, picked.month, picked.day);
      });
    }
  }

  Future<void> _pickTime({required bool isStart}) async {
    final picked = await showTimePicker(
      context: context,
      initialTime: isStart ? _startTime : _endTime,
      builder: (context, child) {
        return Theme(
          data: Theme.of(context).copyWith(
            colorScheme: ColorScheme.dark(
              primary: GlassTokens.meshAqua,
              onPrimary: const Color(0xFF08333C),
              surface: GlassTokens.glassTealMid,
              onSurface: GlassTokens.textPrimary,
            ),
          ),
          child: child!,
        );
      },
    );
    if (picked != null) {
      setState(() {
        if (isStart) {
          _startTime = picked;
        } else {
          _endTime = picked;
        }
      });
    }
  }

  Future<void> _save(StudySubject subject) async {
    final nowUtc = DateTime.now().toUtc();
    final startUtc = _startDateTimeLocal.toUtc();
    final endUtc = _endDateTimeLocal.toUtc();
    final duration = endUtc.difference(startUtc).inSeconds;

    if (widget.existing != null) {
      final updated = widget.existing!.copyWith(
        subjectId: subject.id,
        groupId: subject.groupId,
        startTimeUtc: startUtc,
        endTimeUtc: endUtc,
        durationSeconds: duration,
        tags: _selectedTags.toList(),
        note: _noteController.text.trim(),
        updatedAtUtc: nowUtc,
      );
      await ref.read(sessionsProvider.notifier).updateSession(updated);
    } else {
      final created = StudySession(
        id: _uuid.v4(),
        subjectId: subject.id,
        groupId: subject.groupId,
        startTimeUtc: startUtc,
        endTimeUtc: endUtc,
        durationSeconds: duration,
        mode: TimerMode.stopwatch,
        tags: _selectedTags.toList(),
        note: _noteController.text.trim(),
        isManual: true,
        createdAtUtc: nowUtc,
        updatedAtUtc: nowUtc,
      );
      await ref.read(sessionsProvider.notifier).addSession(created);
    }

    if (mounted) {
      Navigator.of(context).pop(true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final allGroups = ref.watch(groupsProvider);
    final allSubjects = ref.watch(subjectsProvider);
    final prefs = ref.watch(preferencesProvider);
    final sessions = ref.watch(sessionsProvider);

    final groupsById = {for (final g in allGroups) g.id: g};
    final selectableSubjects = allSubjects
        .where((s) => !s.isArchived || s.id == widget.existing?.subjectId)
        .toList();

    final selectedSubject = selectableSubjects
            .where((s) => s.id == _selectedSubjectId)
            .firstOrNull ??
        selectableSubjects.firstOrNull;
    if (_selectedSubjectId != selectedSubject?.id) {
      _selectedSubjectId = selectedSubject?.id;
    }

    final rangeError = _validateRangeAndDuration();
    final conflict = rangeError == null
        ? ref.read(sessionsProvider.notifier).checkOverlap(
              startUtc: _startDateTimeLocal.toUtc(),
              endUtc: _endDateTimeLocal.toUtc(),
              ignoreSessionId: widget.existing?.id,
            )
        : null;

    final conflictSubjectName = conflict == null
        ? null
        : allSubjects
                .where((s) => s.id == conflict.subjectId)
                .firstOrNull
                ?.name ??
            'another session';

    final canSave =
        selectedSubject != null && rangeError == null && conflict == null;

    final dateLabel = DateFormat('MM/dd/yyyy').format(_selectedDate);
    final timeFormat = DateFormat('hh:mm a');
    final startLabel = timeFormat.format(_startDateTimeLocal);
    final endLabel = timeFormat.format(_endDateTimeLocal);

    final durationBadgeText = _durationSeconds > 0
        ? DurationFormatter.formatHuman(_durationSeconds)
        : 'Invalid';

    final allTags = <String>{
      ...prefs.customTags,
      ..._selectedTags,
    }.toList();

    return Material(
      type: MaterialType.transparency,
      child: GlassContainer(
        preset: GlassSurfacePreset.modal,
        isDarkGlass: widget.isDarkGlass,
        width: 492,
        borderRadius: GlassTokens.radiusSidebar,
        padding: const EdgeInsets.all(26),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Modal Header
              Row(
                children: [
                  Expanded(
                    child: Text(
                      widget.existing == null
                          ? 'Log Manual Session'
                          : 'Edit Study Session',
                      style: AppTypography.headlineMd,
                    ),
                  ),
                  GlassIconButton(
                    icon: Symbols.close,
                    size: 36,
                    iconSize: 18,
                    isDarkGlass: widget.isDarkGlass,
                    onPressed: () => Navigator.of(context).pop(false),
                  ),
                ],
              ),
              const SizedBox(height: 20),

              // Subject Selector
              Text('Subject', style: AppTypography.labelMd),
              const SizedBox(height: 8),
              GlassContainer(
                preset: GlassSurfacePreset.input,
                isDarkGlass: widget.isDarkGlass,
                enableBlur: false,
                borderRadius: GlassTokens.radiusPill,
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: selectableSubjects.isEmpty
                    ? Padding(
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        child: Text(
                          'No active subjects — create one in Subjects first.',
                          style: AppTypography.bodySm.copyWith(
                            color: GlassTokens.danger,
                          ),
                        ),
                      )
                    : DropdownButtonHideUnderline(
                        child: DropdownButton<String>(
                          value: selectedSubject?.id,
                          isExpanded: true,
                          dropdownColor:
                              GlassTokens.glassTealMid.withValues(alpha: 0.96),
                          icon: Icon(
                            Symbols.expand_more,
                            color: GlassTokens.textSecondary,
                          ),
                          items: selectableSubjects.map((sub) {
                            final grp = groupsById[sub.groupId];
                            final color = sub.resolvedColor(grp);
                            return DropdownMenuItem(
                              value: sub.id,
                              child: Row(
                                children: [
                                  GroupDot(color: color, size: 9),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: Text(
                                      grp != null
                                          ? '${sub.name} · ${grp.name}'
                                          : sub.name,
                                      style: AppTypography.bodyMd,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ),
                                ],
                              ),
                            );
                          }).toList(),
                          onChanged: (val) {
                            if (val != null) {
                              setState(() => _selectedSubjectId = val);
                            }
                          },
                        ),
                      ),
              ),
              const SizedBox(height: 16),

              // Date Picker Input
              Text('Date', style: AppTypography.labelMd),
              const SizedBox(height: 8),
              _PickerGlassField(
                label: dateLabel,
                icon: Symbols.calendar_today,
                isDarkGlass: widget.isDarkGlass,
                onTap: _pickDate,
              ),
              const SizedBox(height: 16),

              // Time Range + Live Auto-Calculated Duration Pill
              Row(
                children: [
                  Text('Time Range', style: AppTypography.labelMd),
                  const Spacer(),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 11,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      borderRadius:
                          BorderRadius.circular(GlassTokens.radiusPill),
                      color: rangeError != null
                          ? GlassTokens.danger.withValues(alpha: 0.24)
                          : GlassTokens.glassTealMid.withValues(alpha: 0.55),
                      border: Border.all(
                        color: rangeError != null
                            ? GlassTokens.danger.withValues(alpha: 0.72)
                            : Colors.white.withValues(alpha: 0.44),
                      ),
                    ),
                    child: Text(
                      _endsNextDay && rangeError == null
                          ? '$durationBadgeText · Split at 12 AM'
                          : durationBadgeText,
                      style: AppTypography.labelMd.tabular.copyWith(
                        color: rangeError != null
                            ? GlassTokens.danger
                            : GlassTokens.textPrimary,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: _PickerGlassField(
                      label: startLabel,
                      icon: Symbols.schedule,
                      isDarkGlass: widget.isDarkGlass,
                      onTap: () => _pickTime(isStart: true),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: _PickerGlassField(
                      label: endLabel,
                      icon: Symbols.schedule,
                      isDarkGlass: widget.isDarkGlass,
                      onTap: () => _pickTime(isStart: false),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              // Optional midnight-crossing toggle
              Align(
                alignment: Alignment.centerLeft,
                child: MouseRegion(
                  cursor: SystemMouseCursors.click,
                  child: GestureDetector(
                    onTap: () => setState(() => _endsNextDay = !_endsNextDay),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          _endsNextDay
                              ? Symbols.check_box
                              : Symbols.check_box_outline_blank,
                          size: 16,
                          color: _endsNextDay
                              ? GlassTokens.meshAqua
                              : GlassTokens.textSecondary,
                        ),
                        const SizedBox(width: 6),
                        Flexible(
                          child: Text(
                            'Ends next day (auto-splits at 12:00 AM)',
                            overflow: TextOverflow.ellipsis,
                            style: AppTypography.labelMd.copyWith(
                              color: _endsNextDay
                                  ? GlassTokens.textPrimary
                                  : GlassTokens.textSecondary,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 16),

              // Tags Multi-Select Chips
              Text('Tags', style: AppTypography.labelMd),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final tag in allTags)
                    TagChip(
                      label: tag,
                      selected: _selectedTags.contains(tag),
                      onTap: () {
                        setState(() {
                          if (_selectedTags.contains(tag)) {
                            _selectedTags.remove(tag);
                          } else {
                            _selectedTags.add(tag);
                          }
                        });
                      },
                    ),
                ],
              ),
              const SizedBox(height: 16),

              // Note Input
              Text('Note', style: AppTypography.labelMd),
              const SizedBox(height: 8),
              GlassContainer(
                preset: GlassSurfacePreset.input,
                isDarkGlass: widget.isDarkGlass,
                enableBlur: false,
                borderRadius: GlassTokens.radiusPill,
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 2),
                child: TextField(
                  controller: _noteController,
                  style: AppTypography.bodyMd,
                  decoration: InputDecoration(
                    border: InputBorder.none,
                    hintText: 'What did you study or accomplish?',
                    hintStyle: AppTypography.bodyMd.copyWith(
                      color: GlassTokens.textMuted,
                    ),
                  ),
                ),
              ),

              // Inline Validation or OverlapValidator Conflict Warning
              if (rangeError != null || conflict != null) ...[
                const SizedBox(height: 14),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 10,
                  ),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(GlassTokens.radiusDefault),
                    color: GlassTokens.danger.withValues(alpha: 0.20),
                    border: Border.all(
                      color: GlassTokens.danger.withValues(alpha: 0.65),
                    ),
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Padding(
                        padding: EdgeInsets.only(top: 1),
                        child: Icon(
                          Symbols.warning,
                          size: 17,
                          color: GlassTokens.danger,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          rangeError ??
                              'Overlaps with $conflictSubjectName (${timeFormat.format(conflict!.startLocal)} – ${timeFormat.format(conflict.endLocal)}). Adjust the time range before saving.',
                          style: AppTypography.bodySm.copyWith(
                            color: GlassTokens.textPrimary,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],

              // Subtle helper count (references sessions so Riverpod re-evaluates conflict live)
              if (sessions.isEmpty) const SizedBox.shrink(),

              const SizedBox(height: 22),

              // Modal Actions
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  GlassPillButton(
                    label: 'Cancel',
                    variant: GlassButtonVariant.secondary,
                    isDarkGlass: widget.isDarkGlass,
                    onPressed: () => Navigator.of(context).pop(false),
                  ),
                  const SizedBox(width: 12),
                  GlassPillButton(
                    label: widget.existing == null
                        ? 'Save Session'
                        : 'Save Changes',
                    variant: GlassButtonVariant.primary,
                    isDarkGlass: widget.isDarkGlass,
                    onPressed: canSave ? () => _save(selectedSubject) : null,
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

class _PickerGlassField extends StatefulWidget {
  const _PickerGlassField({
    required this.label,
    required this.icon,
    required this.isDarkGlass,
    required this.onTap,
  });

  final String label;
  final IconData icon;
  final bool isDarkGlass;
  final VoidCallback onTap;

  @override
  State<_PickerGlassField> createState() => _PickerGlassFieldState();
}

class _PickerGlassFieldState extends State<_PickerGlassField> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: GestureDetector(
        onTap: widget.onTap,
        child: GlassContainer(
          preset: GlassSurfacePreset.input,
          isDarkGlass: widget.isDarkGlass,
          enableBlur: false,
          borderRadius: GlassTokens.radiusPill,
          borderGlowColor: _hovered ? Colors.white : null,
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  widget.label,
                  style: AppTypography.bodyMd.tabular,
                ),
              ),
              Icon(
                widget.icon,
                size: 17,
                color: GlassTokens.textSecondary,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
