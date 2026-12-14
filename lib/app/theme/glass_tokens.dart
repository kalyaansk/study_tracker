import 'package:flutter/material.dart';

/// Supported appearance presets (synced with Stitch Settings Screen 6).
enum AppGlassThemeMode {
  luminousGlass,
  deepDarkGlass,
  system,
}

/// Visual surface levels matching the approved Stitch Liquid Glass hierarchy.
enum GlassSurfacePreset {
  sidebar,
  hero,
  card,
  modal,
  pill,
  activeLens,
  buttonPrimary,
  buttonSecondary,
  input,
}

/// Approved Google Stitch tokens for Study Tracker (Luminous Liquid Glass).
abstract final class GlassTokens {
  // Fluid Silk Mesh Backdrop — Luminous Glass
  static const Color meshTealDeep = Color(0xFF0B4A56);
  static const Color meshTealOcean = Color(0xFF0E5A68);
  static const Color meshTealMid = Color(0xFF146872);
  static const Color meshTealBright = Color(0xFF2B8D98);
  static const Color meshCoral = Color(0xFFE86A5C);
  static const Color meshPeach = Color(0xFFF5A398);
  static const Color meshAqua = Color(0xFF6CCBD4);
  static const Color meshMist = Color(0xFFEDF5F7);

  // Deep Dark Glass Backdrop Palette
  static const Color darkMeshBase = Color(0xFF070C14);
  static const Color darkMeshSlate = Color(0xFF111C2E);
  static const Color darkMeshIndigo = Color(0xFF1E3A5F);
  static const Color darkMeshTeal = Color(0xFF0F3E4B);
  static const Color darkMeshCoralAccent = Color(0xFF5C2836);

  // Glass Fill Base Colors (Deep Ocean-Teal Tint from Stitch)
  static const Color glassTealTop = Color(0xFF0E4854);
  static const Color glassTealMid = Color(0xFF0B3A44);
  static const Color darkGlassTop = Color(0xFF0F1B2B);
  static const Color darkGlassMid = Color(0xFF09121F);

  // Group & Semantic Accent Colors (Synced with Stitch)
  static const Color groupCollege = Color(0xFF38BDF8); // Sky Blue
  static const Color groupPlacements = Color(0xFF34D399); // Mint Emerald
  static const Color groupGate = Color(0xFFFBBF24); // Warm Gold
  static const Color groupProjects = Color(0xFFC084FC); // Soft Lavender (Stitch)

  static const Color success = Color(0xFF34D399);
  static const Color warning = Color(0xFFFBBF24);
  static const Color danger = Color(0xFFFB7185);

  // Text & Contrast Tokens
  static const Color textPrimary = Color(0xFFFFFFFF);
  static const Color textSecondary = Color(0xD6E6F4F6); // ~84% icy white
  static const Color textMuted = Color(0x94FFFFFF); // ~58% white
  static const Color divider = Color(0x47FFFFFF); // ~28% white

  static const Shadow luminousTextShadow = Shadow(
    color: Color(0x57082D36),
    offset: Offset(0, 1),
    blurRadius: 10,
  );

  // Corner Radii (Continuous Curved Geometry)
  static const double radiusSm = 8;
  static const double radiusRow = 12;
  static const double radiusDefault = 16;
  static const double radiusMd = 20;
  static const double radiusLg = 24;
  static const double radiusSidebar = 28;
  static const double radiusXl = 32;
  static const double radiusHero = 36;
  static const double radiusPill = 9999;

  // Spacing & Layout Grid (Desktop Web V1)
  static const double spaceXs = 4;
  static const double spaceSm = 8;
  static const double spaceMd = 16;
  static const double spaceLg = 24;
  static const double spaceXl = 32;

  static const double viewportPadding = 20;
  static const double sidebarWidth = 240;
  static const double sidebarCollapsedWidth = 76;
  static const double sidebarGap = 20;
  static const double compactBreakpoint = 1024;

  // Motion Durations (Stitch Baseline)
  static const Duration durationStateChange = Duration(milliseconds: 150);
  static const Duration durationSurfaceEnter = Duration(milliseconds: 280);
  static const Duration durationSurfaceExit = Duration(milliseconds: 180);
  static const Curve curveStandard = Curves.easeOutCubic;

  /// Resolves the calibrated CanvasKit glass specification for a preset.
  static GlassSurfaceSpec specFor(
    GlassSurfacePreset preset, {
    bool isDarkGlass = false,
  }) {
    final topBase = isDarkGlass ? darkGlassTop : glassTealTop;
    final midBase = isDarkGlass ? darkGlassMid : glassTealMid;
    final shadowBase = isDarkGlass
        ? const Color(0xFF04080F)
        : const Color(0xFF0E5A68);

    switch (preset) {
      case GlassSurfacePreset.sidebar:
        return GlassSurfaceSpec(
          blurSigma: 22,
          borderRadius: radiusSidebar,
          gradient: LinearGradient(
            begin: const Alignment(-0.7, -1.0),
            end: const Alignment(0.7, 1.0),
            colors: [
              topBase.withValues(alpha: isDarkGlass ? 0.56 : 0.42),
              midBase.withValues(alpha: isDarkGlass ? 0.46 : 0.34),
              topBase.withValues(alpha: isDarkGlass ? 0.52 : 0.40),
            ],
            stops: const [0.0, 0.55, 1.0],
          ),
          topLeftRimAlpha: isDarkGlass ? 0.38 : 0.62,
          bottomRightRimAlpha: isDarkGlass ? 0.14 : 0.24,
          innerTopHighlightAlpha: isDarkGlass ? 0.28 : 0.48,
          shadowColor: shadowBase.withValues(alpha: isDarkGlass ? 0.34 : 0.20),
          shadowBlur: 44,
          shadowOffset: const Offset(0, 18),
        );
      case GlassSurfacePreset.hero:
        return GlassSurfaceSpec(
          blurSigma: 26,
          borderRadius: radiusHero,
          gradient: LinearGradient(
            begin: const Alignment(-0.8, -1.0),
            end: const Alignment(0.8, 1.0),
            colors: [
              topBase.withValues(alpha: isDarkGlass ? 0.52 : 0.34),
              midBase.withValues(alpha: isDarkGlass ? 0.44 : 0.28),
              topBase.withValues(alpha: isDarkGlass ? 0.50 : 0.34),
            ],
            stops: const [0.0, 0.52, 1.0],
          ),
          topLeftRimAlpha: isDarkGlass ? 0.44 : 0.68,
          bottomRightRimAlpha: isDarkGlass ? 0.16 : 0.26,
          innerTopHighlightAlpha: isDarkGlass ? 0.34 : 0.56,
          shadowColor: shadowBase.withValues(alpha: isDarkGlass ? 0.36 : 0.20),
          shadowBlur: 54,
          shadowOffset: const Offset(0, 22),
        );
      case GlassSurfacePreset.card:
        return GlassSurfaceSpec(
          blurSigma: 20,
          borderRadius: radiusLg,
          gradient: LinearGradient(
            begin: const Alignment(-0.7, -1.0),
            end: const Alignment(0.7, 1.0),
            colors: [
              topBase.withValues(alpha: isDarkGlass ? 0.54 : 0.40),
              midBase.withValues(alpha: isDarkGlass ? 0.46 : 0.34),
              topBase.withValues(alpha: isDarkGlass ? 0.52 : 0.38),
            ],
            stops: const [0.0, 0.52, 1.0],
          ),
          topLeftRimAlpha: isDarkGlass ? 0.36 : 0.62,
          bottomRightRimAlpha: isDarkGlass ? 0.14 : 0.24,
          innerTopHighlightAlpha: isDarkGlass ? 0.26 : 0.48,
          shadowColor: shadowBase.withValues(alpha: isDarkGlass ? 0.32 : 0.18),
          shadowBlur: 40,
          shadowOffset: const Offset(0, 16),
        );
      case GlassSurfacePreset.modal:
        return GlassSurfaceSpec(
          blurSigma: 28,
          borderRadius: radiusSidebar,
          gradient: LinearGradient(
            begin: const Alignment(-0.7, -1.0),
            end: const Alignment(0.7, 1.0),
            colors: [
              midBase.withValues(alpha: isDarkGlass ? 0.78 : 0.64),
              topBase.withValues(alpha: isDarkGlass ? 0.72 : 0.56),
            ],
          ),
          topLeftRimAlpha: isDarkGlass ? 0.48 : 0.72,
          bottomRightRimAlpha: isDarkGlass ? 0.18 : 0.28,
          innerTopHighlightAlpha: isDarkGlass ? 0.34 : 0.54,
          shadowColor: shadowBase.withValues(alpha: isDarkGlass ? 0.46 : 0.28),
          shadowBlur: 56,
          shadowOffset: const Offset(0, 24),
        );
      case GlassSurfacePreset.pill:
        return GlassSurfaceSpec(
          blurSigma: 18,
          borderRadius: radiusPill,
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              midBase.withValues(alpha: isDarkGlass ? 0.58 : 0.42),
              midBase.withValues(alpha: isDarkGlass ? 0.62 : 0.46),
            ],
          ),
          topLeftRimAlpha: isDarkGlass ? 0.34 : 0.56,
          bottomRightRimAlpha: isDarkGlass ? 0.14 : 0.24,
          innerTopHighlightAlpha: isDarkGlass ? 0.24 : 0.42,
          shadowColor: shadowBase.withValues(alpha: isDarkGlass ? 0.26 : 0.14),
          shadowBlur: 22,
          shadowOffset: const Offset(0, 8),
        );
      case GlassSurfacePreset.activeLens:
        return GlassSurfaceSpec(
          blurSigma: 12,
          borderRadius: radiusPill,
          gradient: RadialGradient(
            center: const Alignment(0, -1.0),
            radius: 1.4,
            colors: [
              topBase.withValues(alpha: isDarkGlass ? 0.52 : 0.38),
              midBase.withValues(alpha: isDarkGlass ? 0.66 : 0.52),
              topBase.withValues(alpha: isDarkGlass ? 0.58 : 0.44),
            ],
            stops: const [0.0, 0.65, 1.0],
          ),
          topLeftRimAlpha: isDarkGlass ? 0.56 : 0.76,
          bottomRightRimAlpha: isDarkGlass ? 0.28 : 0.44,
          innerTopHighlightAlpha: isDarkGlass ? 0.40 : 0.56,
          shadowColor: shadowBase.withValues(alpha: isDarkGlass ? 0.26 : 0.16),
          shadowBlur: 14,
          shadowOffset: const Offset(0, 4),
        );
      case GlassSurfacePreset.buttonPrimary:
        return GlassSurfaceSpec(
          blurSigma: 16,
          borderRadius: radiusPill,
          gradient: RadialGradient(
            center: const Alignment(0, -1.0),
            radius: 1.35,
            colors: [
              topBase.withValues(alpha: isDarkGlass ? 0.48 : 0.34),
              midBase.withValues(alpha: isDarkGlass ? 0.62 : 0.46),
              topBase.withValues(alpha: isDarkGlass ? 0.54 : 0.38),
            ],
            stops: const [0.0, 0.58, 1.0],
          ),
          topLeftRimAlpha: isDarkGlass ? 0.62 : 0.80,
          bottomRightRimAlpha: isDarkGlass ? 0.32 : 0.50,
          innerTopHighlightAlpha: isDarkGlass ? 0.44 : 0.60,
          shadowColor: shadowBase.withValues(alpha: isDarkGlass ? 0.30 : 0.20),
          shadowBlur: 22,
          shadowOffset: const Offset(0, 8),
        );
      case GlassSurfacePreset.buttonSecondary:
        return GlassSurfaceSpec(
          blurSigma: 14,
          borderRadius: radiusPill,
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              topBase.withValues(alpha: isDarkGlass ? 0.54 : 0.40),
              midBase.withValues(alpha: isDarkGlass ? 0.62 : 0.48),
            ],
          ),
          topLeftRimAlpha: isDarkGlass ? 0.38 : 0.58,
          bottomRightRimAlpha: isDarkGlass ? 0.18 : 0.30,
          innerTopHighlightAlpha: isDarkGlass ? 0.28 : 0.46,
          shadowColor: shadowBase.withValues(alpha: isDarkGlass ? 0.24 : 0.14),
          shadowBlur: 18,
          shadowOffset: const Offset(0, 6),
        );
      case GlassSurfacePreset.input:
        return GlassSurfaceSpec(
          blurSigma: 12,
          borderRadius: radiusDefault,
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              midBase.withValues(alpha: isDarkGlass ? 0.56 : 0.44),
              midBase.withValues(alpha: isDarkGlass ? 0.60 : 0.46),
            ],
          ),
          topLeftRimAlpha: isDarkGlass ? 0.30 : 0.48,
          bottomRightRimAlpha: isDarkGlass ? 0.14 : 0.22,
          innerTopHighlightAlpha: isDarkGlass ? 0.18 : 0.26,
          shadowColor: shadowBase.withValues(alpha: 0.10),
          shadowBlur: 12,
          shadowOffset: const Offset(0, 4),
        );
    }
  }
}

class GlassSurfaceSpec {
  const GlassSurfaceSpec({
    required this.blurSigma,
    required this.borderRadius,
    required this.gradient,
    required this.topLeftRimAlpha,
    required this.bottomRightRimAlpha,
    required this.innerTopHighlightAlpha,
    required this.shadowColor,
    required this.shadowBlur,
    required this.shadowOffset,
  });

  final double blurSigma;
  final double borderRadius;
  final Gradient gradient;
  final double topLeftRimAlpha;
  final double bottomRightRimAlpha;
  final double innerTopHighlightAlpha;
  final Color shadowColor;
  final double shadowBlur;
  final Offset shadowOffset;
}
