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
/// Moves the start forward by whole periods on the local wall clock, then
/// returns UTC. Closed by arithmetic so multi-year series do not hit a loop
/// guard and silently retire themselves.
DateTime nexNextOccurrence(DateTime start, NoteRepeat repeat, DateTime now) {
  var at = start.toLocal();
  final step = switch (repeat) {
    NoteRepeat.once => 0,
    NoteRepeat.daily => 1,
    NoteRepeat.weekly => 7,
  };
  if (step == 0) return start;
  final localNow = now.toLocal();
  if (!at.isAfter(localNow)) {
    final daysBehind = localNow.difference(at).inDays;
    final periodsBehind = daysBehind ~/ step;
    at = DateTime(
      at.year,
      at.month,
      at.day + step * (periodsBehind + 1),
      at.hour,
      at.minute,
    );
  }
  for (var guard = 0; guard < 800 && !at.isAfter(localNow); guard++) {
    at = DateTime(at.year, at.month, at.day + step, at.hour, at.minute);
  }
  return at.toUtc();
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
  ///   already passed unanswered (and is not before the series start), that
  ///   ring is returned so the live Recap/Nudge can flag today's slip without
  ///   blaming the age of the series.
  DateTime? reminderDueAt(DateTime now, {bool includeMissedToday = true}) {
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
      final prevLocal = DateTime(
        nextLocal.year,
        nextLocal.month,
        nextLocal.day - step,
        nextLocal.hour,
        nextLocal.minute,
      );
      final startLocal = due.toLocal();
      final sameDay =
          prevLocal.year == localNow.year &&
          prevLocal.month == localNow.month &&
          prevLocal.day == localNow.day;
      if (sameDay &&
          !prevLocal.isBefore(startLocal) &&
          !prevLocal.isAfter(localNow)) {
        return prevLocal.toUtc();
      }
    }
    return next;
  }
}
