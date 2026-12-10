import 'package:flutter/material.dart';
import 'package:nex_client/modules/module_api.dart';

/// The appointment reading of a salon notebook (2.9.18): every record the
/// notebook holds, placed by the day it is waiting for rather than by the
/// day it was written. A visit booked ahead is an appointment on its own
/// day; a visit already happened stands for the follow-up its record still
/// names — the lash fill due three weeks later — and one whose follow-up
/// has already passed gathers at the top, where the thing a person most
/// needs to call about is. A cancelled visit or a no-show is neither an
/// appointment nor history: it keeps its own corner, because a view that
/// quietly drops a record is a view nobody trusts.
///
/// Bands, first-read-first: overdue follow-ups, today, then the days ahead
/// — one band a day, so the list reads like the book at the front desk —
/// then the visits that have happened, then the cancelled ones. Records
/// with no day of their own stay in the view's own «no date» corner, the
/// way every grouped view leaves them.
const beautyAppointmentsView = NotebookViewSpec(
  'appointments',
  'Appointments',
  'نوبت‌ها',
  grouper: _beautyAppointmentGroup,
  icon: Icons.event_available_outlined,
);

NotebookGroup? _beautyAppointmentGroup(
  NotebookTemplate template,
  Map<String, Object?> body,
) => beautyAppointmentGroup(template, body);

/// Where the bands sit. Bands sort by descending order, so the smallest of
/// these reads last: a follow-up already past is the first thing read, and
/// a cancelled visit is the last. The day bands sit between «today» and
/// «past» on their own scale: a day's order is its distance run backwards,
/// so the nearest day reads first.
const _overdueOrder = 4.0;
const _todayOrder = 3.0;
const _pastOrder = -1e13;
const _cancelledOrder = -2e13;

NotebookGroup? beautyAppointmentGroup(
  NotebookTemplate template,
  Map<String, Object?> body, {
  DateTime? now,
}) {
  if (notebookVisitNoService(body) != null) {
    return NotebookGroup(
      key: 'cancelled',
      order: _cancelledOrder,
      label: (context) => notebookWords(
        'Cancelled visits',
        'مراجعه‌های لغوشده',
      ).inContext(context),
    );
  }
  final clock = now ?? DateTime.now();
  final today = DateTime(clock.year, clock.month, clock.day);
  final visit = template.dateKey == null
      ? null
      : notebookDay(body[template.dateKey]);
  final follow = beautyFollowUpDay(template, body);
  // The day this record is waiting for: the visit while it is still ahead
  // or today, and once it has happened, the follow-up its record still
  // names. A record with neither — a visit that is simply over — is
  // history, not an appointment, and its own band says so.
  final DateTime? waiting = visit != null && !visit.isBefore(today)
      ? visit
      : follow;
  if (waiting == null) {
    if (visit == null) return null;
    return NotebookGroup(
      key: 'past',
      order: _pastOrder,
      label: (context) =>
          notebookWords('Past visits', 'مراجعه‌های گذشته').inContext(context),
    );
  }
  if (waiting.isBefore(today)) {
    return NotebookGroup(
      key: 'overdue',
      order: _overdueOrder,
      label: (context) => notebookWords(
        'Overdue follow-up',
        'ترمیم عقب‌افتاده',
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

/// The follow-up day a visit's record still stands for: the first due day
/// the notebook keeps that falls on or after the visit itself — the lash
/// fill three weeks later, the next keratin session. A due day before the
/// visit is a step toward it — the trial before a wedding updo — not a
/// return the visit stands for, and no band is built from it. Null when the
/// notebook keeps no such day or the record does not hold one.
DateTime? beautyFollowUpDay(
  NotebookTemplate template,
  Map<String, Object?> body,
) {
  final visit = template.dateKey == null
      ? null
      : notebookDay(body[template.dateKey]);
  for (final field in template.fields) {
    if (!field.due) continue;
    final day = notebookDay(body[field.key]);
    if (day == null) continue;
    if (visit != null && day.isBefore(visit)) continue;
    return day;
  }
  return null;
}
