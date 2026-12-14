import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:study_tracker/core/models/active_timer_state.dart';
import 'package:study_tracker/core/models/study_session.dart';
import 'package:study_tracker/core/models/user_preferences.dart';
import 'package:study_tracker/core/providers/app_providers.dart';
import 'package:study_tracker/core/seed/demo_seed_data.dart';
import 'package:study_tracker/core/services/analytics_aggregator.dart';
import 'package:study_tracker/core/services/duration_formatter.dart';
import 'package:study_tracker/core/services/midnight_session_splitter.dart';
import 'package:study_tracker/core/services/overlap_validator.dart';
import 'package:study_tracker/core/services/streak_calculator.dart';
import 'package:study_tracker/core/services/timer_engine.dart';
import 'package:study_tracker/core/storage/local_json_store.dart';
import 'package:study_tracker/features/analytics/analytics_dashboard_engine.dart';

void main() {
  group('TimerEngine (timestamp-based accuracy)', () {
    test('computes elapsed seconds excluding accumulated pause time', () {
      final started = DateTime.utc(2026, 12, 12, 10, 0, 0);
      final now = DateTime.utc(2026, 12, 12, 10, 45, 0);
      final state = ActiveTimerState(
        isRunning: true,
        isPaused: false,
        mode: TimerMode.pomodoro,
        subjectId: 'sub_dsa',
        startedAtUtc: started,
        accumulatedPausedSeconds: 300, // 5 min paused
        targetDurationSeconds: 3000, // 50 min target
      );

      expect(TimerEngine.computeElapsedSeconds(state, now), 2400); // 40 min
      expect(TimerEngine.computeDisplaySeconds(state, now), 600); // 10 min left
      expect(TimerEngine.computeProgress(state, now), closeTo(0.8, 0.001));
    });

    test('freezes elapsed seconds at pausedAtUtc when paused', () {
      final started = DateTime.utc(2026, 12, 12, 10, 0, 0);
      final paused = DateTime.utc(2026, 12, 12, 10, 20, 0);
      final muchLater = DateTime.utc(2026, 12, 12, 12, 0, 0);
      final state = ActiveTimerState(
        isRunning: false,
        isPaused: true,
        mode: TimerMode.stopwatch,
        subjectId: 'sub_dsa',
        startedAtUtc: started,
        pausedAtUtc: paused,
      );

      expect(TimerEngine.computeElapsedSeconds(state, muchLater), 1200);
      expect(TimerEngine.computeDisplaySeconds(state, muchLater), 1200);
    });

    test('enforces minimum 60-second valid session rule', () {
      expect(TimerEngine.isValidSessionDuration(59), isFalse);
      expect(TimerEngine.isValidSessionDuration(60), isTrue);
    });

    test('detects >95s sleep gap without triggering on 60s background tab throttle', () {
      final lastBeat = DateTime.utc(2026, 12, 14, 10, 0, 0);
      expect(
        TimerEngine.isSleepGapExceeded(
          lastBeat,
          lastBeat.add(const Duration(seconds: 60)),
        ),
        isFalse,
      );
      expect(
        TimerEngine.isSleepGapExceeded(
          lastBeat,
          lastBeat.add(const Duration(seconds: 95)),
        ),
        isFalse,
      );
      expect(
        TimerEngine.isSleepGapExceeded(
          lastBeat,
          lastBeat.add(const Duration(seconds: 96)),
        ),
        isTrue,
      );
    });

    test('pauseWithRollback rolls elapsed time back to last awake heartbeat', () {
      final started = DateTime.utc(2026, 12, 14, 10, 0, 0);
      final lastBeat = DateTime.utc(2026, 12, 14, 10, 12, 0); // 12m studied
      final wokeUp = DateTime.utc(2026, 12, 14, 11, 30, 0); // 1h 18m asleep

      final running = ActiveTimerState(
        isRunning: true,
        isPaused: false,
        mode: TimerMode.stopwatch,
        subjectId: 'sub_dsa',
        startedAtUtc: started,
        lastHeartbeatUtc: lastBeat,
      );

      final rolledBack = TimerEngine.pauseWithRollback(running, lastBeat);
      expect(rolledBack.isRunning, isFalse);
      expect(rolledBack.isPaused, isTrue);
      expect(rolledBack.pausedAtUtc, lastBeat);
      // Even 1h 18m later after waking up, elapsed time stays exactly 12m (720s)
      expect(TimerEngine.computeElapsedSeconds(rolledBack, wokeUp), 720);
    });

    test('ActiveTimerController auto-pauses and rolls back on >95s sleep gap when enabled', () async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      await ensureLocalStorageSeeded(prefs);

      final container = ProviderContainer(
        overrides: [sharedPreferencesProvider.overrideWithValue(prefs)],
      );
      addTearDown(container.dispose);

      // Enable autoPauseOnLockOrSleep
      final currentPrefs = container.read(preferencesProvider);
      await container.read(preferencesProvider.notifier).update(
            currentPrefs.copyWith(autoPauseOnLockOrSleep: true),
          );

      final controller = container.read(activeTimerProvider.notifier);
      await controller.start();

      final startedAt = container.read(activeTimerProvider).timer.startedAtUtc!;
      // Normal heartbeat 20s later (stays running)
      final beat1 = startedAt.add(const Duration(seconds: 20));
      controller.handleHeartbeatTick(beat1);
      expect(container.read(activeTimerProvider).timer.isRunning, isTrue);

      // Normal Chrome background-tab throttle 65s later (<= 95s, stays running)
      final beat2 = beat1.add(const Duration(seconds: 65));
      controller.handleHeartbeatTick(beat2);
      expect(container.read(activeTimerProvider).timer.isRunning, isTrue);

      // Laptop sleep for 20 minutes (> 95s -> auto-pauses and rolls back to beat2)
      final afterSleep = beat2.add(const Duration(minutes: 20));
      controller.handleHeartbeatTick(afterSleep);
      await Future<void>.delayed(const Duration(milliseconds: 20));

      final afterState = container.read(activeTimerProvider);
      expect(afterState.timer.isRunning, isFalse);
      expect(afterState.timer.isPaused, isTrue);
      expect(afterState.timer.pausedAtUtc, beat2);
      expect(
        TimerEngine.computeElapsedSeconds(afterState.timer, afterSleep),
        85, // 20s + 65s — zero sleep time counted!
      );
      expect(
        afterState.autoPauseNotice,
        'Timer auto-paused while Mac was locked or asleep',
      );
    });
  });

  group('MidnightSessionSplitter', () {
    test('splits a midnight-crossing session into two linked daily slices', () {
      final startLocal = DateTime(2026, 12, 11, 23, 30);
      final endLocal = DateTime(2026, 12, 12, 0, 45);
      final session = StudySession(
        id: 'ses_cross',
        subjectId: 'sub_dsa',
        groupId: 'grp_college',
        startTimeUtc: startLocal.toUtc(),
        endTimeUtc: endLocal.toUtc(),
        durationSeconds: 75 * 60,
        createdAtUtc: endLocal.toUtc(),
        updatedAtUtc: endLocal.toUtc(),
      );

      final slices = MidnightSessionSplitter.splitIfCrossesMidnight(session);
      expect(slices.length, 2);
      expect(slices[0].durationSeconds, 30 * 60);
      expect(slices[1].durationSeconds, 45 * 60);
      expect(slices[0].splitParentId, 'ses_cross');
      expect(slices[1].splitParentId, 'ses_cross');
      expect(slices[0].startLocal.day, 11);
      expect(slices[1].startLocal.day, 12);
    });

    test('keeps same-day sessions unsplit', () {
      final startLocal = DateTime(2026, 12, 12, 9, 0);
      final endLocal = DateTime(2026, 12, 12, 10, 30);
      final session = StudySession(
        id: 'ses_same',
        subjectId: 'sub_dsa',
        groupId: 'grp_college',
        startTimeUtc: startLocal.toUtc(),
        endTimeUtc: endLocal.toUtc(),
        durationSeconds: 90 * 60,
        createdAtUtc: endLocal.toUtc(),
        updatedAtUtc: endLocal.toUtc(),
      );

      final slices = MidnightSessionSplitter.splitIfCrossesMidnight(session);
      expect(slices.length, 1);
      expect(slices.first.id, 'ses_same');
    });
  });

  group('OverlapValidator', () {
    test('detects overlapping ranges and allows adjacent ranges', () {
      final existing = [
        StudySession(
          id: 's1',
          subjectId: 'sub_dsa',
          groupId: 'grp_college',
          startTimeUtc: DateTime.utc(2026, 12, 12, 10, 0),
          endTimeUtc: DateTime.utc(2026, 12, 12, 11, 0),
          durationSeconds: 3600,
          createdAtUtc: DateTime.utc(2026, 12, 12, 11, 0),
          updatedAtUtc: DateTime.utc(2026, 12, 12, 11, 0),
        ),
      ];

      // Overlapping
      final conflict = OverlapValidator.findOverlap(
        proposedStartUtc: DateTime.utc(2026, 12, 12, 10, 30),
        proposedEndUtc: DateTime.utc(2026, 12, 12, 11, 30),
        existingSessions: existing,
      );
      expect(conflict?.id, 's1');

      // Adjacent (allowed)
      final adjacent = OverlapValidator.findOverlap(
        proposedStartUtc: DateTime.utc(2026, 12, 12, 11, 0),
        proposedEndUtc: DateTime.utc(2026, 12, 12, 12, 0),
        existingSessions: existing,
      );
      expect(adjacent, isNull);

      // Self-edit ignored
      final selfEdit = OverlapValidator.findOverlap(
        proposedStartUtc: DateTime.utc(2026, 12, 12, 10, 15),
        proposedEndUtc: DateTime.utc(2026, 12, 12, 11, 15),
        existingSessions: existing,
        ignoreSessionId: 's1',
      );
      expect(selfEdit, isNull);
    });
  });

  group('StreakCalculator (with Monday-reset weekly rest days)', () {
    StudySession sessionOn(DateTime localDay, int minutes) {
      final start = DateTime(localDay.year, localDay.month, localDay.day, 10);
      final end = start.add(Duration(minutes: minutes));
      return StudySession(
        id: 's_${localDay.toIso8601String()}',
        subjectId: 'sub_dsa',
        groupId: 'grp_college',
        startTimeUtc: start.toUtc(),
        endTimeUtc: end.toUtc(),
        durationSeconds: minutes * 60,
        createdAtUtc: end.toUtc(),
        updatedAtUtc: end.toUtc(),
      );
    }

    test('preserves streak across 1 allowed rest day in the week', () {
      // Saturday Dec 12, 2026; skipped Thursday Dec 10 (1 rest day)
      final today = DateTime(2026, 12, 12, 18, 0);
      final sessions = [
        sessionOn(DateTime(2026, 12, 12), 60),
        sessionOn(DateTime(2026, 12, 11), 60),
        // Dec 10 missed -> 1 rest day applied
        sessionOn(DateTime(2026, 12, 9), 60),
        sessionOn(DateTime(2026, 12, 8), 60),
      ];

      final summary = StreakCalculator.calculate(
        sessions: sessions,
        dailyStreakMinMinutes: 30,
        weeklyAllowedRestDays: 1,
        nowLocal: today,
      );

      expect(summary.currentStreakDays, 4);
      expect(summary.restDaysUsedThisWeek, 1);
      expect(summary.restDaysRemainingThisWeek, 0);
      expect(summary.todayMetMinimum, isTrue);
    });
  });

  group('AnalyticsAggregator & LocalJsonStore Backup', () {
    test('rolls up group totals without double-counting', () {
      final seed = buildStitchDemoSeed(nowLocal: DateTime(2026, 12, 12, 17, 0));
      final todaySecs = AnalyticsAggregator.totalSecondsForDay(
        seed.sessions,
        DateTime(2026, 12, 12),
      );
      // 80 + 65 + 50 + 25 = 220 minutes = 3h 40m
      expect(todaySecs, 220 * 60);
      expect(DurationFormatter.formatHuman(todaySecs), '3h 40m');
    });

    test('exports, clears, and imports JSON backup cleanly', () async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      final store = LocalJsonStore(prefs);
      final seed = buildStitchDemoSeed();

      await store.writeJsonList(
        LocalJsonStore.keyGroups,
        seed.groups.map((e) => e.toJson()).toList(),
      );
      await store.writeJsonList(
        LocalJsonStore.keySubjects,
        seed.subjects.map((e) => e.toJson()).toList(),
      );
      await store.writeJsonList(
        LocalJsonStore.keySessions,
        seed.sessions.map((e) => e.toJson()).toList(),
      );
      await store.markInitialized(seededDemoData: true);

      final exported = await store.exportBackupJson();
      await store.clearAllData();
      expect(store.readJsonList(LocalJsonStore.keyGroups), isEmpty);
      expect(store.hasInitialized, isTrue);

      final summary = await store.importBackupJson(exported);
      expect(summary.groupCount, seed.groups.length);
      expect(summary.subjectCount, seed.subjects.length);
      expect(summary.sessionCount, seed.sessions.length);
    });
  });

  group('AnalyticsDashboardEngine (This Month & Long Custom Ranges)', () {
    test('This Month renders all 31 days of December with non-zero bars for Dec 1-12', () {
      final now = DateTime(2026, 12, 12, 18, 0);
      final seed = buildStitchDemoSeed(nowLocal: now);

      final data = AnalyticsDashboardEngine.compute(
        groups: seed.groups,
        subjects: seed.subjects,
        sessions: seed.sessions,
        prefs: const UserPreferences(),
        filter: const AnalyticsFilterState(
          dateRange: AnalyticsDateRange.thisMonth,
        ),
        nowLocal: now,
      );

      // Full month of December = 31 buckets (Dec 1 .. Dec 31)
      expect(data.dailyBuckets.length, 31);
      expect(data.dailyBuckets.first.day, DateTime(2026, 12, 1));
      expect(data.dailyBuckets.last.day, DateTime(2026, 12, 31));

      // Dec 1–12 all have seeded sessions -> non-zero buckets
      final dec1To12 = data.dailyBuckets.sublist(0, 12);
      final nonZeroCount = dec1To12.where((b) => b.totalSeconds > 0).length;
      expect(nonZeroCount, 12);

      // Bar sum equals range total exactly (no dropped days)
      final barSum = data.dailyBuckets.fold<int>(0, (s, b) => s + b.totalSeconds);
      expect(barSum, data.rangeTotalSeconds);
      expect(barSum, greaterThan(0));
    });

    test('Long Custom range (> 31 days) aggregates into weekly buckets without dropping data', () {
      final now = DateTime(2026, 12, 12, 18, 0);
      final seed = buildStitchDemoSeed(nowLocal: now);

      final data = AnalyticsDashboardEngine.compute(
        groups: seed.groups,
        subjects: seed.subjects,
        sessions: seed.sessions,
        prefs: const UserPreferences(),
        filter: AnalyticsFilterState(
          dateRange: AnalyticsDateRange.custom,
          customStart: DateTime(2026, 10, 1),
          customEnd: DateTime(2026, 12, 12),
        ),
        nowLocal: now,
      );

      // 73 days -> 11 weekly buckets
      expect(data.dailyBuckets.length, 11);
      final barSum = data.dailyBuckets.fold<int>(0, (s, b) => s + b.totalSeconds);
      expect(barSum, data.rangeTotalSeconds);
      expect(barSum, greaterThan(0));
    });
  });
}
