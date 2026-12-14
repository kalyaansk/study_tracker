import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:study_tracker/core/providers/app_providers.dart';
import 'package:study_tracker/main.dart';

void main() {
  testWidgets(
      'All 6 screens render cleanly with Analytics drill-down and Settings controls',
      (WidgetTester tester) async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    await ensureLocalStorageSeeded(prefs);

    tester.view.physicalSize = const Size(1440, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          sharedPreferencesProvider.overrideWithValue(prefs),
        ],
        child: const StudyTrackerApp(),
      ),
    );
    await tester.pumpAndSettle();

    // 1. Focus screen
    expect(find.text('Study Tracker'), findsOneWidget);
    expect(find.text('DSA · College'), findsOneWidget);
    expect(find.text('00:50:00'), findsOneWidget);

    // 2. Groups & Subjects
    await tester.tap(find.text('Subjects'));
    await tester.pumpAndSettle();
    expect(find.text('Groups & Subjects'), findsOneWidget);
    expect(find.text('Active (4)'), findsOneWidget);

    // 3. History + Date filter menu + Log Manual Session modal
    await tester.tap(find.text('History'));
    await tester.pumpAndSettle();
    expect(find.text('Add Session'), findsOneWidget);
    await tester.tap(find.text('Date'));
    await tester.pumpAndSettle();
    expect(find.text('Select Date...'), findsOneWidget);
    await tester.tap(find.text('All Time'));
    await tester.pumpAndSettle();

    // 4. Calendar
    await tester.tap(find.text('Calendar'));
    await tester.pumpAndSettle();
    expect(find.text('Log Session'), findsOneWidget);

    // 5. Analytics + This Month + Group Drill-Down
    await tester.tap(find.text('Analytics'));
    await tester.pumpAndSettle();
    expect(find.text('Compare Groups'), findsOneWidget);
    expect(find.text('Yearly Consistency'), findsOneWidget);
    expect(find.text('Daily Study Volume'), findsOneWidget);
    expect(find.text('Group Breakdown & Goals'), findsOneWidget);

    // Switch to This Month and verify full-month ticks appear with no overflow
    await tester.tap(find.text('This Month'));
    await tester.pumpAndSettle();
    expect(find.text('This Month'), findsWidgets);

    // Switch back to This Week and drill down into Placements
    await tester.tap(find.text('This Week').first);
    await tester.pumpAndSettle();
    final placementsRow = find.text('Placements').last;
    await tester.ensureVisible(placementsRow);
    await tester.pumpAndSettle();
    await tester.tap(placementsRow);
    await tester.pumpAndSettle();
    expect(find.text('Group: Placements'), findsOneWidget);
    expect(find.text('Subject Breakdown & Goals'), findsOneWidget);

    // 6. Settings + Appearance toggle + Local Storage card
    await tester.tap(find.byTooltip('Settings'));
    await tester.pumpAndSettle();
    expect(find.text('Appearance'), findsOneWidget);
    expect(find.text('Daily Goals & Streak Rules'), findsOneWidget);
    expect(find.text('Pomodoro Timer Intervals'), findsOneWidget);
    expect(find.text('Local Storage & Backup'), findsOneWidget);
    expect(find.text('Export JSON'), findsOneWidget);
    expect(find.text('Clear / Start Fresh'), findsOneWidget);

    await tester.tap(find.text('Deep Dark Glass'));
    await tester.pumpAndSettle();
    expect(find.text('Preferences saved'), findsOneWidget);
  });
}
