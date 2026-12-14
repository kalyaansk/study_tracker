import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../app/theme/app_theme.dart';
import '../../app/theme/glass_container.dart';
import '../../app/theme/glass_dialog.dart';
import '../../app/theme/glass_pill_button.dart';
import '../../app/theme/glass_tokens.dart';
import '../../app/theme/group_dot.dart';
import '../../core/models/study_group.dart';
import '../../core/models/study_session.dart';
import '../../core/models/study_subject.dart';
import '../../core/providers/app_providers.dart';
import '../../core/services/duration_formatter.dart';
import 'session_form_dialog.dart';

enum _HistoryDateFilter { all, today, thisWeek, thisMonth, specificDate }

/// Screen 4: Session History & Log Manual Session Modal synced directly to
/// `design-references/approved/04_session_history.png`.
class HistoryScreen extends ConsumerStatefulWidget {
  const HistoryScreen({super.key});

  @override
  ConsumerState<HistoryScreen> createState() => _HistoryScreenState();
}

class _HistoryScreenState extends ConsumerState<HistoryScreen> {
  final TextEditingController _searchController = TextEditingController();
  String _searchQuery = '';
  String? _selectedGroupId;
  String? _selectedSubjectId;
  String? _selectedTag;
  _HistoryDateFilter _dateFilter = _HistoryDateFilter.all;
  DateTime? _specificDate;

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  bool _isDarkGlass(BuildContext context, AppGlassThemeMode mode) {
    final platformDark =
        MediaQuery.platformBrightnessOf(context) == Brightness.dark;
    return switch (mode) {
      AppGlassThemeMode.luminousGlass => false,
      AppGlassThemeMode.deepDarkGlass => true,
      AppGlassThemeMode.system => platformDark,
    };
  }

  bool get _hasActiveFilters =>
      _searchQuery.trim().isNotEmpty ||
      _selectedGroupId != null ||
      _selectedSubjectId != null ||
      _selectedTag != null ||
      _dateFilter != _HistoryDateFilter.all;

  void _clearFilters() {
    setState(() {
      _searchController.clear();
      _searchQuery = '';
      _selectedGroupId = null;
      _selectedSubjectId = null;
      _selectedTag = null;
      _dateFilter = _HistoryDateFilter.all;
      _specificDate = null;
    });
  }

  Future<void> _pickSpecificDate() async {
    final now = DateTime.now();
    final initial = _specificDate ?? DateTime(now.year, now.month, now.day);
    final picked = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: DateTime(2020),
      lastDate: now.add(const Duration(days: 365)),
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
    if (picked != null && mounted) {
      setState(() {
        _specificDate = DateTime(picked.year, picked.month, picked.day);
        _dateFilter = _HistoryDateFilter.specificDate;
      });
    }
  }

  Future<void> _confirmDelete(StudySession session, bool isDarkGlass) async {
    final confirmed = await showAnimatedGlassDialog<bool>(
      context: context,
      builder: (ctx) => Dialog(
        backgroundColor: Colors.transparent,
        elevation: 0,
        child: GlassContainer(
          preset: GlassSurfacePreset.modal,
          isDarkGlass: isDarkGlass,
          width: 400,
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Delete session?', style: AppTypography.headlineMd),
              const SizedBox(height: 10),
              Text(
                'This study block (${DurationFormatter.formatHuman(session.durationSeconds)}) will be permanently removed and your totals and streak will recalculate.',
                style: AppTypography.bodySm,
              ),
              const SizedBox(height: 22),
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
                    label: 'Delete',
                    icon: Symbols.delete,
                    variant: GlassButtonVariant.primary,
                    isDarkGlass: isDarkGlass,
                    isDestructive: true,
                    onPressed: () => Navigator.of(ctx).pop(true),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
    if (confirmed == true) {
      await ref.read(sessionsProvider.notifier).deleteSession(session.id);
    }
  }

  @override
  Widget build(BuildContext context) {
    final sessions = ref.watch(sessionsProvider);
    final groups = ref.watch(groupsProvider);
    final subjects = ref.watch(subjectsProvider);
    final prefs = ref.watch(preferencesProvider);
    final isDarkGlass = _isDarkGlass(context, prefs.themeMode);

    final groupsById = {for (final g in groups) g.id: g};
    final subjectsById = {for (final s in subjects) s.id: s};

    final allTags = <String>{
      ...prefs.customTags,
      for (final s in sessions) ...s.tags,
    }.toList()
      ..sort();

    // Apply all filters
    final now = DateTime.now();
    final todayStart = DateTime(now.year, now.month, now.day);
    final weekStart =
        todayStart.subtract(Duration(days: todayStart.weekday - DateTime.monday));
    final monthStart = DateTime(now.year, now.month, 1);
    final lowerQuery = _searchQuery.trim().toLowerCase();

    final filtered = sessions.where((s) {
      if (_selectedGroupId != null && s.groupId != _selectedGroupId) {
        return false;
      }
      if (_selectedSubjectId != null && s.subjectId != _selectedSubjectId) {
        return false;
      }
      if (_selectedTag != null && !s.tags.contains(_selectedTag)) {
        return false;
      }
      final localStart = s.startLocal;
      switch (_dateFilter) {
        case _HistoryDateFilter.all:
          break;
        case _HistoryDateFilter.today:
          if (localStart.isBefore(todayStart)) return false;
        case _HistoryDateFilter.thisWeek:
          if (localStart.isBefore(weekStart)) return false;
        case _HistoryDateFilter.thisMonth:
          if (localStart.isBefore(monthStart)) return false;
        case _HistoryDateFilter.specificDate:
          if (_specificDate != null) {
            if (localStart.year != _specificDate!.year ||
                localStart.month != _specificDate!.month ||
                localStart.day != _specificDate!.day) {
              return false;
            }
          }
      }
      if (lowerQuery.isNotEmpty) {
        final subName = subjectsById[s.subjectId]?.name.toLowerCase() ?? '';
        final grpName = groupsById[s.groupId]?.name.toLowerCase() ?? '';
        final noteMatch = s.note.toLowerCase().contains(lowerQuery);
        final tagMatch =
            s.tags.any((t) => t.toLowerCase().contains(lowerQuery));
        if (!noteMatch &&
            !subName.contains(lowerQuery) &&
            !grpName.contains(lowerQuery) &&
            !tagMatch) {
          return false;
        }
      }
      return true;
    }).toList();

    // Group filtered sessions by local calendar day (descending)
    final groupedDays = <DateTime, List<StudySession>>{};
    for (final s in filtered) {
      final local = s.startLocal;
      final day = DateTime(local.year, local.month, local.day);
      groupedDays.putIfAbsent(day, () => []).add(s);
    }
    final sortedDays = groupedDays.keys.toList()
      ..sort((a, b) => b.compareTo(a));

    final visibleSubjectsForFilter = _selectedGroupId == null
        ? subjects
        : subjects.where((s) => s.groupId == _selectedGroupId).toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Top Bar: Search Input + Filter Dropdown Pills + "+ Add Session"
        Padding(
          padding: const EdgeInsets.only(top: 2, bottom: 20),
          child: Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 12,
            runSpacing: 12,
            children: [
              Wrap(
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: 10,
                runSpacing: 10,
                children: [
                  // Frosted Glass Search Capsule
                  GlassContainer(
                    preset: GlassSurfacePreset.pill,
                    isDarkGlass: isDarkGlass,
                    width: 280,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 2,
                    ),
                    child: TextField(
                      controller: _searchController,
                      onChanged: (v) => setState(() => _searchQuery = v),
                      style: AppTypography.bodySm.copyWith(
                        color: GlassTokens.textPrimary,
                      ),
                      decoration: InputDecoration(
                        border: InputBorder.none,
                        isDense: true,
                        contentPadding: const EdgeInsets.symmetric(vertical: 9),
                        icon: Icon(
                          Symbols.search,
                          size: 18,
                          color: GlassTokens.textPrimary,
                        ),
                        hintText: 'Search session notes...',
                        hintStyle: AppTypography.bodySm.copyWith(
                          color: GlassTokens.textSecondary,
                        ),
                        suffixIcon: _searchQuery.isNotEmpty
                            ? IconButton(
                                iconSize: 16,
                                padding: EdgeInsets.zero,
                                constraints: const BoxConstraints(),
                                icon: const Icon(Symbols.close),
                                onPressed: () {
                                  _searchController.clear();
                                  setState(() => _searchQuery = '');
                                },
                              )
                            : null,
                      ),
                    ),
                  ),

                  // Group Filter Dropdown Pill
                  _FilterDropdownPill<String?>(
                    label: _selectedGroupId == null
                        ? 'Group'
                        : (groupsById[_selectedGroupId]?.name ?? 'Group'),
                    isActive: _selectedGroupId != null,
                    isDarkGlass: isDarkGlass,
                    items: [
                      const PopupMenuItem<String?>(
                        value: null,
                        child: Text('All Groups'),
                      ),
                      for (final g in groups)
                        PopupMenuItem<String?>(
                          value: g.id,
                          child: Row(
                            children: [
                              GroupDot(color: g.color, size: 9),
                              const SizedBox(width: 8),
                              Text(g.name),
                            ],
                          ),
                        ),
                    ],
                    onSelected: (val) {
                      setState(() {
                        _selectedGroupId = val;
                        if (_selectedSubjectId != null &&
                            val != null &&
                            subjectsById[_selectedSubjectId]?.groupId != val) {
                          _selectedSubjectId = null;
                        }
                      });
                    },
                  ),

                  // Subject Filter Dropdown Pill
                  _FilterDropdownPill<String?>(
                    label: _selectedSubjectId == null
                        ? 'Subject'
                        : (subjectsById[_selectedSubjectId]?.name ?? 'Subject'),
                    isActive: _selectedSubjectId != null,
                    isDarkGlass: isDarkGlass,
                    items: [
                      const PopupMenuItem<String?>(
                        value: null,
                        child: Text('All Subjects'),
                      ),
                      for (final s in visibleSubjectsForFilter)
                        PopupMenuItem<String?>(
                          value: s.id,
                          child: Row(
                            children: [
                              GroupDot(
                                color: s.resolvedColor(groupsById[s.groupId]),
                                size: 9,
                              ),
                              const SizedBox(width: 8),
                              Text(s.name),
                            ],
                          ),
                        ),
                    ],
                    onSelected: (val) =>
                        setState(() => _selectedSubjectId = val),
                  ),

                  // Tag Filter Dropdown Pill
                  _FilterDropdownPill<String?>(
                    label: _selectedTag ?? 'Tag',
                    isActive: _selectedTag != null,
                    isDarkGlass: isDarkGlass,
                    items: [
                      const PopupMenuItem<String?>(
                        value: null,
                        child: Text('All Tags'),
                      ),
                      for (final tag in allTags)
                        PopupMenuItem<String?>(
                          value: tag,
                          child: Text(tag),
                        ),
                    ],
                    onSelected: (val) => setState(() => _selectedTag = val),
                  ),

                  // Date Range Filter Dropdown Pill
                  _FilterDropdownPill<_HistoryDateFilter>(
                    label: switch (_dateFilter) {
                      _HistoryDateFilter.all => 'Date',
                      _HistoryDateFilter.today => 'Today',
                      _HistoryDateFilter.thisWeek => 'This Week',
                      _HistoryDateFilter.thisMonth => 'This Month',
                      _HistoryDateFilter.specificDate => _specificDate != null
                          ? DateFormat('MMM d, yyyy').format(_specificDate!)
                          : 'Date',
                    },
                    isActive: _dateFilter != _HistoryDateFilter.all,
                    isDarkGlass: isDarkGlass,
                    items: const [
                      PopupMenuItem(
                        value: _HistoryDateFilter.all,
                        child: Text('All Time'),
                      ),
                      PopupMenuItem(
                        value: _HistoryDateFilter.today,
                        child: Text('Today'),
                      ),
                      PopupMenuItem(
                        value: _HistoryDateFilter.thisWeek,
                        child: Text('This Week'),
                      ),
                      PopupMenuItem(
                        value: _HistoryDateFilter.thisMonth,
                        child: Text('This Month'),
                      ),
                      PopupMenuDivider(),
                      PopupMenuItem(
                        value: _HistoryDateFilter.specificDate,
                        child: Row(
                          children: [
                            Icon(Symbols.calendar_today, size: 16),
                            SizedBox(width: 8),
                            Text('Select Date...'),
                          ],
                        ),
                      ),
                    ],
                    onSelected: (val) {
                      if (val == _HistoryDateFilter.specificDate) {
                        _pickSpecificDate();
                      } else {
                        setState(() {
                          _dateFilter = val;
                          _specificDate = null;
                        });
                      }
                    },
                  ),

                  if (_hasActiveFilters)
                    TagChip(
                      label: 'Clear Filters',
                      selected: true,
                      onTap: _clearFilters,
                    ),
                ],
              ),

              // + Add Session Primary Droplet Button
              GlassPillButton(
                label: 'Add Session',
                icon: Symbols.add,
                variant: GlassButtonVariant.primary,
                isDarkGlass: isDarkGlass,
                onPressed: () => showSessionFormDialog(
                  context,
                  isDarkGlass: isDarkGlass,
                ),
              ),
            ],
          ),
        ),

        // Date-Grouped Session Feed
        Expanded(
          child: sortedDays.isEmpty
              ? Center(
                  child: GlassContainer(
                    preset: GlassSurfacePreset.card,
                    isDarkGlass: isDarkGlass,
                    width: 440,
                    padding: const EdgeInsets.all(32),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Symbols.history,
                          size: 40,
                          color: GlassTokens.textSecondary,
                        ),
                        const SizedBox(height: 12),
                        Text(
                          _hasActiveFilters
                              ? 'No sessions match your search or filters'
                              : 'No study sessions logged yet',
                          textAlign: TextAlign.center,
                          style: AppTypography.titleLg,
                        ),
                        const SizedBox(height: 8),
                        Text(
                          _hasActiveFilters
                              ? 'Try adjusting your search query or clearing active filters.'
                              : 'Start a focus timer or log an offline study block manually.',
                          textAlign: TextAlign.center,
                          style: AppTypography.bodySm,
                        ),
                        const SizedBox(height: 20),
                        GlassPillButton(
                          label: _hasActiveFilters
                              ? 'Clear Filters'
                              : 'Add Session',
                          icon: _hasActiveFilters
                              ? Symbols.filter_alt_off
                              : Symbols.add,
                          variant: GlassButtonVariant.primary,
                          isDarkGlass: isDarkGlass,
                          onPressed: _hasActiveFilters
                              ? _clearFilters
                              : () => showSessionFormDialog(
                                    context,
                                    isDarkGlass: isDarkGlass,
                                  ),
                        ),
                      ],
                    ),
                  ),
                )
              : ListView.separated(
                  padding: const EdgeInsets.only(bottom: 20),
                  itemCount: sortedDays.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 18),
                  itemBuilder: (context, index) {
                    final day = sortedDays[index];
                    final daySessions = groupedDays[day]!;
                    return _DateGroupSessionCard(
                      day: day,
                      todayStart: todayStart,
                      sessions: daySessions,
                      groupsById: groupsById,
                      subjectsById: subjectsById,
                      isDarkGlass: isDarkGlass,
                      onEdit: (s) => showSessionFormDialog(
                        context,
                        isDarkGlass: isDarkGlass,
                        existing: s,
                      ),
                      onDelete: (s) => _confirmDelete(s, isDarkGlass),
                    );
                  },
                ),
        ),
      ],
    );
  }
}

class _DateGroupSessionCard extends StatelessWidget {
  const _DateGroupSessionCard({
    required this.day,
    required this.todayStart,
    required this.sessions,
    required this.groupsById,
    required this.subjectsById,
    required this.isDarkGlass,
    required this.onEdit,
    required this.onDelete,
  });

  final DateTime day;
  final DateTime todayStart;
  final List<StudySession> sessions;
  final Map<String, StudyGroup> groupsById;
  final Map<String, StudySubject> subjectsById;
  final bool isDarkGlass;
  final ValueChanged<StudySession> onEdit;
  final ValueChanged<StudySession> onDelete;

  String _formatDayTitle(int totalSeconds) {
    final diffDays = todayStart.difference(day).inDays;
    final datePart = DateFormat('MMM d').format(day);
    final prefix = switch (diffDays) {
      0 => 'Today — $datePart',
      1 => 'Yesterday — $datePart',
      _ => DateFormat('EEEE, MMM d').format(day),
    };
    return '$prefix · ${DurationFormatter.formatHuman(totalSeconds)}';
  }

  @override
  Widget build(BuildContext context) {
    final totalSeconds =
        sessions.fold<int>(0, (sum, s) => sum + s.durationSeconds);

    return GlassContainer(
      preset: GlassSurfacePreset.card,
      isDarkGlass: isDarkGlass,
      borderRadius: GlassTokens.radiusLg,
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Date Group Header
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    _formatDayTitle(totalSeconds),
                    style: AppTypography.titleLg.tabular,
                  ),
                ),
                Text(
                  sessions.length == 1
                      ? '1 session'
                      : '${sessions.length} sessions',
                  style: AppTypography.labelMd.tabular.copyWith(
                    color: GlassTokens.textSecondary,
                  ),
                ),
              ],
            ),
          ),
          Divider(
            height: 1,
            thickness: 1,
            color: Colors.white.withValues(alpha: 0.20),
          ),

          // Chronological Session Rows
          for (var i = 0; i < sessions.length; i++) ...[
            _SessionHistoryRow(
              session: sessions[i],
              subject: subjectsById[sessions[i].subjectId],
              group: groupsById[sessions[i].groupId],
              onEdit: () => onEdit(sessions[i]),
              onDelete: () => onDelete(sessions[i]),
            ),
            if (i < sessions.length - 1)
              Divider(
                height: 1,
                thickness: 1,
                color: Colors.white.withValues(alpha: 0.14),
              ),
          ],
        ],
      ),
    );
  }
}

class _SessionHistoryRow extends StatefulWidget {
  const _SessionHistoryRow({
    required this.session,
    required this.subject,
    required this.group,
    required this.onEdit,
    required this.onDelete,
  });

  final StudySession session;
  final StudySubject? subject;
  final StudyGroup? group;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  @override
  State<_SessionHistoryRow> createState() => _SessionHistoryRowState();
}

class _SessionHistoryRowState extends State<_SessionHistoryRow> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final color =
        widget.subject?.resolvedColor(widget.group) ?? GlassTokens.groupCollege;
    final subjectName = widget.subject?.name ?? 'Unknown Subject';
    final groupName = widget.group?.name ?? 'Group';
    final timeFormat = DateFormat('hh:mm a');
    final rangeText =
        '${timeFormat.format(widget.session.startLocal)} – ${timeFormat.format(widget.session.endLocal)}';
    final durationText =
        DurationFormatter.formatHuman(widget.session.durationSeconds);

    return LayoutBuilder(
      builder: (context, constraints) {
        final isCompactRow = constraints.maxWidth < 760;
        final visibleTags =
            widget.session.tags.take(isCompactRow ? 1 : 2).toList();

        return MouseRegion(
          onEnter: (_) => setState(() => _hovered = true),
          onExit: (_) => setState(() => _hovered = false),
          child: AnimatedContainer(
            duration: GlassTokens.durationStateChange,
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 12),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(GlassTokens.radiusRow),
              color: _hovered
                  ? Colors.white.withValues(alpha: 0.06)
                  : Colors.transparent,
            ),
            child: Row(
              children: [
                GroupDot(color: color, size: 10),
                const SizedBox(width: 12),
                ConstrainedBox(
                  constraints:
                      BoxConstraints(maxWidth: isCompactRow ? 130 : 180),
                  child: Text(
                    subjectName,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTypography.titleMd,
                  ),
                ),
                const SizedBox(width: 8),
                _InlineGlassBadge(label: groupName),
                for (final tag in visibleTags) ...[
                  const SizedBox(width: 6),
                  _InlineGlassBadge(label: tag),
                ],
                if (!isCompactRow && widget.session.splitParentId != null) ...[
                  const SizedBox(width: 6),
                  const _InlineGlassBadge(label: 'Split · 12 AM'),
                ],
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    widget.session.note.isNotEmpty
                        ? widget.session.note
                        : (widget.session.isManual
                            ? 'Manual study block'
                            : 'Focused session'),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTypography.bodySm.copyWith(
                      color: widget.session.note.isNotEmpty
                          ? GlassTokens.textSecondary
                          : GlassTokens.textMuted,
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                if (!isCompactRow) ...[
                  Text(
                    rangeText,
                    style: AppTypography.labelMd.tabular.copyWith(
                      color: GlassTokens.textSecondary,
                    ),
                  ),
                  const SizedBox(width: 14),
                ],
                SizedBox(
                  width: 56,
                  child: Text(
                    durationText,
                    textAlign: TextAlign.right,
                    style: AppTypography.titleMd.tabular,
                  ),
                ),
                const SizedBox(width: 8),
                AnimatedOpacity(
                  opacity: _hovered ? 1.0 : 0.65,
                  duration: GlassTokens.durationStateChange,
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      _RowIconAction(
                        icon: Symbols.edit,
                        tooltip: 'Edit session',
                        onTap: widget.onEdit,
                      ),
                      const SizedBox(width: 4),
                      _RowIconAction(
                        icon: Symbols.delete,
                        tooltip: 'Delete session',
                        hoverColor: GlassTokens.danger,
                        onTap: widget.onDelete,
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _InlineGlassBadge extends StatelessWidget {
  const _InlineGlassBadge({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 2.5),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(GlassTokens.radiusPill),
        color: GlassTokens.glassTealMid.withValues(alpha: 0.48),
        border: Border.all(
          color: Colors.white.withValues(alpha: 0.30),
        ),
      ),
      child: Text(
        label,
        style: AppTypography.labelMd.copyWith(
          color: GlassTokens.textPrimary,
          fontSize: 11.5,
        ),
      ),
    );
  }
}

class _RowIconAction extends StatefulWidget {
  const _RowIconAction({
    required this.icon,
    required this.tooltip,
    required this.onTap,
    this.hoverColor,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback onTap;
  final Color? hoverColor;

  @override
  State<_RowIconAction> createState() => _RowIconActionState();
}

class _RowIconActionState extends State<_RowIconAction> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: widget.tooltip,
      child: MouseRegion(
        cursor: SystemMouseCursors.click,
        onEnter: (_) => setState(() => _hovered = true),
        onExit: (_) => setState(() => _hovered = false),
        child: GestureDetector(
          onTap: widget.onTap,
          child: Container(
            width: 30,
            height: 30,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: _hovered
                  ? Colors.white.withValues(alpha: 0.16)
                  : Colors.transparent,
            ),
            child: Icon(
              widget.icon,
              size: 16,
              color: _hovered
                  ? (widget.hoverColor ?? GlassTokens.textPrimary)
                  : GlassTokens.textSecondary,
            ),
          ),
        ),
      ),
    );
  }
}

class _FilterDropdownPill<T> extends StatelessWidget {
  const _FilterDropdownPill({
    required this.label,
    required this.isActive,
    required this.isDarkGlass,
    required this.items,
    required this.onSelected,
  });

  final String label;
  final bool isActive;
  final bool isDarkGlass;
  final List<PopupMenuEntry<T>> items;
  final ValueChanged<T> onSelected;

  @override
  Widget build(BuildContext context) {
    return PopupMenuButton<T>(
      color: GlassTokens.glassTealMid.withValues(alpha: 0.96),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: Colors.white.withValues(alpha: 0.34)),
      ),
      onSelected: onSelected,
      itemBuilder: (_) => items,
      child: GlassContainer(
        preset: isActive
            ? GlassSurfacePreset.activeLens
            : GlassSurfacePreset.buttonSecondary,
        isDarkGlass: isDarkGlass,
        borderRadius: GlassTokens.radiusPill,
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              label,
              style: AppTypography.labelMd.copyWith(
                color: GlassTokens.textPrimary,
              ),
            ),
            const SizedBox(width: 5),
            const Icon(
              Symbols.expand_more,
              size: 16,
              color: GlassTokens.textPrimary,
            ),
          ],
        ),
      ),
    );
  }
}
