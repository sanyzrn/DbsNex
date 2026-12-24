import 'package:nex_core/nex_core.dart';

import '../../platform/display_date.dart';
import '../../platform/tools_for_assistant.dart';
import '../plan_calendar_model.dart';

/// Modules whose dates are treated as sensitive in Plan (financial, health,
/// and belongings): titles and amounts stay masked, and entries are strictly
/// excluded from bulk or automatic rescheduling.
///
/// Extends [nexToolsKeptOnPhone] with `installments`, which carries payment
/// deadlines just like `cheques` and `lent_borrowed`.
const nexSensitivePlanModuleIds = <String>{
  ...nexToolsKeptOnPhone,
  'installments',
};

/// Conservative assumed duration for point-in-time timed items in conflict
/// detection and Timeline rendering, so back-to-back slots like 10:00 and
/// 10:30 never raise false overlap warnings.
const planDefaultSlot = Duration(minutes: 30);

/// Default planning day window (08:00–20:00 = 12 hours).
const planDayStartHour = 8;
const planDayEndHour = 20;

/// Returns whether [entry] represents a financial, health, or otherwise
/// sensitive due that must stay masked and protected from general moves.
bool isPlanEntrySensitive(PlanAgendaEntry entry) {
  if (entry.kind == PlanEntryKind.loanDue) return true;
  if (entry.moduleDue case final due?) {
    return due.isSensitive || nexSensitivePlanModuleIds.contains(due.moduleId);
  }
  if (entry.kind == PlanEntryKind.recurring) {
    final amount = entry.commitment?.amountMinor;
    if (amount != null && amount > 0) return true;
  }
  return false;
}

/// Returns whether [entry] may participate in bulk or conflict-suggestion
/// rescheduling (still ALWAYS behind an explicit user confirmation).
///
/// Sensitive dues (cheques, instalments, medicine, loans, payment-bearing
/// recurring items) and module-owned records are strictly excluded.
bool canRescheduleInBulk(PlanAgendaEntry entry) {
  if (entry.isDone || entry.isOptional || entry.isAdvanceAlert) return false;
  if (isPlanEntrySensitive(entry)) return false;
  return switch (entry.kind) {
    PlanEntryKind.recurring =>
      entry.isNextOccurrence && entry.commitment != null,
    PlanEntryKind.scheduledNote => entry.scheduledNote != null,
    PlanEntryKind.noteReminder =>
      entry.note != null && entry.repeat == NoteRepeat.once,
    PlanEntryKind.archiveReturn ||
    PlanEntryKind.dailyNudge ||
    PlanEntryKind.loanDue ||
    PlanEntryKind.moduleDue => false,
  };
}

/// Returns whether an individual entry can be moved from the Planner's own
/// confirmed reschedule sheet. Module records open their owning tool instead.
bool canMoveEntryIndividually(PlanAgendaEntry entry) {
  if (entry.isDone || entry.isOptional || entry.isAdvanceAlert) return false;
  return switch (entry.kind) {
    PlanEntryKind.recurring =>
      entry.isNextOccurrence && entry.commitment != null,
    PlanEntryKind.scheduledNote => entry.scheduledNote != null,
    PlanEntryKind.noteReminder => entry.note != null,
    PlanEntryKind.archiveReturn ||
    PlanEntryKind.dailyNudge ||
    PlanEntryKind.loanDue ||
    PlanEntryKind.moduleDue => false,
  };
}

/// Whether [entry] belongs to the day's all-day / untimed section.
bool isPlanAllDay(PlanAgendaEntry entry) =>
    entry.isDateOnly || entry.kind == PlanEntryKind.archiveReturn;

/// How busy a calendar day is, derived from real non-optional entries.
enum PlanLoadLevel { free, light, balanced, busy }

class PlanDayLoad {
  const PlanDayLoad({
    required this.openCount,
    required this.doneCount,
    required this.totalCount,
    required this.timedMinutes,
    required this.freeMinutes,
    required this.level,
  });

  final int openCount;
  final int doneCount;
  final int totalCount;
  final int timedMinutes;
  final int freeMinutes;
  final PlanLoadLevel level;

  double get progress => totalCount == 0 ? 0 : doneCount / totalCount;

  /// Compact 0..1 ratio for the 7-day ribbon workload bar.
  double get barRatio {
    if (totalCount == 0) return 0;
    final raw = (openCount * 14 + timedMinutes ~/ 6) / 100.0;
    return raw.clamp(0.22, 1.0);
  }
}

/// Summarises workload for a single day's resolved [entries].
/// Optional Daily Nudge markers never inflate workload.
PlanDayLoad planDayLoad(List<PlanAgendaEntry> entries) {
  final concrete = [
    for (final e in entries)
      if (!e.isOptional && !e.isAdvanceAlert) e,
  ];
  final total = concrete.length;
  final done = concrete.where((e) => e.isDone).length;
  final open = total - done;
  var timedMinutes = 0;
  for (final e in concrete) {
    if (!e.isDone && !isPlanAllDay(e)) {
      timedMinutes += planDefaultSlot.inMinutes;
    }
  }
  final budgetMinutes = (planDayEndHour - planDayStartHour) * 60;
  final freeMinutes = (budgetMinutes - timedMinutes).clamp(0, budgetMinutes);
  final score = open * 14 + timedMinutes ~/ 6;
  final level = total == 0
      ? PlanLoadLevel.free
      : score >= 95
      ? PlanLoadLevel.busy
      : score >= 45
      ? PlanLoadLevel.balanced
      : PlanLoadLevel.light;
  return PlanDayLoad(
    openCount: open,
    doneCount: done,
    totalCount: total,
    timedMinutes: timedMinutes,
    freeMinutes: freeMinutes,
    level: level,
  );
}

/// Soonest active undone timed entry on a day, or null when none remain.
PlanAgendaEntry? planNextUp(
  List<PlanAgendaEntry> dayEntries,
  DateTime now, {
  required DateTime selectedDay,
}) {
  final timed = [
    for (final e in dayEntries)
      if (!e.isDone && !e.isOptional && !e.isAdvanceAlert && !isPlanAllDay(e))
        e,
  ]..sort((a, b) => a.at.compareTo(b.at));
  if (timed.isEmpty) return null;
  final sameDay =
      selectedDay.year == now.year &&
      selectedDay.month == now.month &&
      selectedDay.day == now.day;
  if (!sameDay) return timed.first;
  for (final e in timed) {
    if (e.at.add(planDefaultSlot).isAfter(now)) return e;
  }
  return null;
}

/// One detected time overlap between two active timed entries.
class PlanConflictPair {
  const PlanConflictPair({
    required this.first,
    required this.second,
    this.movable,
    this.suggestedAt,
  });

  final PlanAgendaEntry first;
  final PlanAgendaEntry second;

  /// Whichever entry is safe to suggest moving (null when both are protected
  /// or owned by modules).
  final PlanAgendaEntry? movable;

  /// Non-overlapping candidate slot on the same day, if one fits.
  final DateTime? suggestedAt;
}

class PlanConflicts {
  const PlanConflicts({required this.pairs, required this.entryIds});

  final List<PlanConflictPair> pairs;
  final Set<String> entryIds;

  bool get isEmpty => pairs.isEmpty;
  bool get isNotEmpty => pairs.isNotEmpty;
}

/// Detects genuinely overlapping active timed entries on a single day.
///
/// When [notBefore] is supplied (for example, `now + 15m` when viewing today),
/// suggested free slots are guaranteed not to land in the past.
PlanConflicts planDetectConflicts(
  List<PlanAgendaEntry> dayEntries, {
  required DateTime day,
  DateTime? notBefore,
}) {
  final timed = [
    for (final e in dayEntries)
      if (!e.isDone && !e.isOptional && !e.isAdvanceAlert && !isPlanAllDay(e))
        e,
  ]..sort((a, b) => a.at.compareTo(b.at));

  final pairs = <PlanConflictPair>[];
  final ids = <String>{};
  for (var i = 0; i < timed.length; i++) {
    for (var j = i + 1; j < timed.length; j++) {
      final a = timed[i];
      final b = timed[j];
      final aEnd = a.at.add(planDefaultSlot);
      final bEnd = b.at.add(planDefaultSlot);
      if (a.at.isBefore(bEnd) && b.at.isBefore(aEnd)) {
        final movable = canRescheduleInBulk(b)
            ? b
            : (canRescheduleInBulk(a) ? a : null);
        DateTime? suggestion;
        if (movable != null) {
          var after = movable.id == a.id ? bEnd : aEnd;
          if (notBefore != null && after.isBefore(notBefore)) {
            after = notBefore;
          }
          suggestion = planFindFirstFreeSlot(
            dayEntries,
            day: day,
            after: after,
            ignoreEntryId: movable.id,
          );
        }
        pairs.add(
          PlanConflictPair(
            first: a,
            second: b,
            movable: movable,
            suggestedAt: suggestion,
          ),
        );
        ids
          ..add(a.id)
          ..add(b.id);
      }
    }
  }
  return PlanConflicts(pairs: pairs, entryIds: ids);
}

/// Searches `08:00..22:00` on [day] for the first open window of [slot]
/// starting at or after [after] (rounded up to 15-minute increments).
DateTime? planFindFirstFreeSlot(
  List<PlanAgendaEntry> dayEntries, {
  required DateTime day,
  required DateTime after,
  Duration slot = planDefaultSlot,
  String? ignoreEntryId,
}) {
  final dayStart = DateTime(day.year, day.month, day.day, planDayStartHour);
  final dayEnd = DateTime(day.year, day.month, day.day, 22);
  var candidate = after.isBefore(dayStart) ? dayStart : after;
  // Round up to the nearest 15-minute boundary.
  final mod = candidate.minute % 15;
  if (mod != 0 || candidate.second != 0 || candidate.millisecond != 0) {
    candidate = DateTime(
      candidate.year,
      candidate.month,
      candidate.day,
      candidate.hour,
      candidate.minute + (15 - mod),
    );
  }
  final busy = [
    for (final e in dayEntries)
      if (!e.isDone &&
          !e.isOptional &&
          !e.isAdvanceAlert &&
          !isPlanAllDay(e) &&
          e.id != ignoreEntryId)
        (start: e.at, end: e.at.add(planDefaultSlot)),
  ]..sort((a, b) => a.start.compareTo(b.start));

  while (!candidate.add(slot).isAfter(dayEnd)) {
    final end = candidate.add(slot);
    DateTime? bump;
    for (final block in busy) {
      if (candidate.isBefore(block.end) && end.isAfter(block.start)) {
        if (bump == null || block.end.isAfter(bump)) bump = block.end;
      }
    }
    if (bump == null) return candidate;
    final rem = bump.minute % 15;
    candidate = DateTime(
      bump.year,
      bump.month,
      bump.day,
      bump.hour,
      bump.minute + (rem == 0 ? 0 : 15 - rem),
    );
  }
  return null;
}

/// Free gaps of at least [minGap] between active timed items on [day].
List<({DateTime start, Duration duration})> planFindFreeGaps(
  List<PlanAgendaEntry> dayEntries, {
  required DateTime day,
  int startHour = planDayStartHour,
  int endHour = planDayEndHour,
  Duration minGap = const Duration(minutes: 60),
}) {
  final start = DateTime(day.year, day.month, day.day, startHour);
  final end = DateTime(day.year, day.month, day.day, endHour);
  final busy = [
    for (final e in dayEntries)
      if (!e.isDone && !e.isOptional && !e.isAdvanceAlert && !isPlanAllDay(e))
        (start: e.at, end: e.at.add(planDefaultSlot)),
  ]..sort((a, b) => a.start.compareTo(b.start));

  final gaps = <({DateTime start, Duration duration})>[];
  var cursor = start;
  for (final b in busy) {
    if (b.end.isBefore(start) || b.start.isAfter(end)) continue;
    if (b.start.isAfter(cursor)) {
      final d = b.start.difference(cursor);
      if (d >= minGap) gaps.add((start: cursor, duration: d));
    }
    if (b.end.isAfter(cursor)) cursor = b.end;
  }
  if (end.isAfter(cursor)) {
    final d = end.difference(cursor);
    if (d >= minGap) gaps.add((start: cursor, duration: d));
  }
  return gaps;
}

/// A discreet grouped representation of sensitive/private module items on a
/// day so financial and health titles/amounts never leak in general surfaces.
class PlanPrivateGroup {
  const PlanPrivateGroup({
    required this.moduleId,
    required this.moduleTitle,
    required this.count,
    required this.earliestAt,
    required this.isDateOnly,
  });

  final String moduleId;
  final String moduleTitle;
  final int count;
  final DateTime earliestAt;
  final bool isDateOnly;
}

/// Splits [entries] into public items and per-module private groups.
({List<PlanAgendaEntry> publicEntries, List<PlanPrivateGroup> privateGroups})
planPartitionPrivacy(List<PlanAgendaEntry> entries) {
  final pub = <PlanAgendaEntry>[];
  final grouped = <String, List<PlanAgendaEntry>>{};
  for (final e in entries) {
    if (e.isPrivateModuleItem && e.moduleDue != null) {
      grouped.putIfAbsent(e.moduleDue!.moduleId, () => []).add(e);
    } else {
      pub.add(e);
    }
  }
  final groups = <PlanPrivateGroup>[];
  for (final entry in grouped.entries) {
    final list = entry.value..sort((a, b) => a.at.compareTo(b.at));
    final first = list.first.moduleDue!;
    groups.add(
      PlanPrivateGroup(
        moduleId: first.moduleId,
        moduleTitle: first.moduleTitle,
        count: list.length,
        earliestAt: list.first.at,
        isDateOnly: list.every((item) => item.isDateOnly),
      ),
    );
  }
  groups.sort((a, b) => a.earliestAt.compareTo(b.earliestAt));
  return (publicEntries: pub, privateGroups: groups);
}

/// Overdue items cleanly separated between movable core entries and protected
/// financial/health/module items that must never be bulk-moved.
class PlanOverdueBuckets {
  const PlanOverdueBuckets({required this.movable, required this.protected});

  final List<PlanAgendaEntry> movable;
  final List<PlanAgendaEntry> protected;

  int get totalCount => movable.length + protected.length;
  bool get isEmpty => movable.isEmpty && protected.isEmpty;
}

PlanOverdueBuckets planCollectOverdue(
  Map<DateTime, List<PlanAgendaEntry>> byDay,
  DateTime now,
) {
  final today = DateTime(now.year, now.month, now.day);
  final movable = <PlanAgendaEntry>[];
  final protected = <PlanAgendaEntry>[];
  for (final dayEntry in byDay.entries) {
    if (!dayEntry.key.isBefore(today)) continue;
    for (final item in dayEntry.value) {
      if (item.isDone || item.isOptional || item.isAdvanceAlert) continue;
      if (!item.isOverdue) continue;
      if (item.moduleDue != null && item.moduleDue!.isOver(today)) continue;
      if (canRescheduleInBulk(item)) {
        movable.add(item);
      } else {
        protected.add(item);
      }
    }
  }
  movable.sort((a, b) => a.at.compareTo(b.at));
  protected.sort((a, b) => a.at.compareTo(b.at));
  return PlanOverdueBuckets(movable: movable, protected: protected);
}

/// Subtle secondary calendar representation (Gregorian when primary is Jalali,
/// Jalali when primary is Gregorian).
String planSecondaryDateLabel(
  DateTime day, {
  required bool primarySolar,
  required bool persian,
}) {
  final local = day.toLocal();
  final secondarySolar = !primarySolar;
  final d = secondarySolar
      ? nexPersianDate(local)
      : (year: local.year, month: local.month, day: local.day);
  final month = nexCalendarMonthName(
    d.month,
    solar: secondarySolar,
    persian: persian,
  );
  return nexDigits('${d.day} $month', persian: persian);
}

/// Subtle secondary month name(s) spanning the primary calendar period.
String planSecondaryMonthLabel(
  DateTime from,
  DateTime to, {
  required bool primarySolar,
  required bool persian,
}) {
  final secondarySolar = !primarySolar;
  final a = secondarySolar
      ? nexPersianDate(from.toLocal())
      : (year: from.year, month: from.month, day: from.day);
  final b = secondarySolar
      ? nexPersianDate(to.toLocal())
      : (year: to.year, month: to.month, day: to.day);
  final mA = nexCalendarMonthName(
    a.month,
    solar: secondarySolar,
    persian: persian,
  );
  if (a.month == b.month) return mA;
  final mB = nexCalendarMonthName(
    b.month,
    solar: secondarySolar,
    persian: persian,
  );
  return '$mA – $mB';
}

/// Unified recurrence choice shared by quick add and [planParseQuickEntry].
enum PlannerRecurrence {
  once,
  daily,
  weekly,
  monthly;

  NoteRepeat toNoteRepeat() => switch (this) {
    PlannerRecurrence.daily => NoteRepeat.daily,
    PlannerRecurrence.weekly => NoteRepeat.weekly,
    PlannerRecurrence.once || PlannerRecurrence.monthly => NoteRepeat.once,
  };

  NexCadence toCadence() => switch (this) {
    PlannerRecurrence.weekly => NexCadence.weeks,
    PlannerRecurrence.monthly => NexCadence.months,
    PlannerRecurrence.once || PlannerRecurrence.daily => NexCadence.days,
  };
}

/// Result of parsing a quick-add line in Persian or English.
class ParsedQuickEntry {
  const ParsedQuickEntry({
    required this.title,
    this.day,
    this.hour,
    this.minute,
    this.repeat = NoteRepeat.once,
    this.recurrence = PlannerRecurrence.once,
    this.suggestRecurring = false,
  });

  final String title;
  final DateTime? day;
  final int? hour;
  final int? minute;
  final NoteRepeat repeat;
  final PlannerRecurrence recurrence;
  final bool suggestRecurring;

  bool get hasDate => day != null;
  bool get hasTime => hour != null && minute != null;
}

/// Lightweight deterministic natural-language date/time/repeat detector for
/// Persian and English quick-add inputs.
ParsedQuickEntry planParseQuickEntry(
  String raw, {
  required DateTime anchorDay,
  required DateTime now,
}) {
  final title = raw.trim();
  if (title.isEmpty) return const ParsedQuickEntry(title: '');
  final norm = _normalizeDigits(title).toLowerCase();
  final compact = norm.replaceAll('\u200c', ' ');
  final today = DateTime(now.year, now.month, now.day);

  DateTime? day;
  if (compact.contains('پس فردا') || compact.contains('day after tomorrow')) {
    day = DateTime(today.year, today.month, today.day + 2);
  } else if (compact.contains('فردا') || _hasWord(compact, 'tomorrow')) {
    day = DateTime(today.year, today.month, today.day + 1);
  } else if (compact.contains('امروز') || _hasWord(compact, 'today')) {
    day = today;
  } else {
    // Compound Persian weekdays MUST be checked before plain «شنبه» so
    // یکشنبه / دوشنبه / سه‌شنبه / چهارشنبه / پنجشنبه never match Saturday.
    const weekdays = <(String, int)>[
      ('چهارشنبه', DateTime.wednesday),
      ('چهار شنبه', DateTime.wednesday),
      ('پنجشنبه', DateTime.thursday),
      ('پنج شنبه', DateTime.thursday),
      ('یکشنبه', DateTime.sunday),
      ('یک شنبه', DateTime.sunday),
      ('سه شنبه', DateTime.tuesday),
      ('سه‌شنبه', DateTime.tuesday),
      ('دوشنبه', DateTime.monday),
      ('دو شنبه', DateTime.monday),
      ('جمعه', DateTime.friday),
      ('شنبه', DateTime.saturday),
      ('wednesday', DateTime.wednesday),
      ('thursday', DateTime.thursday),
      ('saturday', DateTime.saturday),
      ('tuesday', DateTime.tuesday),
      ('monday', DateTime.monday),
      ('sunday', DateTime.sunday),
      ('friday', DateTime.friday),
    ];
    for (final (token, weekday) in weekdays) {
      if (_hasStandaloneWeekday(compact, token)) {
        var delta = (weekday - today.weekday) % 7;
        if (delta == 0) delta = 7;
        day = DateTime(today.year, today.month, today.day + delta);
        break;
      }
    }
  }

  var recurrence = PlannerRecurrence.once;
  var suggestRecurring = false;
  if (compact.contains('هر روز') ||
      compact.contains('هرروز') ||
      _hasWord(compact, 'daily') ||
      compact.contains('every day')) {
    recurrence = PlannerRecurrence.daily;
    suggestRecurring = true;
  } else if (compact.contains('هر هفته') ||
      compact.contains('هرهفته') ||
      _hasWord(compact, 'weekly') ||
      compact.contains('every week')) {
    recurrence = PlannerRecurrence.weekly;
    suggestRecurring = true;
  } else if (compact.contains('هر ماه') ||
      compact.contains('هرماه') ||
      _hasWord(compact, 'monthly') ||
      compact.contains('every month')) {
    recurrence = PlannerRecurrence.monthly;
    suggestRecurring = true;
  }

  int? hour;
  int? minute;
  final match = RegExp(
    r'(?:(ساعت)\s*)?(\d{1,2})(?:[:.](\d{2}))?\s*(صبح|ظهر|عصر|شب|am|pm)?',
  ).firstMatch(compact);
  if (match != null) {
    final hasCue =
        match.group(1) != null ||
        match.group(3) != null ||
        match.group(4) != null;
    if (hasCue) {
      var h = int.tryParse(match.group(2) ?? '');
      final m = int.tryParse(match.group(3) ?? '') ?? 0;
      final meridiem = match.group(4) ?? '';
      if (h != null && h >= 0 && h <= 23 && m >= 0 && m <= 59) {
        if ((meridiem == 'عصر' || meridiem == 'شب' || meridiem == 'pm') &&
            h < 12) {
          h += 12;
        } else if ((meridiem == 'صبح' || meridiem == 'am') && h == 12) {
          h = 0;
        }
        hour = h;
        minute = m;
      }
    }
  }

  return ParsedQuickEntry(
    title: title,
    day: day,
    hour: hour,
    minute: minute,
    repeat: recurrence.toNoteRepeat(),
    recurrence: recurrence,
    suggestRecurring: suggestRecurring,
  );
}

bool _hasWord(String text, String word) =>
    RegExp('(?<![a-z])${RegExp.escape(word)}(?![a-z])').hasMatch(text);

bool _hasStandaloneWeekday(String text, String token) {
  final isLatin = RegExp(r'^[a-z]+$').hasMatch(token);
  if (isLatin) return _hasWord(text, token);
  final pattern = token == 'شنبه'
      ? r'(?<![\u0600-\u06FF\u200c])شنبه(?![\u0600-\u06FF])'
      : '(?<![\\u0600-\\u06FF])${RegExp.escape(token)}(?![\\u0600-\\u06FF])';
  return RegExp(pattern).hasMatch(text);
}

String _normalizeDigits(String input) {
  const persian = '۰۱۲۳۴۵۶۷۸۹';
  const arabic = '٠١٢٣٤٥٦٧٨٩';
  final out = StringBuffer();
  for (var i = 0; i < input.length; i++) {
    final ch = input[i];
    final p = persian.indexOf(ch);
    if (p >= 0) {
      out.write(p);
      continue;
    }
    final a = arabic.indexOf(ch);
    if (a >= 0) {
      out.write(a);
      continue;
    }
    out.write(ch);
  }
  return out.toString();
}
