import 'note.dart';

// When a reminder next means something, in one place.
//
// A repeating reminder's stored time is when its series *started*. After the
// first ring that is in the past, and will stay there for as long as the
// note exists — the alarm is moved forward when it is scheduled, the stored
// time never is. So everything that reads a reminder shares this rule so the
// alarm scheduler, Recap, facts, ledger, plain report, and Daily Nudge agree.
//
// Pure: no storage, no clock of its own.

/// The first time a reminder starting at [start], repeating every [repeat],
/// is still ahead of [now].
///
/// Moves the start forward by whole calendar days/weeks on the local wall
/// clock, then returns UTC. Closed by arithmetic so multi-year series do not
/// hit a loop guard and silently retire themselves.
DateTime nexNextOccurrence(DateTime start, NoteRepeat repeat, DateTime now) =>
    nexNextOccurrenceInZone(
      start,
      repeat,
      now,
      toWallClock: (value) => value.toLocal(),
      wallToUtc: (year, month, day, hour, minute) =>
          DateTime(year, month, day, hour, minute).toUtc(),
    );

/// Calendar-date implementation of [nexNextOccurrence] parameterized by zone
/// conversion so DST transitions can be verified deterministically.
DateTime nexNextOccurrenceInZone(
  DateTime start,
  NoteRepeat repeat,
  DateTime now, {
  required DateTime Function(DateTime) toWallClock,
  required DateTime Function(int year, int month, int day, int hour, int minute)
  wallToUtc,
}) {
  final step = switch (repeat) {
    NoteRepeat.once => 0,
    NoteRepeat.daily => 1,
    NoteRepeat.weekly => 7,
  };
  if (step == 0) return start;
  final startWall = toWallClock(start);
  final nowWall = toWallClock(now);
  final nowUtc = now.toUtc();
  final calendarDaysBehind =
      DateTime.utc(nowWall.year, nowWall.month, nowWall.day)
          .difference(
            DateTime.utc(startWall.year, startWall.month, startWall.day),
          )
          .inDays;
  final periodsBehind = calendarDaysBehind <= 0
      ? 0
      : calendarDaysBehind ~/ step;
  var rolled = DateTime.utc(
    startWall.year,
    startWall.month,
    startWall.day + step * periodsBehind,
    startWall.hour,
    startWall.minute,
  );
  var candidateUtc = wallToUtc(
    rolled.year,
    rolled.month,
    rolled.day,
    rolled.hour,
    rolled.minute,
  );
  for (var guard = 0; guard < 800 && !candidateUtc.isAfter(nowUtc); guard++) {
    rolled = DateTime.utc(
      rolled.year,
      rolled.month,
      rolled.day + step,
      rolled.hour,
      rolled.minute,
    );
    candidateUtc = wallToUtc(
      rolled.year,
      rolled.month,
      rolled.day,
      rolled.hour,
      rolled.minute,
    );
  }
  return candidateUtc;
}

/// [Note.dueAt] read consistently across reminders, Recap, and Daily Nudge.
extension NoteReminderDue on Note {
  /// Whether this note's reminder repeats on its own.
  bool get repeats => dueRepeat != NoteRepeat.once;

  /// The moment this note's reminder next means something, read at [now], or
  /// null when there is nothing left to wait on.
  ///
  /// - A one-off reminder is its stored time until **Done** answers it
  ///   (`reminderAckedAt != null`), after which it returns `null` on all days.
  /// - A repeating reminder advances to its next occurrence. If answered today
  ///   (`reminderAnsweredOn(localNow)`), it advances past the end of the
  ///   local day. Otherwise, when [includeMissedToday] is true and today's ring
  ///   already passed unanswered (and is not before the series start and not
  ///   after [missedBefore] when supplied), that ring is returned so the live
  ///   Recap/Nudge can flag today's slip without predicting future misses or
  ///   blaming the age of the series.
  DateTime? reminderDueAt(
    DateTime now, {
    bool includeMissedToday = true,
    DateTime? missedBefore,
  }) {
    final due = dueAt;
    if (due == null) return null;
    if (dueRepeat == NoteRepeat.once) {
      return reminderAckedAt == null ? due : null;
    }
    final localNow = now.toLocal();
    if (reminderAnsweredOn(localNow)) {
      final endOfDay = DateTime(
        localNow.year,
        localNow.month,
        localNow.day,
        23,
        59,
        59,
        999,
      );
      return nexNextOccurrence(due, dueRepeat, endOfDay);
    }
    final next = nexNextOccurrence(due, dueRepeat, localNow);
    if (includeMissedToday) {
      final step = dueRepeat == NoteRepeat.daily ? 1 : 7;
      final nextLocal = next.toLocal();
      final prevCal = DateTime.utc(
        nextLocal.year,
        nextLocal.month,
        nextLocal.day - step,
      );
      final prevLocal = DateTime(
        prevCal.year,
        prevCal.month,
        prevCal.day,
        nextLocal.hour,
        nextLocal.minute,
      );
      final startLocal = due.toLocal();
      final cutoffLocal = (missedBefore ?? now).toLocal();
      final sameDay =
          prevLocal.year == localNow.year &&
          prevLocal.month == localNow.month &&
          prevLocal.day == localNow.day;
      if (sameDay &&
          !prevLocal.isBefore(startLocal) &&
          !prevLocal.isAfter(localNow) &&
          !prevLocal.isAfter(cutoffLocal)) {
        return prevLocal.toUtc();
      }
    }
    return next;
  }
}
