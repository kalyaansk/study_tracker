import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import 'glass_tokens.dart';

extension GlassTextStyleX on TextStyle {
  /// Enforces mandatory `tabular-nums` so timers, counters, and durations never jitter.
  TextStyle get tabular => copyWith(
        fontFeatures: const [FontFeature.tabularFigures()],
      );

  /// Applies Stitch's subtle ambient contrast shadow over the luminous coral-teal canvas.
  TextStyle get withLuminousShadow => copyWith(
        shadows: const [GlassTokens.luminousTextShadow],
      );
}

/// Canonical Inter typography scale synced directly from Stitch's design system.
abstract final class AppTypography {
  static const List<String> _fallback = [
    '-apple-system',
    'SF Pro Display',
    'BlinkMacSystemFont',
    'sans-serif',
  ];

  static TextStyle _base({
    required double fontSize,
    required FontWeight fontWeight,
    required double height,
    double letterSpacing = 0,
    Color color = GlassTokens.textPrimary,
    bool shadow = true,
    bool tabular = false,
  }) {
    return GoogleFonts.inter(
      fontSize: fontSize,
      fontWeight: fontWeight,
      height: height,
      letterSpacing: letterSpacing,
      color: color,
      shadows: shadow ? const [GlassTokens.luminousTextShadow] : null,
      fontFeatures: tabular ? const [FontFeature.tabularFigures()] : null,
    ).copyWith(fontFamilyFallback: _fallback);
  }

  static TextStyle get displayXl => _base(
        fontSize: 64,
        fontWeight: FontWeight.w600,
        height: 72 / 64,
        letterSpacing: -1.5,
        tabular: true,
      );

  static TextStyle get displayLg => _base(
        fontSize: 40,
        fontWeight: FontWeight.w600,
        height: 46 / 40,
        letterSpacing: -1.0,
        tabular: true,
      );

  static TextStyle get headlineLg => _base(
        fontSize: 24,
        fontWeight: FontWeight.w600,
        height: 30 / 24,
        letterSpacing: -0.4,
      );

  static TextStyle get headlineMd => _base(
        fontSize: 20,
        fontWeight: FontWeight.w600,
        height: 26 / 20,
        letterSpacing: -0.25,
      );

  static TextStyle get titleLg => _base(
        fontSize: 16,
        fontWeight: FontWeight.w600,
        height: 22 / 16,
        letterSpacing: -0.15,
      );

  static TextStyle get titleMd => _base(
        fontSize: 14,
        fontWeight: FontWeight.w500,
        height: 20 / 14,
      );

  static TextStyle get bodyLg => _base(
        fontSize: 15,
        fontWeight: FontWeight.w400,
        height: 22 / 15,
      );

  static TextStyle get bodyMd => _base(
        fontSize: 14,
        fontWeight: FontWeight.w400,
        height: 20 / 14,
      );

  static TextStyle get bodySm => _base(
        fontSize: 13,
        fontWeight: FontWeight.w400,
        height: 18 / 13,
        color: GlassTokens.textSecondary,
      );

  static TextStyle get labelLg => _base(
        fontSize: 14,
        fontWeight: FontWeight.w500,
        height: 18 / 14,
      );

  static TextStyle get labelMd => _base(
        fontSize: 12,
        fontWeight: FontWeight.w500,
        height: 16 / 12,
        letterSpacing: 0.2,
        color: GlassTokens.textSecondary,
      );

  static TextStyle get labelSm => _base(
        fontSize: 12,
        fontWeight: FontWeight.w600,
        height: 16 / 12,
        letterSpacing: 0.6,
        color: GlassTokens.textSecondary,
      );
}

abstract final class AppTheme {
  static ThemeData buildTheme({bool isDarkGlass = false}) {
    final baseTextTheme = GoogleFonts.interTextTheme(
      ThemeData.dark().textTheme,
    ).apply(
      bodyColor: GlassTokens.textPrimary,
      displayColor: GlassTokens.textPrimary,
    );

    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.dark,
      scaffoldBackgroundColor: Colors.transparent,
      canvasColor: isDarkGlass
          ? GlassTokens.darkMeshBase
          : GlassTokens.meshTealDeep,
      colorScheme: ColorScheme.dark(
        primary: GlassTokens.meshAqua,
        onPrimary: const Color(0xFF08333C),
        secondary: GlassTokens.meshPeach,
        onSecondary: const Color(0xFF3D120D),
        surface: isDarkGlass
            ? GlassTokens.darkMeshBase
            : GlassTokens.meshTealOcean,
        onSurface: GlassTokens.textPrimary,
        error: GlassTokens.danger,
        onError: GlassTokens.textPrimary,
        outline: Colors.white.withValues(alpha: 0.4),
      ),
      textTheme: baseTextTheme,
      textSelectionTheme: TextSelectionThemeData(
        cursorColor: GlassTokens.textPrimary,
        selectionColor: GlassTokens.meshAqua.withValues(alpha: 0.35),
        selectionHandleColor: GlassTokens.textPrimary,
      ),
      iconTheme: const IconThemeData(
        color: GlassTokens.textPrimary,
        size: 18,
      ),
      tooltipTheme: TooltipThemeData(
        decoration: BoxDecoration(
          color: GlassTokens.glassTealMid.withValues(alpha: 0.92),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: Colors.white.withValues(alpha: 0.32)),
        ),
        textStyle: AppTypography.labelMd.copyWith(color: GlassTokens.textPrimary),
      ),
      scrollbarTheme: ScrollbarThemeData(
        thumbColor: WidgetStatePropertyAll(
          Colors.white.withValues(alpha: 0.24),
        ),
        radius: const Radius.circular(999),
        thickness: const WidgetStatePropertyAll(6),
      ),
    );
  }
}
