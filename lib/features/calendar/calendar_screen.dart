import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../app/theme/app_theme.dart';
import '../../app/theme/glass_container.dart';
import '../../app/theme/glass_dialog.dart';
import '../../app/theme/glass_pill_button.dart';
import '../../app/theme/glass_segmented_control.dart';
import '../../app/theme/glass_tokens.dart';
import '../../app/theme/group_dot.dart';
import '../../core/models/study_group.dart';
import '../../core/models/study_session.dart';
import '../../core/models/study_subject.dart';
import '../../core/providers/app_providers.dart';
import '../../core/services/analytics_aggregator.dart';
import '../../core/services/duration_formatter.dart';
import '../history/session_form_dialog.dart';

enum _CalendarViewMode { day, week, month }

/// Screen 2: Time-Block Calendar (Day / Week / Month) synced directly to
/// `design-references/approved/02_calendar.png`.
class CalendarScreen extends ConsumerStatefulWidget {
  const CalendarScreen({super.key});

  @override
  ConsumerState<CalendarScreen> createState() => _CalendarScreenState();
}

class _CalendarScreenState extends ConsumerState<CalendarScreen> {
  _CalendarViewMode _viewMode = _CalendarViewMode.week;
  late DateTime _anchorDate;
  final Set<String> _hiddenGroupIds = {};

  /// Selected session for the anchored high-blur Session Detail Popover.
  String? _selectedSessionId;
  Offset? _popoverAnchorGlobal;

  final GlobalKey _stageKey = GlobalKey();
  final ScrollController _timelineScrollController = ScrollController();

  static const double _hourHeight = 56.0;
  static const double _timeGutterWidth = 66.0;

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    _anchorDate = DateTime(now.year, now.month, now.day);
  }

  @override
  void dispose() {
    _timelineScrollController.dispose();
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

  void _dismissPopover() {
    if (_selectedSessionId != null) {
      setState(() {
        _selectedSessionId = null;
        _popoverAnchorGlobal = null;
      });
    }
  }

  void _openPopover(StudySession session, Offset globalPosition) {
    setState(() {
      _selectedSessionId = session.id;
      _popoverAnchorGlobal = globalPosition;
    });
  }

  void _stepDate(int direction) {
    _dismissPopover();
    setState(() {
      switch (_viewMode) {
        case _CalendarViewMode.day:
          _anchorDate = _anchorDate.add(Duration(days: direction));
        case _CalendarViewMode.week:
          _anchorDate = _anchorDate.add(Duration(days: 7 * direction));
        case _CalendarViewMode.month:
          _anchorDate = DateTime(_anchorDate.year, _anchorDate.month + direction, 1);
      }
    });
  }

  void _jumpToToday() {
    _dismissPopover();
    final now = DateTime.now();
    setState(() {
      _anchorDate = DateTime(now.year, now.month, now.day);
    });
  }

  String _rangeLabel() {
    switch (_viewMode) {
      case _CalendarViewMode.day:
        return DateFormat('EEE, MMM d, yyyy').format(_anchorDate);
      case _CalendarViewMode.week:
        final mon = AnalyticsAggregator.startOfLocalWeek(_anchorDate);
        final sun = mon.add(const Duration(days: 6));
        if (mon.month == sun.month) {
          return '${DateFormat('MMM d').format(mon)} – ${DateFormat('d, yyyy').format(sun)}';
        }
        return '${DateFormat('MMM d').format(mon)} – ${DateFormat('MMM d, yyyy').format(sun)}';
      case _CalendarViewMode.month:
        return DateFormat('MMMM yyyy').format(_anchorDate);
    }
  }

  String _timezoneGmtLabel() {
    final offset = DateTime.now().timeZoneOffset;
    final sign = offset.isNegative ? '-' : '+';
    final totalMins = offset.inMinutes.abs();
    final hours = totalMins ~/ 60;
    final mins = totalMins % 60;
    return mins == 0 ? 'GMT$sign$hours' : 'GMT$sign$hours:${mins.toString().padLeft(2, '0')}';
  }

  Future<void> _deleteSession(StudySession session, bool isDarkGlass) async {
    _dismissPopover();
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
                'This study block (${DurationFormatter.formatHuman(session.durationSeconds)}) will be permanently removed and totals will recalculate.',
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
    final allGroups = ref.watch(groupsProvider);
    final allSubjects = ref.watch(subjectsProvider);
    final allSessions = ref.watch(sessionsProvider);
    final themeMode = ref.watch(resolvedThemeModeProvider);
    final isDarkGlass = _isDarkGlass(context, themeMode);

    final groupsById = {for (final g in allGroups) g.id: g};
    final subjectsById = {for (final s in allSubjects) s.id: s};

    // Visible range calculation
    final DateTime rangeStart;
    final DateTime rangeEndExclusive;
    final List<DateTime> visibleDays;

    switch (_viewMode) {
      case _CalendarViewMode.day:
        rangeStart = _anchorDate;
        rangeEndExclusive = _anchorDate.add(const Duration(days: 1));
        visibleDays = [_anchorDate];
      case _CalendarViewMode.week:
        final mon = AnalyticsAggregator.startOfLocalWeek(_anchorDate);
        rangeStart = mon;
        rangeEndExclusive = mon.add(const Duration(days: 7));
        visibleDays = List.generate(7, (i) => mon.add(Duration(days: i)));
      case _CalendarViewMode.month:
        final firstOfMonth = DateTime(_anchorDate.year, _anchorDate.month, 1);
        final gridStart = AnalyticsAggregator.startOfLocalWeek(firstOfMonth);
        rangeStart = gridStart;
        rangeEndExclusive = gridStart.add(const Duration(days: 42));
        visibleDays = List.generate(42, (i) => gridStart.add(Duration(days: i)));
    }

    // Filter sessions to visible range & active Group layer toggles
    final rangeSessions = allSessions.where((s) {
      final local = s.startLocal;
      return !local.isBefore(rangeStart) && local.isBefore(rangeEndExclusive);
    }).toList();

    final visibleSessions = rangeSessions
        .where((s) => !_hiddenGroupIds.contains(s.groupId))
        .toList();

    // Active groups + any archived group that has sessions in this range
    final rangeGroupIds = rangeSessions.map((s) => s.groupId).toSet();
    final filterGroups = allGroups
        .where((g) => !g.isArchived || rangeGroupIds.contains(g.id))
        .toList();

    final selectedSession = _selectedSessionId == null
        ? null
        : visibleSessions
            .where((s) => s.id == _selectedSessionId)
            .firstOrNull;

    return Stack(
      key: _stageKey,
      clipBehavior: Clip.none,
      children: [
        Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Header: Title + [Day|Week|Month] + Date Navigation + "+ Log Session"
            Padding(
              padding: const EdgeInsets.only(top: 2, bottom: 14),
              child: Wrap(
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: 14,
                runSpacing: 12,
                children: [
                  Wrap(
                    crossAxisAlignment: WrapCrossAlignment.center,
                    spacing: 16,
                    runSpacing: 10,
                    children: [
                      Text('Calendar', style: AppTypography.headlineLg),
                      GlassSegmentedControl<_CalendarViewMode>(
                        isDarkGlass: isDarkGlass,
                        compact: true,
                        selectedValue: _viewMode,
                        onChanged: (mode) {
                          _dismissPopover();
                          setState(() => _viewMode = mode);
                        },
                        items: const [
                          GlassSegmentItem(
                            value: _CalendarViewMode.day,
                            label: 'Day',
                          ),
                          GlassSegmentItem(
                            value: _CalendarViewMode.week,
                            label: 'Week',
                          ),
                          GlassSegmentItem(
                            value: _CalendarViewMode.month,
                            label: 'Month',
                          ),
                        ],
                      ),
                    ],
                  ),
                  Wrap(
                    crossAxisAlignment: WrapCrossAlignment.center,
                    spacing: 12,
                    runSpacing: 10,
                    children: [
                      // < Date Range > | Today Pill
                      GlassContainer(
                        preset: GlassSurfacePreset.pill,
                        isDarkGlass: isDarkGlass,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 4,
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            _CompactNavIconButton(
                              icon: Symbols.chevron_left,
                              tooltip: 'Previous',
                              onTap: () => _stepDate(-1),
                            ),
                            Padding(
                              padding: const EdgeInsets.symmetric(horizontal: 6),
                              child: Text(
                                _rangeLabel(),
                                style: AppTypography.labelLg.tabular,
                              ),
                            ),
                            _CompactNavIconButton(
                              icon: Symbols.chevron_right,
                              tooltip: 'Next',
                              onTap: () => _stepDate(1),
                            ),
                            Container(
                              height: 16,
                              width: 1,
                              margin: const EdgeInsets.symmetric(horizontal: 6),
                              color: Colors.white.withValues(alpha: 0.30),
                            ),
                            MouseRegion(
                              cursor: SystemMouseCursors.click,
                              child: GestureDetector(
                                onTap: _jumpToToday,
                                child: Padding(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 10,
                                    vertical: 5,
                                  ),
                                  child: Text(
                                    'Today',
                                    style: AppTypography.labelMd.copyWith(
                                      color: GlassTokens.textPrimary,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),

                      // + Log Session Primary Droplet Button
                      GlassPillButton(
                        label: 'Log Session',
                        icon: Symbols.add,
                        variant: GlassButtonVariant.primary,
                        isDarkGlass: isDarkGlass,
                        onPressed: () {
                          _dismissPopover();
                          showSessionFormDialog(
                            context,
                            isDarkGlass: isDarkGlass,
                            initialDateLocal: _anchorDate,
                          );
                        },
                      ),
                    ],
                  ),
                ],
              ),
            ),

            // Filter Strip: Toggleable Frosted Glass Group Layer Pills
            Padding(
              padding: const EdgeInsets.only(bottom: 14),
              child: Wrap(
                spacing: 10,
                runSpacing: 8,
                children: [
                  for (final group in filterGroups)
                    _GroupLayerPill(
                      group: group,
                      isEnabled: !_hiddenGroupIds.contains(group.id),
                      isDarkGlass: isDarkGlass,
                      onTap: () {
                        _dismissPopover();
                        setState(() {
                          if (_hiddenGroupIds.contains(group.id)) {
                            _hiddenGroupIds.remove(group.id);
                          } else {
                            _hiddenGroupIds.add(group.id);
                          }
                        });
                      },
                    ),
                ],
              ),
            ),

            // Main Calendar Glass Panel
            Expanded(
              child: GlassContainer(
                preset: GlassSurfacePreset.card,
                isDarkGlass: isDarkGlass,
                borderRadius: GlassTokens.radiusSidebar,
                child: _viewMode == _CalendarViewMode.month
                    ? _MonthCalendarView(
                        anchorMonth: _anchorDate,
                        days: visibleDays,
                        sessions: visibleSessions,
                        groupsById: groupsById,
                        subjectsById: subjectsById,
                        onTapSession: _openPopover,
                        onTapEmptyDay: (day) {
                          _dismissPopover();
                          showSessionFormDialog(
                            context,
                            isDarkGlass: isDarkGlass,
                            initialDateLocal: day,
                            initialStartTime: const TimeOfDay(hour: 9, minute: 0),
                          );
                        },
                      )
                    : _TimelineCalendarView(
                        days: visibleDays,
                        sessions: visibleSessions,
                        groupsById: groupsById,
                        subjectsById: subjectsById,
                        timezoneLabel: _timezoneGmtLabel(),
                        isDayView: _viewMode == _CalendarViewMode.day,
                        hourHeight: _hourHeight,
                        timeGutterWidth: _timeGutterWidth,
                        scrollController: _timelineScrollController,
                        selectedSessionId: _selectedSessionId,
                        onTapSession: _openPopover,
                        onTapEmptySlot: (day, hour) {
                          _dismissPopover();
                          showSessionFormDialog(
                            context,
                            isDarkGlass: isDarkGlass,
                            initialDateLocal: day,
                            initialStartTime: TimeOfDay(hour: hour, minute: 0),
                          );
                        },
                      ),
              ),
            ),
          ],
        ),

        // Anchored High-Blur Session Detail Popover (matching 02_calendar.png)
        if (selectedSession != null && _popoverAnchorGlobal != null) ...[
          Positioned.fill(
            child: GestureDetector(
              behavior: HitTestBehavior.translucent,
              onTap: _dismissPopover,
              child: const SizedBox.expand(),
            ),
          ),
          _buildAnchoredPopover(
            session: selectedSession,
            subject: subjectsById[selectedSession.subjectId],
            group: groupsById[selectedSession.groupId],
            isDarkGlass: isDarkGlass,
          ),
        ],
      ],
    );
  }

  Widget _buildAnchoredPopover({
    required StudySession session,
    required StudySubject? subject,
    required StudyGroup? group,
    required bool isDarkGlass,
  }) {
    final renderBox =
        _stageKey.currentContext?.findRenderObject() as RenderBox?;
    final stageSize = renderBox?.size ?? const Size(1100, 820);
    final localAnchor = renderBox != null
        ? renderBox.globalToLocal(_popoverAnchorGlobal!)
        : const Offset(420, 260);

    const popoverWidth = 330.0;
    const popoverEstimatedHeight = 225.0;

    final left = (localAnchor.dx - 40)
        .clamp(16.0, math.max(16.0, stageSize.width - popoverWidth - 16.0))
        .toDouble();
    final preferBelow =
        localAnchor.dy + 20 + popoverEstimatedHeight < stageSize.height;
    final top = (preferBelow
            ? (localAnchor.dy + 14)
                .clamp(16.0, math.max(16.0, stageSize.height - popoverEstimatedHeight))
            : (localAnchor.dy - popoverEstimatedHeight - 12)
                .clamp(16.0, stageSize.height))
        .toDouble();

    final accent = subject?.resolvedColor(group) ?? GlassTokens.groupCollege;
    final datePart = DateFormat('EEE, MMM d').format(session.startLocal);
    final timeFormat = DateFormat('h:mm a');
    final rangeStr =
        '$datePart · ${timeFormat.format(session.startLocal)} – ${timeFormat.format(session.endLocal)} (${DurationFormatter.formatHuman(session.durationSeconds)})';

    return Positioned(
      left: left,
      top: top,
      child: TweenAnimationBuilder<double>(
        key: ValueKey('popover_${session.id}'),
        tween: Tween(begin: 0.0, end: 1.0),
        duration: const Duration(milliseconds: 240),
        curve: GlassTokens.curveStandard,
        builder: (context, t, child) {
          return Opacity(
            opacity: t,
            child: Transform.scale(
              scale: 0.96 + (0.04 * t),
              alignment: Alignment.topLeft,
              child: child,
            ),
          );
        },
        child: GlassContainer(
          preset: GlassSurfacePreset.modal,
          isDarkGlass: isDarkGlass,
          width: popoverWidth,
          borderRadius: 22,
          padding: const EdgeInsets.all(20),
          child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                GroupDot(color: accent, size: 11),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    group != null
                        ? '${subject?.name ?? 'Subject'} · ${group.name}'
                        : (subject?.name ?? 'Study Session'),
                    style: AppTypography.titleLg,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                GestureDetector(
                  onTap: _dismissPopover,
                  child: MouseRegion(
                    cursor: SystemMouseCursors.click,
                    child: Icon(
                      Symbols.close,
                      size: 18,
                      color: GlassTokens.textSecondary,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Text(
              rangeStr,
              style: AppTypography.bodySm.tabular.copyWith(
                color: GlassTokens.textSecondary,
              ),
            ),
            if (session.tags.isNotEmpty || session.splitParentId != null) ...[
              const SizedBox(height: 10),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  for (final tag in session.tags) TagChip(label: tag),
                  if (session.splitParentId != null)
                    const TagChip(label: 'Split · 12 AM'),
                ],
              ),
            ],
            if (session.note.isNotEmpty) ...[
              const SizedBox(height: 12),
              Text(
                session.note,
                style: AppTypography.bodyMd,
              ),
            ],
            const SizedBox(height: 16),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                GlassPillButton(
                  label: 'Edit',
                  icon: Symbols.edit,
                  variant: GlassButtonVariant.secondary,
                  isDarkGlass: isDarkGlass,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 18,
                    vertical: 8,
                  ),
                  onPressed: () {
                    _dismissPopover();
                    showSessionFormDialog(
                      context,
                      isDarkGlass: isDarkGlass,
                      existing: session,
                    );
                  },
                ),
                const SizedBox(width: 10),
                GlassPillButton(
                  label: 'Delete',
                  icon: Symbols.delete,
                  variant: GlassButtonVariant.secondary,
                  isDarkGlass: isDarkGlass,
                  isDestructive: true,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 18,
                    vertical: 8,
                  ),
                  onPressed: () => _deleteSession(session, isDarkGlass),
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

class _TimelineCalendarView extends StatelessWidget {
  const _TimelineCalendarView({
    required this.days,
    required this.sessions,
    required this.groupsById,
    required this.subjectsById,
    required this.timezoneLabel,
    required this.isDayView,
    required this.hourHeight,
    required this.timeGutterWidth,
    required this.scrollController,
    required this.selectedSessionId,
    required this.onTapSession,
    required this.onTapEmptySlot,
  });

  final List<DateTime> days;
  final List<StudySession> sessions;
  final Map<String, StudyGroup> groupsById;
  final Map<String, StudySubject> subjectsById;
  final String timezoneLabel;
  final bool isDayView;
  final double hourHeight;
  final double timeGutterWidth;
  final ScrollController scrollController;
  final String? selectedSessionId;
  final void Function(StudySession session, Offset globalPos) onTapSession;
  final void Function(DateTime day, int hour) onTapEmptySlot;

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);

    // Start at 6 AM normally, or 0 AM if any visible session starts before 6 AM (e.g. midnight splits).
    var startHour = 6;
    for (final s in sessions) {
      if (s.startLocal.hour < startHour) {
        startHour = 0;
        break;
      }
    }
    const endHour = 24;
    final totalHours = endHour - startHour;
    final totalGridHeight = totalHours * hourHeight;

    // Group sessions by day index
    final sessionsByDay = <int, List<StudySession>>{};
    for (var i = 0; i < days.length; i++) {
      final d = days[i];
      sessionsByDay[i] = sessions.where((s) {
        final local = s.startLocal;
        return local.year == d.year &&
            local.month == d.month &&
            local.day == d.day;
      }).toList()
        ..sort((a, b) => a.startLocal.compareTo(b.startLocal));
    }

    // Current time line offset
    final nowMinutesFromStart = (now.hour - startHour) * 60 + now.minute;
    final showCurrentTimeLine =
        nowMinutesFromStart >= 0 && nowMinutesFromStart <= totalHours * 60;
    final currentTimeTop = (nowMinutesFromStart / 60.0) * hourHeight;

    return Column(
      children: [
        // Sticky Day Header Row
        Container(
          height: 46,
          decoration: BoxDecoration(
            border: Border(
              bottom: BorderSide(
                color: Colors.white.withValues(alpha: 0.16),
              ),
            ),
          ),
          child: Row(
            children: [
              SizedBox(
                width: timeGutterWidth,
                child: Center(
                  child: Text(
                    timezoneLabel,
                    style: AppTypography.labelMd.tabular.copyWith(
                      fontSize: 11,
                      color: GlassTokens.textSecondary,
                    ),
                  ),
                ),
              ),
              for (final day in days)
                Expanded(
                  child: Container(
                    decoration: BoxDecoration(
                      border: Border(
                        left: BorderSide(
                          color: Colors.white.withValues(alpha: 0.12),
                        ),
                      ),
                    ),
                    alignment: Alignment.center,
                    child: _DayHeaderPill(
                      day: day,
                      isToday: day == today,
                      isDayView: isDayView,
                    ),
                  ),
                ),
            ],
          ),
        ),

        // Scrollable Hourly Timeline Grid
        Expanded(
          child: Stack(
            children: [
              SingleChildScrollView(
                controller: scrollController,
                child: SizedBox(
                  height: totalGridHeight,
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      // Left Time Axis Labels (6 AM .. 11 PM)
                      SizedBox(
                        width: timeGutterWidth,
                        child: Stack(
                          children: [
                            for (var h = startHour; h < endHour; h++)
                              Positioned(
                                top: (h - startHour) * hourHeight + 4,
                                left: 0,
                                right: 10,
                                child: Text(
                                  _formatHourAxis(h),
                                  textAlign: TextAlign.right,
                                  style: AppTypography.labelMd.tabular.copyWith(
                                    fontSize: 11.5,
                                    color: GlassTokens.textSecondary,
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ),

                      // Day Columns Stack + Current Time Line
                      Expanded(
                        child: Stack(
                          clipBehavior: Clip.none,
                          children: [
                            Row(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                for (var colIdx = 0;
                                    colIdx < days.length;
                                    colIdx++)
                                  Expanded(
                                    child: _DayTimelineColumn(
                                      day: days[colIdx],
                                      startHour: startHour,
                                      endHour: endHour,
                                      hourHeight: hourHeight,
                                      sessions: sessionsByDay[colIdx] ?? const [],
                                      groupsById: groupsById,
                                      subjectsById: subjectsById,
                                      isDayView: isDayView,
                                      selectedSessionId: selectedSessionId,
                                      onTapSession: onTapSession,
                                      onTapEmptySlot: (hour) =>
                                          onTapEmptySlot(days[colIdx], hour),
                                    ),
                                  ),
                              ],
                            ),

                            // Luminous Current-Time Horizontal Line (matching 02_calendar.png)
                            if (showCurrentTimeLine)
                              Positioned(
                                top: currentTimeTop - 4.5,
                                left: -4.5,
                                right: 0,
                                child: IgnorePointer(
                                  child: Row(
                                    children: [
                                      Container(
                                        width: 9,
                                        height: 9,
                                        decoration: BoxDecoration(
                                          shape: BoxShape.circle,
                                          color: Colors.white,
                                          boxShadow: [
                                            BoxShadow(
                                              color: Colors.white
                                                  .withValues(alpha: 0.75),
                                              blurRadius: 8,
                                            ),
                                          ],
                                        ),
                                      ),
                                      Expanded(
                                        child: Container(
                                          height: 1.6,
                                          decoration: BoxDecoration(
                                            color: Colors.white
                                                .withValues(alpha: 0.88),
                                            boxShadow: [
                                              BoxShadow(
                                                color: Colors.white
                                                    .withValues(alpha: 0.45),
                                                blurRadius: 6,
                                              ),
                                            ],
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),

              // Subtle Empty-Range Helper Banner (doesn't block slot clicks!)
              if (sessions.isEmpty)
                Align(
                  alignment: Alignment.center,
                  child: IgnorePointer(
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 20,
                        vertical: 12,
                      ),
                      decoration: BoxDecoration(
                        borderRadius:
                            BorderRadius.circular(GlassTokens.radiusPill),
                        color: GlassTokens.glassTealMid.withValues(alpha: 0.65),
                        border: Border.all(
                          color: Colors.white.withValues(alpha: 0.28),
                        ),
                      ),
                      child: Text(
                        'No sessions logged in this range — click any time slot or "+ Log Session" to add one.',
                        style: AppTypography.bodySm.copyWith(
                          color: GlassTokens.textPrimary,
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }

  String _formatHourAxis(int hour) {
    if (hour == 0) return '12 AM';
    if (hour == 12) return '12 PM';
    if (hour < 12) return '$hour AM';
    return '${hour - 12} PM';
  }
}

class _DayTimelineColumn extends StatelessWidget {
  const _DayTimelineColumn({
    required this.day,
    required this.startHour,
    required this.endHour,
    required this.hourHeight,
    required this.sessions,
    required this.groupsById,
    required this.subjectsById,
    required this.isDayView,
    required this.selectedSessionId,
    required this.onTapSession,
    required this.onTapEmptySlot,
  });

  final DateTime day;
  final int startHour;
  final int endHour;
  final double hourHeight;
  final List<StudySession> sessions;
  final Map<String, StudyGroup> groupsById;
  final Map<String, StudySubject> subjectsById;
  final bool isDayView;
  final String? selectedSessionId;
  final void Function(StudySession session, Offset globalPos) onTapSession;
  final ValueChanged<int> onTapEmptySlot;

  @override
  Widget build(BuildContext context) {
    final totalHours = endHour - startHour;
    final laidOut = _computeNonOverlappingLanes(sessions);

    return LayoutBuilder(
      builder: (context, constraints) {
        final colWidth = constraints.maxWidth;

        return Stack(
          children: [
            // Background clickable hour cells
            Column(
              children: [
                for (var h = startHour; h < endHour; h++)
                  SizedBox(
                    height: hourHeight,
                    child: MouseRegion(
                      cursor: SystemMouseCursors.click,
                      child: GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onTap: () => onTapEmptySlot(h),
                        child: Container(
                          decoration: BoxDecoration(
                            border: Border(
                              left: BorderSide(
                                color: Colors.white.withValues(alpha: 0.11),
                              ),
                              bottom: BorderSide(
                                color: Colors.white.withValues(alpha: 0.10),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),

            // Positioned Translucent Tinted Session Blocks
            for (final item in laidOut)
              _buildBlock(item, colWidth, totalHours),
          ],
        );
      },
    );
  }

  Widget _buildBlock(_LaneItem item, double colWidth, int totalHours) {
    final session = item.session;
    final startLocal = session.startLocal;
    final endLocal = session.endLocal;

    final startMinutes = (startLocal.hour - startHour) * 60 + startLocal.minute;
    final endMinutesRaw =
        startMinutes + (endLocal.difference(startLocal).inSeconds / 60.0);
    final clampedStart = startMinutes.clamp(0.0, totalHours * 60.0);
    final clampedEnd = endMinutesRaw.clamp(clampedStart + 24.0, totalHours * 60.0);

    final top = (clampedStart / 60.0) * hourHeight + 2;
    final height = math.max(
      28.0,
      ((clampedEnd - clampedStart) / 60.0) * hourHeight - 4,
    );

    final laneWidth = (colWidth - 8) / item.laneCount;
    final left = 4.0 + item.laneIndex * laneWidth;
    final width = math.max(36.0, laneWidth - 2);

    final subject = subjectsById[session.subjectId];
    final group = groupsById[session.groupId];
    final accent = subject?.resolvedColor(group) ?? GlassTokens.groupCollege;
    final isSelected = session.id == selectedSessionId;

    return Positioned(
      top: top,
      left: left,
      width: width,
      height: height,
      child: _CalendarSessionBlock(
        session: session,
        subjectName: subject?.name ?? 'Subject',
        groupName: group?.name,
        accentColor: accent,
        isDayView: isDayView,
        isSelected: isSelected,
        height: height,
        onTap: (globalPos) => onTapSession(session, globalPos),
      ),
    );
  }
}

class _LaneItem {
  const _LaneItem({
    required this.session,
    required this.laneIndex,
    required this.laneCount,
  });

  final StudySession session;
  final int laneIndex;
  final int laneCount;
}

List<_LaneItem> _computeNonOverlappingLanes(List<StudySession> sessions) {
  if (sessions.isEmpty) return const [];
  final sorted = List<StudySession>.from(sessions)
    ..sort((a, b) => a.startTimeUtc.compareTo(b.startTimeUtc));

  // Simple greedy interval lane assignment
  final laneEndTimes = <DateTime>[];
  final assigned = <(StudySession, int)>[];

  for (final s in sorted) {
    var chosenLane = -1;
    for (var i = 0; i < laneEndTimes.length; i++) {
      if (!s.startTimeUtc.isBefore(laneEndTimes[i])) {
        chosenLane = i;
        laneEndTimes[i] = s.endTimeUtc;
        break;
      }
    }
    if (chosenLane == -1) {
      chosenLane = laneEndTimes.length;
      laneEndTimes.add(s.endTimeUtc);
    }
    assigned.add((s, chosenLane));
  }

  final totalLanes = math.max(1, laneEndTimes.length);
  return [
    for (final entry in assigned)
      _LaneItem(
        session: entry.$1,
        laneIndex: entry.$2,
        laneCount: totalLanes,
      ),
  ];
}

class _CalendarSessionBlock extends StatefulWidget {
  const _CalendarSessionBlock({
    required this.session,
    required this.subjectName,
    required this.groupName,
    required this.accentColor,
    required this.isDayView,
    required this.isSelected,
    required this.height,
    required this.onTap,
  });

  final StudySession session;
  final String subjectName;
  final String? groupName;
  final Color accentColor;
  final bool isDayView;
  final bool isSelected;
  final double height;
  final ValueChanged<Offset> onTap;

  @override
  State<_CalendarSessionBlock> createState() => _CalendarSessionBlockState();
}

class _CalendarSessionBlockState extends State<_CalendarSessionBlock> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final durationLabel =
        DurationFormatter.formatHuman(widget.session.durationSeconds);
    final compact = widget.height < 48;

    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: GestureDetector(
        onTapUp: (details) => widget.onTap(details.globalPosition),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(12),
          child: AnimatedContainer(
            duration: GlassTokens.durationStateChange,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(12),
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [
                  widget.accentColor.withValues(
                    alpha: widget.isSelected || _hovered ? 0.34 : 0.24,
                  ),
                  GlassTokens.glassTealMid.withValues(
                    alpha: widget.isSelected || _hovered ? 0.56 : 0.44,
                  ),
                ],
              ),
              border: Border.all(
                color: widget.isSelected
                    ? Colors.white.withValues(alpha: 0.85)
                    : Colors.white.withValues(alpha: _hovered ? 0.58 : 0.34),
                width: widget.isSelected ? 1.4 : 1.0,
              ),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // 3px Solid Glowing Left Accent Strip (Stitch 02_calendar.png)
                Container(
                  width: 3.5,
                  decoration: BoxDecoration(
                    color: widget.accentColor,
                    boxShadow: [
                      BoxShadow(
                        color: widget.accentColor.withValues(alpha: 0.7),
                        blurRadius: 6,
                      ),
                    ],
                  ),
                ),
                Expanded(
                  child: Padding(
                    padding: EdgeInsets.symmetric(
                      horizontal: 9,
                      vertical: compact ? 4 : 7,
                    ),
                    child: compact
                        ? Row(
                            children: [
                              Expanded(
                                child: Text(
                                  widget.subjectName,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: AppTypography.labelMd.copyWith(
                                    color: GlassTokens.textPrimary,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 6),
                              Text(
                                durationLabel,
                                style: AppTypography.labelMd.tabular.copyWith(
                                  fontSize: 11,
                                  color: GlassTokens.textSecondary,
                                ),
                              ),
                            ],
                          )
                        : Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Row(
                                children: [
                                  Expanded(
                                    child: Text(
                                      widget.subjectName,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: AppTypography.titleMd.copyWith(
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ),
                                  if (widget.isDayView &&
                                      widget.groupName != null) ...[
                                    const SizedBox(width: 8),
                                    TagChip(label: widget.groupName!),
                                  ],
                                ],
                              ),
                              if (widget.isDayView &&
                                  widget.height >= 72 &&
                                  widget.session.note.isNotEmpty)
                                Text(
                                  widget.session.note,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: AppTypography.bodySm,
                                ),
                              Text(
                                widget.isDayView
                                    ? '${DateFormat('h:mm a').format(widget.session.startLocal)} – ${DateFormat('h:mm a').format(widget.session.endLocal)} · $durationLabel'
                                    : durationLabel,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: AppTypography.labelMd.tabular.copyWith(
                                  color: GlassTokens.textPrimary
                                      .withValues(alpha: 0.90),
                                ),
                              ),
                            ],
                          ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _MonthCalendarView extends StatelessWidget {
  const _MonthCalendarView({
    required this.anchorMonth,
    required this.days,
    required this.sessions,
    required this.groupsById,
    required this.subjectsById,
    required this.onTapSession,
    required this.onTapEmptyDay,
  });

  final DateTime anchorMonth;
  final List<DateTime> days;
  final List<StudySession> sessions;
  final Map<String, StudyGroup> groupsById;
  final Map<String, StudySubject> subjectsById;
  final void Function(StudySession session, Offset globalPos) onTapSession;
  final ValueChanged<DateTime> onTapEmptyDay;

  static const _weekdays = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);

    final byDay = <DateTime, List<StudySession>>{};
    for (final s in sessions) {
      final d = AnalyticsAggregator.startOfLocalDay(s.startLocal);
      byDay.putIfAbsent(d, () => []).add(s);
    }

    return Column(
      children: [
        // Weekday header row
        Container(
          height: 40,
          decoration: BoxDecoration(
            border: Border(
              bottom: BorderSide(color: Colors.white.withValues(alpha: 0.16)),
            ),
          ),
          child: Row(
            children: [
              for (final w in _weekdays)
                Expanded(
                  child: Center(
                    child: Text(
                      w,
                      style: AppTypography.labelMd.copyWith(
                        color: GlassTokens.textSecondary,
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),

        // 6-Week Grid
        Expanded(
          child: Column(
            children: [
              for (var week = 0; week < 6; week++)
                Expanded(
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      for (var col = 0; col < 7; col++)
                        _buildMonthCell(
                          day: days[week * 7 + col],
                          inCurrentMonth:
                              days[week * 7 + col].month == anchorMonth.month,
                          isToday: days[week * 7 + col] == today,
                          daySessions: byDay[days[week * 7 + col]] ?? const [],
                        ),
                    ],
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildMonthCell({
    required DateTime day,
    required bool inCurrentMonth,
    required bool isToday,
    required List<StudySession> daySessions,
  }) {
    final totalSecs =
        daySessions.fold<int>(0, (sum, s) => sum + s.durationSeconds);

    return Expanded(
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => onTapEmptyDay(day),
        child: Container(
          padding: const EdgeInsets.all(7),
          decoration: BoxDecoration(
            color: inCurrentMonth
                ? Colors.transparent
                : Colors.black.withValues(alpha: 0.10),
            border: Border(
              right: BorderSide(color: Colors.white.withValues(alpha: 0.10)),
              bottom: BorderSide(color: Colors.white.withValues(alpha: 0.10)),
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 7,
                      vertical: 2,
                    ),
                    decoration: isToday
                        ? BoxDecoration(
                            borderRadius:
                                BorderRadius.circular(GlassTokens.radiusPill),
                            color: Colors.white.withValues(alpha: 0.24),
                            border: Border.all(
                              color: Colors.white.withValues(alpha: 0.72),
                            ),
                          )
                        : null,
                    child: Text(
                      '${day.day}',
                      style: AppTypography.labelMd.tabular.copyWith(
                        color: inCurrentMonth
                            ? GlassTokens.textPrimary
                            : GlassTokens.textMuted,
                        fontWeight: isToday ? FontWeight.w600 : FontWeight.w500,
                      ),
                    ),
                  ),
                  if (totalSecs > 0)
                    Text(
                      DurationFormatter.formatHuman(totalSecs),
                      style: AppTypography.labelMd.tabular.copyWith(
                        fontSize: 10.5,
                        color: GlassTokens.textSecondary,
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 4),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    for (final s in daySessions.take(2)) ...[
                      _MonthMiniChip(
                        session: s,
                        subject: subjectsById[s.subjectId],
                        group: groupsById[s.groupId],
                        onTap: (pos) => onTapSession(s, pos),
                      ),
                      const SizedBox(height: 3),
                    ],
                    if (daySessions.length > 2)
                      Text(
                        '+${daySessions.length - 2} more',
                        style: AppTypography.labelMd.copyWith(
                          fontSize: 10.5,
                          color: GlassTokens.textSecondary,
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _MonthMiniChip extends StatelessWidget {
  const _MonthMiniChip({
    required this.session,
    required this.subject,
    required this.group,
    required this.onTap,
  });

  final StudySession session;
  final StudySubject? subject;
  final StudyGroup? group;
  final ValueChanged<Offset> onTap;

  @override
  Widget build(BuildContext context) {
    final color = subject?.resolvedColor(group) ?? GlassTokens.groupCollege;
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      child: GestureDetector(
        onTapUp: (details) => onTap(details.globalPosition),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2.5),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(6),
            color: color.withValues(alpha: 0.24),
            border: Border(
              left: BorderSide(color: color, width: 2.5),
            ),
          ),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  subject?.name ?? 'Session',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTypography.labelMd.copyWith(
                    fontSize: 10.5,
                    color: GlassTokens.textPrimary,
                  ),
                ),
              ),
              const SizedBox(width: 4),
              Text(
                DurationFormatter.formatHuman(session.durationSeconds),
                style: AppTypography.labelMd.tabular.copyWith(
                  fontSize: 10,
                  color: GlassTokens.textSecondary,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _DayHeaderPill extends StatelessWidget {
  const _DayHeaderPill({
    required this.day,
    required this.isToday,
    required this.isDayView,
  });

  final DateTime day;
  final bool isToday;
  final bool isDayView;

  @override
  Widget build(BuildContext context) {
    final label = isDayView
        ? DateFormat('EEEE, MMM d').format(day)
        : DateFormat('EEE d').format(day);

    if (!isToday) {
      return Text(
        label,
        style: AppTypography.labelMd.tabular.copyWith(
          color: GlassTokens.textPrimary,
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(GlassTokens.radiusPill),
        color: GlassTokens.glassTealMid.withValues(alpha: 0.56),
        border: Border.all(
          color: Colors.white.withValues(alpha: 0.78),
          width: 1.1,
        ),
      ),
      child: Text(
        label,
        style: AppTypography.labelMd.tabular.copyWith(
          color: GlassTokens.textPrimary,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}

class _GroupLayerPill extends StatefulWidget {
  const _GroupLayerPill({
    required this.group,
    required this.isEnabled,
    required this.isDarkGlass,
    required this.onTap,
  });

  final StudyGroup group;
  final bool isEnabled;
  final bool isDarkGlass;
  final VoidCallback onTap;

  @override
  State<_GroupLayerPill> createState() => _GroupLayerPillState();
}

class _GroupLayerPillState extends State<_GroupLayerPill> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: GestureDetector(
        onTap: widget.onTap,
        child: AnimatedOpacity(
          duration: GlassTokens.durationStateChange,
          opacity: widget.isEnabled ? 1.0 : (_hovered ? 0.72 : 0.48),
          child: GlassContainer(
            preset: widget.isEnabled
                ? GlassSurfacePreset.activeLens
                : GlassSurfacePreset.pill,
            isDarkGlass: widget.isDarkGlass,
            borderRadius: GlassTokens.radiusPill,
            padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 7),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (widget.isEnabled) ...[
                  const Icon(
                    Symbols.check,
                    size: 15,
                    color: GlassTokens.textPrimary,
                  ),
                  const SizedBox(width: 6),
                ],
                GroupDot(color: widget.group.color, size: 9),
                const SizedBox(width: 8),
                Text(
                  widget.group.name,
                  style: AppTypography.labelMd.copyWith(
                    color: GlassTokens.textPrimary,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _CompactNavIconButton extends StatefulWidget {
  const _CompactNavIconButton({
    required this.icon,
    required this.tooltip,
    required this.onTap,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback onTap;

  @override
  State<_CompactNavIconButton> createState() => _CompactNavIconButtonState();
}

class _CompactNavIconButtonState extends State<_CompactNavIconButton> {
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
            width: 28,
            height: 28,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: _hovered
                  ? Colors.white.withValues(alpha: 0.16)
                  : Colors.transparent,
            ),
            child: Icon(
              widget.icon,
              size: 18,
              color: GlassTokens.textPrimary,
            ),
          ),
        ),
      ),
    );
  }
}
