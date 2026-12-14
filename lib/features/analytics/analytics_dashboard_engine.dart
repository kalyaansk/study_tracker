import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../app/theme/glass_tokens.dart';
import '../../core/models/study_group.dart';
import '../../core/models/study_session.dart';
import '../../core/models/study_subject.dart';
import '../../core/models/user_preferences.dart';
import '../../core/services/analytics_aggregator.dart';
import '../../core/services/streak_calculator.dart';

enum AnalyticsCompareMode { groups, subjects }

enum AnalyticsDateRange { today, thisWeek, thisMonth, custom }

enum AnalyticsScopeType { all, group, subject, tag }

class AnalyticsFilterState {
  const AnalyticsFilterState({
    this.compareMode = AnalyticsCompareMode.groups,
    this.scopeType = AnalyticsScopeType.all,
    this.scopeId,
    this.dateRange = AnalyticsDateRange.thisWeek,
    this.customStart,
    this.customEnd,
    this.drillDownGroupId,
  });

  final AnalyticsCompareMode compareMode;
  final AnalyticsScopeType scopeType;
  final String? scopeId;
  final AnalyticsDateRange dateRange;
  final DateTime? customStart;
  final DateTime? customEnd;
  final String? drillDownGroupId;

  /// Effective comparison mode: clicking a group drills down to compare its subjects.
  AnalyticsCompareMode get effectiveCompareMode =>
      drillDownGroupId != null ? AnalyticsCompareMode.subjects : compareMode;

  bool get hasCustomFilter =>
      scopeType != AnalyticsScopeType.all ||
      drillDownGroupId != null ||
      dateRange != AnalyticsDateRange.thisWeek;

  AnalyticsFilterState copyWith({
    AnalyticsCompareMode? compareMode,
    AnalyticsScopeType? scopeType,
    String? scopeId,
    bool clearScopeId = false,
    AnalyticsDateRange? dateRange,
    DateTime? customStart,
    DateTime? customEnd,
    String? drillDownGroupId,
    bool clearDrillDown = false,
  }) {
    return AnalyticsFilterState(
      compareMode: compareMode ?? this.compareMode,
      scopeType: scopeType ?? this.scopeType,
      scopeId: clearScopeId ? null : (scopeId ?? this.scopeId),
      dateRange: dateRange ?? this.dateRange,
      customStart: customStart ?? this.customStart,
      customEnd: customEnd ?? this.customEnd,
      drillDownGroupId: clearDrillDown
          ? null
          : (drillDownGroupId ?? this.drillDownGroupId),
    );
  }
}

class BreakdownSeriesItem {
  const BreakdownSeriesItem({
    required this.id,
    required this.label,
    required this.color,
    required this.loggedSeconds,
    required this.targetMinutes,
    required this.sharePercent,
    required this.isGroup,
  });

  final String id;
  final String label;
  final Color color;
  final int loggedSeconds;
  final int targetMinutes;
  final double sharePercent;
  final bool isGroup;

  double get goalProgress {
    if (targetMinutes <= 0) return loggedSeconds > 0 ? 1.0 : 0.0;
    return (loggedSeconds / (targetMinutes * 60.0)).clamp(0.0, 1.0);
  }

  int get goalPercent => targetMinutes <= 0
      ? 0
      : ((loggedSeconds / (targetMinutes * 60.0)) * 100).round();
}

class DailyBarSegment {
  const DailyBarSegment({
    required this.entityId,
    required this.label,
    required this.color,
    required this.seconds,
    required this.isGroup,
  });

  final String entityId;
  final String label;
  final Color color;
  final int seconds;
  final bool isGroup;
}

class DailyBarBucket {
  const DailyBarBucket({
    required this.day,
    required this.label,
    required this.tooltipLabel,
    required this.showTick,
    required this.segments,
  });

  final DateTime day;
  final String label;
  final String tooltipLabel;
  final bool showTick;
  final List<DailyBarSegment> segments;

  int get totalSeconds =>
      segments.fold<int>(0, (sum, seg) => sum + seg.seconds);
}

class AnalyticsDashboardData {
  const AnalyticsDashboardData({
    required this.todaySeconds,
    required this.todayDeltaVsAvgSeconds,
    required this.rangeLabel,
    required this.rangeTotalSeconds,
    required this.rangeTargetMinutes,
    required this.streak,
    required this.topEntity,
    required this.heatmapSecondsByDay,
    required this.dailyBuckets,
    required this.breakdownItems,
    required this.legendItems,
    required this.isDrilledDown,
    required this.isComparingGroups,
  });

  final int todaySeconds;
  final int todayDeltaVsAvgSeconds;
  final String rangeLabel;
  final int rangeTotalSeconds;
  final int rangeTargetMinutes;
  final StreakSummary streak;
  final BreakdownSeriesItem? topEntity;
  final Map<DateTime, int> heatmapSecondsByDay;
  final List<DailyBarBucket> dailyBuckets;
  final List<BreakdownSeriesItem> breakdownItems;
  final List<BreakdownSeriesItem> legendItems;
  final bool isDrilledDown;
  final bool isComparingGroups;

  int get rangeTargetPercent {
    if (rangeTargetMinutes <= 0) return 0;
    return ((rangeTotalSeconds / (rangeTargetMinutes * 60.0)) * 100).round();
  }
}

/// Pure Dart Analytics Dashboard computation engine supporting Universal Filter Bar
/// and interactive Group Click-to-Drill-Down.
abstract final class AnalyticsDashboardEngine {
  static AnalyticsDashboardData compute({
    required List<StudyGroup> groups,
    required List<StudySubject> subjects,
    required List<StudySession> sessions,
    required UserPreferences prefs,
    required AnalyticsFilterState filter,
    DateTime? nowLocal,
  }) {
    final now = nowLocal ?? DateTime.now();
    final today = AnalyticsAggregator.startOfLocalDay(now);
    final groupsById = {for (final g in groups) g.id: g};
    final subjectsById = {for (final s in subjects) s.id: s};

    // 1. Scope sessions across all time (applies Scope + active Drill-Down Group)
    final scopedSessions = sessions.where((s) {
      if (filter.drillDownGroupId != null &&
          s.groupId != filter.drillDownGroupId) {
        return false;
      }
      switch (filter.scopeType) {
        case AnalyticsScopeType.all:
          return true;
        case AnalyticsScopeType.group:
          return filter.scopeId == null || s.groupId == filter.scopeId;
        case AnalyticsScopeType.subject:
          return filter.scopeId == null || s.subjectId == filter.scopeId;
        case AnalyticsScopeType.tag:
          return filter.scopeId == null || s.tags.contains(filter.scopeId);
      }
    }).toList();

    // 2. Date range window
    final DateTime rangeStart;
    final DateTime rangeEndExclusive;
    final String rangeLabel;

    switch (filter.dateRange) {
      case AnalyticsDateRange.today:
        rangeStart = today;
        rangeEndExclusive = today.add(const Duration(days: 1));
        rangeLabel = 'Today';
      case AnalyticsDateRange.thisWeek:
        rangeStart = AnalyticsAggregator.startOfLocalWeek(today);
        rangeEndExclusive = rangeStart.add(const Duration(days: 7));
        rangeLabel = 'This Week';
      case AnalyticsDateRange.thisMonth:
        rangeStart = DateTime(today.year, today.month, 1);
        rangeEndExclusive = DateTime(today.year, today.month + 1, 1);
        rangeLabel = 'This Month';
      case AnalyticsDateRange.custom:
        final s = filter.customStart ?? today.subtract(const Duration(days: 6));
        final e = filter.customEnd ?? today;
        rangeStart = AnalyticsAggregator.startOfLocalDay(s);
        rangeEndExclusive =
            AnalyticsAggregator.startOfLocalDay(e).add(const Duration(days: 1));
        rangeLabel =
            '${DateFormat('MMM d').format(rangeStart)} – ${DateFormat('MMM d').format(rangeEndExclusive.subtract(const Duration(days: 1)))}';
    }

    final rangeSessions = scopedSessions.where((s) {
      final local = s.startLocal;
      return !local.isBefore(rangeStart) && local.isBefore(rangeEndExclusive);
    }).toList();

    // 3. KPI 1: Today + Delta vs 14-day daily average (within active scope)
    final todaySeconds =
        AnalyticsAggregator.totalSecondsForDay(scopedSessions, today);
    var past14Total = 0;
    for (var d = 1; d <= 14; d++) {
      past14Total += AnalyticsAggregator.totalSecondsForDay(
        scopedSessions,
        today.subtract(Duration(days: d)),
      );
    }
    final avg14Seconds = (past14Total / 14).round();
    final todayDeltaVsAvgSeconds = todaySeconds - avg14Seconds;

    // 4. KPI 2: Range Total & Scaled Target
    final rangeTotalSeconds =
        rangeSessions.fold<int>(0, (sum, s) => sum + s.durationSeconds);

    final activeGroupFilter = filter.drillDownGroupId ??
        (filter.scopeType == AnalyticsScopeType.group ? filter.scopeId : null);

    int weeklyTargetMinutes;
    if (filter.scopeType == AnalyticsScopeType.subject &&
        filter.scopeId != null) {
      weeklyTargetMinutes =
          subjectsById[filter.scopeId]?.weeklyTargetMinutes ?? 0;
    } else if (activeGroupFilter != null) {
      final g = groupsById[activeGroupFilter];
      weeklyTargetMinutes = g == null
          ? 0
          : AnalyticsAggregator.effectiveGroupWeeklyTargetMinutes(
              g,
              subjects.where((s) => s.groupId == g.id).toList(),
            );
    } else {
      weeklyTargetMinutes = groups
          .where((g) => !g.isArchived)
          .fold<int>(
            0,
            (sum, g) =>
                sum +
                AnalyticsAggregator.effectiveGroupWeeklyTargetMinutes(
                  g,
                  subjects.where((s) => s.groupId == g.id).toList(),
                ),
          );
    }

    final dayCount =
        rangeEndExclusive.difference(rangeStart).inDays.clamp(1, 366);
    final scaledTargetMinutes = filter.dateRange == AnalyticsDateRange.today
        ? prefs.dailyGoalMinutes
        : ((weeklyTargetMinutes * (dayCount / 7.0)).round());

    // 5. KPI 3: Current Streak (scoped)
    final streak = StreakCalculator.calculate(
      sessions: scopedSessions,
      dailyStreakMinMinutes: prefs.dailyStreakMinMinutes,
      weeklyAllowedRestDays: prefs.weeklyAllowedRestDays,
      nowLocal: now,
    );

    // 6. Heatmap map (52 weeks of daily totals in scopedSessions)
    final heatmapSecondsByDay = <DateTime, int>{};
    for (final s in scopedSessions) {
      final d = AnalyticsAggregator.startOfLocalDay(s.startLocal);
      heatmapSecondsByDay[d] = (heatmapSecondsByDay[d] ?? 0) + s.durationSeconds;
    }

    // 7. Breakdown series (Compare Groups vs Compare Subjects)
    final isComparingGroups =
        filter.effectiveCompareMode == AnalyticsCompareMode.groups;

    final totalsByEntity = <String, int>{};
    for (final s in rangeSessions) {
      final key = isComparingGroups ? s.groupId : s.subjectId;
      totalsByEntity[key] = (totalsByEntity[key] ?? 0) + s.durationSeconds;
    }

    final breakdownItems = <BreakdownSeriesItem>[];
    if (isComparingGroups) {
      final relevantGroups = groups.where((g) {
        if (activeGroupFilter != null && g.id != activeGroupFilter) return false;
        return !g.isArchived || (totalsByEntity[g.id] ?? 0) > 0;
      }).toList();

      for (final g in relevantGroups) {
        final logged = totalsByEntity[g.id] ?? 0;
        final baseTarget = AnalyticsAggregator.effectiveGroupWeeklyTargetMinutes(
          g,
          subjects.where((s) => s.groupId == g.id).toList(),
        );
        final target = filter.dateRange == AnalyticsDateRange.thisWeek
            ? baseTarget
            : (baseTarget * (dayCount / 7.0)).round();
        final share = rangeTotalSeconds > 0
            ? (logged / rangeTotalSeconds) * 100.0
            : 0.0;
        breakdownItems.add(
          BreakdownSeriesItem(
            id: g.id,
            label: g.name,
            color: g.color,
            loggedSeconds: logged,
            targetMinutes: target,
            sharePercent: share,
            isGroup: true,
          ),
        );
      }
    } else {
      final relevantSubjects = subjects.where((sub) {
        if (activeGroupFilter != null && sub.groupId != activeGroupFilter) {
          return false;
        }
        if (filter.scopeType == AnalyticsScopeType.subject &&
            filter.scopeId != null &&
            sub.id != filter.scopeId) {
          return false;
        }
        return !sub.isArchived || (totalsByEntity[sub.id] ?? 0) > 0;
      }).toList();

      for (final sub in relevantSubjects) {
        final logged = totalsByEntity[sub.id] ?? 0;
        final grp = groupsById[sub.groupId];
        final target = filter.dateRange == AnalyticsDateRange.thisWeek
            ? sub.weeklyTargetMinutes
            : (sub.weeklyTargetMinutes * (dayCount / 7.0)).round();
        final share = rangeTotalSeconds > 0
            ? (logged / rangeTotalSeconds) * 100.0
            : 0.0;
        breakdownItems.add(
          BreakdownSeriesItem(
            id: sub.id,
            label: sub.name,
            color: sub.resolvedColor(grp),
            loggedSeconds: logged,
            targetMinutes: target,
            sharePercent: share,
            isGroup: false,
          ),
        );
      }
    }

    breakdownItems.sort((a, b) => b.loggedSeconds.compareTo(a.loggedSeconds));
    final topEntity =
        breakdownItems.where((e) => e.loggedSeconds > 0).firstOrNull;

    // 8. Stacked Bar Buckets (Full range — never drops earlier days with data)
    final totalDays = rangeEndExclusive.difference(rangeStart).inDays.clamp(1, 3660);
    final dailyBuckets = <DailyBarBucket>[];

    if (totalDays > 31) {
      // Long Custom range (> 31 days): aggregate cleanly into 7-day weekly buckets
      var cursor = rangeStart;
      final weekRanges = <(DateTime, DateTime)>[];
      while (cursor.isBefore(rangeEndExclusive)) {
        final next = cursor.add(const Duration(days: 7));
        final end = next.isBefore(rangeEndExclusive) ? next : rangeEndExclusive;
        weekRanges.add((cursor, end));
        cursor = end;
      }

      final tickStep = math.max(1, (weekRanges.length / 7).ceil());
      for (var i = 0; i < weekRanges.length; i++) {
        final (bStart, bEndExclusive) = weekRanges[i];
        final bEndInclusive = bEndExclusive.subtract(const Duration(days: 1));
        final bucketSessions = rangeSessions.where((s) {
          final d = AnalyticsAggregator.startOfLocalDay(s.startLocal);
          return !d.isBefore(bStart) && d.isBefore(bEndExclusive);
        });
        final bucketTotals = <String, int>{};
        for (final s in bucketSessions) {
          final key = isComparingGroups ? s.groupId : s.subjectId;
          bucketTotals[key] = (bucketTotals[key] ?? 0) + s.durationSeconds;
        }
        final segments = <DailyBarSegment>[
          for (final item in breakdownItems)
            if ((bucketTotals[item.id] ?? 0) > 0)
              DailyBarSegment(
                entityId: item.id,
                label: item.label,
                color: item.color,
                seconds: bucketTotals[item.id]!,
                isGroup: item.isGroup,
              ),
        ];

        final showTick =
            i == 0 || i == weekRanges.length - 1 || i % tickStep == 0;
        dailyBuckets.add(
          DailyBarBucket(
            day: bStart,
            label: DateFormat('MMM d').format(bStart),
            tooltipLabel:
                '${DateFormat('MMM d').format(bStart)} – ${DateFormat('MMM d').format(bEndInclusive)}',
            showTick: showTick,
            segments: segments,
          ),
        );
      }
    } else {
      // Daily buckets covering the full selected range (Today, This Week, This Month, or Custom <= 31d)
      final barDays = List.generate(
        totalDays,
        (i) => rangeStart.add(Duration(days: i)),
      );

      for (var i = 0; i < barDays.length; i++) {
        final day = barDays[i];
        final daySessions = rangeSessions.where((s) {
          final d = AnalyticsAggregator.startOfLocalDay(s.startLocal);
          return d == day;
        });
        final dayTotals = <String, int>{};
        for (final s in daySessions) {
          final key = isComparingGroups ? s.groupId : s.subjectId;
          dayTotals[key] = (dayTotals[key] ?? 0) + s.durationSeconds;
        }

        final segments = <DailyBarSegment>[
          for (final item in breakdownItems)
            if ((dayTotals[item.id] ?? 0) > 0)
              DailyBarSegment(
                entityId: item.id,
                label: item.label,
                color: item.color,
                seconds: dayTotals[item.id]!,
                isGroup: item.isGroup,
              ),
        ];

        final bool showTick;
        final String label;
        if (filter.dateRange == AnalyticsDateRange.thisWeek) {
          showTick = true;
          label = DateFormat('EEE').format(day);
        } else if (filter.dateRange == AnalyticsDateRange.today) {
          showTick = true;
          label = DateFormat('EEE, MMM d').format(day);
        } else if (filter.dateRange == AnalyticsDateRange.thisMonth) {
          final isFirst = i == 0;
          final isLast = i == barDays.length - 1;
          // Clean non-overlapping ticks: Day 1, 5, 10, 15, 20, 25, and last day (avoiding 30+31 collision)
          showTick = isFirst ||
              isLast ||
              (day.day % 5 == 0 && (barDays.length - 1 - i) >= 3);
          label = DateFormat('MMM d').format(day);
        } else {
          final step = totalDays <= 10 ? 1 : (totalDays <= 20 ? 3 : 5);
          showTick = i == 0 ||
              i == barDays.length - 1 ||
              (i % step == 0 && (barDays.length - 1 - i) >= 2);
          label = DateFormat('MMM d').format(day);
        }

        dailyBuckets.add(
          DailyBarBucket(
            day: day,
            label: label,
            tooltipLabel: DateFormat('EEE, MMM d').format(day),
            showTick: showTick,
            segments: segments,
          ),
        );
      }
    }

    return AnalyticsDashboardData(
      todaySeconds: todaySeconds,
      todayDeltaVsAvgSeconds: todayDeltaVsAvgSeconds,
      rangeLabel: rangeLabel,
      rangeTotalSeconds: rangeTotalSeconds,
      rangeTargetMinutes: scaledTargetMinutes,
      streak: streak,
      topEntity: topEntity,
      heatmapSecondsByDay: heatmapSecondsByDay,
      dailyBuckets: dailyBuckets,
      breakdownItems: breakdownItems,
      legendItems: breakdownItems.take(6).toList(),
      isDrilledDown: filter.drillDownGroupId != null,
      isComparingGroups: isComparingGroups,
    );
  }

  /// Intensity level 0..4 for a daily duration on the 52-week consistency heatmap.
  static int heatmapIntensityLevel(int seconds) {
    if (seconds <= 0) return 0;
    final mins = seconds ~/ 60;
    if (mins < 45) return 1;
    if (mins < 105) return 2;
    if (mins < 180) return 3;
    return 4;
  }

  static Color heatmapCellColor(int level, {bool isDarkGlass = false}) {
    return switch (level) {
      0 => Colors.white.withValues(alpha: isDarkGlass ? 0.08 : 0.12),
      1 => GlassTokens.meshAqua.withValues(alpha: 0.34),
      2 => GlassTokens.meshAqua.withValues(alpha: 0.62),
      3 => Colors.white.withValues(alpha: 0.72),
      _ => Colors.white.withValues(alpha: 0.96),
    };
  }
}
