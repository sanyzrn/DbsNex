import 'package:flutter/material.dart';
import 'package:nex_client/modules/module_api.dart';

/// The calendar reading of a sessions notebook (2.9.19): every record the
/// notebook holds, placed by the day it is waiting for rather than by the day
/// it was written. A session booked ahead sits on its own day; a session
/// already held stands for the next date its record still names — the next
/// tutoring appointment, the exam a study page is working toward — and one
/// whose day has passed without being marked off gathers at the top, where
/// the thing a person most needs to reschedule is. A cancelled appointment
/// or a no-show is neither a session on the calendar nor history: it keeps
/// its own corner, because a view that quietly drops a record is a view
/// nobody trusts.
///
/// Bands, first-read-first: overdue, today, then the days ahead — one band
/// a day, so the list reads like the week's calendar page — then the
/// sessions that have been held, then the cancelled ones. Records with no
/// day of their own stay in the view's own «no date» corner, the way every
/// grouped view leaves them.
const sessionsScheduleView = NotebookViewSpec(
  'schedule',
  'Schedule',
  'برنامهٔ جلسه‌ها',
  grouper: _sessionsScheduleGroup,
  icon: Icons.calendar_month_outlined,
);

NotebookGroup? _sessionsScheduleGroup(
  NotebookTemplate template,
  Map<String, Object?> body,
) => sessionsScheduleGroup(template, body);

/// Where the bands sit. Bands sort by descending order, so the smallest of
/// these reads last: an overdue session is the first thing read, and a
/// cancelled one the last. The day bands sit between «today» and «held» on
/// their own scale: a day's order is its distance run backwards, so the
/// nearest day reads first.
const _overdueOrder = 4.0;
const _todayOrder = 3.0;
const _pastOrder = -1e13;
const _cancelledOrder = -2e13;

NotebookGroup? sessionsScheduleGroup(
  NotebookTemplate template,
  Map<String, Object?> body, {
  DateTime? now,
}) {
  if (notebookVisitNoService(body) != null) {
    return NotebookGroup(
      key: 'cancelled',
      order: _cancelledOrder,
      label: (context) => notebookWords(
        'Cancelled appointments',
        'نوبت‌های لغوشده',
      ).inContext(context),
    );
  }
  final clock = now ?? DateTime.now();
  final today = DateTime(clock.year, clock.month, clock.day);
  final day = template.dateKey == null
      ? null
      : notebookDay(body[template.dateKey]);
  final follow = sessionsFollowUpDay(template, body);
  // The day this record is waiting for: the session while it is still
  // ahead or today, and once it has been held, the next date its record
  // still names. A record with neither — a session that is simply over —
  // is history, not an appointment, and its own band says so.
  // The appointment log records explicit completion, unlike session logs
  // whose old entries are treated as held unless they have a follow-up.
  final bookedAppointment =
      template.key == 'appointments' && !template.complete(body);
  final DateTime? waiting =
      day != null &&
          (bookedAppointment ||
              (template.key != 'appointments' && !day.isBefore(today)))
      ? day
      : follow;
  if (waiting == null) {
    if (day == null) return null;
    return NotebookGroup(
      key: 'held',
      order: _pastOrder,
      label: (context) => notebookWords(
        'Sessions held',
        'جلسه‌های برگزارشده',
      ).inContext(context),
    );
  }
  if (waiting.isBefore(today)) {
    return NotebookGroup(
      key: 'overdue',
      order: _overdueOrder,
      label: (context) => notebookWords(
        'Overdue sessions',
        'جلسه‌های عقب‌افتاده',
      ).inContext(context),
    );
  }
  if (waiting.isAtSameMomentAs(today)) {
    return NotebookGroup(
      key: 'today',
      order: _todayOrder,
      label: (context) => notebookWords('Today', 'امروز').inContext(context),
    );
  }
  return NotebookGroup(
    key: notebookDateText(waiting),
    order: -waiting.millisecondsSinceEpoch,
    label: (context) => nexModuleDateLabel(context, waiting),
  );
}

/// The next day a held session's record still stands for: the first due day
/// the record keeps that falls on or after the session itself — the next
/// tutoring session a week on, the exam a study page is reaching for. A
/// due day before the session is a step toward it, not a return it stands
/// for, and no band is built from it. Null when the record keeps no such
/// day.
DateTime? sessionsFollowUpDay(
  NotebookTemplate template,
  Map<String, Object?> body,
) {
  final day = template.dateKey == null
      ? null
      : notebookDay(body[template.dateKey]);
  for (final field in template.fields) {
    if (!field.due || field.hidden || field.key == template.dateKey) continue;
    final candidate = notebookDay(body[field.key]);
    if (candidate == null) continue;
    if (day != null && candidate.isBefore(day)) continue;
    return candidate;
  }
  return null;
}
