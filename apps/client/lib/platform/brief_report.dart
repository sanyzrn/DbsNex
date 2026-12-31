import 'package:intl/intl.dart';
import 'package:nex_core/nex_core.dart';

import '../l10n/app_localizations.dart';
import '../l10n/relative_span.dart';

import 'package:nex_ai/cloud.dart';

/// The brief the app writes itself, from what it already knows.
///
/// Three groups in the order somebody actually wants them — what has slipped,
/// what is coming, what is half-done — one line each, and no line that is not
/// a fact already in the database. It is the whole of the plain-report
/// style, and the part the two styles with a model in them state for
/// themselves before the model is asked for anything.
///
/// Null rather than a sentence when nothing is waiting. A quiet day is a real
/// answer and the card already has a line for it; inventing "you have 4
/// notes" to fill the space is the habit this whole setting exists to break.
/// When [notes] are provided, their recent content is also reported in short
/// excerpts after the dated facts. A note does not need a reminder to matter.
///
/// The [maxLines] budget goes to reminders, then ordinary notes. Within each
/// group, retain the existing date order.
///
/// A reminder coming up is said by its day and time — "call the plumber —
/// tomorrow at 09:00" — not as a countdown (2.1.6). Most reminders are when
/// somebody means to do a thing, not a deadline, and "due in 15 hours" said
/// the opposite; it was also wrong for most of the hour a brief stays on the
/// card. [clock] writes the time the way the phone does; left out, it is
/// 24-hour in the interface's digits.
String? nexBriefReport(
  NexBriefFacts facts,
  AppLocalizations l10n, {
  int maxLines = 4,
  List<Note> notes = const [],
  int maxWords = 28,
  DateTime? now,
  String Function(DateTime local)? clock,
}) {
  final lines = nexBriefReportLines(
    facts,
    l10n,
    maxLines: maxLines,
    notes: notes,
    maxWords: maxWords,
    now: now,
    clock: clock,
  );
  return lines.isEmpty ? null : lines.map((line) => line.text).join('\n');
}

/// One line of the brief the app writes, and the note it was written from.
///
/// [noteId] is what lets a line on the home screen open its note (2.8.0): the
/// brief used to be a paragraph to read and then go looking for. Null for a
/// standing commitment, which is not a note.
typedef NexBriefLine = ({String text, String? noteId});

/// Maps the user's brief length setting to its data-selection depth profile.
NexRecapDepth nexRecapDepthFor(NexBriefLength length) => switch (length) {
  NexBriefLength.short => NexRecapDepth.short,
  NexBriefLength.medium => NexRecapDepth.standard,
  NexBriefLength.long => NexRecapDepth.long,
};

/// [nexBriefReport], line by line, each with the note it is about.
List<NexBriefLine> nexBriefReportLines(
  NexBriefFacts facts,
  AppLocalizations l10n, {
  int maxLines = 4,
  List<Note> notes = const [],
  int maxWords = 28,
  DateTime? now,
  String Function(DateTime local)? clock,
}) {
  if (maxLines <= 0) return const [];
  final at = now ?? DateTime.now();
  final persian = l10n.localeName == 'fa';
  String time(DateTime local) =>
      clock?.call(local) ??
      nexDigits(
        '${local.hour.toString().padLeft(2, '0')}:'
        '${local.minute.toString().padLeft(2, '0')}',
        persian: persian,
      );
  String titleOf(String text) {
    final words = text.replaceAll(RegExp(r'\s+'), ' ').trim().split(' ');
    if (words.isEmpty || words.first.isEmpty) return '';
    return words.length <= maxWords
        ? words.join(' ')
        : '${words.take(maxWords).join(' ')}…';
  }

  final reminderTitles = {
    for (final entry in [...facts.overdue, ...facts.dueSoon])
      entry.title.trim(),
  };
  final groups = [<NexBriefLine>[], <NexBriefLine>[]];

  void add(String line, String title, [String? noteId]) {
    final key = title.trim();
    final priority = reminderTitles.contains(key) ? 0 : 1;
    groups[priority].add((
      text: line.replaceAll(RegExp(r'\s*[\r\n]+\s*'), ' '),
      noteId: noteId,
    ));
  }

  NexBriefLine formatOverdue(NexBriefEntry entry) {
    final due = entry.dueAt!.toLocal();
    final days = _calendarDays(due, at.toLocal());
    final span = days >= 60
        ? l10n.spanMonths(days ~/ 30)
        : days >= 1
        ? l10n.spanDays(days)
        : nexRelativeSpan(l10n, at.difference(entry.dueAt!));
    return (
      text: '⏰ ${l10n.briefLineOverdue(titleOf(entry.title), span)}'.replaceAll(
        RegExp(r'\s*[\r\n]+\s*'),
        ' ',
      ),
      noteId: entry.noteId,
    );
  }

  NexBriefLine formatDueSoon(NexBriefEntry entry) {
    final title = titleOf(entry.title);
    final due = entry.dueAt!.toLocal();
    final days = _calendarDays(at.toLocal(), due);
    final when = entry.recurring || days >= 7
        ? null
        : days <= 0
        ? l10n.briefWhenToday(time(due))
        : days == 1
        ? l10n.briefWhenTomorrow(time(due))
        : l10n.briefWhenOn(
            DateFormat.EEEE(l10n.localeName).format(due),
            time(due),
          );
    return (
      text:
          (when != null
                  ? '📅 ${l10n.briefLineAt(title, when)}'
                  : '📅 ${l10n.briefLineDue(title, days >= 1 ? l10n.spanDays(days) : nexRelativeSpan(l10n, entry.dueAt!.difference(at)))}')
              .replaceAll(RegExp(r'\s*[\r\n]+\s*'), ' '),
      noteId: entry.noteId,
    );
  }

  // Recent overdue (<= 7d) leads, then due today so a stale overdue backlog
  // never hides today's live appointments, followed by stale overdue (> 7d)
  // and later due-soon entries.
  final recentOverdue = <NexBriefEntry>[];
  final staleOverdue = <NexBriefEntry>[];
  for (final entry in facts.overdue) {
    final days = _calendarDays(entry.dueAt!.toLocal(), at.toLocal());
    if (days > 7) {
      staleOverdue.add(entry);
    } else {
      recentOverdue.add(entry);
    }
  }
  final dueToday = <NexBriefEntry>[];
  final dueUpcoming = <NexBriefEntry>[];
  for (final entry in facts.dueSoon) {
    final days = _calendarDays(at.toLocal(), entry.dueAt!.toLocal());
    if (days <= 0) {
      dueToday.add(entry);
    } else {
      dueUpcoming.add(entry);
    }
  }

  for (final entry in recentOverdue) {
    groups[0].add(formatOverdue(entry));
  }
  for (final entry in dueToday) {
    groups[0].add(formatDueSoon(entry));
  }
  for (final entry in staleOverdue) {
    groups[0].add(formatOverdue(entry));
  }
  for (final entry in dueUpcoming) {
    groups[0].add(formatDueSoon(entry));
  }
  for (final entry in facts.unfinished) {
    add(
      '☑️ ${l10n.briefLineChecklist(titleOf(entry.title), entry.remaining!, entry.total!)}',
      entry.title,
      entry.noteId,
    );
  }

  // Include topic-diverse ordinary recent notes after actionable items.
  final covered = {
    for (final entry in [
      ...facts.overdue,
      ...facts.dueSoon,
      ...facts.unfinished,
    ])
      entry.title.trim(),
  };
  final selected = nexRecapNoteIds(notes, now: at).toSet();
  final recent = _diversifyReportNotes([
    for (final note in notes)
      if (selected.contains(note.id) && !note.isDeleted && !note.isSetAside(at))
        note,
  ]);
  for (final note in recent) {
    final text = _reportNoteText(note);
    if (text.isEmpty || !covered.add(text)) continue;
    final words = text.replaceAll(RegExp(r'\s+'), ' ').split(' ');
    final excerpt = words.take(maxWords).join(' ');
    add('📝 $excerpt${words.length > maxWords ? '…' : ''}', text, note.id);
  }

  return groups.expand((group) => group).take(maxLines).toList();
}

final _reportTopicWord = RegExp(r'\p{L}{4,}', unicode: true);

String _reportNoteText(Note note) {
  final title = note.title?.trim() ?? '';
  final display = note.displayText?.trim() ?? '';
  if (title.isEmpty) return display;
  if (display.isEmpty) return title;
  return display.toLowerCase().contains(title.toLowerCase())
      ? display
      : '$title — $display';
}

List<Note> _diversifyReportNotes(List<Note> notes) {
  if (notes.length <= 1) return notes;
  final sorted = [...notes]..sort((a, b) => b.updatedAt.compareTo(a.updatedAt));
  final pinned = [
    for (final note in sorted)
      if (note.pinnedAt != null) note,
  ];
  final unpinned = [
    for (final note in sorted)
      if (note.pinnedAt == null) note,
  ];
  final buckets = <String, List<Note>>{};
  for (final note in unpinned) {
    final key = note.tags.isNotEmpty
        ? 'tag:${note.tags.first.name.trim().toLowerCase()}'
        : (_reportTopicWord
                  .firstMatch(_reportNoteText(note).toLowerCase())
                  ?.group(0) ??
              note.id);
    buckets.putIfAbsent(key, () => []).add(note);
  }
  final result = <Note>[...pinned];
  final queues = buckets.values.toList();
  var round = 0;
  while (true) {
    var added = false;
    for (final queue in queues) {
      if (round < queue.length) {
        result.add(queue[round]);
        added = true;
      }
    }
    if (!added) break;
    round++;
  }
  return result;
}

/// Whole calendar days from [from] to [to], through UTC midnights so a clock
/// change in between cannot shorten a day.
int _calendarDays(DateTime from, DateTime to) => DateTime.utc(
  to.year,
  to.month,
  to.day,
).difference(DateTime.utc(from.year, from.month, from.day)).inDays;

/// The facts actually written alongside a model reply, without relative ages.
String nexBriefFactsSignature(NexBriefFacts facts, {required int maxLines}) => [
  for (final entry in [
    for (final value in facts.overdue) ('overdue', value),
    for (final value in facts.dueSoon) ('soon', value),
    for (final value in facts.unfinished) ('unfinished', value),
  ].take(maxLines))
    '${entry.$1}|${entry.$2.title}|${entry.$2.dueAt?.toUtc().toIso8601String()}|'
        '${entry.$2.remaining}|${entry.$2.total}',
].join('\n');

/// Everything a brief was made from, as one string to fingerprint.
///
/// The notes are the obvious half and were the only half for a while, which
/// was the bug: the recap is cached against what it was written from, so a
/// brief written under one style, length or language stayed on the card
/// after any of them changed. The setting appeared to do nothing — nothing
/// had asked for a new brief.
///
/// The headline beside the brief has always keyed its own cache on the
/// language, which is why choosing English turned the greeting English
/// immediately and left a Persian brief sitting under it.
///
/// Separate from `recapFingerprint`, which hashes this: what goes into a
/// brief is a fact about briefs, and hashing is a fact about hashing.
String nexBriefSignature({
  required String source,
  required NexBriefStyle style,
  required NexBriefLength length,
  required AiOutputLanguage language,
  required String instruction,
}) =>
    '${style.wireName}|${length.wireName}'
    '|${language.wireName}|${instruction.trim()}\n$source';
