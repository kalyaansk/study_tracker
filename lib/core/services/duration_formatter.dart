/// Consistent time and duration formatters across timers, sidebar, calendar, and analytics.
abstract final class DurationFormatter {
  /// Formats total seconds as `HH:MM:SS` (`00:42:18`).
  static String formatClock(int totalSeconds) {
    final safe = totalSeconds < 0 ? 0 : totalSeconds;
    final hours = safe ~/ 3600;
    final minutes = (safe % 3600) ~/ 60;
    final seconds = safe % 60;
    return '${_two(hours)}:${_two(minutes)}:${_two(seconds)}';
  }

  /// Compact browser tab title format: `42:18` when < 1 hour, `1:12:05` when >= 1 hour.
  static String formatTabClock(int totalSeconds) {
    final safe = totalSeconds < 0 ? 0 : totalSeconds;
    final hours = safe ~/ 3600;
    final minutes = (safe % 3600) ~/ 60;
    final seconds = safe % 60;
    if (hours > 0) {
      return '$hours:${_two(minutes)}:${_two(seconds)}';
    }
    return '${_two(minutes)}:${_two(seconds)}';
  }

  /// Formats accumulated duration as `1h 20m`, `45m`, or `0m`.
  static String formatHuman(int totalSeconds) {
    final safeMinutes = (totalSeconds < 0 ? 0 : totalSeconds) ~/ 60;
    return formatHumanMinutes(safeMinutes);
  }

  static String formatHumanMinutes(int totalMinutes) {
    final safe = totalMinutes < 0 ? 0 : totalMinutes;
    final hours = safe ~/ 60;
    final mins = safe % 60;
    if (hours == 0) return '${mins}m';
    if (mins == 0) return '${hours}h 00m';
    return '${hours}h ${_two(mins)}m';
  }

  /// Compact format for sidebar/pills (`1h 20m`, `5h`, `45m`, `0m`).
  static String formatCompactMinutes(int totalMinutes) {
    final safe = totalMinutes < 0 ? 0 : totalMinutes;
    final hours = safe ~/ 60;
    final mins = safe % 60;
    if (hours == 0) return '${mins}m';
    if (mins == 0) return '${hours}h';
    return '${hours}h ${_two(mins)}m';
  }

  /// Formats weekly target minutes as `12h/wk` or `7.5h/wk`.
  static String formatWeeklyTarget(int minutes) {
    if (minutes <= 0) return 'No target';
    if (minutes % 60 == 0) {
      return '${minutes ~/ 60}h/wk';
    }
    final hours = minutes / 60.0;
    return '${hours.toStringAsFixed(1)}h/wk';
  }

  static String _two(int v) => v.toString().padLeft(2, '0');
}
