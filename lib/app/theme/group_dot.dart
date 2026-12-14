import 'package:flutter/material.dart';

import 'app_theme.dart';
import 'glass_tokens.dart';

/// Glowing circular status indicator for study Groups and Subjects.
class GroupDot extends StatelessWidget {
  const GroupDot({
    super.key,
    required this.color,
    this.size = 10,
    this.showRing = true,
  });

  final Color color;
  final double size;
  final bool showRing;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: color,
        border: showRing
            ? Border.all(
                color: Colors.white.withValues(alpha: 0.44),
                width: 1.5,
              )
            : null,
        boxShadow: [
          BoxShadow(
            color: color.withValues(alpha: 0.55),
            blurRadius: 8,
          ),
        ],
      ),
    );
  }
}

/// Rounded translucent glass tag chip (`#GATE`, `#Placements`, `Deep Focus`).
class TagChip extends StatefulWidget {
  const TagChip({
    super.key,
    required this.label,
    this.selected = false,
    this.onTap,
    this.onRemove,
    this.leadingDotColor,
  });

  final String label;
  final bool selected;
  final VoidCallback? onTap;
  final VoidCallback? onRemove;
  final Color? leadingDotColor;

  @override
  State<TagChip> createState() => _TagChipState();
}

class _TagChipState extends State<TagChip> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final interactive = widget.onTap != null;
    final bgColor = widget.selected
        ? Colors.white.withValues(alpha: 0.24)
        : (_hovered && interactive
            ? Colors.white.withValues(alpha: 0.14)
            : GlassTokens.glassTealMid.withValues(alpha: 0.42));

    final borderColor = widget.selected
        ? Colors.white.withValues(alpha: 0.72)
        : Colors.white.withValues(alpha: _hovered ? 0.48 : 0.30);

    return MouseRegion(
      cursor: interactive ? SystemMouseCursors.click : SystemMouseCursors.basic,
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: GestureDetector(
        onTap: widget.onTap,
        child: AnimatedContainer(
          duration: GlassTokens.durationStateChange,
          curve: GlassTokens.curveStandard,
          padding: EdgeInsets.only(
            left: 11,
            right: widget.onRemove != null ? 6 : 11,
            top: 5,
            bottom: 5,
          ),
          decoration: BoxDecoration(
            color: bgColor,
            borderRadius: BorderRadius.circular(GlassTokens.radiusPill),
            border: Border.all(color: borderColor, width: 1),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (widget.leadingDotColor != null) ...[
                GroupDot(
                  color: widget.leadingDotColor!,
                  size: 8,
                  showRing: false,
                ),
                const SizedBox(width: 6),
              ],
              Text(
                widget.label,
                style: AppTypography.labelMd.copyWith(
                  color: widget.selected || _hovered
                      ? GlassTokens.textPrimary
                      : GlassTokens.textSecondary,
                ),
              ),
              if (widget.onRemove != null) ...[
                const SizedBox(width: 4),
                GestureDetector(
                  onTap: widget.onRemove,
                  child: Icon(
                    Icons.close_rounded,
                    size: 14,
                    color: GlassTokens.textSecondary,
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
