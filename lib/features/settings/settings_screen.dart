import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../app/theme/app_theme.dart';
import '../../app/theme/glass_container.dart';
import '../../app/theme/glass_dialog.dart';
import '../../app/theme/glass_pill_button.dart';
import '../../app/theme/glass_segmented_control.dart';
import '../../app/theme/glass_tokens.dart';
import '../../app/theme/group_dot.dart';
import '../../core/models/user_preferences.dart';
import '../../core/providers/app_providers.dart';
import '../../core/services/duration_formatter.dart';
import '../../core/services/system_presence_service.dart';
import '../../core/services/web_platform_service.dart';

/// Screen 6: Settings & Preferences synced directly to
/// `design-references/approved/06_settings.png` (adapted with V1 Local Storage & Backup Card 5).
class SettingsScreen extends ConsumerStatefulWidget {
  const SettingsScreen({super.key});

  @override
  ConsumerState<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends ConsumerState<SettingsScreen> {
  late final TextEditingController _focusMinController;
  late final TextEditingController _shortBreakController;
  late final TextEditingController _longBreakController;

  Timer? _toastTimer;
  String? _toastMessage;
  bool _toastIsError = false;
  IdlePermissionStatus? _idlePermissionStatus;

  @override
  void initState() {
    super.initState();
    final prefs = ref.read(preferencesProvider);
    _focusMinController =
        TextEditingController(text: '${prefs.pomodoroFocusMinutes}');
    _shortBreakController =
        TextEditingController(text: '${prefs.pomodoroShortBreakMinutes}');
    _longBreakController =
        TextEditingController(text: '${prefs.pomodoroLongBreakMinutes}');
    unawaited(_refreshIdlePermissionStatus());
  }

  Future<void> _refreshIdlePermissionStatus() async {
    final queried =
        await SystemPresenceService.queryIdleDetectionPermission();
    if (!mounted) return;
    setState(() => _idlePermissionStatus = queried);

    // If the user already enabled auto-pause and later granted Chrome permission,
    // immediately start IdleDetector so screen-lock detection activates cleanly.
    if (ref.read(preferencesProvider).autoPauseOnLockOrSleep &&
        queried == IdlePermissionStatus.granted) {
      final monitorStatus = await ref
          .read(activeTimerProvider.notifier)
          .syncSystemPresenceMonitor();
      if (mounted) {
        setState(() => _idlePermissionStatus = monitorStatus);
      }
    }
  }

  @override
  void dispose() {
    _toastTimer?.cancel();
    _focusMinController.dispose();
    _shortBreakController.dispose();
    _longBreakController.dispose();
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

  void _showToast(String message, {bool isError = false}) {
    _toastTimer?.cancel();
    setState(() {
      _toastMessage = message;
      _toastIsError = isError;
    });
    _toastTimer = Timer(const Duration(seconds: 3), () {
      if (mounted) {
        setState(() => _toastMessage = null);
      }
    });
  }

  Future<void> _savePrefs(
    UserPreferences next, {
    bool syncTimer = false,
  }) async {
    await ref.read(preferencesProvider.notifier).update(next);
    if (syncTimer) {
      await ref
          .read(activeTimerProvider.notifier)
          .syncIdleTargetWithPreferences();
    }
    _showToast('Preferences saved');
  }

  Future<void> _toggleAutoPause(
    UserPreferences prefs,
    bool enabled,
  ) async {
    if (!enabled) {
      await _savePrefs(prefs.copyWith(autoPauseOnLockOrSleep: false));
      return;
    }

    // If permission is ALREADY granted (pre-queried via navigator.permissions),
    // skip IdleDetector.requestPermission() completely to avoid NotAllowedError.
    // Only invoke requestPermission() synchronously before any await when state == 'prompt'.
    IdlePermissionStatus status;
    if (_idlePermissionStatus == IdlePermissionStatus.granted) {
      status = IdlePermissionStatus.granted;
    } else if (_idlePermissionStatus == IdlePermissionStatus.prompt ||
        _idlePermissionStatus == null) {
      status = await SystemPresenceService.requestIdleDetectionPermission();
    } else {
      status = await SystemPresenceService.queryIdleDetectionPermission();
    }

    await _savePrefs(prefs.copyWith(autoPauseOnLockOrSleep: true));
    final monitorStatus = await ref
        .read(activeTimerProvider.notifier)
        .syncSystemPresenceMonitor();

    if (!mounted) return;
    setState(() {
      _idlePermissionStatus = status == IdlePermissionStatus.granted
          ? monitorStatus
          : (monitorStatus == IdlePermissionStatus.granted
              ? IdlePermissionStatus.granted
              : status);
    });
  }

  String? _autoPauseStatusNote(bool enabled) {
    if (!enabled) return null;
    final status = _idlePermissionStatus ??
        (SystemPresenceService.isIdleDetectorSupported
            ? null
            : IdlePermissionStatus.unsupported);
    return switch (status) {
      IdlePermissionStatus.granted =>
        'Screen lock detection & sleep-gap protection active.',
      IdlePermissionStatus.prompt =>
        'Allow "Your device use" in Chrome site settings for instant screen-lock pause — laptop sleep-gap (>95s) & freeze detection are active.',
      IdlePermissionStatus.denied =>
        'Screen lock permission is blocked in Chrome — laptop sleep-gap (>95s) & freeze auto-pause remain active.',
      IdlePermissionStatus.unsupported =>
        'IdleDetector is unsupported in this browser — laptop sleep-gap (>95s) & freeze auto-pause are active.',
      IdlePermissionStatus.error =>
        'Could not start IdleDetector (see browser console) — laptop sleep-gap (>95s) & freeze auto-pause remain active.',
      null =>
        'Checking screen-lock permission… sleep-gap (>95s) & freeze detection active.',
    };
  }

  Future<void> _exportBackup() async {
    try {
      final json = await ref.read(workspaceCoordinatorProvider).exportBackup();
      final dateStamp = DateFormat('yyyy-MM-dd').format(DateTime.now());
      WebPlatformService.downloadJsonFile(
        'study-tracker-backup-$dateStamp.json',
        json,
      );
      _showToast('Backup exported as JSON');
    } catch (e) {
      _showToast('Export failed: $e', isError: true);
    }
  }

  Future<void> _importBackup(bool isDarkGlass) async {
    final raw = await WebPlatformService.pickJsonFileText();
    if (raw == null || raw.trim().isEmpty) return;

    try {
      final summary =
          await ref.read(workspaceCoordinatorProvider).importBackup(raw);
      final updatedPrefs = ref.read(preferencesProvider);
      _focusMinController.text = '${updatedPrefs.pomodoroFocusMinutes}';
      _shortBreakController.text = '${updatedPrefs.pomodoroShortBreakMinutes}';
      _longBreakController.text = '${updatedPrefs.pomodoroLongBreakMinutes}';
      _showToast(
        'Imported ${summary.groupCount} groups, ${summary.subjectCount} subjects, ${summary.sessionCount} sessions',
      );
    } catch (e) {
      _showToast('Import failed: $e', isError: true);
    }
  }

  Future<void> _confirmClearAll(bool isDarkGlass) async {
    final confirmed = await showAnimatedGlassDialog<bool>(
      context: context,
      barrierAlpha: 0.38,
      builder: (ctx) => Dialog(
        backgroundColor: Colors.transparent,
        elevation: 0,
        child: GlassContainer(
          preset: GlassSurfacePreset.modal,
          isDarkGlass: isDarkGlass,
          width: 440,
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Clear all data & start fresh?',
                  style: AppTypography.headlineMd),
              const SizedBox(height: 10),
              Text(
                'This permanently deletes all local groups, subjects, and study sessions in this browser. Consider exporting a JSON backup first.',
                style: AppTypography.bodySm,
              ),
              const SizedBox(height: 22),
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  GlassPillButton(
                    label: 'Cancel',
                    variant: GlassButtonVariant.secondary,
                    isDarkGlass: isDarkGlass,
                    onPressed: () => Navigator.of(ctx).pop(false),
                  ),
                  const SizedBox(width: 10),
                  GlassPillButton(
                    label: 'Clear Everything',
                    icon: Symbols.delete_forever,
                    variant: GlassButtonVariant.primary,
                    isDarkGlass: isDarkGlass,
                    isDestructive: true,
                    onPressed: () => Navigator.of(ctx).pop(true),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
    if (confirmed == true) {
      await ref.read(workspaceCoordinatorProvider).clearAllAndStartFresh();
      _showToast('Workspace cleared — ready to start fresh');
    }
  }

  Future<void> _confirmRestoreDemo(bool isDarkGlass) async {
    final confirmed = await showAnimatedGlassDialog<bool>(
      context: context,
      barrierAlpha: 0.38,
      builder: (ctx) => Dialog(
        backgroundColor: Colors.transparent,
        elevation: 0,
        child: GlassContainer(
          preset: GlassSurfacePreset.modal,
          isDarkGlass: isDarkGlass,
          width: 440,
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Restore starter demo data?',
                  style: AppTypography.headlineMd),
              const SizedBox(height: 10),
              Text(
                'Replaces current browser storage with the sample College, Placements, GATE, and Projects dataset.',
                style: AppTypography.bodySm,
              ),
              const SizedBox(height: 22),
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  GlassPillButton(
                    label: 'Cancel',
                    variant: GlassButtonVariant.secondary,
                    isDarkGlass: isDarkGlass,
                    onPressed: () => Navigator.of(ctx).pop(false),
                  ),
                  const SizedBox(width: 10),
                  GlassPillButton(
                    label: 'Restore Demo',
                    icon: Symbols.restart_alt,
                    variant: GlassButtonVariant.primary,
                    isDarkGlass: isDarkGlass,
                    onPressed: () => Navigator.of(ctx).pop(true),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
    if (confirmed == true) {
      await ref.read(workspaceCoordinatorProvider).restoreStarterDemoData();
      _showToast('Starter demo data restored');
    }
  }

  @override
  Widget build(BuildContext context) {
    final prefs = ref.watch(preferencesProvider);
    final groups = ref.watch(groupsProvider);
    final subjects = ref.watch(subjectsProvider);
    final sessions = ref.watch(sessionsProvider);
    final isDarkGlass = _isDarkGlass(context, prefs.themeMode);

    return Stack(
      children: [
        SingleChildScrollView(
          padding: const EdgeInsets.only(bottom: 32),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 740),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Padding(
                    padding: const EdgeInsets.only(top: 4, bottom: 20),
                    child: Text('Settings', style: AppTypography.headlineLg),
                  ),

                  // 1. Appearance Card
                  _SettingsSectionCard(
                    icon: Symbols.palette,
                    title: 'Appearance',
                    trailingLabel: 'Theme & Glass Surface',
                    isDarkGlass: isDarkGlass,
                    child: _ThemeModeSelector(
                      selected: prefs.themeMode,
                      isDarkGlass: isDarkGlass,
                      onChanged: (mode) =>
                          _savePrefs(prefs.copyWith(themeMode: mode)),
                    ),
                  ),
                  const SizedBox(height: 18),

                  // 2. Daily Goals & Streak Rules Card
                  _SettingsSectionCard(
                    icon: Symbols.local_fire_department,
                    title: 'Daily Goals & Streak Rules',
                    isDarkGlass: isDarkGlass,
                    child: Column(
                      children: [
                        _NestedSettingsRow(
                          title: 'Daily Study Goal',
                          subtitle:
                              'Target shown on your Focus Timer daily progress ring.',
                          trailing: _MinutesStepperPill(
                            minutes: prefs.dailyGoalMinutes,
                            minMinutes: 30,
                            maxMinutes: 960,
                            stepMinutes: 30,
                            isDarkGlass: isDarkGlass,
                            onChanged: (m) => _savePrefs(
                              prefs.copyWith(dailyGoalMinutes: m),
                            ),
                          ),
                        ),
                        const SizedBox(height: 12),
                        _NestedSettingsRow(
                          title: 'Daily Minimum Study Target',
                          subtitle:
                              'Minimum focused time required to extend your daily streak.',
                          trailing: _MinutesStepperPill(
                            minutes: prefs.dailyStreakMinMinutes,
                            minMinutes: 30,
                            maxMinutes: 720,
                            stepMinutes: 30,
                            isDarkGlass: isDarkGlass,
                            onChanged: (m) => _savePrefs(
                              prefs.copyWith(dailyStreakMinMinutes: m),
                            ),
                          ),
                        ),
                        const SizedBox(height: 12),
                        _NestedSettingsRow(
                          title: 'Weekly Allowed Rest Days',
                          subtitle:
                              'Protects your streak on scheduled off-days (resets Monday).',
                          trailing: _RestDaysSelector(
                            selected: prefs.weeklyAllowedRestDays,
                            isDarkGlass: isDarkGlass,
                            onChanged: (days) => _savePrefs(
                              prefs.copyWith(weeklyAllowedRestDays: days),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 18),

                  // 3. Pomodoro Timer Intervals Card
                  _SettingsSectionCard(
                    icon: Symbols.timer,
                    title: 'Pomodoro Timer Intervals',
                    isDarkGlass: isDarkGlass,
                    child: Column(
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: _IntervalInputBox(
                                label: 'Focus',
                                controller: _focusMinController,
                                isDarkGlass: isDarkGlass,
                                onCommit: (val) {
                                  final clamped = val.clamp(5, 180);
                                  _focusMinController.text = '$clamped';
                                  _savePrefs(
                                    prefs.copyWith(
                                      pomodoroFocusMinutes: clamped,
                                    ),
                                    syncTimer: true,
                                  );
                                },
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: _IntervalInputBox(
                                label: 'Short Break',
                                controller: _shortBreakController,
                                isDarkGlass: isDarkGlass,
                                onCommit: (val) {
                                  final clamped = val.clamp(1, 60);
                                  _shortBreakController.text = '$clamped';
                                  _savePrefs(
                                    prefs.copyWith(
                                      pomodoroShortBreakMinutes: clamped,
                                    ),
                                    syncTimer: true,
                                  );
                                },
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: _IntervalInputBox(
                                label: 'Long Break',
                                controller: _longBreakController,
                                isDarkGlass: isDarkGlass,
                                onCommit: (val) {
                                  final clamped = val.clamp(5, 90);
                                  _longBreakController.text = '$clamped';
                                  _savePrefs(
                                    prefs.copyWith(
                                      pomodoroLongBreakMinutes: clamped,
                                    ),
                                    syncTimer: true,
                                  );
                                },
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        _NestedSettingsRow(
                          title: 'Auto-start breaks',
                          subtitle:
                              'Automatically transition into break countdown when a focus block ends.',
                          trailing: _GlassToggleSwitch(
                            value: prefs.autoStartBreaks,
                            onChanged: (v) => _savePrefs(
                              prefs.copyWith(autoStartBreaks: v),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 18),

                  // 4. Notifications & Shortcuts Card
                  _SettingsSectionCard(
                    icon: Symbols.notifications_active,
                    title: 'Notifications & Shortcuts',
                    isDarkGlass: isDarkGlass,
                    child: Column(
                      children: [
                        _NestedSettingsRow(
                          title: 'Session & break completion sounds',
                          subtitle:
                              'Play a soft chime when a focus or break timer finishes.',
                          trailing: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              TagChip(
                                label: 'Test Chime',
                                onTap: () {
                                  WebPlatformService.playCompletionChime();
                                  _showToast('Played completion chime');
                                },
                              ),
                              const SizedBox(width: 12),
                              _GlassToggleSwitch(
                                value: prefs.soundEnabled,
                                onChanged: (v) => _savePrefs(
                                  prefs.copyWith(soundEnabled: v),
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 12),
                        _NestedSettingsRow(
                          title: 'Auto-pause on screen lock & laptop sleep',
                          subtitle:
                              'Pauses the timer when you lock your Mac or close the lid, while keeping background studying running when switching windows.',
                          note: _autoPauseStatusNote(
                            prefs.autoPauseOnLockOrSleep,
                          ),
                          noteColor: _idlePermissionStatus ==
                                      IdlePermissionStatus.denied ||
                                  _idlePermissionStatus ==
                                      IdlePermissionStatus.error
                              ? GlassTokens.warning
                              : GlassTokens.meshAqua,
                          trailing: _GlassToggleSwitch(
                            value: prefs.autoPauseOnLockOrSleep,
                            onChanged: (v) => _toggleAutoPause(prefs, v),
                          ),
                        ),
                        const SizedBox(height: 12),
                        _NestedSettingsRow(
                          title: 'Keyboard Shortcuts',
                          subtitle: 'Active on the Focus Timer workspace.',
                          trailing: Wrap(
                            spacing: 12,
                            runSpacing: 8,
                            children: const [
                              _ShortcutHintPill(
                                keycap: 'Space',
                                description: '= Start / Pause',
                              ),
                              _ShortcutHintPill(
                                keycap: 'S',
                                description: '= Switch Subject',
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 18),

                  // 5. Local Storage & Backup Card (V1 Local-First)
                  _SettingsSectionCard(
                    icon: Symbols.hard_drive,
                    title: 'Local Storage & Backup',
                    trailingLabel: 'Cloud Sync · Coming in V2',
                    isDarkGlass: isDarkGlass,
                    child: Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        borderRadius:
                            BorderRadius.circular(GlassTokens.radiusDefault),
                        color: GlassTokens.glassTealMid.withValues(alpha: 0.36),
                        border: Border.all(
                          color: Colors.white.withValues(alpha: 0.22),
                        ),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Row(
                            children: [
                              Container(
                                width: 42,
                                height: 42,
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  color: GlassTokens.glassTealMid
                                      .withValues(alpha: 0.65),
                                  border: Border.all(
                                    color: Colors.white.withValues(alpha: 0.45),
                                  ),
                                ),
                                child: const Icon(
                                  Symbols.database,
                                  size: 20,
                                  color: GlassTokens.textPrimary,
                                ),
                              ),
                              const SizedBox(width: 14),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      'Browser Local Persistence',
                                      style: AppTypography.titleMd.copyWith(
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      '${groups.length} groups · ${subjects.length} subjects · ${sessions.length} study sessions',
                                      style: AppTypography.bodySm.tabular,
                                    ),
                                  ],
                                ),
                              ),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 12,
                                  vertical: 5,
                                ),
                                decoration: BoxDecoration(
                                  borderRadius: BorderRadius.circular(
                                    GlassTokens.radiusPill,
                                  ),
                                  color: GlassTokens.glassTealMid
                                      .withValues(alpha: 0.52),
                                  border: Border.all(
                                    color: Colors.white.withValues(alpha: 0.32),
                                  ),
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    const GroupDot(
                                      color: GlassTokens.success,
                                      size: 8,
                                      showRing: false,
                                    ),
                                    const SizedBox(width: 7),
                                    Text(
                                      'Saved locally',
                                      style: AppTypography.labelMd.copyWith(
                                        color: GlassTokens.textPrimary,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 16),
                          Wrap(
                            spacing: 10,
                            runSpacing: 10,
                            children: [
                              GlassPillButton(
                                label: 'Export JSON',
                                icon: Symbols.download,
                                variant: GlassButtonVariant.primary,
                                isDarkGlass: isDarkGlass,
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 16,
                                  vertical: 9,
                                ),
                                onPressed: _exportBackup,
                              ),
                              GlassPillButton(
                                label: 'Import JSON',
                                icon: Symbols.upload,
                                variant: GlassButtonVariant.secondary,
                                isDarkGlass: isDarkGlass,
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 16,
                                  vertical: 9,
                                ),
                                onPressed: () => _importBackup(isDarkGlass),
                              ),
                              GlassPillButton(
                                label: 'Restore Demo Data',
                                icon: Symbols.restart_alt,
                                variant: GlassButtonVariant.secondary,
                                isDarkGlass: isDarkGlass,
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 16,
                                  vertical: 9,
                                ),
                                onPressed: () =>
                                    _confirmRestoreDemo(isDarkGlass),
                              ),
                              GlassPillButton(
                                label: 'Clear / Start Fresh',
                                icon: Symbols.delete_sweep,
                                variant: GlassButtonVariant.secondary,
                                isDarkGlass: isDarkGlass,
                                isDestructive: true,
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 16,
                                  vertical: 9,
                                ),
                                onPressed: () => _confirmClearAll(isDarkGlass),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),

        // Subtle Bottom-Right Auto-Save Toast with Smooth Entry/Exit
        Positioned(
          right: 8,
          bottom: 12,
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
            child: _toastMessage == null
                ? const SizedBox.shrink(key: ValueKey('empty-toast'))
                : GlassContainer(
                    key: ValueKey(_toastMessage),
                    preset: GlassSurfacePreset.modal,
                    isDarkGlass: isDarkGlass,
                    borderRadius: GlassTokens.radiusPill,
                    borderGlowColor: _toastIsError
                        ? GlassTokens.danger
                        : GlassTokens.success,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 18,
                      vertical: 10,
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          _toastIsError ? Symbols.error : Symbols.check_circle,
                          size: 17,
                          color: _toastIsError
                              ? GlassTokens.danger
                              : GlassTokens.success,
                        ),
                        const SizedBox(width: 9),
                        Text(_toastMessage!, style: AppTypography.labelLg),
                      ],
                    ),
                  ),
          ),
        ),
      ],
    );
  }
}

class _SettingsSectionCard extends StatelessWidget {
  const _SettingsSectionCard({
    required this.icon,
    required this.title,
    required this.isDarkGlass,
    required this.child,
    this.trailingLabel,
  });

  final IconData icon;
  final String title;
  final bool isDarkGlass;
  final Widget child;
  final String? trailingLabel;

  @override
  Widget build(BuildContext context) {
    return GlassContainer(
      preset: GlassSurfacePreset.card,
      isDarkGlass: isDarkGlass,
      borderRadius: GlassTokens.radiusSidebar,
      padding: const EdgeInsets.all(24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Icon(icon, size: 20, color: GlassTokens.textPrimary),
              const SizedBox(width: 10),
              Expanded(child: Text(title, style: AppTypography.titleLg)),
              if (trailingLabel != null)
                Text(
                  trailingLabel!,
                  style: AppTypography.labelMd.copyWith(
                    color: GlassTokens.textSecondary,
                  ),
                ),
            ],
          ),
          const SizedBox(height: 16),
          child,
        ],
      ),
    );
  }
}

class _NestedSettingsRow extends StatelessWidget {
  const _NestedSettingsRow({
    required this.title,
    required this.subtitle,
    required this.trailing,
    this.note,
    this.noteColor,
  });

  final String title;
  final String subtitle;
  final Widget trailing;
  final String? note;
  final Color? noteColor;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(GlassTokens.radiusDefault),
        color: GlassTokens.glassTealMid.withValues(alpha: 0.36),
        border: Border.all(
          color: Colors.white.withValues(alpha: 0.22),
        ),
      ),
      child: Wrap(
        alignment: WrapAlignment.spaceBetween,
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: 16,
        runSpacing: 12,
        children: [
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 440),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: AppTypography.titleMd),
                const SizedBox(height: 2),
                Text(subtitle, style: AppTypography.bodySm),
                if (note != null) ...[
                  const SizedBox(height: 6),
                  Text(
                    note!,
                    style: AppTypography.labelMd.copyWith(
                      color: noteColor ?? GlassTokens.meshAqua,
                    ),
                  ),
                ],
              ],
            ),
          ),
          trailing,
        ],
      ),
    );
  }
}

class _ThemeModeSelector extends StatelessWidget {
  const _ThemeModeSelector({
    required this.selected,
    required this.isDarkGlass,
    required this.onChanged,
  });

  final AppGlassThemeMode selected;
  final bool isDarkGlass;
  final ValueChanged<AppGlassThemeMode> onChanged;

  @override
  Widget build(BuildContext context) {
    final options = [
      (
        AppGlassThemeMode.luminousGlass,
        'Luminous Glass',
        const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            GlassTokens.meshTealOcean,
            GlassTokens.meshCoral,
            GlassTokens.meshAqua,
          ],
        ),
      ),
      (
        AppGlassThemeMode.deepDarkGlass,
        'Deep Dark Glass',
        const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF090A0F), Color(0xFF1E293B), Color(0xFF3B82F6)],
        ),
      ),
      (
        AppGlassThemeMode.system,
        'System',
        const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            GlassTokens.meshTealOcean,
            GlassTokens.meshCoral,
            Color(0xFF090A0F),
            Color(0xFF1E293B),
          ],
          stops: [0.0, 0.49, 0.51, 1.0],
        ),
      ),
    ];

    final selectedIdx = options.indexWhere((o) => o.$1 == selected).clamp(0, 2);
    final alignX = -1.0 + selectedIdx.toDouble(); // -1.0, 0.0, +1.0

    return GlassContainer(
      preset: GlassSurfacePreset.pill,
      isDarkGlass: isDarkGlass,
      enableBlur: false,
      padding: const EdgeInsets.all(5),
      child: Stack(
        children: [
          Positioned.fill(
            child: AnimatedAlign(
              duration: const Duration(milliseconds: 220),
              curve: GlassTokens.curveStandard,
              alignment: Alignment(alignX, 0),
              child: FractionallySizedBox(
                widthFactor: 1 / 3,
                heightFactor: 1,
                child: GlassContainer(
                  preset: GlassSurfacePreset.activeLens,
                  isDarkGlass: isDarkGlass,
                  enableBlur: false,
                  borderRadius: GlassTokens.radiusPill,
                  child: const SizedBox.expand(),
                ),
              ),
            ),
          ),
          Row(
            children: [
              for (final opt in options)
                Expanded(
                  child: _ThemeOptionButton(
                    label: opt.$2,
                    swatch: opt.$3,
                    isSelected: selected == opt.$1,
                    onTap: () => onChanged(opt.$1),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _ThemeOptionButton extends StatefulWidget {
  const _ThemeOptionButton({
    required this.label,
    required this.swatch,
    required this.isSelected,
    required this.onTap,
  });

  final String label;
  final Gradient swatch;
  final bool isSelected;
  final VoidCallback onTap;

  @override
  State<_ThemeOptionButton> createState() => _ThemeOptionButtonState();
}

class _ThemeOptionButtonState extends State<_ThemeOptionButton> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: GestureDetector(
        onTap: widget.onTap,
        behavior: HitTestBehavior.opaque,
        child: AnimatedContainer(
          duration: GlassTokens.durationStateChange,
          curve: GlassTokens.curveStandard,
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(GlassTokens.radiusPill),
            color: !widget.isSelected && _hovered
                ? Colors.white.withValues(alpha: 0.08)
                : Colors.transparent,
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Container(
                width: 18,
                height: 18,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: widget.swatch,
                  border: Border.all(
                    color: Colors.white.withValues(alpha: 0.72),
                    width: 1.1,
                  ),
                ),
              ),
              const SizedBox(width: 9),
              Flexible(
                child: Text(
                  widget.label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTypography.labelLg.copyWith(
                    color: widget.isSelected || _hovered
                        ? GlassTokens.textPrimary
                        : GlassTokens.textSecondary,
                    fontWeight:
                        widget.isSelected ? FontWeight.w600 : FontWeight.w500,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _MinutesStepperPill extends StatelessWidget {
  const _MinutesStepperPill({
    required this.minutes,
    required this.minMinutes,
    required this.maxMinutes,
    required this.stepMinutes,
    required this.isDarkGlass,
    required this.onChanged,
  });

  final int minutes;
  final int minMinutes;
  final int maxMinutes;
  final int stepMinutes;
  final bool isDarkGlass;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    return GlassContainer(
      preset: GlassSurfacePreset.pill,
      isDarkGlass: isDarkGlass,
      enableBlur: false,
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          GlassIconButton(
            icon: Symbols.remove,
            size: 30,
            iconSize: 16,
            isDarkGlass: isDarkGlass,
            onPressed: minutes - stepMinutes >= minMinutes
                ? () => onChanged(minutes - stepMinutes)
                : null,
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: Text(
              '${DurationFormatter.formatHumanMinutes(minutes)} / day',
              style: AppTypography.labelLg.tabular,
            ),
          ),
          GlassIconButton(
            icon: Symbols.add,
            size: 30,
            iconSize: 16,
            isDarkGlass: isDarkGlass,
            onPressed: minutes + stepMinutes <= maxMinutes
                ? () => onChanged(minutes + stepMinutes)
                : null,
          ),
        ],
      ),
    );
  }
}

class _RestDaysSelector extends StatelessWidget {
  const _RestDaysSelector({
    required this.selected,
    required this.isDarkGlass,
    required this.onChanged,
  });

  final int selected;
  final bool isDarkGlass;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    return GlassSegmentedControl<int>(
      isDarkGlass: isDarkGlass,
      compact: true,
      selectedValue: selected,
      onChanged: onChanged,
      items: const [
        GlassSegmentItem(value: 0, label: '0 days'),
        GlassSegmentItem(value: 1, label: '1 day / week'),
        GlassSegmentItem(value: 2, label: '2 days'),
        GlassSegmentItem(value: 3, label: '3 days'),
      ],
    );
  }
}

class _IntervalInputBox extends StatelessWidget {
  const _IntervalInputBox({
    required this.label,
    required this.controller,
    required this.isDarkGlass,
    required this.onCommit,
  });

  final String label;
  final TextEditingController controller;
  final bool isDarkGlass;
  final ValueChanged<int> onCommit;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(GlassTokens.radiusDefault),
        color: GlassTokens.glassTealMid.withValues(alpha: 0.36),
        border: Border.all(
          color: Colors.white.withValues(alpha: 0.22),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: AppTypography.labelMd.copyWith(
              color: GlassTokens.textSecondary,
            ),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: GlassContainer(
                  preset: GlassSurfacePreset.input,
                  isDarkGlass: isDarkGlass,
                  enableBlur: false,
                  borderRadius: 12,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 2,
                  ),
                  child: TextField(
                    controller: controller,
                    keyboardType: TextInputType.number,
                    inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                    style: AppTypography.titleLg.tabular,
                    decoration: const InputDecoration(
                      border: InputBorder.none,
                      isDense: true,
                      contentPadding: EdgeInsets.symmetric(vertical: 8),
                    ),
                    onSubmitted: (raw) {
                      final parsed = int.tryParse(raw);
                      if (parsed != null) onCommit(parsed);
                    },
                    onEditingComplete: () {
                      final parsed = int.tryParse(controller.text);
                      if (parsed != null) onCommit(parsed);
                      FocusScope.of(context).unfocus();
                    },
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Text(
                'min',
                style: AppTypography.labelMd.copyWith(
                  color: GlassTokens.textSecondary,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _GlassToggleSwitch extends StatelessWidget {
  const _GlassToggleSwitch({
    required this.value,
    required this.onChanged,
  });

  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      child: GestureDetector(
        onTap: () => onChanged(!value),
        child: AnimatedContainer(
          duration: GlassTokens.durationStateChange,
          curve: GlassTokens.curveStandard,
          width: 48,
          height: 28,
          padding: const EdgeInsets.all(3),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(GlassTokens.radiusPill),
            gradient: value
                ? LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      GlassTokens.meshAqua.withValues(alpha: 0.55),
                      GlassTokens.meshTealBright.withValues(alpha: 0.78),
                    ],
                  )
                : null,
            color: value
                ? null
                : GlassTokens.glassTealMid.withValues(alpha: 0.56),
            border: Border.all(
              color: Colors.white.withValues(alpha: value ? 0.78 : 0.34),
              width: 1.1,
            ),
            boxShadow: value
                ? [
                    BoxShadow(
                      color: GlassTokens.meshAqua.withValues(alpha: 0.34),
                      blurRadius: 14,
                    ),
                  ]
                : null,
          ),
          child: AnimatedAlign(
            duration: GlassTokens.durationStateChange,
            curve: GlassTokens.curveStandard,
            alignment: value ? Alignment.centerRight : Alignment.centerLeft,
            child: Container(
              width: 20,
              height: 20,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: Colors.white,
                boxShadow: [
                  BoxShadow(
                    color: const Color(0xFF082D36).withValues(alpha: 0.35),
                    blurRadius: 6,
                    offset: const Offset(0, 2),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _ShortcutHintPill extends StatelessWidget {
  const _ShortcutHintPill({
    required this.keycap,
    required this.description,
  });

  final String keycap;
  final String description;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(GlassTokens.radiusPill),
        color: GlassTokens.glassTealMid.withValues(alpha: 0.44),
        border: Border.all(color: Colors.white.withValues(alpha: 0.28)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(8),
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  Colors.white.withValues(alpha: 0.22),
                  GlassTokens.glassTealMid.withValues(alpha: 0.55),
                ],
              ),
              border: Border.all(
                color: Colors.white.withValues(alpha: 0.60),
              ),
            ),
            child: Text(
              keycap,
              style: AppTypography.labelMd.copyWith(
                color: GlassTokens.textPrimary,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          const SizedBox(width: 7),
          Text(
            description,
            style: AppTypography.labelMd.copyWith(
              color: GlassTokens.textPrimary,
            ),
          ),
        ],
      ),
    );
  }
}
