import 'package:flutter/material.dart';

import 'app_theme.dart';
import 'glass_container.dart';
import 'glass_tokens.dart';

enum GlassButtonVariant {
  primary,
  secondary,
  tertiary,
}

/// Water-droplet refractive capsule button matching Stitch's primary/secondary/tertiary controls.
class GlassPillButton extends StatefulWidget {
  const GlassPillButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.icon,
    this.trailing,
    this.variant = GlassButtonVariant.secondary,
    this.isDarkGlass = false,
    this.padding,
    this.isDestructive = false,
    this.isActive = false,
  });

  final String label;
  final VoidCallback? onPressed;
  final IconData? icon;
  final Widget? trailing;
  final GlassButtonVariant variant;
  final bool isDarkGlass;
  final EdgeInsetsGeometry? padding;
  final bool isDestructive;
  final bool isActive;

  @override
  State<GlassPillButton> createState() => _GlassPillButtonState();
}

class _GlassPillButtonState extends State<GlassPillButton> {
  bool _hovered = false;
  bool _pressed = false;

  bool get _enabled => widget.onPressed != null;

  @override
  Widget build(BuildContext context) {
    final preset = switch (widget.variant) {
      GlassButtonVariant.primary => GlassSurfacePreset.buttonPrimary,
      GlassButtonVariant.secondary => GlassSurfacePreset.buttonSecondary,
      GlassButtonVariant.tertiary => GlassSurfacePreset.pill,
    };

    final effectivePadding = widget.padding ??
        (widget.variant == GlassButtonVariant.primary
            ? const EdgeInsets.symmetric(horizontal: 24, vertical: 11)
            : const EdgeInsets.symmetric(horizontal: 18, vertical: 11));

    final foreground = widget.isDestructive
        ? GlassTokens.danger
        : GlassTokens.textPrimary;

    return MouseRegion(
      cursor: _enabled ? SystemMouseCursors.click : SystemMouseCursors.basic,
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() {
        _hovered = false;
        _pressed = false;
      }),
      child: GestureDetector(
        onTapDown: _enabled ? (_) => setState(() => _pressed = true) : null,
        onTapUp: _enabled ? (_) => setState(() => _pressed = false) : null,
        onTapCancel: _enabled ? () => setState(() => _pressed = false) : null,
        onTap: widget.onPressed,
        child: AnimatedScale(
          scale: _pressed ? 0.97 : 1.0,
          duration: GlassTokens.durationStateChange,
          curve: GlassTokens.curveStandard,
          child: AnimatedOpacity(
            opacity: _enabled ? 1.0 : 0.42,
            duration: GlassTokens.durationStateChange,
            child: GlassContainer(
              preset: widget.isActive ? GlassSurfacePreset.activeLens : preset,
              isDarkGlass: widget.isDarkGlass,
              borderRadius: GlassTokens.radiusPill,
              borderGlowColor: widget.isDestructive
                  ? GlassTokens.danger
                  : (_hovered && _enabled ? Colors.white : null),
              child: AnimatedContainer(
                duration: GlassTokens.durationStateChange,
                curve: GlassTokens.curveStandard,
                padding: effectivePadding,
                color: _hovered && _enabled
                    ? Colors.white.withValues(alpha: 0.08)
                    : Colors.transparent,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    if (widget.icon != null) ...[
                      Icon(widget.icon, size: 17, color: foreground),
                      const SizedBox(width: 8),
                    ],
                    Text(
                      widget.label,
                      style: AppTypography.labelLg.copyWith(color: foreground),
                    ),
                    if (widget.trailing != null) ...[
                      const SizedBox(width: 6),
                      widget.trailing!,
                    ],
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Circular refractive droplet icon button (e.g., bottom-left Settings button, close modal button).
class GlassIconButton extends StatefulWidget {
  const GlassIconButton({
    super.key,
    required this.icon,
    required this.onPressed,
    this.tooltip,
    this.size = 40,
    this.iconSize = 20,
    this.isActive = false,
    this.isDarkGlass = false,
  });

  final IconData icon;
  final VoidCallback? onPressed;
  final String? tooltip;
  final double size;
  final double iconSize;
  final bool isActive;
  final bool isDarkGlass;

  @override
  State<GlassIconButton> createState() => _GlassIconButtonState();
}

class _GlassIconButtonState extends State<GlassIconButton> {
  bool _hovered = false;
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    Widget button = MouseRegion(
      cursor: widget.onPressed != null
          ? SystemMouseCursors.click
          : SystemMouseCursors.basic,
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() {
        _hovered = false;
        _pressed = false;
      }),
      child: GestureDetector(
        onTapDown: (_) => setState(() => _pressed = true),
        onTapUp: (_) => setState(() => _pressed = false),
        onTapCancel: () => setState(() => _pressed = false),
        onTap: widget.onPressed,
        child: AnimatedScale(
          scale: _pressed ? 0.94 : 1.0,
          duration: GlassTokens.durationStateChange,
          curve: GlassTokens.curveStandard,
          child: GlassContainer(
            preset: widget.isActive
                ? GlassSurfacePreset.activeLens
                : GlassSurfacePreset.buttonSecondary,
            isDarkGlass: widget.isDarkGlass,
            width: widget.size,
            height: widget.size,
            borderRadius: GlassTokens.radiusPill,
            borderGlowColor: widget.isActive || _hovered ? Colors.white : null,
            child: AnimatedContainer(
              duration: GlassTokens.durationStateChange,
              color: _hovered
                  ? Colors.white.withValues(alpha: 0.08)
                  : Colors.transparent,
              alignment: Alignment.center,
              child: Icon(
                widget.icon,
                size: widget.iconSize,
                color: GlassTokens.textPrimary,
              ),
            ),
          ),
        ),
      ),
    );

    if (widget.tooltip != null) {
      button = Tooltip(message: widget.tooltip!, child: button);
    }

    return button;
  }
}
