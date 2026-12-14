import 'dart:math' as math;

import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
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
import 'analytics_dashboard_engine.dart';

/// Screen 3: Analytics Dashboard synced directly to
/// `design-references/approved/03_analytics.png`.
class AnalyticsScreen extends ConsumerStatefulWidget {
  const AnalyticsScreen({super.key});

  @override
  ConsumerState<AnalyticsScreen> createState() => _AnalyticsScreenState();
}

class _AnalyticsScreenState extends ConsumerState<AnalyticsScreen> {
  AnalyticsFilterState _filter = const AnalyticsFilterState();
  int _touchedPieIndex = -1;

  bool _isDarkGlass(BuildContext context, AppGlassThemeMode mode) {
    final platformDark =
        MediaQuery.platformBrightnessOf(context) == Brightness.dark;
    return switch (mode) {
      AppGlassThemeMode.luminousGlass => false,
      AppGlassThemeMode.deepDarkGlass => true,
      AppGlassThemeMode.system => platformDark,
    };
  }

  void _drillDownGroup(String groupId) {
    setState(() {
      _touchedPieIndex = -1;
      _filter = _filter.copyWith(drillDownGroupId: groupId);
    });
  }

  void _clearDrillDown() {
    setState(() {
      _touchedPieIndex = -1;
      _filter = _filter.copyWith(clearDrillDown: true);
    });
  }

  void _resetAllFilters() {
    setState(() {
      _touchedPieIndex = -1;
      _filter = const AnalyticsFilterState();
    });
  }

  Future<void> _pickCustomDateRange() async {
    final now = DateTime.now();
    final initialStart =
        _filter.customStart ?? now.subtract(const Duration(days: 6));
    final initialEnd = _filter.customEnd ?? now;

    final picked = await showDateRangePicker(
      context: context,
      firstDate: DateTime(2020),
      lastDate: now.add(const Duration(days: 30)),
      initialDateRange: DateTimeRange(start: initialStart, end: initialEnd),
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
        _filter = _filter.copyWith(
          dateRange: AnalyticsDateRange.custom,
          customStart: picked.start,
          customEnd: picked.end,
        );
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final groups = ref.watch(groupsProvider);
    final subjects = ref.watch(subjectsProvider);
    final sessions = ref.watch(sessionsProvider);
    final prefs = ref.watch(preferencesProvider);
    final isDarkGlass = _isDarkGlass(context, prefs.themeMode);

    final groupsById = {for (final g in groups) g.id: g};
    final subjectsById = {for (final s in subjects) s.id: s};
    final allTags = <String>{
      ...prefs.customTags,
      for (final s in sessions) ...s.tags,
    }.toList()
      ..sort();

    final data = AnalyticsDashboardEngine.compute(
      groups: groups,
      subjects: subjects,
      sessions: sessions,
      prefs: prefs,
      filter: _filter,
    );

    final drilledGroup = _filter.drillDownGroupId == null
        ? null
        : groupsById[_filter.drillDownGroupId];

    final scopeLabel = switch (_filter.scopeType) {
      AnalyticsScopeType.all => 'All Groups & Subjects',
      AnalyticsScopeType.group =>
        'Group: ${groupsById[_filter.scopeId]?.name ?? 'Selected'}',
      AnalyticsScopeType.subject =>
        'Subject: ${subjectsById[_filter.scopeId]?.name ?? 'Selected'}',
      AnalyticsScopeType.tag => 'Tag: ${_filter.scopeId ?? ''}',
    };

    return SingleChildScrollView(
      padding: const EdgeInsets.only(bottom: 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // 1. Top Universal Filter Bar
          GlassContainer(
            preset: GlassSurfacePreset.card,
            isDarkGlass: isDarkGlass,
            borderRadius: GlassTokens.radiusMd,
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            child: Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 12,
              runSpacing: 10,
              children: [
                Wrap(
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: 12,
                  runSpacing: 10,
                  children: [
                    GlassSegmentedControl<AnalyticsCompareMode>(
                      isDarkGlass: isDarkGlass,
                      compact: true,
                      selectedValue: _filter.effectiveCompareMode,
                      onChanged: (mode) {
                        setState(() {
                          _touchedPieIndex = -1;
                          _filter = _filter.copyWith(
                            compareMode: mode,
                            clearDrillDown: mode == AnalyticsCompareMode.groups,
                          );
                        });
                      },
                      items: const [
                        GlassSegmentItem(
                          value: AnalyticsCompareMode.groups,
                          label: 'Compare Groups',
                        ),
                        GlassSegmentItem(
                          value: AnalyticsCompareMode.subjects,
                          label: 'Compare Subjects',
                        ),
                      ],
                    ),

                    // Scope Dropdown Pill (All / Group / Subject / Tag)
                    _ScopeDropdownPill(
                      label: scopeLabel,
                      isActive: _filter.scopeType != AnalyticsScopeType.all,
                      isDarkGlass: isDarkGlass,
                      groups: groups,
                      subjects: subjects,
                      groupsById: groupsById,
                      tags: allTags,
                      onSelected: (type, id) {
                        setState(() {
                          _touchedPieIndex = -1;
                          _filter = _filter.copyWith(
                            scopeType: type,
                            scopeId: id,
                            clearScopeId: id == null,
                            clearDrillDown: true,
                          );
                        });
                      },
                    ),
                  ],
                ),

                // Date Range Switcher (Today | This Week | This Month | Custom)
                GlassSegmentedControl<AnalyticsDateRange>(
                  isDarkGlass: isDarkGlass,
                  compact: true,
                  selectedValue: _filter.dateRange,
                  onChanged: (range) {
                    if (range == AnalyticsDateRange.custom) {
                      _pickCustomDateRange();
                    } else {
                      setState(() {
                        _filter = _filter.copyWith(dateRange: range);
                      });
                    }
                  },
                  items: [
                    const GlassSegmentItem(
                      value: AnalyticsDateRange.today,
                      label: 'Today',
                    ),
                    const GlassSegmentItem(
                      value: AnalyticsDateRange.thisWeek,
                      label: 'This Week',
                    ),
                    const GlassSegmentItem(
                      value: AnalyticsDateRange.thisMonth,
                      label: 'This Month',
                    ),
                    GlassSegmentItem(
                      value: AnalyticsDateRange.custom,
                      label: _filter.dateRange == AnalyticsDateRange.custom
                          ? data.rangeLabel
                          : 'Custom',
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),

          // Drill-down Hint Pill OR Active Removable Breadcrumb Pill (Smooth Transition)
          AnimatedSwitcher(
            duration: const Duration(milliseconds: 220),
            switchInCurve: GlassTokens.curveStandard,
            switchOutCurve: Curves.easeInCubic,
            child: Align(
              key: ValueKey('${drilledGroup?.id}_${_filter.hasCustomFilter}_${data.isComparingGroups}'),
              alignment: Alignment.centerLeft,
              child: Wrap(
                spacing: 10,
                runSpacing: 8,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  if (drilledGroup != null)
                    TagChip(
                      label: 'Group: ${drilledGroup.name}',
                      leadingDotColor: drilledGroup.color,
                      selected: true,
                      onRemove: _clearDrillDown,
                      onTap: _clearDrillDown,
                    )
                  else if (data.isComparingGroups)
                    GlassContainer(
                      preset: GlassSurfacePreset.pill,
                      isDarkGlass: isDarkGlass,
                      enableBlur: false,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 13,
                        vertical: 5,
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(
                            Symbols.touch_app,
                            size: 14,
                            color: GlassTokens.textPrimary,
                          ),
                          const SizedBox(width: 6),
                          Text(
                            'Click any group bar or slice to drill down',
                            style: AppTypography.labelMd.copyWith(
                              color: GlassTokens.textPrimary,
                            ),
                          ),
                        ],
                      ),
                    ),
                  if (_filter.hasCustomFilter)
                    TagChip(
                      label: 'Reset Filters',
                      onTap: _resetAllFilters,
                    ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),

          // 2. Row 1: 4 Equal Liquid Glass KPI Cards
          _KpiCardsRow(
            data: data,
            isDarkGlass: isDarkGlass,
          ),
          const SizedBox(height: 18),

          // 3. Row 2: Full-Width 52-Week Yearly Consistency Heatmap
          _YearlyHeatmapCard(
            secondsByDay: data.heatmapSecondsByDay,
            isDarkGlass: isDarkGlass,
            subtitle: drilledGroup != null
                ? 'Filtered · ${drilledGroup.name}'
                : null,
          ),
          const SizedBox(height: 18),

          // 4. Row 3: 60% / 40% Split — Stacked Daily Bar Chart + Donut & Weekly Goals
          if (data.rangeTotalSeconds == 0)
            _EmptyAnalyticsCard(
              isDarkGlass: isDarkGlass,
              onReset: _resetAllFilters,
            )
          else
            LayoutBuilder(
              builder: (context, constraints) {
                final stackedCard = _StackedDailyBarCard(
                  data: data,
                  isDarkGlass: isDarkGlass,
                  onDrillDownGroup:
                      data.isComparingGroups ? _drillDownGroup : null,
                );
                final breakdownCard = _DonutAndGoalsCard(
                  data: data,
                  touchedIndex: _touchedPieIndex,
                  isDarkGlass: isDarkGlass,
                  onTouchIndex: (idx) => setState(() => _touchedPieIndex = idx),
                  onDrillDownGroup:
                      data.isComparingGroups ? _drillDownGroup : null,
                );

                if (constraints.maxWidth < 900) {
                  return Column(
                    children: [
                      stackedCard,
                      const SizedBox(height: 18),
                      breakdownCard,
                    ],
                  );
                }

                return IntrinsicHeight(
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Expanded(flex: 60, child: stackedCard),
                      const SizedBox(width: 18),
                      Expanded(flex: 40, child: breakdownCard),
                    ],
                  ),
                );
              },
            ),
        ],
      ),
    );
  }
}

class _KpiCardsRow extends StatelessWidget {
  const _KpiCardsRow({
    required this.data,
    required this.isDarkGlass,
  });

  final AnalyticsDashboardData data;
  final bool isDarkGlass;

  @override
  Widget build(BuildContext context) {
    final deltaMins = (data.todayDeltaVsAvgSeconds / 60).round();
    final deltaText = deltaMins >= 0
        ? '+${DurationFormatter.formatCompactMinutes(deltaMins)} vs avg'
        : '-${DurationFormatter.formatCompactMinutes(deltaMins.abs())} vs avg';

    final targetHoursText =
        DurationFormatter.formatCompactMinutes(data.rangeTargetMinutes);
    final rangeSubtext = data.rangeTargetMinutes > 0
        ? '${data.rangeTargetPercent}% of $targetHoursText target'
        : 'No target set';

    final restCount = data.streak.restDaysRemainingThisWeek;
    final restBadge = restCount == 1
        ? '1 rest day available'
        : '$restCount rest days available';

    final top = data.topEntity;

    final cards = [
      // KPI 1: Today
      _KpiCard(
        label: 'Today',
        value: DurationFormatter.formatHuman(data.todaySeconds),
        footer: Text(deltaText, style: AppTypography.bodySm.tabular),
        isDarkGlass: isDarkGlass,
      ),
      // KPI 2: Selected Period (This Week)
      _KpiCard(
        label: data.rangeLabel,
        value: DurationFormatter.formatHuman(data.rangeTotalSeconds),
        footer: Text(rangeSubtext, style: AppTypography.bodySm.tabular),
        isDarkGlass: isDarkGlass,
      ),
      // KPI 3: Current Streak
      _KpiCard(
        label: 'Current Streak',
        value: data.streak.currentStreakDays == 1
            ? '1 Day'
            : '${data.streak.currentStreakDays} Days',
        footer: Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(GlassTokens.radiusPill),
            color: GlassTokens.glassTealMid.withValues(alpha: 0.48),
            border: Border.all(
              color: Colors.white.withValues(alpha: 0.34),
            ),
          ),
          child: Text(
            restBadge,
            style: AppTypography.labelMd.copyWith(
              color: GlassTokens.textPrimary,
              fontSize: 11.5,
            ),
          ),
        ),
        isDarkGlass: isDarkGlass,
      ),
      // KPI 4: Top Group / Top Subject
      GlassContainer(
        preset: GlassSurfacePreset.card,
        isDarkGlass: isDarkGlass,
        borderRadius: GlassTokens.radiusLg,
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              data.isComparingGroups ? 'Top Group' : 'Top Subject',
              style: AppTypography.labelMd.copyWith(
                color: GlassTokens.textPrimary,
              ),
            ),
            const SizedBox(height: 10),
            if (top != null)
              Row(
                children: [
                  GroupDot(color: top.color, size: 11),
                  const SizedBox(width: 9),
                  Expanded(
                    child: Text(
                      '${top.label} · ${DurationFormatter.formatHuman(top.loggedSeconds)}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTypography.headlineMd.tabular,
                    ),
                  ),
                ],
              )
            else
              Text('—', style: AppTypography.displayLg),
            const SizedBox(height: 10),
            Text(
              top != null
                  ? '${top.sharePercent.round()}% of focus time'
                  : 'No sessions in range',
              style: AppTypography.bodySm.tabular,
            ),
          ],
        ),
      ),
    ];

    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth < 880) {
          return Column(
            children: [
              IntrinsicHeight(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Expanded(child: cards[0]),
                    const SizedBox(width: 14),
                    Expanded(child: cards[1]),
                  ],
                ),
              ),
              const SizedBox(height: 14),
              IntrinsicHeight(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Expanded(child: cards[2]),
                    const SizedBox(width: 14),
                    Expanded(child: cards[3]),
                  ],
                ),
              ),
            ],
          );
        }

        return IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (var i = 0; i < cards.length; i++) ...[
                Expanded(child: cards[i]),
                if (i < cards.length - 1) const SizedBox(width: 16),
              ],
            ],
          ),
        );
      },
    );
  }
}

class _KpiCard extends StatelessWidget {
  const _KpiCard({
    required this.label,
    required this.value,
    required this.footer,
    required this.isDarkGlass,
  });

  final String label;
  final String value;
  final Widget footer;
  final bool isDarkGlass;

  @override
  Widget build(BuildContext context) {
    return GlassContainer(
      preset: GlassSurfacePreset.card,
      isDarkGlass: isDarkGlass,
      borderRadius: GlassTokens.radiusLg,
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            label,
            style: AppTypography.labelMd.copyWith(
              color: GlassTokens.textPrimary,
            ),
          ),
          const SizedBox(height: 6),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(value, style: AppTypography.displayLg),
          ),
          const SizedBox(height: 8),
          footer,
        ],
      ),
    );
  }
}

class _YearlyHeatmapCard extends StatelessWidget {
  const _YearlyHeatmapCard({
    required this.secondsByDay,
    required this.isDarkGlass,
    this.subtitle,
  });

  final Map<DateTime, int> secondsByDay;
  final bool isDarkGlass;
  final String? subtitle;

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final today = AnalyticsAggregator.startOfLocalDay(now);
    final thisMonday = AnalyticsAggregator.startOfLocalWeek(today);
    const totalWeeks = 52;
    final firstMonday =
        thisMonday.subtract(const Duration(days: (totalWeeks - 1) * 7));

    // Precompute month label positions across the 52 columns
    final monthLabels = <int, String>{};
    var lastMonth = -1;
    for (var w = 0; w < totalWeeks; w++) {
      final weekStart = firstMonday.add(Duration(days: w * 7));
      if (weekStart.month != lastMonth) {
        monthLabels[w] = DateFormat('MMM').format(weekStart);
        lastMonth = weekStart.month;
      }
    }

    return GlassContainer(
      preset: GlassSurfacePreset.card,
      isDarkGlass: isDarkGlass,
      borderRadius: GlassTokens.radiusLg,
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Text('Yearly Consistency', style: AppTypography.titleLg),
              if (subtitle != null) ...[
                const SizedBox(width: 10),
                TagChip(label: subtitle!, selected: true),
              ],
              const Spacer(),
              Text(
                'Less',
                style: AppTypography.labelMd.copyWith(
                  fontSize: 11.5,
                  color: GlassTokens.textSecondary,
                ),
              ),
              const SizedBox(width: 6),
              for (var level = 0; level <= 4; level++) ...[
                Container(
                  width: 11,
                  height: 11,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(3),
                    color: AnalyticsDashboardEngine.heatmapCellColor(
                      level,
                      isDarkGlass: isDarkGlass,
                    ),
                    border: Border.all(
                      color: Colors.white.withValues(alpha: 0.18),
                      width: 0.6,
                    ),
                  ),
                ),
                const SizedBox(width: 4),
              ],
              const SizedBox(width: 2),
              Text(
                'More',
                style: AppTypography.labelMd.copyWith(
                  fontSize: 11.5,
                  color: GlassTokens.textSecondary,
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),

          // Responsive 52-week grid with month headers & per-cell hover tooltips
          LayoutBuilder(
            builder: (context, constraints) {
              const gap = 3.5;
              final availableWidth = constraints.maxWidth;
              final cellSize = ((availableWidth - (totalWeeks - 1) * gap) /
                      totalWeeks)
                  .clamp(9.0, 15.0);
              final gridWidth = totalWeeks * cellSize + (totalWeeks - 1) * gap;

              return SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: SizedBox(
                  width: gridWidth,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Month labels row
                      SizedBox(
                        height: 18,
                        child: Stack(
                          clipBehavior: Clip.none,
                          children: [
                            for (final entry in monthLabels.entries)
                              Positioned(
                                left: entry.key * (cellSize + gap),
                                top: 0,
                                child: Text(
                                  entry.value,
                                  style: AppTypography.labelMd.copyWith(
                                    fontSize: 11,
                                    color: GlassTokens.textSecondary,
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 6),

                      // 7 rows x 52 columns
                      Row(
                        children: [
                          for (var w = 0; w < totalWeeks; w++) ...[
                            Column(
                              children: [
                                for (var d = 0; d < 7; d++) ...[
                                  _HeatmapCell(
                                    day: firstMonday.add(
                                      Duration(days: w * 7 + d),
                                    ),
                                    today: today,
                                    seconds: secondsByDay[firstMonday.add(
                                          Duration(days: w * 7 + d),
                                        )] ??
                                        0,
                                    size: cellSize,
                                    isDarkGlass: isDarkGlass,
                                  ),
                                  if (d < 6) const SizedBox(height: gap),
                                ],
                              ],
                            ),
                            if (w < totalWeeks - 1) const SizedBox(width: gap),
                          ],
                        ],
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
        ],
      ),
    );
  }
}

class _HeatmapCell extends StatelessWidget {
  const _HeatmapCell({
    required this.day,
    required this.today,
    required this.seconds,
    required this.size,
    required this.isDarkGlass,
  });

  final DateTime day;
  final DateTime today;
  final int seconds;
  final double size;
  final bool isDarkGlass;

  @override
  Widget build(BuildContext context) {
    final isFuture = day.isAfter(today);
    final level = isFuture
        ? 0
        : AnalyticsDashboardEngine.heatmapIntensityLevel(seconds);
    final color = isFuture
        ? Colors.white.withValues(alpha: 0.04)
        : AnalyticsDashboardEngine.heatmapCellColor(
            level,
            isDarkGlass: isDarkGlass,
          );

    final tooltip = isFuture
        ? DateFormat('MMM d, yyyy').format(day)
        : '${DateFormat('EEE, MMM d').format(day)} · ${DurationFormatter.formatHuman(seconds)}';

    return Tooltip(
      message: tooltip,
      waitDuration: const Duration(milliseconds: 120),
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(3),
          color: color,
          border: Border.all(
            color: Colors.white.withValues(alpha: level >= 3 ? 0.45 : 0.14),
            width: 0.6,
          ),
        ),
      ),
    );
  }
}

class _StackedDailyBarCard extends StatelessWidget {
  const _StackedDailyBarCard({
    required this.data,
    required this.isDarkGlass,
    required this.onDrillDownGroup,
  });

  final AnalyticsDashboardData data;
  final bool isDarkGlass;
  final ValueChanged<String>? onDrillDownGroup;

  @override
  Widget build(BuildContext context) {
    final maxHoursRaw = data.dailyBuckets.fold<double>(
      0,
      (m, b) => math.max(m, b.totalSeconds / 3600.0),
    );
    final maxY = math.max(6.0, ((maxHoursRaw / 2).ceil() * 2).toDouble());

    return GlassContainer(
      preset: GlassSurfacePreset.card,
      isDarkGlass: isDarkGlass,
      borderRadius: GlassTokens.radiusLg,
      padding: const EdgeInsets.all(22),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 12,
            runSpacing: 8,
            children: [
              Text('Daily Study Volume', style: AppTypography.titleLg),
              Wrap(
                spacing: 12,
                runSpacing: 6,
                children: [
                  for (final item in data.legendItems)
                    MouseRegion(
                      cursor: onDrillDownGroup != null
                          ? SystemMouseCursors.click
                          : SystemMouseCursors.basic,
                      child: GestureDetector(
                        onTap: onDrillDownGroup != null
                            ? () => onDrillDownGroup!(item.id)
                            : null,
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            GroupDot(
                              color: item.color,
                              size: 8,
                              showRing: false,
                            ),
                            const SizedBox(width: 6),
                            Text(
                              item.label,
                              style: AppTypography.labelMd.copyWith(
                                color: GlassTokens.textPrimary,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 24),
          SizedBox(
            height: 260,
            child: BarChart(
              BarChartData(
                maxY: maxY,
                alignment: BarChartAlignment.spaceAround,
                gridData: FlGridData(
                  show: true,
                  drawVerticalLine: false,
                  horizontalInterval: 2,
                  getDrawingHorizontalLine: (_) => FlLine(
                    color: Colors.white.withValues(alpha: 0.14),
                    strokeWidth: 1,
                  ),
                ),
                borderData: FlBorderData(show: false),
                titlesData: FlTitlesData(
                  topTitles: const AxisTitles(
                    sideTitles: SideTitles(showTitles: false),
                  ),
                  rightTitles: const AxisTitles(
                    sideTitles: SideTitles(showTitles: false),
                  ),
                  leftTitles: AxisTitles(
                    sideTitles: SideTitles(
                      showTitles: true,
                      reservedSize: 34,
                      interval: 2,
                      getTitlesWidget: (value, meta) {
                        return Padding(
                          padding: const EdgeInsets.only(right: 8),
                          child: Text(
                            '${value.toInt()}h',
                            textAlign: TextAlign.right,
                            style: AppTypography.labelMd.tabular.copyWith(
                              color: GlassTokens.textSecondary,
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                  bottomTitles: AxisTitles(
                    sideTitles: SideTitles(
                      showTitles: true,
                      reservedSize: 28,
                      interval: 1,
                      getTitlesWidget: (value, meta) {
                        final idx = value.toInt();
                        if (idx < 0 || idx >= data.dailyBuckets.length) {
                          return const SizedBox.shrink();
                        }
                        final bucket = data.dailyBuckets[idx];
                        if (!bucket.showTick) {
                          return const SizedBox.shrink();
                        }
                        return Padding(
                          padding: const EdgeInsets.only(top: 8),
                          child: Text(
                            bucket.label,
                            maxLines: 1,
                            softWrap: false,
                            style: AppTypography.labelMd.copyWith(
                              fontSize: data.dailyBuckets.length > 14 ? 10.5 : 12,
                              color: GlassTokens.textPrimary,
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                ),
                barTouchData: BarTouchData(
                  enabled: true,
                  handleBuiltInTouches: true,
                  touchCallback: (event, response) {
                    if (event is FlTapUpEvent &&
                        onDrillDownGroup != null &&
                        response?.spot != null) {
                      final groupIdx = response!.spot!.touchedBarGroupIndex;
                      final stackIdx = response.spot!.touchedStackItemIndex;
                      if (groupIdx >= 0 &&
                          groupIdx < data.dailyBuckets.length) {
                        final bucket = data.dailyBuckets[groupIdx];
                        if (stackIdx >= 0 &&
                            stackIdx < bucket.segments.length) {
                          final seg = bucket.segments[stackIdx];
                          if (seg.isGroup) {
                            onDrillDownGroup!(seg.entityId);
                          }
                        } else if (bucket.segments.isNotEmpty &&
                            bucket.segments.first.isGroup) {
                          onDrillDownGroup!(bucket.segments.first.entityId);
                        }
                      }
                    }
                  },
                  touchTooltipData: BarTouchTooltipData(
                    getTooltipColor: (_) =>
                        GlassTokens.glassTealMid.withValues(alpha: 0.94),
                    tooltipBorderRadius: BorderRadius.circular(12),
                    tooltipBorder: BorderSide(
                      color: Colors.white.withValues(alpha: 0.36),
                    ),
                    getTooltipItem: (group, groupIndex, rod, rodIndex) {
                      final bucket = data.dailyBuckets[groupIndex];
                      final lines = <String>[
                        '${bucket.tooltipLabel} · ${DurationFormatter.formatHuman(bucket.totalSeconds)}',
                        for (final seg in bucket.segments)
                          '${seg.label}: ${DurationFormatter.formatHuman(seg.seconds)}',
                      ];
                      return BarTooltipItem(
                        lines.join('\n'),
                        AppTypography.labelMd.tabular.copyWith(
                          color: GlassTokens.textPrimary,
                          height: 1.45,
                        ),
                      );
                    },
                  ),
                ),
                barGroups: [
                  for (var i = 0; i < data.dailyBuckets.length; i++)
                    _buildBarGroup(
                      i,
                      data.dailyBuckets[i],
                      totalBars: data.dailyBuckets.length,
                    ),
                ],
              ),
              duration: const Duration(milliseconds: 300),
              curve: GlassTokens.curveStandard,
            ),
          ),
        ],
      ),
    );
  }

  BarChartGroupData _buildBarGroup(
    int index,
    DailyBarBucket bucket, {
    required int totalBars,
  }) {
    final barWidth = totalBars <= 7
        ? 24.0
        : (totalBars <= 14 ? 16.0 : (totalBars <= 22 ? 11.5 : 8.5));
    final cornerRadius = totalBars <= 10 ? 8.0 : (totalBars <= 20 ? 5.5 : 4.0);

    final stackItems = <BarChartRodStackItem>[];
    var runningHours = 0.0;
    for (final seg in bucket.segments) {
      final hrs = seg.seconds / 3600.0;
      stackItems.add(
        BarChartRodStackItem(
          runningHours,
          runningHours + hrs,
          seg.color,
          borderSide: BorderSide(
            color: Colors.white.withValues(alpha: 0.45),
            width: totalBars > 20 ? 0.5 : 0.8,
          ),
        ),
      );
      runningHours += hrs;
    }

    return BarChartGroupData(
      x: index,
      barRods: [
        BarChartRodData(
          toY: runningHours,
          width: barWidth,
          borderRadius: BorderRadius.all(Radius.circular(cornerRadius)),
          rodStackItems: stackItems,
          color: Colors.transparent,
        ),
      ],
    );
  }
}

class _DonutAndGoalsCard extends StatelessWidget {
  const _DonutAndGoalsCard({
    required this.data,
    required this.touchedIndex,
    required this.isDarkGlass,
    required this.onTouchIndex,
    required this.onDrillDownGroup,
  });

  final AnalyticsDashboardData data;
  final int touchedIndex;
  final bool isDarkGlass;
  final ValueChanged<int> onTouchIndex;
  final ValueChanged<String>? onDrillDownGroup;

  @override
  Widget build(BuildContext context) {
    final nonEmpty =
        data.breakdownItems.where((e) => e.loggedSeconds > 0).toList();

    return GlassContainer(
      preset: GlassSurfacePreset.card,
      isDarkGlass: isDarkGlass,
      borderRadius: GlassTokens.radiusLg,
      padding: const EdgeInsets.all(22),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            data.isComparingGroups
                ? 'Group Breakdown & Goals'
                : 'Subject Breakdown & Goals',
            style: AppTypography.titleLg,
          ),
          const SizedBox(height: 16),

          // Thin-Ring Donut Chart with Centered Total
          SizedBox(
            height: 158,
            child: Stack(
              alignment: Alignment.center,
              children: [
                PieChart(
                  PieChartData(
                    startDegreeOffset: -90,
                    sectionsSpace: 2.5,
                    centerSpaceRadius: 52,
                    pieTouchData: PieTouchData(
                      touchCallback: (event, response) {
                        if (!event.isInterestedForInteractions ||
                            response?.touchedSection == null) {
                          if (touchedIndex != -1) onTouchIndex(-1);
                          return;
                        }
                        final idx =
                            response!.touchedSection!.touchedSectionIndex;
                        if (idx != touchedIndex) {
                          onTouchIndex(idx);
                        }
                        if (event is FlTapUpEvent &&
                            onDrillDownGroup != null &&
                            idx >= 0 &&
                            idx < nonEmpty.length &&
                            nonEmpty[idx].isGroup) {
                          onDrillDownGroup!(nonEmpty[idx].id);
                        }
                      },
                    ),
                    sections: [
                      for (var i = 0; i < nonEmpty.length; i++)
                        PieChartSectionData(
                          value: nonEmpty[i].loggedSeconds.toDouble(),
                          color: nonEmpty[i].color,
                          radius: i == touchedIndex ? 18 : 13,
                          showTitle: false,
                        ),
                    ],
                  ),
                  duration: const Duration(milliseconds: 300),
                  curve: GlassTokens.curveStandard,
                ),
                Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      touchedIndex >= 0 && touchedIndex < nonEmpty.length
                          ? DurationFormatter.formatHuman(
                              nonEmpty[touchedIndex].loggedSeconds,
                            )
                          : DurationFormatter.formatHuman(
                              data.rangeTotalSeconds,
                            ),
                      style: AppTypography.headlineMd.tabular,
                    ),
                    const SizedBox(height: 2),
                    Text(
                      touchedIndex >= 0 && touchedIndex < nonEmpty.length
                          ? '${nonEmpty[touchedIndex].label} (${nonEmpty[touchedIndex].sharePercent.round()}%)'
                          : data.rangeLabel.toLowerCase(),
                      style: AppTypography.labelMd.copyWith(
                        fontSize: 11.5,
                        color: GlassTokens.textSecondary,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 18),

          // Actual vs Target Horizontal Goal Progress Bars
          for (var i = 0; i < data.breakdownItems.length; i++) ...[
            _GoalProgressRow(
              item: data.breakdownItems[i],
              onTap: onDrillDownGroup != null && data.breakdownItems[i].isGroup
                  ? () => onDrillDownGroup!(data.breakdownItems[i].id)
                  : null,
            ),
            if (i < data.breakdownItems.length - 1) const SizedBox(height: 12),
          ],
        ],
      ),
    );
  }
}

class _GoalProgressRow extends StatefulWidget {
  const _GoalProgressRow({
    required this.item,
    this.onTap,
  });

  final BreakdownSeriesItem item;
  final VoidCallback? onTap;

  @override
  State<_GoalProgressRow> createState() => _GoalProgressRowState();
}

class _GoalProgressRowState extends State<_GoalProgressRow> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final loggedStr = DurationFormatter.formatHuman(widget.item.loggedSeconds);
    final rightLabel = widget.item.targetMinutes > 0
        ? '$loggedStr / ${DurationFormatter.formatCompactMinutes(widget.item.targetMinutes)} (${widget.item.goalPercent}%)'
        : '$loggedStr (${widget.item.sharePercent.round()}%)';

    return MouseRegion(
      cursor: widget.onTap != null
          ? SystemMouseCursors.click
          : SystemMouseCursors.basic,
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: GestureDetector(
        onTap: widget.onTap,
        behavior: HitTestBehavior.opaque,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                GroupDot(
                  color: widget.item.color,
                  size: 8.5,
                  showRing: false,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    widget.item.label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTypography.labelMd.copyWith(
                      color: GlassTokens.textPrimary,
                      fontWeight: _hovered ? FontWeight.w600 : FontWeight.w500,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Text(
                  rightLabel,
                  style: AppTypography.labelMd.tabular.copyWith(
                    color: GlassTokens.textPrimary,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            ClipRRect(
              borderRadius: BorderRadius.circular(999),
              child: SizedBox(
                height: 6,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    Container(
                      color: Colors.white.withValues(alpha: 0.16),
                    ),
                    FractionallySizedBox(
                      alignment: Alignment.centerLeft,
                      widthFactor: widget.item.goalProgress,
                      child: Container(
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(999),
                          color: widget.item.color,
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
    );
  }
}

class _EmptyAnalyticsCard extends StatelessWidget {
  const _EmptyAnalyticsCard({
    required this.isDarkGlass,
    required this.onReset,
  });

  final bool isDarkGlass;
  final VoidCallback onReset;

  @override
  Widget build(BuildContext context) {
    return GlassContainer(
      preset: GlassSurfacePreset.card,
      isDarkGlass: isDarkGlass,
      padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 44),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            Symbols.bar_chart,
            size: 40,
            color: GlassTokens.textSecondary,
          ),
          const SizedBox(height: 12),
          Text(
            'No study sessions in this filter range',
            style: AppTypography.titleLg,
          ),
          const SizedBox(height: 6),
          Text(
            'Try widening the date range or resetting your active scope filters.',
            style: AppTypography.bodySm,
          ),
          const SizedBox(height: 18),
          GlassPillButton(
            label: 'Reset Filters',
            icon: Symbols.restart_alt,
            variant: GlassButtonVariant.primary,
            isDarkGlass: isDarkGlass,
            onPressed: onReset,
          ),
        ],
      ),
    );
  }
}

class _ScopeDropdownPill extends StatelessWidget {
  const _ScopeDropdownPill({
    required this.label,
    required this.isActive,
    required this.isDarkGlass,
    required this.groups,
    required this.subjects,
    required this.groupsById,
    required this.tags,
    required this.onSelected,
  });

  final String label;
  final bool isActive;
  final bool isDarkGlass;
  final List<StudyGroup> groups;
  final List<StudySubject> subjects;
  final Map<String, StudyGroup> groupsById;
  final List<String> tags;
  final void Function(AnalyticsScopeType type, String? id) onSelected;

  @override
  Widget build(BuildContext context) {
    return PopupMenuButton<(AnalyticsScopeType, String?)>(
      color: GlassTokens.glassTealMid.withValues(alpha: 0.96),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: Colors.white.withValues(alpha: 0.34)),
      ),
      onSelected: (pair) => onSelected(pair.$1, pair.$2),
      itemBuilder: (_) => [
        const PopupMenuItem(
          value: (AnalyticsScopeType.all, null),
          child: Text('All Groups & Subjects'),
        ),
        if (groups.isNotEmpty) const PopupMenuDivider(),
        for (final g in groups.where((g) => !g.isArchived))
          PopupMenuItem(
            value: (AnalyticsScopeType.group, g.id),
            child: Row(
              children: [
                GroupDot(color: g.color, size: 9),
                const SizedBox(width: 8),
                Text('Group: ${g.name}'),
              ],
            ),
          ),
        if (subjects.isNotEmpty) const PopupMenuDivider(),
        for (final s in subjects.where((s) => !s.isArchived))
          PopupMenuItem(
            value: (AnalyticsScopeType.subject, s.id),
            child: Row(
              children: [
                GroupDot(
                  color: s.resolvedColor(groupsById[s.groupId]),
                  size: 8,
                ),
                const SizedBox(width: 8),
                Text(s.name),
              ],
            ),
          ),
        if (tags.isNotEmpty) const PopupMenuDivider(),
        for (final t in tags)
          PopupMenuItem(
            value: (AnalyticsScopeType.tag, t),
            child: Text('Tag: $t'),
          ),
      ],
      child: GlassContainer(
        preset: isActive
            ? GlassSurfacePreset.activeLens
            : GlassSurfacePreset.buttonSecondary,
        isDarkGlass: isDarkGlass,
        borderRadius: GlassTokens.radiusPill,
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              label,
              style: AppTypography.labelMd.copyWith(
                color: GlassTokens.textPrimary,
              ),
            ),
            const SizedBox(width: 6),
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
