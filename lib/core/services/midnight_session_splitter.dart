import 'package:uuid/uuid.dart';

import '../models/study_session.dart';

/// Splits any study session crossing local midnight (`00:00`) into linked daily slices
/// sharing `splitParentId`, guaranteeing accurate daily Calendar blocks, KPIs, and Heatmaps.
abstract final class MidnightSessionSplitter {
  static const _uuid = Uuid();

  static List<StudySession> splitIfCrossesMidnight(StudySession session) {
    final startLocal = session.startTimeUtc.toLocal();
    final endLocal = session.endTimeUtc.toLocal();

    if (!endLocal.isAfter(startLocal)) {
      return [session];
    }

    final startDay = DateTime(startLocal.year, startLocal.month, startLocal.day);
    final endDay = DateTime(endLocal.year, endLocal.month, endLocal.day);

    // Same local calendar day (or ends exactly at 00:00 of the next day).
    if (startDay == endDay ||
        (endLocal.hour == 0 &&
            endLocal.minute == 0 &&
            endLocal.second == 0 &&
            endDay.difference(startDay).inDays == 1)) {
      return [session];
    }

    final parentId = session.splitParentId ?? session.id;
    final slices = <StudySession>[];
    var cursor = startLocal;
    var index = 0;

    while (cursor.isBefore(endLocal)) {
      final nextMidnight = DateTime(cursor.year, cursor.month, cursor.day + 1);
      final sliceEnd = nextMidnight.isBefore(endLocal) ? nextMidnight : endLocal;
      final duration = sliceEnd.difference(cursor).inSeconds;

      if (duration > 0) {
        slices.add(
          session.copyWith(
            id: index == 0 ? session.id : _uuid.v4(),
            startTimeUtc: cursor.toUtc(),
            endTimeUtc: sliceEnd.toUtc(),
            durationSeconds: duration,
            splitParentId: parentId,
          ),
        );
        index++;
      }
      cursor = sliceEnd;
    }

    return slices.isEmpty ? [session] : slices;
  }
}
