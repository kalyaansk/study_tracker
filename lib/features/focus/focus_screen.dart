import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../app/theme/app_theme.dart';
import '../../app/theme/glass_container.dart';
import '../../app/theme/glass_pill_button.dart';
import '../../app/theme/glass_segmented_control.dart';
import '../../app/theme/glass_tokens.dart';
import '../../app/theme/group_dot.dart';
import '../../core/models/active_timer_state.dart';
import '../../core/models/study_group.dart';
import '../../core/models/study_session.dart';
import '../../core/models/study_subject.dart';
import '../../core/providers/app_providers.dart';
import '../../core/services/duration_formatter.dart';
import 'subject_picker_dialog.dart';

/// Screen 1: Focus Timer (Home) — Luminous Liquid Glass implementation
/// synced directly with `design-references/approved/01_focus_timer.png`.
class FocusScreen extends ConsumerStatefulWidget {
  const FocusScreen({super.key});

  @override
  ConsumerState<FocusScreen> createState() => _FocusScreenState();
}

class _FocusScreenState extends ConsumerState<FocusScreen> {
  late final TextEditingController _noteController;
  final FocusNode _noteFocusNode = FocusNode();
  final FocusNode _shortcutFocusNode = FocusNode();

  Timer? _toastTimer;
  TimerActionFeedback? _visibleToast;

  @override
  void initState() {
    super.initState();
    final initialNote = ref.read(activeTimerProvider).timer.draftNote;
    _noteController = TextEditingController(text: initialNote);
  }

  @override
  void dispose() {
    _toastTimer?.cancel();
    _noteController.dispose();
    _noteFocusNode.dispose();
    _shortcutFocusNode.dispose();
    super.dispose();
  }

  bool _isDarkGlass(BuildContext context, AppGlassThemeMode mode) {
    final platformDark =
        MediaQuery.platformBrightnessOf(context) == Brightness.dark;
    return switch (mode) {
      AppGlassThemeMode.luminousGlass => false,
      AppGlassThemeMode.deepDarkGlass => true,
      AppGlassThemeMode.system => platformDark,
    };
  }

  void _showToast(TimerActionFeedback feedback) {
    _toastTimer?.cancel();
    setState(() => _visibleToast = feedback);
    _toastTimer = Timer(const Duration(seconds: 3), () {
      if (mounted) {
        setState(() => _visibleToast = null);
      }
    });
  }

  Future<void> _openSubjectPicker(bool isDarkGlass) async {
    final timerState = ref.read(activeTimerProvider).timer;
    final picked = await showGlassSubjectPicker(
      context,
      isDarkGlass: isDarkGlass,
      currentSubjectId: timerState.subjectId,
      isTimerActive: timerState.hasActiveSession,
    );
    if (picked != null && mounted) {
      await ref
          .read(activeTimerProvider.notifier)
          .selectOrSwitchSubject(picked.id);
    }
  }

  KeyEventResult _handleKeyEvent(
    FocusNode node,
    KeyEvent event,
    bool isDarkGlass,
  ) {
    if (event is! KeyDownEvent) return KeyEventResult.ignored;
    // Never steal Space or S while typing inside the note input or an open dialog.
    if (_noteFocusNode.hasFocus) return KeyEventResult.ignored;
    if (ModalRoute.of(context)?.isCurrent != true) {
      return KeyEventResult.ignored;
    }

    if (event.logicalKey == LogicalKeyboardKey.space) {
      ref.read(activeTimerProvider.notifier).startOrTogglePause();
      return KeyEventResult.handled;
    }
    if (event.logicalKey == LogicalKeyboardKey.keyS) {
      _openSubjectPicker(isDarkGlass);
      return KeyEventResult.handled;
    }
    return KeyEventResult.ignored;
  }

  @override
  Widget build(BuildContext context) {
    ref.listen<TimerActionFeedback?>(
      activeTimerProvider.select((s) => s.lastFeedback),
      (prev, next) {
        if (next != null) {
          _showToast(next);
          ref.read(activeTimerProvider.notifier).clearFeedback();
        }
      },
    );

    // Keep note field synchronized if cleared on stop/switch.
    ref.listen<String>(
      activeTimerProvider.select((s) => s.timer.draftNote),
      (prev, next) {
        if (_noteController.text != next && !_noteFocusNode.hasFocus) {
          _noteController.text = next;
        }
      },
    );

    // Watch ONLY structural timer state here (never `nowUtc`), so 1-second ticks
    // never rebuild FocusScreen, TopBar, NoteBar, or the hero BackdropFilter.
    final timer = ref.watch(activeTimerProvider.select((s) => s.timer));
    final autoPauseNotice =
        ref.watch(activeTimerProvider.select((s) => s.autoPauseNotice));
    final prefs = ref.watch(preferencesProvider);
    final groups = ref.watch(groupsProvider);
    final subjects =
        ref.watch(subjectsProvider).where((s) => !s.isArchived).toList();
    final isDarkGlass = _isDarkGlass(context, prefs.themeMode);

    final activeSubject = subjects
            .where((s) => s.id == timer.subjectId)
            .firstOrNull ??
        subjects.firstOrNull;
    final activeGroup = activeSubject == null
        ? null
        : groups.where((g) => g.id == activeSubject.groupId).firstOrNull;

    return Focus(
      focusNode: _shortcutFocusNode,
      autofocus: true,
      onKeyEvent: (node, event) => _handleKeyEvent(node, event, isDarkGlass),
      child: Stack(
        children: [
          Column(
            children: [
              // Top Bar: Centered Mode Switcher + Top-Right Daily Goal Pill
              _FocusTopBar(
                mode: timer.mode,
                isDarkGlass: isDarkGlass,
                dailyGoalMinutes: prefs.dailyGoalMinutes,
                onModeChanged: (mode) =>
                    ref.read(activeTimerProvider.notifier).setMode(mode),
              ),

              // Centerpiece: Hero Focus Medallion
              Expanded(
                child: Center(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.symmetric(vertical: 16),
                    child: activeSubject == null
                        ? _EmptySubjectsMedallion(
                            isDarkGlass: isDarkGlass,
                            onCreateFirst: () => context.go('/subjects'),
                          )
                        : _HeroFocusMedallion(
                            timer: timer,
                            subject: activeSubject,
                            group: activeGroup,
                            prefsFocusMinutes: prefs.pomodoroFocusMinutes,
                            prefsCycles: prefs.pomodoroCyclesBeforeLongBreak,
                            countdownMinutes: prefs.countdownDefaultMinutes,
                            isDarkGlass: isDarkGlass,
                            onPickSubject: () =>
                                _openSubjectPicker(isDarkGlass),
                            onToggleStartPause: () => ref
                                .read(activeTimerProvider.notifier)
                                .startOrTogglePause(),
                            onStopAndSave: () => ref
                                .read(activeTimerProvider.notifier)
                                .stopAndSave(),
                            onSkipBreak: () => ref
                                .read(activeTimerProvider.notifier)
                                .skipBreakToFocus(),
                            onSelectCountdownMinutes: (mins) => ref
                                .read(activeTimerProvider.notifier)
                                .setCountdownMinutes(mins),
                          ),
                  ),
                ),
              ),

              // Subtle non-intrusive banner when timer was auto-paused on screen lock / sleep
              AnimatedSwitcher(
                duration: const Duration(milliseconds: 220),
                switchInCurve: GlassTokens.curveStandard,
                switchOutCurve: Curves.easeInCubic,
                child: autoPauseNotice == null
                    ? const SizedBox.shrink(key: ValueKey('no-autopause'))
                    : Padding(
                        key: ValueKey(autoPauseNotice),
                        padding: const EdgeInsets.only(bottom: 10),
                        child: GlassContainer(
                          preset: GlassSurfacePreset.pill,
                          isDarkGlass: isDarkGlass,
                          enableBlur: false,
                          borderGlowColor: GlassTokens.warning,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 8,
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(
                                Symbols.bedtime,
                                size: 16,
                                color: GlassTokens.warning,
                              ),
                              const SizedBox(width: 9),
                              Flexible(
                                child: Text(
                                  autoPauseNotice,
                                  style: AppTypography.labelMd.copyWith(
                                    color: GlassTokens.textPrimary,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 10),
                              MouseRegion(
                                cursor: SystemMouseCursors.click,
                                child: GestureDetector(
                                  onTap: () => ref
                                      .read(activeTimerProvider.notifier)
                                      .clearAutoPauseNotice(),
                                  child: Icon(
                                    Symbols.close,
                                    size: 15,
                                    color: GlassTokens.textSecondary,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
              ),

              // Bottom Floating Capsule Note Input + Tag Chips
              _FocusBottomNoteBar(
                controller: _noteController,
                focusNode: _noteFocusNode,
                availableTags: prefs.customTags.take(4).toList(),
                selectedTags: timer.draftTags,
                isDarkGlass: isDarkGlass,
                onNoteChanged: (text) => ref
                    .read(activeTimerProvider.notifier)
                    .updateDraftNote(text),
                onToggleTag: (tag) => ref
                    .read(activeTimerProvider.notifier)
                    .toggleDraftTag(tag),
              ),
              const SizedBox(height: 4),
            ],
          ),

          // Non-intrusive Frosted Glass Feedback Toast with Smooth Entry/Exit
          Positioned(
            right: 8,
            bottom: 72,
            child: AnimatedSwitcher(
              duration: const Duration(milliseconds: 220),
              switchInCurve: GlassTokens.curveStandard,
              switchOutCurve: Curves.easeInCubic,
              transitionBuilder: (child, anim) => FadeTransition(
                opacity: anim,
                child: SlideTransition(
                  position: Tween<Offset>(
                    begin: const Offset(0, 0.25),
                    end: Offset.zero,
                  ).animate(anim),
                  child: child,
                ),
              ),
              child: _visibleToast == null
                  ? const SizedBox.shrink(key: ValueKey('empty-focus-toast'))
                  : _GlassToast(
                      key: ValueKey(_visibleToast!.message),
                      feedback: _visibleToast!,
                      isDarkGlass: isDarkGlass,
                    ),
            ),
          ),
        ],
      ),
    );
  }
}

class _FocusTopBar extends StatelessWidget {
  const _FocusTopBar({
    required this.mode,
    required this.isDarkGlass,
    required this.dailyGoalMinutes,
    required this.onModeChanged,
  });

  final TimerMode mode;
  final bool isDarkGlass;
  final int dailyGoalMinutes;
  final ValueChanged<TimerMode> onModeChanged;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final goalPill = _DailyGoalPill(
          isDarkGlass: isDarkGlass,
          dailyGoalMinutes: dailyGoalMinutes,
        );

        final switcher = GlassSegmentedControl<TimerMode>(
          isDarkGlass: isDarkGlass,
          selectedValue: mode,
          onChanged: onModeChanged,
          items: const [
            GlassSegmentItem(
              value: TimerMode.stopwatch,
              label: 'Stopwatch',
            ),
            GlassSegmentItem(
              value: TimerMode.pomodoro,
              label: 'Pomodoro',
            ),
            GlassSegmentItem(
              value: TimerMode.countdown,
              label: 'Countdown',
            ),
          ],
        );

        if (constraints.maxWidth < 760) {
          return Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 12,
            runSpacing: 10,
            children: [switcher, goalPill],
          );
        }

        return SizedBox(
          height: 48,
          child: Stack(
            alignment: Alignment.center,
            children: [
              switcher,
              Align(
                alignment: Alignment.centerRight,
                child: goalPill,
              ),
            ],
          ),
        );
      },
    );
  }
}

/// Narrowly scoped consumer that updates ONLY when the displayed minute changes
/// (at most once per 60 seconds while studying), keeping its glass blur idle.
class _DailyGoalPill extends ConsumerWidget {
  const _DailyGoalPill({
    required this.isDarkGlass,
    required this.dailyGoalMinutes,
  });

  final bool isDarkGlass;
  final int dailyGoalMinutes;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final todaySavedMinutes = ref.watch(todayTotalSecondsProvider) ~/ 60;
    final liveFocusMinutes = ref.watch(
      activeTimerProvider.select((s) {
        if (!s.timer.hasActiveSession ||
            s.timer.pomodoroPhase != PomodoroPhase.focus) {
          return 0;
        }
        return s.elapsedSeconds ~/ 60;
      }),
    );

    final totalMinutes = todaySavedMinutes + liveFocusMinutes;
    final goalMinutes = dailyGoalMinutes <= 0 ? 300 : dailyGoalMinutes;
    final progress = (totalMinutes / goalMinutes).clamp(0.0, 1.0);

    final loggedLabel = DurationFormatter.formatHumanMinutes(totalMinutes);
    final goalLabel = DurationFormatter.formatCompactMinutes(goalMinutes);

    return GlassContainer(
      preset: GlassSurfacePreset.pill,
      isDarkGlass: isDarkGlass,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          SizedBox(
            width: 18,
            height: 18,
            child: CustomPaint(
              painter: _MiniGoalRingPainter(progress: progress),
            ),
          ),
          const SizedBox(width: 9),
          Text(
            '$loggedLabel / $goalLabel goal',
            style: AppTypography.labelMd.tabular.copyWith(
              color: GlassTokens.textPrimary,
            ),
          ),
        ],
      ),
    );
  }
}

class _HeroFocusMedallion extends StatelessWidget {
  const _HeroFocusMedallion({
    required this.timer,
    required this.subject,
    required this.group,
    required this.prefsFocusMinutes,
    required this.prefsCycles,
    required this.countdownMinutes,
    required this.isDarkGlass,
    required this.onPickSubject,
    required this.onToggleStartPause,
    required this.onStopAndSave,
    required this.onSkipBreak,
    required this.onSelectCountdownMinutes,
  });

  final ActiveTimerState timer;
  final StudySubject subject;
  final StudyGroup? group;
  final int prefsFocusMinutes;
  final int prefsCycles;
  final int countdownMinutes;
  final bool isDarkGlass;
  final VoidCallback onPickSubject;
  final VoidCallback onToggleStartPause;
  final VoidCallback onStopAndSave;
  final VoidCallback onSkipBreak;
  final ValueChanged<int> onSelectCountdownMinutes;

  @override
  Widget build(BuildContext context) {
    final subjectColor = subject.resolvedColor(group);
    final isBreak = timer.mode == TimerMode.pomodoro &&
        timer.pomodoroPhase != PomodoroPhase.focus;

    final subtitle = switch (timer.mode) {
      TimerMode.stopwatch => timer.isRunning
          ? 'Flow mode · Counting up'
          : (timer.isPaused
              ? 'Flow mode · Paused'
              : 'Flow mode · Ready to begin'),
      TimerMode.pomodoro => switch (timer.pomodoroPhase) {
          PomodoroPhase.focus =>
            'Session ${timer.pomodoroCycleIndex} of $prefsCycles · ${prefsFocusMinutes}m focus',
          PomodoroPhase.shortBreak => 'Short Break · Recharge',
          PomodoroPhase.longBreak => 'Long Break · Well earned',
        },
      TimerMode.countdown => timer.hasActiveSession
          ? 'Countdown target · ${timer.targetDurationSeconds ~/ 60}m block'
          : 'Countdown target · ${countdownMinutes}m block',
    };

    final primaryLabel = timer.isRunning
        ? 'Pause'
        : (timer.isPaused
            ? 'Resume'
            : (isBreak ? 'Start Break' : 'Start Focus'));
    final primaryIcon =
        timer.isRunning ? Symbols.pause : Symbols.play_arrow;

    // Separate the static frosted glass BackdropFilter layer from the foreground
    // 1-second ticking ring/clock layer so 1-second ticks NEVER recompute blur.
    return ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 560),
      child: Stack(
        alignment: Alignment.center,
        children: [
          Positioned.fill(
            child: RepaintBoundary(
              child: GlassContainer(
                preset: GlassSurfacePreset.hero,
                isDarkGlass: isDarkGlass,
                child: const SizedBox.expand(),
              ),
            ),
          ),
          TweenAnimationBuilder<Color?>(
            tween: ColorTween(end: subjectColor),
            duration: const Duration(milliseconds: 280),
            curve: GlassTokens.curveStandard,
            builder: (context, animatedSubjectColor, _) {
              final effectiveTint = animatedSubjectColor ?? subjectColor;

              return Padding(
                padding: const EdgeInsets.fromLTRB(28, 30, 28, 30),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    // Active Subject Dropdown Pill with finite subject tint crossfade
                    MouseRegion(
                      cursor: SystemMouseCursors.click,
                      child: GestureDetector(
                        onTap: onPickSubject,
                        child: GlassContainer(
                          preset: GlassSurfacePreset.pill,
                          isDarkGlass: isDarkGlass,
                          enableBlur: false,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 8,
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              GroupDot(color: effectiveTint, size: 10),
                              const SizedBox(width: 10),
                              Flexible(
                                child: Text(
                                  group != null
                                      ? '${subject.name} · ${group!.name}'
                                      : subject.name,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: AppTypography.labelLg,
                                ),
                              ),
                              const SizedBox(width: 6),
                              Icon(
                                Symbols.expand_more,
                                size: 18,
                                color: GlassTokens.textSecondary,
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 24),

                    // Isolated 1-second Timer Ring & Clock Layer (zero continuous Ticker)
                    _TickingFocusRingAndPulse(
                      isRunning: timer.isRunning,
                      subtitle: subtitle,
                      isBreak: isBreak,
                      subjectTint: effectiveTint,
                      showCountdownPresets: timer.mode == TimerMode.countdown &&
                          !timer.hasActiveSession,
                      countdownMinutes: countdownMinutes,
                      onSelectCountdownMinutes: onSelectCountdownMinutes,
                    ),

                    // Refractive Droplet Action Row
                    Wrap(
                      spacing: 10,
                      runSpacing: 10,
                      alignment: WrapAlignment.center,
                      children: [
                        GlassPillButton(
                          label: primaryLabel,
                          icon: primaryIcon,
                          variant: GlassButtonVariant.primary,
                          isDarkGlass: isDarkGlass,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 20,
                            vertical: 11,
                          ),
                          onPressed: onToggleStartPause,
                        ),
                        if (isBreak)
                          GlassPillButton(
                            label: 'Skip Break',
                            icon: Symbols.skip_next,
                            variant: GlassButtonVariant.secondary,
                            isDarkGlass: isDarkGlass,
                            padding: const EdgeInsets.symmetric(
                              horizontal: 16,
                              vertical: 11,
                            ),
                            onPressed: onSkipBreak,
                          )
                        else
                          GlassPillButton(
                            label: 'Switch Subject',
                            icon: Symbols.swap_horiz,
                            variant: GlassButtonVariant.secondary,
                            isDarkGlass: isDarkGlass,
                            padding: const EdgeInsets.symmetric(
                              horizontal: 16,
                              vertical: 11,
                            ),
                            onPressed: onPickSubject,
                          ),
                        GlassPillButton(
                          label: 'Stop & Save',
                          icon: Symbols.stop_circle,
                          variant: GlassButtonVariant.secondary,
                          isDarkGlass: isDarkGlass,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 11,
                          ),
                          onPressed:
                              timer.hasActiveSession ? onStopAndSave : null,
                        ),
                      ],
                    ),
                  ],
                ),
              );
            },
          ),
        ],
      ),
    );
  }
}

/// Strictly 1-second (1 FPS max) timer readout & progress ring isolated inside
/// its own `RepaintBoundary`. Zero continuous `Ticker` or `AnimationController`.
class _TickingFocusRingAndPulse extends ConsumerWidget {
  const _TickingFocusRingAndPulse({
    required this.isRunning,
    required this.subtitle,
    required this.isBreak,
    required this.subjectTint,
    required this.showCountdownPresets,
    required this.countdownMinutes,
    required this.onSelectCountdownMinutes,
  });

  final bool isRunning;
  final String subtitle;
  final bool isBreak;
  final Color subjectTint;
  final bool showCountdownPresets;
  final int countdownMinutes;
  final ValueChanged<int> onSelectCountdownMinutes;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tickData = ref.watch(
      activeTimerProvider.select((s) => (s.displaySeconds, s.progress)),
    );
    final displaySeconds = tickData.$1;
    final progress = tickData.$2;
    final ringAccent = isBreak ? GlassTokens.groupPlacements : Colors.white;

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        RepaintBoundary(
          child: SizedBox(
            width: 292,
            height: 292,
            child: Stack(
              alignment: Alignment.center,
              children: [
                Positioned.fill(
                  child: CustomPaint(
                    painter: _HeroProgressRingPainter(
                      progress: progress,
                      isRunning: isRunning,
                      accentColor: ringAccent,
                      ambientSubjectTint: subjectTint,
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 26),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      SizedBox(
                        width: double.infinity,
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text(
                            DurationFormatter.formatClock(displaySeconds),
                            maxLines: 1,
                            softWrap: false,
                            overflow: TextOverflow.visible,
                            style: AppTypography.displayXl.copyWith(
                              fontSize: 58,
                              letterSpacing: -1.2,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        subtitle,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppTypography.bodySm,
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
        if (showCountdownPresets) ...[
          const SizedBox(height: 16),
          Wrap(
            spacing: 8,
            children: [
              for (final mins in const [25, 45, 60, 90])
                TagChip(
                  label: '${mins}m',
                  selected: countdownMinutes == mins,
                  onTap: () => onSelectCountdownMinutes(mins),
                ),
            ],
          ),
          const SizedBox(height: 14),
        ] else ...[
          const SizedBox(height: 18),
          RepaintBoundary(
            child: SizedBox(
              width: 256,
              height: 28,
              child: CustomPaint(
                painter: _DottedPulsePainter(isRunning: isRunning),
              ),
            ),
          ),
          const SizedBox(height: 22),
        ],
      ],
    );
  }
}

class _EmptySubjectsMedallion extends StatelessWidget {
  const _EmptySubjectsMedallion({
    required this.isDarkGlass,
    required this.onCreateFirst,
  });

  final bool isDarkGlass;
  final VoidCallback onCreateFirst;

  @override
  Widget build(BuildContext context) {
    return GlassContainer(
      preset: GlassSurfacePreset.hero,
      isDarkGlass: isDarkGlass,
      width: 500,
      padding: const EdgeInsets.all(40),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            Symbols.school,
            size: 44,
            color: GlassTokens.textPrimary.withValues(alpha: 0.9),
          ),
          const SizedBox(height: 16),
          Text(
            'Create your first subject to start studying',
            textAlign: TextAlign.center,
            style: AppTypography.headlineMd,
          ),
          const SizedBox(height: 10),
          Text(
            'Organize your courses, exams, or coding practice into Groups and Subjects to track focused study blocks.',
            textAlign: TextAlign.center,
            style: AppTypography.bodySm,
          ),
          const SizedBox(height: 24),
          GlassPillButton(
            label: 'Add Subject',
            icon: Symbols.add,
            variant: GlassButtonVariant.primary,
            isDarkGlass: isDarkGlass,
            onPressed: onCreateFirst,
          ),
        ],
      ),
    );
  }
}

class _FocusBottomNoteBar extends StatelessWidget {
  const _FocusBottomNoteBar({
    required this.controller,
    required this.focusNode,
    required this.availableTags,
    required this.selectedTags,
    required this.isDarkGlass,
    required this.onNoteChanged,
    required this.onToggleTag,
  });

  final TextEditingController controller;
  final FocusNode focusNode;
  final List<String> availableTags;
  final List<String> selectedTags;
  final bool isDarkGlass;
  final ValueChanged<String> onNoteChanged;
  final ValueChanged<String> onToggleTag;

  @override
  Widget build(BuildContext context) {
    return ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 700),
      child: GlassContainer(
        preset: GlassSurfacePreset.pill,
        isDarkGlass: isDarkGlass,
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 7),
        child: Row(
          children: [
            Icon(
              Symbols.edit_note,
              size: 19,
              color: GlassTokens.textSecondary,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: TextField(
                controller: controller,
                focusNode: focusNode,
                onChanged: onNoteChanged,
                style: AppTypography.bodyMd,
                decoration: InputDecoration(
                  border: InputBorder.none,
                  isDense: true,
                  contentPadding: const EdgeInsets.symmetric(vertical: 8),
                  hintText: "Add what you're working on...",
                  hintStyle: AppTypography.bodyMd.copyWith(
                    color: GlassTokens.textMuted,
                  ),
                ),
              ),
            ),
            const SizedBox(width: 12),
            for (var i = 0; i < availableTags.length; i++) ...[
              TagChip(
                label: availableTags[i],
                selected: selectedTags.contains(availableTags[i]),
                onTap: () => onToggleTag(availableTags[i]),
              ),
              if (i < availableTags.length - 1) const SizedBox(width: 8),
            ],
          ],
        ),
      ),
    );
  }
}

class _GlassToast extends StatelessWidget {
  const _GlassToast({
    super.key,
    required this.feedback,
    required this.isDarkGlass,
  });

  final TimerActionFeedback feedback;
  final bool isDarkGlass;

  @override
  Widget build(BuildContext context) {
    return GlassContainer(
      preset: GlassSurfacePreset.modal,
      isDarkGlass: isDarkGlass,
      borderRadius: GlassTokens.radiusPill,
      borderGlowColor:
          feedback.isWarning ? GlassTokens.warning : GlassTokens.success,
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 11),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            feedback.isWarning ? Symbols.info : Symbols.check_circle,
            size: 18,
            color:
                feedback.isWarning ? GlassTokens.warning : GlassTokens.success,
          ),
          const SizedBox(width: 10),
          Text(
            feedback.message,
            style: AppTypography.labelLg,
          ),
        ],
      ),
    );
  }
}

class _HeroProgressRingPainter extends CustomPainter {
  const _HeroProgressRingPainter({
    required this.progress,
    required this.isRunning,
    required this.accentColor,
    required this.ambientSubjectTint,
  });

  final double progress;
  final bool isRunning;
  final Color accentColor;
  final Color ambientSubjectTint;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = (math.min(size.width, size.height) / 2) - 8;

    // Subtle track ring with faint active subject tint
    canvas.drawCircle(
      center,
      radius,
      Paint()
        ..color = Color.lerp(Colors.white, ambientSubjectTint, 0.16)!
            .withValues(alpha: 0.24)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3.0,
    );

    final sweep = 2 * math.pi * progress.clamp(0.0, 1.0);
    if (sweep <= 0.001) return;
    final rect = Rect.fromCircle(center: center, radius: radius);

    // Subtle subject-tinted outer aura glow
    canvas.drawArc(
      rect,
      -math.pi / 2,
      sweep,
      false,
      Paint()
        ..color = Color.lerp(accentColor, ambientSubjectTint, 0.30)!
            .withValues(alpha: isRunning ? 0.44 : 0.24)
        ..style = PaintingStyle.stroke
        ..strokeWidth = isRunning ? 9.5 : 6.0
        ..strokeCap = StrokeCap.round
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 9),
    );

    // Crisp luminous ring
    canvas.drawArc(
      rect,
      -math.pi / 2,
      sweep,
      false,
      Paint()
        ..color = accentColor
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3.2
        ..strokeCap = StrokeCap.round,
    );
  }

  @override
  bool shouldRepaint(covariant _HeroProgressRingPainter oldDelegate) =>
      oldDelegate.progress != progress ||
      oldDelegate.isRunning != isRunning ||
      oldDelegate.accentColor != accentColor ||
      oldDelegate.ambientSubjectTint != ambientSubjectTint;
}

class _MiniGoalRingPainter extends CustomPainter {
  const _MiniGoalRingPainter({required this.progress});

  final double progress;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = (size.width / 2) - 2;

    canvas.drawCircle(
      center,
      radius,
      Paint()
        ..color = Colors.white.withValues(alpha: 0.28)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.0,
    );

    canvas.drawArc(
      Rect.fromCircle(center: center, radius: radius),
      -math.pi / 2,
      2 * math.pi * progress.clamp(0.0, 1.0),
      false,
      Paint()
        ..color = Colors.white
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.2
        ..strokeCap = StrokeCap.round,
    );
  }

  @override
  bool shouldRepaint(covariant _MiniGoalRingPainter oldDelegate) =>
      oldDelegate.progress != progress;
}

/// Static frosted focus pulse motif (repaints only when running/idle toggles).
class _DottedPulsePainter extends CustomPainter {
  const _DottedPulsePainter({
    required this.isRunning,
  });

  final bool isRunning;

  static const _barHeights = [
    1, 1, 2, 1, 3, 2, 1, 4, 2, 3, 2, 1, 3, 2, 1, 3, 2, 4, 2, 1, 2, 3, 1, 2, 1,
    1,
  ];

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..style = PaintingStyle.fill;
    final colCount = _barHeights.length;
    final dx = size.width / (colCount - 1);
    final midY = size.height / 2;

    for (var i = 0; i < colCount; i++) {
      final h = _barHeights[i];
      final x = i * dx;
      final distFromCenter =
          ((i - (colCount - 1) / 2).abs()) / (colCount / 2);
      final baseAlpha = isRunning ? 0.80 : 0.54;
      final alpha = (baseAlpha - distFromCenter * 0.42).clamp(0.16, 0.82);
      paint.color = Colors.white.withValues(alpha: alpha);

      for (var row = -h + 1; row < h; row++) {
        final y = midY + row * 4.5;
        canvas.drawCircle(Offset(x, y), 1.35, paint);
      }
    }
  }

  @override
  bool shouldRepaint(covariant _DottedPulsePainter oldDelegate) =>
      oldDelegate.isRunning != isRunning;
}
