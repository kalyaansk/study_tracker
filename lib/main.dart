import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'app/router.dart';
import 'app/theme/app_theme.dart';
import 'app/theme/fluid_mesh_background.dart';
import 'app/theme/glass_container.dart';
import 'app/theme/glass_pill_button.dart';
import 'app/theme/glass_tokens.dart';
import 'core/providers/app_providers.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  debugPrint('[StudyTracker] Startup 1/4: WidgetsFlutterBinding initialized');

  try {
    debugPrint('[StudyTracker] Startup 2/4: Loading SharedPreferences...');
    final prefs = await SharedPreferences.getInstance().timeout(
      const Duration(seconds: 5),
      onTimeout: () => throw TimeoutException(
        'Timed out waiting for browser local storage (SharedPreferences).',
      ),
    );

    debugPrint('[StudyTracker] Startup 3/4: Verifying / seeding local storage...');
    await ensureLocalStorageSeeded(prefs).timeout(
      const Duration(seconds: 5),
      onTimeout: () => throw TimeoutException(
        'Timed out seeding initial local storage data.',
      ),
    );

    debugPrint('[StudyTracker] Startup 4/4: Mounting StudyTrackerApp');
    runApp(
      ProviderScope(
        overrides: [
          sharedPreferencesProvider.overrideWithValue(prefs),
        ],
        child: const StudyTrackerApp(),
      ),
    );
  } catch (error, stackTrace) {
    debugPrint('[StudyTracker] Startup ERROR: $error\n$stackTrace');
    runApp(
      _StartupFallbackApp(
        errorMessage: error.toString(),
      ),
    );
  }
}

class StudyTrackerApp extends ConsumerWidget {
  const StudyTrackerApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final router = ref.watch(appRouterProvider);
    final themeMode = ref.watch(resolvedThemeModeProvider);
    final isDarkGlass = themeMode == AppGlassThemeMode.deepDarkGlass;

    return MaterialApp.router(
      title: 'Study Tracker',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.buildTheme(isDarkGlass: isDarkGlass),
      routerConfig: router,
    );
  }
}

/// Guaranteed fallback UI so startup errors never hang silently on web/index.html.
class _StartupFallbackApp extends StatelessWidget {
  const _StartupFallbackApp({required this.errorMessage});

  final String errorMessage;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Study Tracker',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.buildTheme(),
      home: Scaffold(
        backgroundColor: Colors.transparent,
        body: FluidMeshBackground(
          child: Center(
            child: GlassContainer(
              preset: GlassSurfacePreset.modal,
              width: 520,
              padding: const EdgeInsets.all(28),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Unable to initialize local storage',
                    style: AppTypography.headlineMd,
                  ),
                  const SizedBox(height: 12),
                  Text(
                    errorMessage,
                    style: AppTypography.bodySm.copyWith(
                      color: GlassTokens.danger,
                    ),
                  ),
                  const SizedBox(height: 20),
                  GlassPillButton(
                    label: 'Retry Startup',
                    variant: GlassButtonVariant.primary,
                    onPressed: () {
                      main();
                    },
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
