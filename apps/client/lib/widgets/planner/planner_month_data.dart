part of 'planner_month_sheet.dart';

typedef PlanMonthDays = Map<DateTime, List<PlanAgendaEntry>>;

/// Keep usable sources visible without treating an incomplete read as an
/// empty month. The same snapshot feeds the dots and the expanded agenda.
class PlanMonthIncomplete implements Exception {
  const PlanMonthIncomplete(this.days);
  final PlanMonthDays days;
}

/// Only reads. Never run the scheduled-note delivery sweep or a module's
/// reminder upkeep while browsing another month.
Future<PlanMonthDays> loadPlannerMonth(
  NexServices services,
  AppLocalizations l10n, {
  required DateTime from,
  required DateTime to,
  required DateTime now,
  PlanCalendarData? initial,
}) async {
  var incomplete = false;
  Future<List<T>> read<T>(Future<List<T>> Function() source) async {
    try {
      return await source();
    } catch (_) {
      incomplete = true;
      return <T>[];
    }
  }

  final until = DateTime(to.year, to.month, to.day + 1);
  final (commitments, scheduled, notes, dues) = await (
    initial == null
        ? read(services.commitments)
        : Future.value(initial.commitments),
    initial == null
        ? read(services.scheduledNotes)
        : Future.value(initial.scheduledNotes),
    read(() => services.planNotes(from, until)),
    read(
      () => nexLoadPlanModuleDues(
        services,
        l10n,
        from: from,
        // Module ranges include both endpoints. A date at midnight
        // otherwise drops every later timed slot on the last day.
        to: until.subtract(const Duration(microseconds: 1)),
        forMonth: true,
        now: now,
        onIncomplete: () => incomplete = true,
      ),
    ),
  ).wait;
  final days = buildPlanCalendarEntries(
    PlanCalendarData(
      commitments: commitments,
      scheduledNotes: scheduled,
      reminderNotes: notes,
      archiveReturns: notes,
    ),
    from: from,
    to: to,
    now: now,
  );
  // The day planner only needs open dues. A month also shows completed
  // and elapsed occurrences actually returned by active tools.
  final today = DateUtils.dateOnly(now);
  final seen = <(String, String, DateTime)>{};
  for (final due in dues) {
    final at = due.at.toLocal();
    if (at.isBefore(from) ||
        !at.isBefore(until) ||
        !seen.add((due.moduleId, due.id, at))) {
      continue;
    }
    final day = DateUtils.dateOnly(at);
    (days[day] ??= []).add(
      PlanAgendaEntry(
        id: 'module:${due.moduleId}:${due.id}:${at.microsecondsSinceEpoch}',
        kind: PlanEntryKind.moduleDue,
        moduleDue: due,
        title: due.isSensitive ? '' : due.title.trim(),
        at: at,
        isDone: due.done,
        isOverdue:
            !due.done &&
            !due.passes &&
            (due.isDateOnly ? day.isBefore(today) : at.isBefore(now)),
      ),
    );
  }
  if (incomplete) throw PlanMonthIncomplete(days);
  return days;
}

PlanMonthDays _monthDays(PlanMonthDays source, DateTime from, DateTime to) {
  final result = <DateTime, List<PlanAgendaEntry>>{};
  final seen = <String>{};
  for (final items in source.values) {
    for (final item in items) {
      if (item.isOptional || item.kind == PlanEntryKind.dailyNudge) continue;
      final day = DateUtils.dateOnly(item.at.toLocal());
      if (day.isBefore(from) || day.isAfter(to) || !seen.add(item.id)) continue;
      (result[day] ??= []).add(item);
    }
  }
  return result;
}
