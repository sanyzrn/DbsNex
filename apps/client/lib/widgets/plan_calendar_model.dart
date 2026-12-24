import 'package:nex_core/nex_core.dart';

/// Every kind of scheduled entry Nex can place on the Plan calendar.
enum PlanEntryKind {
  recurring,
  scheduledNote,
  noteReminder,
  archiveReturn,
  dailyNudge,
  loanDue,
  moduleDue,
}

/// Date-only loan metadata. No names or amounts enter the Plan model.
typedef PlanLoanDue = ({String id, DateTime day, bool lent});

/// Projection of any active module's `duesBetween()` item into Plan.
///
/// When [isSensitive] is true (financial/health modules or `private: true`),
/// consumers must never display [title] or money amounts in general surfaces;
/// the model itself strips [title] before creating a [PlanAgendaEntry].
class PlanModuleDue {
  const PlanModuleDue({
    required this.id,
    required this.moduleId,
    required this.moduleTitle,
    required this.recordKind,
    required this.recordId,
    required this.at,
    required this.kind,
    this.title = '',
    this.label,
    this.isSensitive = false,
    this.isDateOnly = true,
    this.done = false,
    this.passes = false,
  });

  final String id;
  final String moduleId;
  final String moduleTitle;
  final String recordKind;
  final String recordId;
  final DateTime at;
  final String kind;
  final String title;
  final String? label;
  final bool isSensitive;
  final bool isDateOnly;
  final bool done;
  final bool passes;

  bool isOver(DateTime today) =>
      done ||
      (passes && at.isBefore(DateTime(today.year, today.month, today.day)));
}

/// Raw core Nex and active module records fed into [buildPlanCalendarEntries].
class PlanCalendarData {
  const PlanCalendarData({
    this.commitments = const [],
    this.loanDues = const [],
    this.moduleDues = const [],
    this.scheduledNotes = const [],
    this.reminderNotes = const [],
    this.archiveReturns = const [],
    this.dailyNudgeEnabled = false,
    this.dailyNudgeMinutes,
    this.dailyNudgeMemories = true,
  });

  final List<NexCommitment> commitments;
  final List<PlanLoanDue> loanDues;
  final List<PlanModuleDue> moduleDues;
  final List<ScheduledNote> scheduledNotes;
  final List<Note> reminderNotes;
  final List<Note> archiveReturns;
  final bool dailyNudgeEnabled;
  final int? dailyNudgeMinutes;
  final bool dailyNudgeMemories;
}

/// One resolved occurrence on a specific local calendar day.
class PlanAgendaEntry {
  const PlanAgendaEntry({
    required this.id,
    required this.kind,
    required this.at,
    required this.title,
    this.commitment,
    this.loanDue,
    this.moduleDue,
    this.note,
    this.scheduledNote,
    this.isNextOccurrence = false,
    this.isSnoozed = false,
    this.originalDueAt,
    this.isAdvanceAlert = false,
    this.actualDueAt,
    this.sameDayAdvanceAt,
    this.isOverdue = false,
    this.isDone = false,
    this.repeat = NoteRepeat.once,
    this.clearsOnDone = false,
    this.isOptional = false,
  });

  final String id;
  final PlanEntryKind kind;

  /// Local date and wall-clock time this entry falls on.
  final DateTime at;

  /// Human-readable headline (empty when a media/file note has no text yet,
  /// or when a sensitive module item is masked for privacy).
  final String title;

  final NexCommitment? commitment;
  final PlanLoanDue? loanDue;
  final PlanModuleDue? moduleDue;
  final Note? note;
  final ScheduledNote? scheduledNote;

  bool get isDateOnly =>
      kind == PlanEntryKind.loanDue || (moduleDue?.isDateOnly ?? false);

  bool get isPrivateModuleItem => moduleDue?.isSensitive ?? false;

  /// True only for a recurring item's active [NexCommitment.dueAt] occurrence,
  /// which is the one that can be moved, snoozed or skipped.
  final bool isNextOccurrence;

  /// True when the active recurring occurrence was moved/snoozed from its
  /// scheduled anchor.
  final bool isSnoozed;

  /// The scheduled anchor before a move/snooze, when it differs from [at].
  final DateTime? originalDueAt;

  /// True when this entry represents an advance heads-up (from
  /// [NexCommitment.effectiveLead]) on an earlier day than the actual due time.
  final bool isAdvanceAlert;

  /// The actual due time an advance alert is warning about.
  final DateTime? actualDueAt;

  /// When a recurring item's advance heads-up starts earlier on the *same*
  /// calendar day as its due time (kept on the due row instead of creating a
  /// duplicate entry).
  final DateTime? sameDayAdvanceAt;

  final bool isOverdue;
  final bool isDone;
  final NoteRepeat repeat;
  final bool clearsOnDone;

  /// True for optional markers such as Daily Nudge that only notify when there
  /// is something waiting.
  final bool isOptional;
}

/// Resolves all core Nex scheduled entries falling between [from] and [to]
/// (inclusive calendar days) in local time, grouped by date-only local day.
///
/// Rules enforced here:
/// - Recurring items follow [nexOccurrences] (paused excluded; moves, snoozes
///   and skips reflected accurately). Advance notice ([NexCommitment.effectiveLead])
///   for an upcoming next occurrence is distinguished from the actual due time:
///   same-day heads-ups stay attached to the due row (no duplicate), while
///   earlier-day heads-ups appear as a clearly marked advance alert pointing at
///   the actual due date.
/// - Scheduled notes appear once at their local [ScheduledNote.releaseAt] and
///   never duplicate as note reminders.
/// - One-time and repeating (`daily`/`weekly`) note reminders follow local
///   wall-clock recurrence matching `NexReminders.computeNextOccurrence`.
/// - Archive returns appear only for notes actively set aside with an explicit
///   [Note.setAsideUntil] that has not elapsed at [now].
/// - Daily Nudge appears only when enabled, from [now]'s day onward, as an
///   optional marker.
Map<DateTime, List<PlanAgendaEntry>> buildPlanCalendarEntries(
  PlanCalendarData data, {
  required DateTime from,
  required DateTime to,
  required DateTime now,
}) {
  final fromDay = _dateOnly(from);
  final toDay = _dateOnly(to);
  if (toDay.isBefore(fromDay)) return const {};
  final until = DateTime(toDay.year, toDay.month, toDay.day + 1);
  final today = _dateOnly(now);

  bool inRange(DateTime local) =>
      !local.isBefore(fromDay) && local.isBefore(until);

  final byDay = <DateTime, List<PlanAgendaEntry>>{};
  void add(PlanAgendaEntry entry) {
    final day = _dateOnly(entry.at);
    if (day.isBefore(fromDay) || day.isAfter(toDay)) return;
    byDay.putIfAbsent(day, () => []).add(entry);
  }

  // 1. Recurring items + advance alerts.
  final seenCommitments = <String>{};
  for (final commitment in data.commitments) {
    if (commitment.paused || !seenCommitments.add(commitment.id)) continue;
    final lead = commitment.effectiveLead;
    final hasAdvance = !commitment.isOverdue(now) && lead > Duration.zero;
    final advanceAt = hasAdvance ? commitment.dueAt.subtract(lead) : null;
    final sameDayAdvance =
        advanceAt != null && _sameDay(advanceAt, commitment.dueAt)
        ? advanceAt
        : null;

    final occurrences = nexOccurrences(
      commitment,
      from: fromDay,
      to: until.subtract(const Duration(microseconds: 1)),
      // An hourly schedule is the densest. Allow for a moved occurrence
      // alongside the regular slots in this window.
      max: until.difference(fromDay).inHours + 2,
    );
    final seenOccurrenceMs = <int>{};
    final dueDays = <DateTime>{};
    for (final at in occurrences) {
      if (!seenOccurrenceMs.add(at.millisecondsSinceEpoch)) continue;
      final isNext = at == commitment.dueAt;
      final hasScheduledDue = commitment.details['scheduledDue'] != null;
      final isSnoozed = isNext && hasScheduledDue;
      final original = isSnoozed && commitment.scheduledDue != commitment.dueAt
          ? commitment.scheduledDue
          : null;
      dueDays.add(_dateOnly(at));
      add(
        PlanAgendaEntry(
          id: 'recurring:${commitment.id}:${at.millisecondsSinceEpoch}',
          kind: PlanEntryKind.recurring,
          at: at,
          title: commitment.title.trim(),
          commitment: commitment,
          isNextOccurrence: isNext,
          isSnoozed: isSnoozed,
          originalDueAt: original,
          sameDayAdvanceAt: isNext ? sameDayAdvance : null,
          isOverdue: isNext && commitment.isOverdue(now),
        ),
      );
    }

    // Earlier-day advance heads-up for the upcoming next occurrence.
    if (advanceAt != null &&
        sameDayAdvance == null &&
        inRange(advanceAt) &&
        !dueDays.contains(_dateOnly(advanceAt))) {
      add(
        PlanAgendaEntry(
          id: 'advance:${commitment.id}:${advanceAt.millisecondsSinceEpoch}',
          kind: PlanEntryKind.recurring,
          at: advanceAt,
          title: commitment.title.trim(),
          commitment: commitment,
          isAdvanceAlert: true,
          actualDueAt: commitment.dueAt,
        ),
      );
    }
  }

  // 2. Scheduled notes arriving in the timeline.
  final scheduledIds = <String>{};
  for (final scheduled in data.scheduledNotes) {
    if (!scheduledIds.add(scheduled.id)) continue;
    final at = scheduled.releaseAt.toLocal();
    if (!inRange(at)) continue;
    add(
      PlanAgendaEntry(
        id: 'scheduled:${scheduled.id}',
        kind: PlanEntryKind.scheduledNote,
        at: at,
        title: _previewLine(scheduled.content),
        scheduledNote: scheduled,
        isOverdue: at.isBefore(now),
      ),
    );
  }

  // 3. One-time and repeating note reminders.
  final seenReminders = <String>{};
  for (final note in data.reminderNotes) {
    final stored = note.dueAt;
    if (note.isDeleted ||
        stored == null ||
        scheduledIds.contains(note.id) ||
        !seenReminders.add(note.id)) {
      continue;
    }
    final start = stored.toLocal();
    if (!start.isBefore(until) ||
        (note.dueRepeat == NoteRepeat.once && start.isBefore(fromDay))) {
      continue;
    }
    final startDay = _dateOnly(start);
    final title = _notePreview(note);
    switch (note.dueRepeat) {
      case NoteRepeat.once:
        final done = note.reminderAckedAt != null;
        add(
          PlanAgendaEntry(
            id: 'reminder:${note.id}:${start.millisecondsSinceEpoch}',
            kind: PlanEntryKind.noteReminder,
            at: start,
            title: title,
            note: note,
            isDone: done,
            isOverdue: !done && start.isBefore(now),
            repeat: NoteRepeat.once,
            clearsOnDone: note.dueClears,
          ),
        );
      case NoteRepeat.daily:
        final first = fromDay.isAfter(startDay) ? fromDay : startDay;
        for (
          var day = first;
          !day.isAfter(toDay);
          day = DateTime(day.year, day.month, day.day + 1)
        ) {
          final at = DateTime(
            day.year,
            day.month,
            day.day,
            start.hour,
            start.minute,
          );
          add(
            PlanAgendaEntry(
              id: 'reminder:${note.id}:${at.millisecondsSinceEpoch}',
              kind: PlanEntryKind.noteReminder,
              at: at,
              title: title,
              note: note,
              isDone: note.reminderAnsweredOn(at),
              repeat: NoteRepeat.daily,
            ),
          );
        }
      case NoteRepeat.weekly:
        final base = fromDay.isAfter(startDay) ? fromDay : startDay;
        final delta = (start.weekday - base.weekday) % 7;
        final first = DateTime(base.year, base.month, base.day + delta);
        for (
          var day = first;
          !day.isAfter(toDay);
          day = DateTime(day.year, day.month, day.day + 7)
        ) {
          final at = DateTime(
            day.year,
            day.month,
            day.day,
            start.hour,
            start.minute,
          );
          add(
            PlanAgendaEntry(
              id: 'reminder:${note.id}:${at.millisecondsSinceEpoch}',
              kind: PlanEntryKind.noteReminder,
              at: at,
              title: title,
              note: note,
              isDone: note.reminderAnsweredOn(at),
              repeat: NoteRepeat.weekly,
            ),
          );
        }
    }
  }

  // 4. Notes set to return from Archive on a specific date.
  final seenArchive = <String>{};
  for (final note in data.archiveReturns) {
    final until = note.setAsideUntil;
    if (note.isDeleted ||
        until == null ||
        !note.isSetAside(now) ||
        !seenArchive.add(note.id)) {
      continue;
    }
    final at = until.toLocal();
    if (!inRange(at)) continue;
    add(
      PlanAgendaEntry(
        id: 'archive:${note.id}',
        kind: PlanEntryKind.archiveReturn,
        at: at,
        title: _notePreview(note),
        note: note,
      ),
    );
  }

  // 5. Daily Nudge as an optional marker when enabled (today and future days).
  final nudgeMinutes = data.dailyNudgeMinutes;
  if (data.dailyNudgeEnabled && nudgeMinutes != null) {
    final hour = (nudgeMinutes ~/ 60).clamp(0, 23);
    final minute = (nudgeMinutes % 60).clamp(0, 59);
    final first = fromDay.isAfter(today) ? fromDay : today;
    for (
      var day = first;
      !day.isAfter(toDay);
      day = DateTime(day.year, day.month, day.day + 1)
    ) {
      final at = DateTime(day.year, day.month, day.day, hour, minute);
      add(
        PlanAgendaEntry(
          id: 'nudge:${nexDayKey(day)}',
          kind: PlanEntryKind.dailyNudge,
          at: at,
          title: '',
          isOptional: true,
        ),
      );
    }
  }

  for (final due in data.loanDues) {
    add(
      PlanAgendaEntry(
        id: 'loan-due:${due.id}',
        kind: PlanEntryKind.loanDue,
        at: due.day,
        title: '',
        loanDue: due,
        isOverdue: due.day.isBefore(today),
      ),
    );
  }

  final seenModuleDues = <String>{};
  for (final due in data.moduleDues) {
    if (due.isOver(today)) continue;
    final key = '${due.moduleId}:${due.id}';
    if (!seenModuleDues.add(key)) continue;
    final at = due.at.toLocal();
    if (!inRange(at)) continue;
    final day = _dateOnly(at);
    // Keep sensitive module titles completely out of the shared agenda entry.
    final safeTitle = due.isSensitive ? '' : due.title.trim();
    add(
      PlanAgendaEntry(
        id: 'module:$key',
        kind: PlanEntryKind.moduleDue,
        at: at,
        title: safeTitle,
        moduleDue: due,
        isDone: due.done,
        isOverdue: !due.passes && day.isBefore(today),
      ),
    );
  }

  for (final list in byDay.values) {
    list.sort(_compareEntries);
  }
  return byDay;
}

/// Filters resolved calendar entries by [filter] (null keeps every type).
Map<DateTime, List<PlanAgendaEntry>> filterPlanCalendarEntries(
  Map<DateTime, List<PlanAgendaEntry>> byDay,
  PlanEntryKind? filter,
) {
  if (filter == null) return byDay;
  final out = <DateTime, List<PlanAgendaEntry>>{};
  for (final entry in byDay.entries) {
    final matched = [
      for (final item in entry.value)
        if (item.kind == filter) item,
    ];
    if (matched.isNotEmpty) out[entry.key] = matched;
  }
  return out;
}

/// Counts entries per type across the visible period, for the filter strip.
Map<PlanEntryKind, int> countPlanEntriesByKind(
  Map<DateTime, List<PlanAgendaEntry>> byDay,
) {
  final counts = {for (final kind in PlanEntryKind.values) kind: 0};
  for (final entries in byDay.values) {
    for (final entry in entries) {
      counts[entry.kind] = (counts[entry.kind] ?? 0) + 1;
    }
  }
  return counts;
}

/// How many entries a day cell marks on the calendar grid.
///
/// Optional markers (Daily Nudge) never mark every day of the month as busy
/// when viewing all types; they light up the grid only when the user filters
/// specifically to Daily Nudge.
int planDayMarkerCount(List<PlanAgendaEntry> entries, {PlanEntryKind? filter}) {
  if (entries.isEmpty) return 0;
  if (filter == PlanEntryKind.dailyNudge) return entries.length;
  var count = 0;
  for (final entry in entries) {
    if (!entry.isOptional) count++;
  }
  return count;
}

int _compareEntries(PlanAgendaEntry a, PlanAgendaEntry b) {
  final time = a.at.compareTo(b.at);
  if (time != 0) return time;
  final weight = _weightOf(a).compareTo(_weightOf(b));
  if (weight != 0) return weight;
  final kind = a.kind.index.compareTo(b.kind.index);
  if (kind != 0) return kind;
  final title = a.title.compareTo(b.title);
  return title != 0 ? title : a.id.compareTo(b.id);
}

int _weightOf(PlanAgendaEntry entry) {
  if (entry.isOptional) return 2;
  if (entry.isAdvanceAlert) return 1;
  return 0;
}

DateTime _dateOnly(DateTime value) =>
    DateTime(value.year, value.month, value.day);

bool _sameDay(DateTime a, DateTime b) =>
    a.year == b.year && a.month == b.month && a.day == b.day;

String _previewLine(String? raw) {
  if (raw == null || raw.trim().isEmpty) return '';
  return NexMarkdownText.preview(raw).replaceAll(RegExp(r'\s+'), ' ').trim();
}

String _notePreview(Note note) {
  final primary = _previewLine(note.displayText);
  if (primary.isNotEmpty) return primary;
  final derived = _previewLine(note.searchableDerivedText);
  if (derived.isNotEmpty) return derived;
  return '';
}
