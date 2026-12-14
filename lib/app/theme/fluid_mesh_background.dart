import 'package:flutter/material.dart';

import 'glass_tokens.dart';

/// Full-bleed Fluid Silk Mesh background rendered once at the root app shell.
/// Matches the exact 5-radial + 135deg linear gradient stops from approved Stitch HTML.
class FluidMeshBackground extends StatelessWidget {
  const FluidMeshBackground({
    super.key,
    required this.child,
    this.isDarkGlass = false,
  });

  final Widget child;
  final bool isDarkGlass;

  @override
  Widget build(BuildContext context) {
    return Stack(
      fit: StackFit.expand,
      children: [
        RepaintBoundary(
          child: CustomPaint(
            isComplex: true,
            willChange: false,
            painter: _FluidMeshPainter(isDarkGlass: isDarkGlass),
          ),
        ),
        child,
      ],
    );
  }
}

class _FluidMeshPainter extends CustomPainter {
  const _FluidMeshPainter({required this.isDarkGlass});

  final bool isDarkGlass;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;

    final rect = Offset.zero & size;

    if (isDarkGlass) {
      _paintDeepDarkMesh(canvas, rect);
      return;
    }

    // 1. Diagonal 135deg Silk Linear Base
    final basePaint = Paint()
      ..shader = const LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [
          GlassTokens.meshTealDeep, // 0%
          GlassTokens.meshTealMid, // 28%
          GlassTokens.meshCoral, // 54%
          GlassTokens.meshTealBright, // 78%
          GlassTokens.meshTealOcean, // 100%
        ],
        stops: [0.0, 0.28, 0.54, 0.78, 1.0],
      ).createShader(rect);
    canvas.drawRect(rect, basePaint);

    // 2. Five Layered Elliptical Radial Silk Blobs (bottom-to-top to match CSS stack)
    // CSS background-image stacks top-most first, so we paint reverse order (5 -> 1).

    // Blob 5: Mid-Right Icy Mist (48% 58% at 86% 48%)
    _drawEllipticalBlob(
      canvas: canvas,
      size: size,
      centerFraction: const Offset(0.86, 0.48),
      radiusFraction: const Offset(0.48, 0.58),
      colors: [
        GlassTokens.meshAqua,
        GlassTokens.meshMist.withValues(alpha: 0.42),
        Colors.transparent,
      ],
      stops: const [0.0, 0.34, 0.72],
    );

    // Blob 4: Upper-Right Aqua-Teal (54% 64% at 68% 24%)
    _drawEllipticalBlob(
      canvas: canvas,
      size: size,
      centerFraction: const Offset(0.68, 0.24),
      radiusFraction: const Offset(0.54, 0.64),
      colors: [
        GlassTokens.meshTealBright,
        GlassTokens.meshAqua.withValues(alpha: 0.55),
        Colors.transparent,
      ],
      stops: const [0.0, 0.44, 0.76],
    );

    // Blob 3: Warm Coral-Pink Ribbon nudged higher & center-left behind the Focus Medallion
    _drawEllipticalBlob(
      canvas: canvas,
      size: size,
      centerFraction: const Offset(0.41, 0.49),
      radiusFraction: const Offset(0.54, 0.64),
      colors: [
        GlassTokens.meshCoral,
        GlassTokens.meshCoral.withValues(alpha: 0.88),
        GlassTokens.meshPeach.withValues(alpha: 0.34),
        Colors.transparent,
      ],
      stops: const [0.0, 0.36, 0.68, 0.88],
    );

    // Subtle warm coral tail cascading toward lower-left sidebar edge
    _drawEllipticalBlob(
      canvas: canvas,
      size: size,
      centerFraction: const Offset(0.24, 0.78),
      radiusFraction: const Offset(0.40, 0.48),
      colors: [
        GlassTokens.meshCoral.withValues(alpha: 0.82),
        GlassTokens.meshPeach.withValues(alpha: 0.24),
        Colors.transparent,
      ],
      stops: const [0.0, 0.50, 0.84],
    );

    // Blob 2: Bottom-Right Ocean Teal (48% 58% at 90% 90%)
    _drawEllipticalBlob(
      canvas: canvas,
      size: size,
      centerFraction: const Offset(0.90, 0.90),
      radiusFraction: const Offset(0.48, 0.58),
      colors: [
        GlassTokens.meshTealOcean,
        GlassTokens.meshTealOcean.withValues(alpha: 0.86),
        Colors.transparent,
      ],
      stops: const [0.0, 0.46, 0.78],
    );

    // Blob 1: Top-Left Deep Ocean (50% 56% at 12% 10%)
    _drawEllipticalBlob(
      canvas: canvas,
      size: size,
      centerFraction: const Offset(0.12, 0.10),
      radiusFraction: const Offset(0.50, 0.56),
      colors: [
        GlassTokens.meshTealDeep,
        GlassTokens.meshTealDeep.withValues(alpha: 0.86),
        Colors.transparent,
      ],
      stops: const [0.0, 0.42, 0.76],
    );
  }

  void _paintDeepDarkMesh(Canvas canvas, Rect rect) {
    final size = rect.size;
    final basePaint = Paint()
      ..shader = const LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [
          GlassTokens.darkMeshBase,
          GlassTokens.darkMeshSlate,
          GlassTokens.darkMeshTeal,
          GlassTokens.darkMeshBase,
        ],
        stops: [0.0, 0.38, 0.72, 1.0],
      ).createShader(rect);
    canvas.drawRect(rect, basePaint);

    _drawEllipticalBlob(
      canvas: canvas,
      size: size,
      centerFraction: const Offset(0.32, 0.60),
      radiusFraction: const Offset(0.52, 0.62),
      colors: [
        GlassTokens.darkMeshCoralAccent.withValues(alpha: 0.55),
        Colors.transparent,
      ],
      stops: const [0.0, 0.78],
    );

    _drawEllipticalBlob(
      canvas: canvas,
      size: size,
      centerFraction: const Offset(0.76, 0.24),
      radiusFraction: const Offset(0.50, 0.60),
      colors: [
        GlassTokens.darkMeshIndigo.withValues(alpha: 0.65),
        Colors.transparent,
      ],
      stops: const [0.0, 0.76],
    );

    _drawEllipticalBlob(
      canvas: canvas,
      size: size,
      centerFraction: const Offset(0.84, 0.82),
      radiusFraction: const Offset(0.46, 0.54),
      colors: [
        GlassTokens.darkMeshTeal.withValues(alpha: 0.60),
        Colors.transparent,
      ],
      stops: const [0.0, 0.75],
    );
  }

  void _drawEllipticalBlob({
    required Canvas canvas,
    required Size size,
    required Offset centerFraction,
    required Offset radiusFraction,
    required List<Color> colors,
    required List<double> stops,
  }) {
    final cx = size.width * centerFraction.dx;
    final cy = size.height * centerFraction.dy;
    final rx = size.width * radiusFraction.dx;
    final ry = size.height * radiusFraction.dy;
    if (rx <= 0 || ry <= 0) return;

    canvas.save();
    canvas.translate(cx, cy);
    canvas.scale(1.0, ry / rx);

    final circleRect = Rect.fromCircle(center: Offset.zero, radius: rx);
    final paint = Paint()
      ..shader = RadialGradient(
        colors: colors,
        stops: stops,
      ).createShader(circleRect);

    canvas.drawRect(
      Rect.fromLTRB(
        -cx,
        -cy * (rx / ry),
        size.width - cx,
        (size.height - cy) * (rx / ry),
      ),
      paint,
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _FluidMeshPainter oldDelegate) {
    return oldDelegate.isDarkGlass != isDarkGlass;
  }
}
