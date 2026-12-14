import 'package:flutter/material.dart';

import 'app_theme.dart';
import 'glass_container.dart';
import 'glass_tokens.dart';

class GlassSegmentItem<T> {
  const GlassSegmentItem({
    required this.value,
    required this.label,
    this.icon,
  });

  final T value;
  final String label;
  final IconData? icon;
}

/// Floating Liquid Glass segmented pill track with a smooth sliding illuminated
/// glass lens (`220ms`, `Curves.easeOutCubic`) calibrated to each segment's exact width.
class GlassSegmentedControl<T> extends StatefulWidget {
  const GlassSegmentedControl({
    super.key,
    required this.items,
    required this.selectedValue,
    required this.onChanged,
    this.isDarkGlass = false,
    this.compact = false,
  });

  final List<GlassSegmentItem<T>> items;
  final T selectedValue;
  final ValueChanged<T> onChanged;
  final bool isDarkGlass;
  final bool compact;

  @override
  State<GlassSegmentedControl<T>> createState() =>
      _GlassSegmentedControlState<T>();
}

class _GlassSegmentedControlState<T> extends State<GlassSegmentedControl<T>> {
  final GlobalKey _trackKey = GlobalKey();
  late List<GlobalKey> _itemKeys;

  Rect? _activeRect;
  bool _hasMeasuredOnce = false;

  @override
  void initState() {
    super.initState();
    _itemKeys = List.generate(widget.items.length, (_) => GlobalKey());
    _scheduleMeasure();
  }

  @override
  void didUpdateWidget(covariant GlassSegmentedControl<T> oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.items.length != widget.items.length) {
      _itemKeys = List.generate(widget.items.length, (_) => GlobalKey());
    }
    _scheduleMeasure();
  }

  void _scheduleMeasure() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _measureSelectedSegment();
    });
  }

  void _measureSelectedSegment() {
    final idx =
        widget.items.indexWhere((item) => item.value == widget.selectedValue);
    if (idx < 0 || idx >= _itemKeys.length) return;

    final trackBox =
        _trackKey.currentContext?.findRenderObject() as RenderBox?;
    final itemBox =
        _itemKeys[idx].currentContext?.findRenderObject() as RenderBox?;
    if (trackBox == null || itemBox == null || !itemBox.hasSize) return;

    final offset = itemBox.localToGlobal(Offset.zero, ancestor: trackBox);
    final nextRect = offset & itemBox.size;
    if (_activeRect != nextRect) {
      setState(() {
        _activeRect = nextRect;
        _hasMeasuredOnce = true;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return GlassContainer(
      preset: GlassSurfacePreset.pill,
      isDarkGlass: widget.isDarkGlass,
      borderRadius: GlassTokens.radiusPill,
      padding: const EdgeInsets.all(4),
      child: Stack(
        key: _trackKey,
        children: [
          // Smooth sliding illuminated active glass lens
          if (_activeRect != null)
            AnimatedPositioned(
              duration: _hasMeasuredOnce
                  ? const Duration(milliseconds: 220)
                  : Duration.zero,
              curve: GlassTokens.curveStandard,
              left: _activeRect!.left,
              top: _activeRect!.top,
              width: _activeRect!.width,
              height: _activeRect!.height,
              child: IgnorePointer(
                child: GlassContainer(
                  preset: GlassSurfacePreset.activeLens,
                  isDarkGlass: widget.isDarkGlass,
                  enableBlur: false,
                  borderRadius: GlassTokens.radiusPill,
                  child: const SizedBox.expand(),
                ),
              ),
            ),

          // Segment labels row
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (var i = 0; i < widget.items.length; i++)
                _SegmentOption<T>(
                  key: _itemKeys[i],
                  item: widget.items[i],
                  isSelected: widget.items[i].value == widget.selectedValue,
                  showFallbackLens: _activeRect == null &&
                      widget.items[i].value == widget.selectedValue,
                  isDarkGlass: widget.isDarkGlass,
                  compact: widget.compact,
                  onTap: () => widget.onChanged(widget.items[i].value),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _SegmentOption<T> extends StatefulWidget {
  const _SegmentOption({
    super.key,
    required this.item,
    required this.isSelected,
    required this.showFallbackLens,
    required this.isDarkGlass,
    required this.compact,
    required this.onTap,
  });

  final GlassSegmentItem<T> item;
  final bool isSelected;
  final bool showFallbackLens;
  final bool isDarkGlass;
  final bool compact;
  final VoidCallback onTap;

  @override
  State<_SegmentOption<T>> createState() => _SegmentOptionState<T>();
}

class _SegmentOptionState<T> extends State<_SegmentOption<T>> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final horizontalPad = widget.compact ? 14.0 : 18.0;
    final verticalPad = widget.compact ? 7.0 : 8.0;

    final content = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (widget.item.icon != null) ...[
          Icon(
            widget.item.icon,
            size: 16,
            color: widget.isSelected || _hovered
                ? GlassTokens.textPrimary
                : GlassTokens.textSecondary,
          ),
          const SizedBox(width: 6),
        ],
        AnimatedDefaultTextStyle(
          duration: const Duration(milliseconds: 180),
          curve: GlassTokens.curveStandard,
          style: (widget.compact ? AppTypography.labelMd : AppTypography.labelLg)
              .copyWith(
            color: widget.isSelected || _hovered
                ? GlassTokens.textPrimary
                : GlassTokens.textSecondary,
            fontWeight: widget.isSelected ? FontWeight.w600 : FontWeight.w500,
          ),
          child: Text(widget.item.label),
        ),
      ],
    );

    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: GestureDetector(
        onTap: widget.onTap,
        behavior: HitTestBehavior.opaque,
        child: widget.showFallbackLens
            ? GlassContainer(
                preset: GlassSurfacePreset.activeLens,
                isDarkGlass: widget.isDarkGlass,
                enableBlur: false,
                borderRadius: GlassTokens.radiusPill,
                padding: EdgeInsets.symmetric(
                  horizontal: horizontalPad,
                  vertical: verticalPad,
                ),
                child: content,
              )
            : AnimatedContainer(
                duration: GlassTokens.durationStateChange,
                curve: GlassTokens.curveStandard,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(GlassTokens.radiusPill),
                  color: !widget.isSelected && _hovered
                      ? Colors.white.withValues(alpha: 0.08)
                      : Colors.transparent,
                ),
                padding: EdgeInsets.symmetric(
                  horizontal: horizontalPad,
                  vertical: verticalPad,
                ),
                child: content,
              ),
      ),
    );
  }
}
