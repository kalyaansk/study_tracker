import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/providers/app_providers.dart';
import '../theme/fluid_mesh_background.dart';
import '../theme/glass_tokens.dart';
import 'app_shell_sidebar.dart';

/// Root persistent layout shell hosting the single Fluid Mesh backdrop
/// and the floating Liquid Glass sidebar across all 6 screens.
class AppShell extends ConsumerWidget {
  const AppShell({
    super.key,
    required this.currentPath,
    required this.child,
  });

  final String currentPath;
  final Widget child;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final themeMode = ref.watch(resolvedThemeModeProvider);
    final platformDark =
        MediaQuery.platformBrightnessOf(context) == Brightness.dark;
    final isDarkGlass = switch (themeMode) {
      AppGlassThemeMode.luminousGlass => false,
      AppGlassThemeMode.deepDarkGlass => true,
      AppGlassThemeMode.system => platformDark,
    };

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: FluidMeshBackground(
        isDarkGlass: isDarkGlass,
        child: LayoutBuilder(
          builder: (context, constraints) {
            final isCompact =
                constraints.maxWidth < GlassTokens.compactBreakpoint;
            return Padding(
              padding: const EdgeInsets.all(GlassTokens.viewportPadding),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  AppShellSidebar(
                    currentPath: currentPath,
                    isDarkGlass: isDarkGlass,
                    isCompact: isCompact,
                  ),
                  const SizedBox(width: GlassTokens.sidebarGap),
                  Expanded(child: child),
                ],
              ),
            );
          },
        ),
      ),
    );
  }
}
