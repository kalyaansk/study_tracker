import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../features/analytics/analytics_screen.dart';
import '../features/calendar/calendar_screen.dart';
import '../features/focus/focus_screen.dart';
import '../features/history/history_screen.dart';
import '../features/settings/settings_screen.dart';
import '../features/subjects/subjects_screen.dart';
import 'shell/app_shell.dart';
import 'theme/glass_tokens.dart';

/// Fast 160ms content fade inside the persistent GoRouter shell so FluidMeshBackground
/// and AppShellSidebar remain completely static with zero flicker.
CustomTransitionPage<void> _glassRoutePage(
  GoRouterState state,
  Widget child,
) {
  return CustomTransitionPage<void>(
    key: state.pageKey,
    child: child,
    transitionDuration: const Duration(milliseconds: 160),
    reverseTransitionDuration: const Duration(milliseconds: 120),
    transitionsBuilder: (context, animation, secondaryAnimation, child) {
      return FadeTransition(
        opacity: CurvedAnimation(
          parent: animation,
          curve: GlassTokens.curveStandard,
        ),
        child: child,
      );
    },
  );
}

final appRouterProvider = Provider<GoRouter>((ref) {
  return GoRouter(
    initialLocation: '/focus',
    routes: [
      ShellRoute(
        builder: (context, state, child) {
          return AppShell(
            currentPath: state.uri.path,
            child: child,
          );
        },
        routes: [
          GoRoute(
            path: '/focus',
            pageBuilder: (context, state) =>
                _glassRoutePage(state, const FocusScreen()),
          ),
          GoRoute(
            path: '/calendar',
            pageBuilder: (context, state) =>
                _glassRoutePage(state, const CalendarScreen()),
          ),
          GoRoute(
            path: '/analytics',
            pageBuilder: (context, state) =>
                _glassRoutePage(state, const AnalyticsScreen()),
          ),
          GoRoute(
            path: '/history',
            pageBuilder: (context, state) =>
                _glassRoutePage(state, const HistoryScreen()),
          ),
          GoRoute(
            path: '/subjects',
            pageBuilder: (context, state) =>
                _glassRoutePage(state, const SubjectsScreen()),
          ),
          GoRoute(
            path: '/settings',
            pageBuilder: (context, state) =>
                _glassRoutePage(state, const SettingsScreen()),
          ),
        ],
      ),
    ],
  );
});
