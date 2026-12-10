/// The recurring engines of the notebook kit (2.9.19): the fixed cycle a
/// template sets once for every record it holds, the rhythm a record
/// carries in its own fields — every N days, months or years — and the run
/// a course counts as its sessions are held. One file for the ways a
/// notebook's records repeat and progress; the rest of the kit reads them
/// through `module_api.dart`.
library;

import 'package:nex_data/nex_data.dart' show ModuleRecord;

import '../platform/display_date.dart' show nexPersianDate;
import 'module_dates.dart' show NexModuleMonth;
import 'module_notebooks.dart';

/// The day a completed visit's follow-up is auto-calculated for (2.9.18):
/// the visit day moved on by the rhythm the notebook names — the lash
/// fill three weeks later, the keratin session a month later. Null when
/// the notebook keeps no rhythm, when the visit has not happened yet, or
/// when the record already holds a follow-up of its own — including one
/// the person deliberately cleared, which is a choice, not an omission.
DateTime? notebookCycleDay(
  NotebookTemplate template,
  Map<String, Object?> saved,
  Map<String, Object?> seed,
  DateTime now,
) {
  final cycle = template.cycle;
  if (cycle == null || template.dateKey == null) return null;
  if (saved.containsKey(cycle.field) ||
      seed.containsKey(cycle.field) ||
      saved['cycleCleared'] == true ||
      seed['cycleCleared'] == true) {
    return null;
  }
  final day = notebookDay(saved[template.dateKey]);
  if (day == null || day.isAfter(DateTime(now.year, now.month, now.day))) {
    return null;
  }
  return DateTime(day.year, day.month, day.day + cycle.days);
}

/// A day moved on by a rhythm: [count] of [unit] ('day', 'week', 'month' or
/// 'year'), the way a person counts maintenance — «every 6 months» is the
/// same month-day six months on, and a month-day a shorter month cannot
/// hold (the 31st of a 30-day month, the 29th of February in a common
/// year, or the 30th of Esfand in a common solar year) settles on that
/// month's last day rather than skipping the month. Null when the unit is
/// not one of the four.
///
/// When [solar] is true, monthly and yearly steps follow the Jalali (Solar
/// Hijri) calendar boundaries instead of Gregorian months.
DateTime? notebookRhythmAdvance(
  DateTime day,
  int count,
  String unit, {
  bool solar = false,
}) {
  if (count < 1) return null;
  const days = {'day', 'week'};
  if (days.contains(unit)) {
    return DateTime(
      day.year,
      day.month,
      day.day + count * (unit == 'week' ? 7 : 1),
    );
  }
  final months = switch (unit) {
    'month' => count,
    'year' => count * 12,
    _ => null,
  };
  if (months == null) return null;
  if (solar) {
    final jalali = nexPersianDate(day);
    final target = NexModuleMonth(
      true,
      jalali.year,
      jalali.month,
    ).shift(months);
    final clamped = jalali.day > target.days ? target.days : jalali.day;
    return target.dayAt(clamped);
  }
  // The last day of the month the rhythm lands in, so the 31st of October
  // plus a month is the 30th of November and the 29th of February in a leap
  // year plus a year is the 28th of the next one.
  final held = DateTime(day.year, day.month + months + 1, 0).day;
  return DateTime(
    day.year,
    day.month + months,
    day.day > held ? held : day.day,
  );
}

/// The history a completion leaves in the record's own log (2.9.19): a row
/// dated the day the work was done, added when the log does not already
/// hold one for that day — the same row the "done today" action writes
/// ahead of a save, so whichever path a completion arrives by, through the
/// action or through the form's own fields, the record keeps the history
/// its rhythm promises. The map is the body being saved, changed in place.
void notebookRhythmLogCompletion(
  Map<String, Object?> saved,
  NotebookRhythm rhythm,
) {
  final done = notebookDay(saved[rhythm.from]);
  if (done == null) return;
  final rows = notebookRows(saved[rhythm.log]);
  if (rows.any((row) => notebookDay(row[rhythm.logDate]) == done)) return;
  saved[rhythm.log] = [
    ...rows,
    {rhythm.logDate: notebookDateText(done)},
  ];
}

/// The turn a completed record's rhythm books next, and the field it is
/// booked into (2.9.19): the record's own rhythm first — every N days,
/// months or years, counted from the day the work was done — then the fixed
/// rhythm a template names for all of its records, as [notebookCycleDay]
/// reads it. Null when there is nothing to book: no rhythm anywhere, work
/// that has not happened yet, or a due day the record already holds.
///
/// A due day at or after the computed one is the person's own choice — a
/// turn deliberately pushed back, including one that now sits beyond the
/// rhythm's own arithmetic, stays pushed back. A stale due day, one the
/// rhythm has already moved past, is rebooked. And a due day the person
/// cleared stays cleared — but only until the work happens again: a new
/// completion day is a new completion, and the rhythm runs from it.
({String field, DateTime day})? notebookRhythmBooking(
  NotebookTemplate template,
  Map<String, Object?> saved,
  Map<String, Object?> seed,
  DateTime now, {
  bool solar = false,
}) {
  final rhythm = template.rhythm;
  if (rhythm != null) {
    final done = notebookDay(saved[rhythm.from]);
    if (done == null || done.isAfter(DateTime(now.year, now.month, now.day))) {
      return null;
    }
    final count = notebookWholeRial(
      notebookText(saved[rhythm.every]),
      money: false,
    );
    final unitKey = notebookText(saved[rhythm.unit]);
    if (count == null || count < 1) return null;
    final computed = notebookRhythmAdvance(done, count, unitKey, solar: solar);
    if (computed == null) return null;
    final held = notebookDay(saved[rhythm.due]);
    if (held != null && !held.isBefore(computed)) return null;
    if (held == null &&
        ((seed.containsKey(rhythm.due) &&
                notebookDay(seed[rhythm.from]) == done) ||
            notebookDay(saved['rhythmDueClearedFor']) == done ||
            notebookDay(seed['rhythmDueClearedFor']) == done)) {
      return null;
    }
    return (field: rhythm.due, day: computed);
  }
  final day = notebookCycleDay(template, saved, seed, now);
  final cycle = template.cycle;
  return day == null || cycle == null ? null : (field: cycle.field, day: day);
}

/// The records a course of this notebook runs in — one person's or one
/// group's sessions, counted oldest first. The date comes from the record,
/// never from its edit time, so correcting an old session does not
/// renumber the course.
Map<String, int> notebookSessionNumbers(
  List<ModuleRecord> pages,
  NotebookTemplate template,
) {
  final courses = <String, List<ModuleRecord>>{};
  for (final page in pages) {
    if (page.body['archived'] == true) continue;
    if (page.body['template'] != template.key) continue;
    final who = notebookCourseKey(template, page.body);
    if (who.isEmpty) continue;
    (courses[who] ??= []).add(page);
  }
  final numbers = <String, int>{};
  for (final sessions in courses.values) {
    sessions.sort((a, b) {
      final byDay = _notebookDayOf(
        a,
        template.dateKey,
      ).compareTo(_notebookDayOf(b, template.dateKey));
      return byDay != 0 ? byDay : a.id.compareTo(b.id);
    });
    for (final (index, session) in sessions.indexed) {
      numbers[session.id] = index + 1;
    }
  }
  return numbers;
}

DateTime _notebookDayOf(ModuleRecord record, String? dateKey) =>
    notebookDay(dateKey == null ? null : record.body[dateKey]) ??
    record.updatedAt;

/// The key one record's course is known by:
/// - Explicit `courseId` first (`course:<id>`), so repeat courses for the same
///   student and separate courses for different students who share a name
///   never collide.
/// - Legacy sessions saved without `courseId` stay in their own `legacy:`
///   namespace so they are never guessed into an explicit course, and separate
///   students by stable `person.id` (when present) plus course facets
///   (`repeatVisitFields` such as subject, package, or group).
/// - Empty for a notebook whose records run in no course of their own.
String notebookCourseKey(NotebookTemplate template, Map<String, Object?> body) {
  if (template.titleKey != 'person' && template.titleKey != 'group') {
    return '';
  }
  final explicit = notebookText(body['courseId']);
  if (explicit.isNotEmpty) return 'course:$explicit';
  final title = notebookClientId(template.title(body));
  if (title.isEmpty) return '';
  final String identity;
  if (template.titleKey == 'person') {
    final personId = notebookText(notebookMap(body['person'])['id']);
    identity = personId.isNotEmpty ? 'id:$personId' : 'name:$title';
  } else {
    identity = 'group:$title';
  }
  final facets = <String>[
    for (final key in template.repeatVisitFields ?? const <String>[])
      if (notebookClientId(notebookText(body[key])) case final value
          when value.isNotEmpty)
        '$key:$value',
  ];
  return facets.isEmpty
      ? 'legacy:$identity'
      : 'legacy:$identity|${facets.join('|')}';
}

/// The sessions a course's record promises in the whole program (2.9.19) —
/// the count field the sessions family reads, `programSessions`, when the
/// record holds one. Each record carries its own promise so an old page
/// never renumbers a course the person has since re-bought.
int? notebookCourseTotal(Map<String, Object?> body) {
  final total = notebookWholeRial(
    notebookText(body['programSessions']),
    money: false,
  );
  return total != null && total >= 1 ? total : null;
}

/// How far the course has run against its own promise: the number of the
/// session this record is, over the total it promises, with the sessions
/// still owed — «session 4 of 12», 8 to go. Null when the record promises
/// no total, so a course that is simply open stays simply open.
({int number, int total, int remaining})? notebookCourseProgress(
  Map<String, Object?> body,
  int number,
) {
  final total = notebookCourseTotal(body);
  if (total == null) return null;
  return (
    number: number,
    total: total,
    remaining: (total - number).clamp(0, total),
  );
}

/// The attendance a course has run on, as its streak: the consecutive
/// sessions, newest first, that were attended — «present» on the roster
/// field the sessions family reads. Sessions with no attendance recorded
/// break neither the run nor the count; an absent one ends it. Zero when
/// the course has no attended session to count.
int notebookAttendanceStreak(List<ModuleRecord> sessions) {
  var streak = 0;
  for (final session in sessions) {
    final attendance = notebookText(session.body['attendance']);
    if (attendance == 'present') {
      streak++;
      continue;
    }
    if (attendance.isEmpty) continue;
    break;
  }
  return streak;
}
