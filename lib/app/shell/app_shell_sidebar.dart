import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../core/providers/app_providers.dart';
import '../theme/app_theme.dart';
import '../theme/glass_container.dart';
import '../theme/glass_pill_button.dart';
import '../theme/glass_tokens.dart';
import '../theme/group_dot.dart';
import 'shell_providers.dart';

class _NavDestination {
  const _NavDestination({
    required this.route,
    required this.label,
    required this.icon,
  });

  final String route;
  final String label;
  final IconData icon;
}

const _primaryDestinations = [
  _NavDestination(route: '/focus', label: 'Focus', icon: Symbols.timer),
  _NavDestination(
    route: '/calendar',
    label: 'Calendar',
    icon: Symbols.calendar_month,
  ),
  _NavDestination(
    route: '/analytics',
    label: 'Analytics',
    icon: Symbols.bar_chart,
  ),
  _NavDestination(route: '/history', label: 'History', icon: Symbols.history),
  _NavDestination(
    route: '/subjects',
    label: 'Subjects',
    icon: Symbols.folder_open,
  ),
];

/// Persistent floating Liquid Glass left sidebar synced to Stitch `01_focus_timer.png`.
/// Automatically compacts to a 76px icon rail below 1024px viewport width.
class AppShellSidebar extends ConsumerWidget {
  const AppShellSidebar({
    super.key,
    required this.currentPath,
    required this.isDarkGlass,
    required this.isCompact,
  });

  final String currentPath;
  final bool isDarkGlass;
  final bool isCompact;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final groups = ref.watch(sidebarGroupsProvider);
    final collapsedGroups = ref.watch(collapsedSidebarGroupsProvider);
    final activeSubjectId = ref.watch(
      activeTimerProvider.select((s) => s.timer.subjectId),
    );
    final isTimerRunning = ref.watch(
      activeTimerProvider.select((s) => s.timer.isRunning),
    );

    return AnimatedContainer(
      duration: const Duration(milliseconds: 220),
      curve: GlassTokens.curveStandard,
      width: isCompact
          ? GlassTokens.sidebarCollapsedWidth
          : GlassTokens.sidebarWidth,
      child: GlassContainer(
        preset: GlassSurfacePreset.sidebar,
        isDarkGlass: isDarkGlass,
        borderRadius: GlassTokens.radiusSidebar,
        padding: EdgeInsets.all(isCompact ? 12 : 16),
        child: Column(
          crossAxisAlignment:
              isCompact ? CrossAxisAlignment.center : CrossAxisAlignment.stretch,
          children: [
            // Brand header
            _SidebarBrandHeader(
              isCompact: isCompact,
              isDarkGlass: isDarkGlass,
            ),
            const SizedBox(height: 20),

            // Main navigation links
            for (final dest in _primaryDestinations) ...[
              _SidebarNavItem(
                destination: dest,
                isActive: currentPath == dest.route,
                isCompact: isCompact,
                isDarkGlass: isDarkGlass,
                showRunningDot: dest.route == '/focus' && isTimerRunning,
                onTap: () => context.go(dest.route),
              ),
              const SizedBox(height: 4),
            ],

            // Subtle translucent divider + scrollable live GROUPS tree (desktop mode)
            if (!isCompact) ...[
              const SizedBox(height: 12),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4),
                child: Divider(
                  height: 1,
                  thickness: 1,
                  color: Colors.white.withValues(alpha: 0.28),
                ),
              ),
              const SizedBox(height: 16),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 8),
                child: Text(
                  'GROUPS',
                  style: AppTypography.labelSm.copyWith(
                    color: GlassTokens.textSecondary,
                    letterSpacing: 0.9,
                  ),
                ),
              ),
              const SizedBox(height: 10),
              Expanded(
                child: groups.isEmpty
                    ? Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 6,
                        ),
                        child: Text(
                          'No groups yet',
                          style: AppTypography.bodySm.copyWith(
                            color: GlassTokens.textMuted,
                          ),
                        ),
                      )
                    : SingleChildScrollView(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            for (final group in groups) ...[
                              _SidebarGroupBlock(
                                group: group,
                                isExpanded: !collapsedGroups.contains(group.id),
                                activeSubjectId: activeSubjectId,
                                onToggleExpand: () {
                                  final next = Set<String>.from(collapsedGroups);
                                  if (next.contains(group.id)) {
                                    next.remove(group.id);
                                  } else {
                                    next.add(group.id);
                                  }
                                  ref
                                      .read(collapsedSidebarGroupsProvider
                                          .notifier)
                                      .state = next;
                                },
                                onSelectSubject: (subject) {
                                  ref
                                      .read(activeTimerProvider.notifier)
                                      .selectOrSwitchSubject(subject.id);
                                  if (currentPath != '/focus') {
                                    context.go('/focus');
                                  }
                                },
                              ),
                              const SizedBox(height: 8),
                            ],
                          ],
                        ),
                      ),
              ),
            ] else
              const Spacer(),

            // Bottom-left circular refractive Settings button
            Padding(
              padding: EdgeInsets.only(
                top: 12,
                left: isCompact ? 0 : 4,
              ),
              child: Align(
                alignment:
                    isCompact ? Alignment.center : Alignment.centerLeft,
                child: GlassIconButton(
                  icon: Symbols.settings,
                  tooltip: 'Settings',
                  isActive: currentPath == '/settings',
                  isDarkGlass: isDarkGlass,
                  onPressed: () => context.go('/settings'),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SidebarBrandHeader extends StatelessWidget {
  const _SidebarBrandHeader({
    required this.isCompact,
    required this.isDarkGlass,
  });

  final bool isCompact;
  final bool isDarkGlass;

  @override
  Widget build(BuildContext context) {
    final mark = GlassContainer(
      preset: GlassSurfacePreset.buttonPrimary,
      isDarkGlass: isDarkGlass,
      enableBlur: false,
      width: 32,
      height: 32,
      borderRadius: GlassTokens.radiusPill,
      child: const Center(
        child: CustomPaint(
          size: Size(16, 16),
          painter: _BrandMarkPainter(),
        ),
      ),
    );

    if (isCompact) {
      return Padding(
        padding: const EdgeInsets.only(top: 4),
        child: Tooltip(message: 'Study Tracker', child: mark),
      );
    }

    return Padding(
      padding: const EdgeInsets.only(left: 6, right: 6, top: 4),
      child: Row(
        children: [
          mark,
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              'Study Tracker',
              style: AppTypography.titleLg.copyWith(letterSpacing: -0.2),
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ],
      ),
    );
  }
}

class _BrandMarkPainter extends CustomPainter {
  const _BrandMarkPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = size.width * 0.42;

    canvas.drawCircle(
      center,
      radius,
      Paint()
        ..color = Colors.white.withValues(alpha: 0.48)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5,
    );

    canvas.drawArc(
      Rect.fromCircle(center: center, radius: radius),
      -math.pi / 2,
      math.pi / 2,
      false,
      Paint()
        ..color = Colors.white
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.9
        ..strokeCap = StrokeCap.round,
    );

    canvas.drawCircle(
      center,
      size.width * 0.13,
      Paint()..color = Colors.white,
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class _SidebarNavItem extends StatefulWidget {
  const _SidebarNavItem({
    required this.destination,
    required this.isActive,
    required this.isCompact,
    required this.isDarkGlass,
    required this.showRunningDot,
    required this.onTap,
  });

  final _NavDestination destination;
  final bool isActive;
  final bool isCompact;
  final bool isDarkGlass;
  final bool showRunningDot;
  final VoidCallback onTap;

  @override
  State<_SidebarNavItem> createState() => _SidebarNavItemState();
}

class _SidebarNavItemState extends State<_SidebarNavItem> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final iconColor = widget.isActive || _hovered
        ? GlassTokens.textPrimary
        : GlassTokens.textSecondary;

    final inner = widget.isCompact
        ? Center(
            child: Icon(widget.destination.icon, size: 19, color: iconColor),
          )
        : Row(
            children: [
              Icon(widget.destination.icon, size: 18, color: iconColor),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  widget.destination.label,
                  style: AppTypography.labelLg.copyWith(
                    color: iconColor,
                    fontWeight:
                        widget.isActive ? FontWeight.w600 : FontWeight.w500,
                  ),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              if (widget.showRunningDot)
                const GroupDot(
                  color: GlassTokens.groupPlacements,
                  size: 7,
                  showRing: false,
                ),
            ],
          );

    final padding = widget.isCompact
        ? const EdgeInsets.symmetric(vertical: 10)
        : const EdgeInsets.symmetric(horizontal: 14, vertical: 10);

    Widget item = MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: GestureDetector(
        onTap: widget.onTap,
        behavior: HitTestBehavior.opaque,
        child: widget.isActive
            ? GlassContainer(
                preset: GlassSurfacePreset.activeLens,
                isDarkGlass: widget.isDarkGlass,
                enableBlur: false,
                borderRadius: GlassTokens.radiusPill,
                padding: padding,
                child: inner,
              )
            : AnimatedContainer(
                duration: GlassTokens.durationStateChange,
                curve: GlassTokens.curveStandard,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(GlassTokens.radiusPill),
                  color: _hovered
                      ? Colors.white.withValues(alpha: 0.12)
                      : Colors.transparent,
                ),
                padding: padding,
                child: inner,
              ),
      ),
    );

    if (widget.isCompact) {
      item = Tooltip(message: widget.destination.label, child: item);
    }

    return item;
  }
}

class _SidebarGroupBlock extends StatefulWidget {
  const _SidebarGroupBlock({
    required this.group,
    required this.isExpanded,
    required this.activeSubjectId,
    required this.onToggleExpand,
    required this.onSelectSubject,
  });

  final SidebarGroupSection group;
  final bool isExpanded;
  final String? activeSubjectId;
  final VoidCallback onToggleExpand;
  final ValueChanged<SidebarSubjectItem> onSelectSubject;

  @override
  State<_SidebarGroupBlock> createState() => _SidebarGroupBlockState();
}

class _SidebarGroupBlockState extends State<_SidebarGroupBlock> {
  bool _headerHovered = false;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        MouseRegion(
          cursor: SystemMouseCursors.click,
          onEnter: (_) => setState(() => _headerHovered = true),
          onExit: (_) => setState(() => _headerHovered = false),
          child: GestureDetector(
            onTap: widget.onToggleExpand,
            behavior: HitTestBehavior.opaque,
            child: AnimatedContainer(
              duration: GlassTokens.durationStateChange,
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(GlassTokens.radiusRow),
                color: _headerHovered
                    ? Colors.white.withValues(alpha: 0.10)
                    : Colors.transparent,
              ),
              child: Row(
                children: [
                  GroupDot(color: widget.group.color, size: 9),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      widget.group.name,
                      style: AppTypography.titleMd,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  AnimatedRotation(
                    turns: widget.isExpanded ? 0.0 : -0.25,
                    duration: GlassTokens.durationStateChange,
                    child: Icon(
                      Symbols.expand_more,
                      size: 16,
                      color: GlassTokens.textSecondary,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        if (widget.isExpanded) ...[
          const SizedBox(height: 3),
          Padding(
            padding: const EdgeInsets.only(left: 12),
            child: Column(
              children: [
                for (final subject in widget.group.subjects)
                  _SidebarSubjectRow(
                    subject: subject,
                    isActive: subject.id == widget.activeSubjectId,
                    onTap: () => widget.onSelectSubject(subject),
                  ),
              ],
            ),
          ),
        ],
      ],
    );
  }
}

class _SidebarSubjectRow extends StatefulWidget {
  const _SidebarSubjectRow({
    required this.subject,
    required this.isActive,
    required this.onTap,
  });

  final SidebarSubjectItem subject;
  final bool isActive;
  final VoidCallback onTap;

  @override
  State<_SidebarSubjectRow> createState() => _SidebarSubjectRowState();
}

class _SidebarSubjectRowState extends State<_SidebarSubjectRow> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final bgColor = widget.isActive
        ? Colors.white.withValues(alpha: 0.22)
        : (_hovered
            ? Colors.white.withValues(alpha: 0.10)
            : Colors.transparent);

    final borderColor = widget.isActive
        ? Colors.white.withValues(alpha: 0.34)
        : Colors.transparent;

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 1.5),
      child: MouseRegion(
        cursor: SystemMouseCursors.click,
        onEnter: (_) => setState(() => _hovered = true),
        onExit: (_) => setState(() => _hovered = false),
        child: GestureDetector(
          onTap: widget.onTap,
          behavior: HitTestBehavior.opaque,
          child: AnimatedContainer(
            duration: GlassTokens.durationStateChange,
            curve: GlassTokens.curveStandard,
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6.5),
            decoration: BoxDecoration(
              color: bgColor,
              borderRadius: BorderRadius.circular(GlassTokens.radiusRow),
              border: Border.all(color: borderColor, width: 1),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    widget.subject.name,
                    style: AppTypography.bodySm.copyWith(
                      color: widget.isActive || _hovered
                          ? GlassTokens.textPrimary
                          : GlassTokens.textSecondary,
                      fontWeight:
                          widget.isActive ? FontWeight.w500 : FontWeight.w400,
                    ),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                const SizedBox(width: 8),
                Text(
                  widget.subject.todayDurationLabel,
                  style: AppTypography.labelMd.tabular.copyWith(
                    color: widget.isActive
                        ? GlassTokens.textPrimary
                        : GlassTokens.textSecondary,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
