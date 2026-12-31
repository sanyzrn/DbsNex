import 'dart:math' as math;

import '../models/commitment.dart';
import '../models/note.dart';
import '../models/note_repeat.dart';
import '../text/grapheme_boundaries.dart' show nexCutCodeUnits;

/// Depth profile that scales data selection, windows, and budgets together
/// across short, standard, and long recaps.
enum NexRecapDepth {
  short(
    maxLines: 14,
    maxChars: 2200,
    textLimit: 120,
    horizon: Duration(days: 3),
    recentWindow: Duration(hours: 24),
    recentShare: 4,
    ledgerBudget: 1200,
  ),
  standard(
    maxLines: 28,
    maxChars: 5600,
    textLimit: 200,
    horizon: Duration(days: 7),
    recentWindow: Duration(hours: 72),
    recentShare: 3,
    ledgerBudget: 2800,
  ),
  long(
    maxLines: 56,
    maxChars: 11000,
    textLimit: 320,
    horizon: Duration(days: 14),
    recentWindow: Duration(days: 7),
    recentShare: 2,
    ledgerBudget: 4400,
  );

  const NexRecapDepth({
    required this.maxLines,
    required this.maxChars,
    required this.textLimit,
    required this.horizon,
    required this.recentWindow,
    required this.recentShare,
    required this.ledgerBudget,
  });

  final int maxLines;
  final int maxChars;
  final int textLimit;
  final Duration horizon;
  final Duration recentWindow;
  final int recentShare;
  final int ledgerBudget;
}

/// What the daily recap is given to work from.
///
/// The recap used to be handed the plain text of the twenty newest notes and
/// nothing else — no dates, no reminders, no note types, no checklist state.
/// That is the whole reason it could only ever be an observation about what
/// someone had been writing: asked to remind them of anything, it had nothing
/// to remind them *with*, and a model with no facts and an instruction to be
/// useful invents them.
///
/// So this sends facts. One line per note:
///
/// ```
/// DUE overdue 2 days, was Sunday 09:00 | checklist 1/3 left | milk · bread
/// DUE today 15:00 | text | pick up the prescription
/// DUE Friday 09:00, in 3 days | text | edit the tax file
/// today | photo | receipt from the garage
/// 4 days ago | text | the flat above is being rewired on the 14th
/// ```
///
/// A DUE line says the day and the clock time rather than a count of hours,
/// and counts days by the calendar (2.1.6). "DUE in 4d" for a reminder on
/// Wednesday at 9, read on Friday evening, was four days by the clock and
/// five by the calendar; the brief said "four days", and with nothing but a
/// span to go on it also read the reminder as a deadline. The day and time
/// are also what stays true while a brief sits cached for an hour: "in 15
/// hours" is wrong for most of that hour, "tomorrow at 9" for none of it.
///
/// The shape is repeated to the model in the prompt, so the abbreviations do
/// not have to be guessed at. It is deliberately terse: every character here
/// is a token spent on every recap, on a provider the user is paying for.
///
/// Selection changes too, and that is the other half of the point. "The
/// twenty newest" is the wrong twenty for a recap whose job is to say what is
/// waiting: a reminder set last month for tomorrow morning is the single most
/// worth mentioning thing in the library and would never have been in it.
///
/// But not *only* what is waiting. With enough reminders and open lists the
/// waiting kind filled every line, and what somebody wrote this morning —
/// a plan, an idea, a date mentioned in passing with no reminder on it —
/// never reached the recap at all. So a share of the lines, a quarter, is
/// kept for notes of the last [recentWindow] that nobody is waiting on.
///
/// A note's tags ride in the middle column as `#name`: they say what a note
/// is about in the words its writer chose, which is what lets the recap say
/// "three things left for the trip" rather than list them one by one.
///
/// The budget is derived, not fixed (2.9.0). Twenty lines of a hundred and
/// sixty characters was one size for every library: a quiet morning paid for
/// room it never used, and a busy one handed the model a slice it had no way
/// to know was a slice. With [limit] and [maxTextLength] left null the source
/// sizes itself from what is actually waiting — more lines and a larger
/// character budget as the waiting set grows, and a per-note share that
/// shrinks as the lines multiply, so one long note still cannot take what the
/// others were meant to share. Both bounds are clamped: the smallest brief is
/// the size the fixed one always was, and the largest stays inside what a
/// small local model's context can hold beside the prompt and the ledger.
/// Passing [limit] explicitly keeps the old fixed contract, which is what
/// the tests that pin a line count ask for.
String nexRecapSource(
  List<Note> notes, {
  List<NexCommitment> commitments = const [],
  DateTime? now,
  int? limit,
  bool forFingerprint = false,
  Duration? horizon,
  int? maxTextLength,
  Duration? recentWindow,
  NexRecapDepth? depth,
}) => _recapLines(
  notes,
  commitments: commitments,
  now: now,
  limit: limit,
  forFingerprint: forFingerprint,
  horizon: horizon,
  maxTextLength: maxTextLength,
  recentWindow: recentWindow,
  depth: depth,
).map((line) => line.$1).join('\n');

/// The exact text and disclosure IDs for one request, selected together
/// so the two cannot disagree when the clock crosses a boundary.
({String text, List<String> noteIds}) nexRecapRequest(
  List<Note> notes, {
  List<NexCommitment> commitments = const [],
  DateTime? now,
  NexRecapDepth? depth,
  Duration? horizon,
  Duration? recentWindow,
  int? limit,
  int? maxTextLength,
}) {
  final lines = _recapLines(
    notes,
    commitments: commitments,
    now: now,
    depth: depth,
    horizon: horizon,
    recentWindow: recentWindow,
    limit: limit,
    maxTextLength: maxTextLength,
  );
  return (
    text: lines.map((line) => line.$1).join('\n'),
    noteIds: [for (final (_, id) in lines) ?id],
  );
}

/// The notes [nexRecapSource] chose its lines from, with the same arguments —
/// what the disclosure log names for the brief that is written from them.
List<String> nexRecapNoteIds(
  List<Note> notes, {
  List<NexCommitment> commitments = const [],
  DateTime? now,
  int? limit,
  Duration? horizon,
  Duration? recentWindow,
  NexRecapDepth? depth,
}) => [
  for (final (_, id) in _recapLines(
    notes,
    commitments: commitments,
    now: now,
    limit: limit,
    horizon: horizon,
    recentWindow: recentWindow,
    depth: depth,
  ))
    ?id,
];

List<(String, String?)> _recapLines(
  List<Note> notes, {
  List<NexCommitment> commitments = const [],
  DateTime? now,
  int? limit,
  bool forFingerprint = false,
  Duration? horizon,
  int? maxTextLength,
  Duration? recentWindow,
  NexRecapDepth? depth,
}) {
  final local = now ?? DateTime.now();
  final at = local.toUtc();
  final effectiveHorizon = horizon ?? depth?.horizon ?? const Duration(days: 7);
  final effectiveRecentWindow =
      recentWindow ?? depth?.recentWindow ?? const Duration(hours: 48);
  final recentShare = depth?.recentShare ?? 4;
  // Calendar days are counted in the zone [now] is in: the phone's own in the
  // app, UTC in a test that passes a UTC clock.
  DateTime zoned(DateTime value) =>
      local.isUtc ? value.toUtc() : value.toLocal();
  final live = [
    for (final note in notes)
      if (note.deletedAt == null && !note.isSetAside(local)) note,
  ];
  final dueOf = <String, DateTime?>{
    for (final note in live)
      if (note.dueAt != null) note.id: note.reminderDueAt(local),
  };

  bool waiting(Note note) {
    final due = dueOf[note.id];
    return due != null && due.toUtc().isBefore(at.add(effectiveHorizon));
  }

  bool unfinished(Note note) =>
      note.type == NoteType.checklist &&
      note.checklistItems.any((item) => !item.done);

  final recentOverdue = <_WaitingRef>[];
  final dueToday = <_WaitingRef>[];
  final staleOverdue = <_WaitingRef>[];
  final upcoming = <_WaitingRef>[];
  final open = <Note>[];
  final dueLater = <Note>[];
  final rawRest = <Note>[];

  void addWaiting(_WaitingRef entry) {
    if (entry.dueUtc.isBefore(at)) {
      if (at.difference(entry.dueUtc) > const Duration(days: 7)) {
        staleOverdue.add(entry);
      } else {
        recentOverdue.add(entry);
      }
    } else if (_dayGap(local, zoned(entry.dueUtc)) == 0) {
      dueToday.add(entry);
    } else {
      upcoming.add(entry);
    }
  }

  for (final note in live) {
    final due = dueOf[note.id];
    if (due != null && waiting(note)) {
      addWaiting((note: note, commitment: null, dueUtc: due.toUtc()));
    } else if (unfinished(note)) {
      open.add(note);
    } else if (due != null) {
      dueLater.add(note);
    } else {
      rawRest.add(note);
    }
  }
  for (final commitment in commitments) {
    if (commitment.isWaiting(local)) {
      addWaiting((
        note: null,
        commitment: commitment,
        dueUtc: commitment.dueAt.toUtc(),
      ));
    }
  }

  int compareWaiting(_WaitingRef a, _WaitingRef b) {
    final byTime = a.dueUtc.compareTo(b.dueUtc);
    if (byTime != 0) return byTime;
    final aCommitment = a.commitment != null;
    final bCommitment = b.commitment != null;
    if (aCommitment != bCommitment) return aCommitment ? -1 : 1;
    return 0;
  }

  recentOverdue.sort(compareWaiting);
  dueToday.sort(compareWaiting);
  staleOverdue.sort(compareWaiting);
  upcoming.sort(compareWaiting);
  open.sort((a, b) => b.updatedAt.compareTo(a.updatedAt));
  dueLater.sort((a, b) => dueOf[a.id]!.compareTo(dueOf[b.id]!));
  rawRest.sort((a, b) => b.updatedAt.compareTo(a.updatedAt));

  final ceiling = depth?.maxLines ?? 64;
  final recentLimit = limit == null ? ceiling : limit ~/ recentShare;
  var recent = 0;
  for (final note in rawRest) {
    if (recent >= recentLimit ||
        at.difference(note.updatedAt.toUtc()) >= effectiveRecentWindow) {
      break;
    }
    if (_hasReadableText(note)) recent++;
  }

  // `waitingCount` excludes far-future reminders (`dueLater`) so they neither
  // inflate the budget nor disguise an otherwise quiet day.
  final waitingCount =
      recentOverdue.length +
      dueToday.length +
      staleOverdue.length +
      upcoming.length +
      open.length;
  final int lineLimit;
  final int textLimit;
  final int? charLimit;
  if (limit != null) {
    lineLimit = limit;
    textLimit = maxTextLength ?? depth?.textLimit ?? 160;
    charLimit = depth?.maxChars;
  } else if (depth != null) {
    lineLimit = depth.maxLines;
    textLimit = maxTextLength ?? depth.textLimit;
    charLimit = depth.maxChars;
  } else {
    final charBudget = (2400 + 150 * waitingCount).clamp(2400, 12000);
    lineLimit = (charBudget ~/ 120).clamp(20, ceiling);
    final expected = (waitingCount + recent).clamp(1, lineLimit);
    textLimit = maxTextLength ?? (charBudget ~/ expected - 45).clamp(60, 240);
    charLimit = null;
  }

  final kept = recent.clamp(0, lineLimit ~/ recentShare);
  final pressingLimit = lineLimit - kept;
  final int? pressingCharCap;
  if (charLimit == null) {
    pressingCharCap = null;
  } else if (kept == 0) {
    pressingCharCap = charLimit;
  } else {
    final maxReserve = charLimit ~/ 2;
    final rawReserve = math.max(
      (charLimit * kept) ~/ lineLimit,
      kept * (textLimit + 45),
    );
    final reserve = maxReserve < 160
        ? math.min(maxReserve, rawReserve)
        : rawReserve.clamp(160, maxReserve);
    pressingCharCap = (charLimit - reserve).clamp(0, charLimit);
  }

  final todayReserve = dueToday.isNotEmpty && pressingLimit >= 2
      ? math.min(dueToday.length, math.max(1, pressingLimit ~/ 3))
      : 0;
  final int? recentOverdueCharCap;
  if (pressingCharCap == null || todayReserve == 0) {
    recentOverdueCharCap = pressingCharCap;
  } else {
    final maxTodayReserve = pressingCharCap ~/ 2;
    final rawTodayReserve = math.max(
      todayReserve * 80,
      math.min(
        (pressingCharCap * todayReserve) ~/ pressingLimit,
        todayReserve * (textLimit + 45),
      ),
    );
    recentOverdueCharCap =
        (pressingCharCap - math.min(maxTodayReserve, rawTodayReserve))
            .clamp(0, pressingCharCap)
            .toInt();
  }

  String? readableNoteLine(Note note) {
    final text = nexOneLine(_sourceText(note), textLimit);
    if (text.isEmpty) return null;
    final due = dueOf[note.id];
    final when = _when(note, local, zoned, due: waiting(note), dueMoment: due);
    return '$when | ${_kind(note)}${_tags(note)} | $text';
  }

  String? fingerprintNoteLine(Note note) {
    final text = nexOneLine(_sourceText(note), textLimit);
    if (text.isEmpty) return null;
    final due = dueOf[note.id];
    final when =
        '${note.id}|${due?.toUtc().toIso8601String() ?? ''}|'
        '${note.dueRepeat.wireName}|'
        '${note.reminderAckedAt?.toUtc().toIso8601String() ?? ''}|'
        '${due != null && waiting(note) ? '${due.toUtc().isBefore(at) ? 'overdue' : 'upcoming'}|${_dayGap(local, zoned(due))}' : ''}';
    return '$when | ${_kind(note)}${_tags(note)} | $text';
  }

  String readableCommitmentLine(NexCommitment commitment) =>
      _commitmentLine(commitment, local, zoned(commitment.dueAt));

  String fingerprintCommitmentLine(NexCommitment commitment) =>
      '${commitment.id}|${commitment.dueAt.toUtc().toIso8601String()}|'
      '${commitment.dueAt.isBefore(local) ? 'overdue' : 'upcoming'}|'
      '${_dayGap(local, zoned(commitment.dueAt))}|'
      '${_cadenceLabel(commitment)}|${commitment.timesPerDay}|'
      '${commitment.metOn(local)}|${nexOneLine(commitment.title, 80)}';

  final selected = <(String, String?)>[];
  var usedChars = 0;

  // Measure every candidate against the readable line length in both modes so
  // readable output, disclosure IDs, and fingerprints select the exact same
  // entries even when `charLimit` saturates.
  bool tryAddMeasured(
    int readableLength,
    String Function() buildOut,
    String? noteId, {
    required int lineCap,
    required int? charCap,
  }) {
    if (selected.length >= lineCap) return false;
    final nextChars = usedChars + readableLength + (selected.isEmpty ? 0 : 1);
    if (charCap != null && selected.isNotEmpty && nextChars > charCap) {
      return false;
    }
    selected.add((buildOut(), noteId));
    usedChars = nextChars;
    return true;
  }

  bool tryAddNote(Note note, {required int lineCap, required int? charCap}) {
    final readable = readableNoteLine(note);
    if (readable == null) return true;
    return tryAddMeasured(
      readable.length,
      () => forFingerprint ? (fingerprintNoteLine(note) ?? readable) : readable,
      note.id,
      lineCap: lineCap,
      charCap: charCap,
    );
  }

  bool tryAddWaiting(
    _WaitingRef entry, {
    required int lineCap,
    required int? charCap,
  }) {
    if (entry.commitment case final commitment?) {
      final readable = readableCommitmentLine(commitment);
      return tryAddMeasured(
        readable.length,
        () => forFingerprint ? fingerprintCommitmentLine(commitment) : readable,
        null,
        lineCap: lineCap,
        charCap: charCap,
      );
    }
    return tryAddNote(entry.note!, lineCap: lineCap, charCap: charCap);
  }

  // Pass 1a: recent overdue (<= 7d), leaving reserved lines and chars for today.
  final deferredRecentOverdue = <_WaitingRef>[];
  final overdueLineCap = pressingLimit - todayReserve;
  for (final entry in recentOverdue) {
    if (selected.length >= overdueLineCap ||
        (recentOverdueCharCap != null &&
            selected.isNotEmpty &&
            recentOverdueCharCap - usedChars < 40)) {
      deferredRecentOverdue.add(entry);
      continue;
    }
    if (!tryAddWaiting(
      entry,
      lineCap: overdueLineCap,
      charCap: recentOverdueCharCap,
    )) {
      deferredRecentOverdue.add(entry);
    }
  }

  // Pass 1b: today's due reminders and commitments in reserved space.
  final deferredDueToday = <_WaitingRef>[];
  for (final entry in dueToday) {
    if (selected.length >= pressingLimit ||
        (pressingCharCap != null &&
            selected.isNotEmpty &&
            pressingCharCap - usedChars < 40)) {
      deferredDueToday.add(entry);
      continue;
    }
    if (!tryAddWaiting(
      entry,
      lineCap: pressingLimit,
      charCap: pressingCharCap,
    )) {
      deferredDueToday.add(entry);
    }
  }

  // Pass 1c: leftover recent overdue, stale overdue (> 7d), upcoming, open
  // checklists, and far-future reminders — kept strictly as raw references so
  // thousands of discarded candidates are never eagerly formatted.
  final deferredWaiting = <_WaitingRef>[];
  final deferredNotes = <Note>[];

  void fillWaiting(Iterable<_WaitingRef> entries) {
    for (final entry in entries) {
      if (selected.length >= pressingLimit ||
          (pressingCharCap != null &&
              selected.isNotEmpty &&
              pressingCharCap - usedChars < 40)) {
        deferredWaiting.add(entry);
        continue;
      }
      if (!tryAddWaiting(
        entry,
        lineCap: pressingLimit,
        charCap: pressingCharCap,
      )) {
        deferredWaiting.add(entry);
      }
    }
  }

  void fillNotes(Iterable<Note> entries) {
    for (final note in entries) {
      if (selected.length >= pressingLimit ||
          (pressingCharCap != null &&
              selected.isNotEmpty &&
              pressingCharCap - usedChars < 40)) {
        deferredNotes.add(note);
        continue;
      }
      if (!tryAddNote(note, lineCap: pressingLimit, charCap: pressingCharCap)) {
        deferredNotes.add(note);
      }
    }
  }

  fillWaiting(deferredDueToday);
  fillWaiting(deferredRecentOverdue);
  fillWaiting(staleOverdue);
  fillWaiting(upcoming);
  fillNotes(open);
  fillNotes(dueLater);

  // Pass 2: topic-diverse recent notes with capped pinned front-priority so
  // neither a single-tag burst nor many old pinned notes starve active notes.
  final maxScan = math.max(lineLimit * 8, 64);
  final pinnedFrontCap = kept >= 4 ? 2 : 1;
  final diversified = _diversifyRest(
    rawRest,
    nowUtc: at,
    recentWindow: effectiveRecentWindow,
    maxScan: maxScan,
    pinnedFrontCap: pinnedFrontCap,
    remainingSlots: (lineLimit - selected.length).clamp(0, lineLimit),
  );
  for (final note in diversified.recentPool) {
    if (selected.length >= lineLimit) break;
    if (charLimit != null &&
        selected.isNotEmpty &&
        charLimit - usedChars < 40) {
      break;
    }
    tryAddNote(note, lineCap: lineLimit, charCap: charLimit);
  }

  // Pass 3: spare space returns to deferred pressing items, then older notes.
  for (final entry in deferredWaiting) {
    if (selected.length >= lineLimit) break;
    if (charLimit != null &&
        selected.isNotEmpty &&
        charLimit - usedChars < 40) {
      break;
    }
    tryAddWaiting(entry, lineCap: lineLimit, charCap: charLimit);
  }
  for (final note in deferredNotes) {
    if (selected.length >= lineLimit) break;
    if (charLimit != null &&
        selected.isNotEmpty &&
        charLimit - usedChars < 40) {
      break;
    }
    tryAddNote(note, lineCap: lineLimit, charCap: charLimit);
  }
  for (final note in diversified.olderRest) {
    if (selected.length >= lineLimit) break;
    if (charLimit != null &&
        selected.isNotEmpty &&
        charLimit - usedChars < 40) {
      break;
    }
    tryAddNote(note, lineCap: lineLimit, charCap: charLimit);
  }
  if (forFingerprint) selected.sort((a, b) => a.$1.compareTo(b.$1));
  return selected;
}

typedef _WaitingRef = ({
  Note? note,
  NexCommitment? commitment,
  DateTime dueUtc,
});

final _topicToken = RegExp(r'\p{L}{4,}', unicode: true);

String _topicKey(Note note) {
  if (note.tags.isNotEmpty) {
    return 'tag:${note.tags.first.name.trim().toLowerCase()}';
  }
  final String raw;
  if (note.title?.trim().isNotEmpty == true) {
    raw = note.title!;
  } else if (note.caption?.trim().isNotEmpty == true) {
    raw = note.caption!;
  } else if (note.type == NoteType.text && note.content?.isNotEmpty == true) {
    raw = note.content!;
  } else {
    raw = note.displayText ?? '';
  }
  final slice = raw.length > 80 ? nexCutCodeUnits(raw, 80) : raw;
  final match = _topicToken.firstMatch(slice.toLowerCase());
  if (match != null) return 'word:${match.group(0)}';
  return 'id:${note.id}';
}

/// Orders ordinary notes round-robin across topics within a bounded scan so
/// neither a single-tag burst nor many old pinned notes starve active notes.
///
/// Round 0 of recent notes leads, followed by a capped slice of older pinned
/// notes (only when enough slots remain), then remaining recent rounds. Any
/// leftover pinned notes are interleaved round-robin with older unpinned
/// topic buckets.
({List<Note> recentPool, List<Note> olderRest}) _diversifyRest(
  List<Note> notes, {
  required DateTime nowUtc,
  required Duration recentWindow,
  required int maxScan,
  required int pinnedFrontCap,
  required int remainingSlots,
}) {
  if (notes.isEmpty) {
    return (recentPool: const [], olderRest: const []);
  }
  final maxPinnedScan = math.max(pinnedFrontCap + maxScan ~/ 4, 24);
  final recentPinned = <Note>[];
  final recentUnpinned = <Note>[];
  final olderPinned = <Note>[];
  final olderUnpinned = <Note>[];

  for (final note in notes) {
    final isRecent = nowUtc.difference(note.updatedAt.toUtc()) < recentWindow;
    if (note.pinnedAt != null) {
      if (isRecent) {
        if (recentPinned.length < maxPinnedScan) recentPinned.add(note);
      } else {
        if (olderPinned.length < maxPinnedScan) olderPinned.add(note);
      }
    } else if (isRecent) {
      if (recentUnpinned.length < maxScan) recentUnpinned.add(note);
    } else if (olderUnpinned.length < maxScan) {
      olderUnpinned.add(note);
    }
    if (recentUnpinned.length >= maxScan &&
        olderUnpinned.length >= maxScan &&
        recentPinned.length >= maxPinnedScan &&
        olderPinned.length >= maxPinnedScan) {
      break;
    }
  }

  List<List<Note>> bucketize(List<Note> list) {
    final buckets = <String, List<Note>>{};
    for (final note in list) {
      buckets.putIfAbsent(_topicKey(note), () => []).add(note);
    }
    return buckets.values.toList();
  }

  final recentBuckets = bucketize(recentUnpinned);
  final recentPool = <Note>[];
  // Put at most `pinnedFrontCap` recently-updated pinned notes up front, then
  // round 0 of distinct recent unpinned topics, then at most one capped slice
  // of older pinned notes when there is room beyond the active topic sweep.
  final frontRecentPinned = recentPinned.take(pinnedFrontCap).toList();
  final restRecentPinned = recentPinned.skip(frontRecentPinned.length).toList();
  recentPool.addAll(frontRecentPinned);
  for (final queue in recentBuckets) {
    recentPool.add(queue.first);
  }
  final olderFrontBudget = remainingSlots >= 6
      ? math.min(pinnedFrontCap, olderPinned.length)
      : (remainingSlots >= 3 &&
            olderPinned.isNotEmpty &&
            recentBuckets.length < remainingSlots)
      ? 1
      : 0;
  final frontOlderPinned = olderPinned.take(olderFrontBudget).toList();
  final restOlderPinned = olderPinned.skip(frontOlderPinned.length).toList();
  recentPool.addAll(frontOlderPinned);

  final laterRecentQueues = [
    ...recentBuckets,
    if (restRecentPinned.isNotEmpty) restRecentPinned,
  ];
  var round = 1;
  while (true) {
    var added = false;
    for (final queue in laterRecentQueues) {
      final index = identical(queue, restRecentPinned) ? round - 1 : round;
      if (index < queue.length) {
        recentPool.add(queue[index]);
        added = true;
      }
    }
    if (!added) break;
    round++;
  }

  final olderBuckets = [
    ...bucketize(olderUnpinned),
    if (restOlderPinned.isNotEmpty) restOlderPinned,
  ];
  final olderRest = <Note>[];
  round = 0;
  while (true) {
    var added = false;
    for (final queue in olderBuckets) {
      if (round < queue.length) {
        olderRest.add(queue[round]);
        added = true;
      }
    }
    if (!added) break;
    round++;
  }

  return (recentPool: recentPool, olderRest: olderRest);
}

String _sourceText(Note note) {
  final title = note.title?.trim() ?? '';
  if (note.type == NoteType.text) {
    final body = note.aiSourceText?.trim() ?? '';
    if (title.isEmpty) return body;
    if (body.isEmpty) return title;
    return body.toLowerCase().startsWith(title.toLowerCase())
        ? body
        : '$title — $body';
  }
  final display = note.displayText?.trim() ?? '';
  if (note.type == NoteType.checklist) {
    if (title.isEmpty) return display;
    if (display.isEmpty) return title;
    return display.toLowerCase().startsWith(title.toLowerCase())
        ? display
        : '$title: $display';
  }
  if (title.isEmpty) return display;
  if (display.isEmpty) return title;
  return display.toLowerCase().contains(title.toLowerCase())
      ? display
      : '$title — $display';
}

/// The note's tags, as ` #name` each, after the kind. Spaces inside a name
/// become underscores so that one tag reads as one word.
String _tags(Note note) {
  if (note.tags.isEmpty) return '';
  return [
    for (final tag in note.tags.take(3))
      ' #${tag.name.trim().replaceAll(RegExp(r'\s+'), '_')}',
  ].join();
}

/// One commitment, in the same three-column shape the notes use.
///
/// ```
/// DUE Sunday 09:00, in 5 days | every year | car insurance
/// DUE overdue 2 days, was Sunday 09:00 | every month | rent
/// DUE now | every 2h · 3 of 7 today | drink water
/// ```
///
/// The middle column carries the cadence rather than a note type, because
/// that is the fact that tells the model how to talk about it: "the insurance
/// is due in five days" and "you have had three glasses today" are different
/// sentences, and the difference is entirely in how often the thing happens.
///
/// The hourly ones carry their tally and are deliberately one line, not one
/// line per glass. Six identical entries saying water is due is not a brief,
/// it is a broken one.
String _commitmentLine(NexCommitment commitment, DateTime now, DateTime due) {
  final when = _due(due, now);
  final cadence = _cadenceLabel(commitment);
  final tally = commitment.timesPerDay;
  final middle = tally == null
      ? cadence
      : '$cadence · ${commitment.metOn(now)} of $tally today';
  return '$when | $middle | ${nexOneLine(commitment.title, 80)}';
}

String _cadenceLabel(NexCommitment commitment) {
  final unit = switch (commitment.cadence) {
    NexCadence.hours => 'h',
    NexCadence.days => 'd',
    NexCadence.weeks => 'w',
    NexCadence.months => 'month',
    NexCadence.years => 'year',
  };
  if (commitment.every == 1) {
    return switch (commitment.cadence) {
      NexCadence.hours => 'every hour',
      NexCadence.days => 'every day',
      NexCadence.weeks => 'every week',
      NexCadence.months => 'every month',
      NexCadence.years => 'every year',
    };
  }
  return 'every ${commitment.every}$unit';
}

/// The left column: when it is due, or failing that, when it was written.
///
/// [due] is the caller's answer, not this function's, and the two must agree:
/// the prompt tells the model that every DUE line comes first, so a note that
/// carries a reminder past the horizon — and is therefore sorted with the
/// ordinary ones — must not be marked DUE either. It is described by when it
/// was written, like anything else nobody is waiting on.
///
/// "today" and "yesterday" are calendar days, not the last 24 hours. A note
/// written at eleven last night that says "tomorrow" means today, and the
/// prompt tells the model to count such words from the day it was written.
String _when(
  Note note,
  DateTime now,
  DateTime Function(DateTime) zoned, {
  required bool due,
  DateTime? dueMoment,
}) {
  final moment = dueMoment == null ? null : zoned(dueMoment);
  if (due && moment != null) {
    final said = _due(moment, now);
    return note.repeats ? '$said, repeats ${note.dueRepeat.wireName}' : said;
  }
  final gap = _dayGap(zoned(note.updatedAt), now);
  final written = gap <= 0
      ? 'today'
      : gap == 1
      ? 'yesterday'
      : '$gap days ago';
  if (moment != null && moment.isAfter(now)) {
    final repeatSuffix = note.repeats
        ? ', repeats ${note.dueRepeat.wireName}'
        : '';
    return '$written · reminder in ${_dayGap(now, moment)} days$repeatSuffix';
  }
  if (note.dueAt != null && moment == null && note.reminderAnsweredOn(now)) {
    return '$written, reminder answered today';
  }
  return written;
}

/// When a reminder or a commitment falls due: the calendar day and the clock.
///
/// ```
/// DUE today 15:00
/// DUE tomorrow 09:00
/// DUE Friday 09:00, in 3 days
/// DUE next Tuesday 09:00, in 7 days
/// DUE overdue, was yesterday 09:00
/// DUE overdue 2 days, was Sunday 09:00
/// DUE overdue 12 days
/// ```
///
/// The weekday and the count together past tomorrow: the weekday is how
/// somebody says it, the count is what stops a model working it out wrong.
/// [due] and [now] are in the same zone — see `zoned` in [nexRecapSource].
String _due(DateTime due, DateTime now) {
  final days = _dayGap(now, due);
  final clock = '${_two(due.hour)}:${_two(due.minute)}';
  final weekday = _weekdays[due.weekday - 1];
  if (due.isBefore(now)) {
    final ago = -days;
    if (ago <= 0) return 'DUE overdue, was today $clock';
    if (ago == 1) return 'DUE overdue, was yesterday $clock';
    if (ago < 7) return 'DUE overdue $ago days, was $weekday $clock';
    return 'DUE overdue $ago days';
  }
  if (due.difference(now).inMinutes < 1) return 'DUE now';
  if (days <= 0) return 'DUE today $clock';
  if (days == 1) return 'DUE tomorrow $clock';
  if (days < 7) return 'DUE $weekday $clock, in $days days';
  return 'DUE next $weekday $clock, in $days days';
}

/// Whole calendar days from [from] to [to], negative when [to] is earlier.
///
/// Through UTC midnights so that a clock change in between cannot make a day
/// 23 hours long and the count come out one short.
int _dayGap(DateTime from, DateTime to) => DateTime.utc(
  to.year,
  to.month,
  to.day,
).difference(DateTime.utc(from.year, from.month, from.day)).inDays;

String _two(int value) => value.toString().padLeft(2, '0');

const _weekdays = [
  'Monday',
  'Tuesday',
  'Wednesday',
  'Thursday',
  'Friday',
  'Saturday',
  'Sunday',
];

/// The middle column: what sort of note, and for a checklist how much of it
/// is still outstanding — which is the one thing about a checklist that says
/// whether it is finished business or not.
String _kind(Note note) {
  final base = note.type.name;
  final files = note.attachmentCount > 0
      ? ' +${note.attachmentCount} ${note.attachmentCount == 1 ? 'file' : 'files'}'
      : '';
  if (note.type != NoteType.checklist) return '$base$files';
  final items = note.checklistItems;
  if (items.isEmpty) return '$base$files';
  final left = items.where((item) => !item.done).length;
  final state = left == 0 ? '$base done' : '$base $left/${items.length} left';
  return '$state$files';
}

/// One piece of text as one line of at most [max] characters.
///
/// Public because the brief's own surfaces share the rule: the recap's
/// per-note cap and the headline's are the same idea — a long note must not
/// take the budget the others were meant to share — and two private copies
/// of one rule is how one of them ends up missing.
String nexOneLine(String? text, int max) {
  final flat = (text ?? '').replaceAll(RegExp(r'\s+'), ' ').trim();
  if (flat.length <= max) return flat;
  return '${nexCutCodeUnits(flat, max).trimRight()}…';
}

/// Whether the `line` builder above would have anything to say about [note].
///
/// The emptiness half of that function only, and therefore cheaper than
/// building the line to find out: the recency count walks the newest notes
/// and must not pay to flatten text it will never show.
bool _hasReadableText(Note note) => _sourceText(note).trim().isNotEmpty;
