import 'package:flutter/material.dart';

import 'glass_tokens.dart';

/// Unified Liquid Glass modal dialog transition (`240ms`, fade + subtle scale `0.96 -> 1.0`).
Future<T?> showAnimatedGlassDialog<T>({
  required BuildContext context,
  required WidgetBuilder builder,
  double barrierAlpha = 0.36,
}) {
  return showGeneralDialog<T>(
    context: context,
    barrierDismissible: true,
    barrierLabel: 'Dismiss dialog',
    barrierColor: Colors.black.withValues(alpha: barrierAlpha),
    transitionDuration: const Duration(milliseconds: 240),
    pageBuilder: (ctx, animation, secondaryAnimation) => builder(ctx),
    transitionBuilder: (ctx, animation, secondaryAnimation, child) {
      final curved = CurvedAnimation(
        parent: animation,
        curve: GlassTokens.curveStandard,
        reverseCurve: Curves.easeInCubic,
      );
      return FadeTransition(
        opacity: curved,
        child: ScaleTransition(
          scale: Tween<double>(begin: 0.96, end: 1.0).animate(curved),
          child: child,
        ),
      );
    },
  );
}
