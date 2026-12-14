import 'dart:math' as math;
import 'dart:ui';

import 'package:flutter/material.dart';

import 'glass_tokens.dart';

/// Core Luminous Liquid Glass container encapsulating:
/// RepaintBoundary -> ClipRRect -> BackdropFilter -> Ocean-Teal Glass Fill -> Asymmetric Specular Rim.
class GlassContainer extends StatelessWidget {
  const GlassContainer({
    super.key,
    required this.child,
    this.preset = GlassSurfacePreset.card,
    this.isDarkGlass = false,
    this.borderRadius,
    this.padding,
    this.margin,
    this.width,
    this.height,
    this.constraints,
    this.blurSigmaOverride,
    this.fillGradientOverride,
    this.tintColor,
    this.borderGlowColor,
    this.enableBlur = true,
  });

  final Widget child;
  final GlassSurfacePreset preset;
  final bool isDarkGlass;
  final double? borderRadius;
  final EdgeInsetsGeometry? padding;
  final EdgeInsetsGeometry? margin;
  final double? width;
  final double? height;
  final BoxConstraints? constraints;
  final double? blurSigmaOverride;
  final Gradient? fillGradientOverride;
  final Color? tintColor;
  final Color? borderGlowColor;
  final bool enableBlur;

  @override
  Widget build(BuildContext context) {
    final spec = GlassTokens.specFor(preset, isDarkGlass: isDarkGlass);
    final radius = borderRadius ?? spec.borderRadius;
    final sigma = blurSigmaOverride ?? spec.blurSigma;
    final effectiveRadius = BorderRadius.circular(radius);

    Widget surface = CustomPaint(
      foregroundPainter: _SpecularRimPainter(
        borderRadius: radius,
        topLeftAlpha: spec.topLeftRimAlpha,
        bottomRightAlpha: spec.bottomRightRimAlpha,
        innerTopHighlightAlpha: spec.innerTopHighlightAlpha,
        accentRimColor: borderGlowColor,
      ),
      child: DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: effectiveRadius,
          gradient: fillGradientOverride ?? spec.gradient,
          color: tintColor,
        ),
        child: Padding(
          padding: padding ?? EdgeInsets.zero,
          child: child,
        ),
      ),
    );

    if (enableBlur && sigma > 0) {
      surface = BackdropFilter(
        filter: ImageFilter.blur(sigmaX: sigma, sigmaY: sigma),
        child: surface,
      );
    }

    Widget framed = RepaintBoundary(
      child: DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: effectiveRadius,
          boxShadow: [
            BoxShadow(
              color: spec.shadowColor,
              blurRadius: spec.shadowBlur,
              offset: spec.shadowOffset,
            ),
            if (borderGlowColor != null)
              BoxShadow(
                color: borderGlowColor!.withValues(alpha: 0.22),
                blurRadius: 18,
                spreadRadius: 1,
              ),
          ],
        ),
        child: ClipRRect(
          borderRadius: effectiveRadius,
          child: surface,
        ),
      ),
    );

    if (width != null || height != null || constraints != null) {
      framed = ConstrainedBox(
        constraints: constraints ??
            BoxConstraints.tightFor(width: width, height: height),
        child: framed,
      );
    }

    if (margin != null) {
      framed = Padding(padding: margin!, child: framed);
    }

    return framed;
  }
}

/// Paints an asymmetric 1px specular rim border (brighter top/left catching light,
/// softer right/bottom) plus a subtle inner top-edge glass luminance highlight.
class _SpecularRimPainter extends CustomPainter {
  const _SpecularRimPainter({
    required this.borderRadius,
    required this.topLeftAlpha,
    required this.bottomRightAlpha,
    required this.innerTopHighlightAlpha,
    this.accentRimColor,
  });

  final double borderRadius;
  final double topLeftAlpha;
  final double bottomRightAlpha;
  final double innerTopHighlightAlpha;
  final Color? accentRimColor;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;

    final maxR = math.min(size.width, size.height) / 2;
    final r = math.min(borderRadius, maxR);
    final rect = Offset.zero & size;

    // 1. Asymmetric 1px outer specular rim
    final rimRRect = RRect.fromRectAndRadius(
      rect.deflate(0.5),
      Radius.circular(math.max(0, r - 0.5)),
    );

    final rimBase = accentRimColor ?? Colors.white;
    final rimPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.0
      ..shader = LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [
          rimBase.withValues(alpha: topLeftAlpha),
          Colors.white.withValues(alpha: (topLeftAlpha + bottomRightAlpha) * 0.45),
          Colors.white.withValues(alpha: bottomRightAlpha),
        ],
        stops: const [0.0, 0.48, 1.0],
      ).createShader(rect);

    canvas.drawRRect(rimRRect, rimPaint);

    // 2. Subtle top-edge inner glass luminance (refraction lip)
    if (innerTopHighlightAlpha > 0 && size.height > 8) {
      final innerRRect = RRect.fromRectAndRadius(
        rect.deflate(1.5),
        Radius.circular(math.max(0, r - 1.5)),
      );
      final innerPaint = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.0
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            Colors.white.withValues(alpha: innerTopHighlightAlpha * 0.65),
            Colors.white.withValues(alpha: 0.0),
            Colors.white.withValues(alpha: innerTopHighlightAlpha * 0.18),
          ],
          stops: const [0.0, 0.22, 1.0],
        ).createShader(rect);

      canvas.drawRRect(innerRRect, innerPaint);
    }
  }

  @override
  bool shouldRepaint(covariant _SpecularRimPainter oldDelegate) {
    return oldDelegate.borderRadius != borderRadius ||
        oldDelegate.topLeftAlpha != topLeftAlpha ||
        oldDelegate.bottomRightAlpha != bottomRightAlpha ||
        oldDelegate.innerTopHighlightAlpha != innerTopHighlightAlpha ||
        oldDelegate.accentRimColor != accentRimColor;
  }
}
