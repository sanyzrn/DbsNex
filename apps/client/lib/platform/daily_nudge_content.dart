import 'package:nex_core/nex_core.dart';

import 'dart:isolate';

import 'reminders.dart' show NexChannelText;

/// Builds dated, local-only notification text. Native delivery chooses the
/// matching date and never repeats a dated factual message indefinitely.
///
/// Each planned day carries two windows, because the two kinds of text age
/// differently: `expires` for the recap (a sentence about now) and
/// `localExpires` for the note-and-reminder bodies (facts about that date).
/// The native side reads both — see `NexDailyNudgeReceiver.deliver`.
abstract final class NexDailyNudgeContent {
  static String dayKey(DateTime at) =>
      '${at.year}-${at.month.toString().padLeft(2, '0')}-${at.day.toString().padLeft(2, '0')}';

  static String short(String text, [int limit = 160]) {
    final plain = NexMarkdownText.preview(text)
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
    return plain.runes.length <= limit
        ? plain
        : '${String.fromCharCodes(plain.runes.take(limit - 1))}…';
  }

  static const emptyFa = [
    'یه ایده توی ذهنت داری؟ قبل از اینکه فراموش بشه، توی Nex ثبتش کن.',
    'برای امروز برنامه‌ای داری؟ حتی یه یادداشت کوچیک هم می‌تونه شروع خوبی باشه.',
    'چیزی هست که بخوای بعداً یادت بیاد؟ Nex می‌تونه نگهش داره.',
    'گاهی بهترین ایده‌ها یهویی به ذهن می‌رسن. یه جا برای ثبتشون داشته باش!',
    'هنوز چیزی توی Nex ثبت نکردی؟ اولین یادداشتت فقط چند ثانیه فاصله داره.',
  ];
  static const emptyEn = [
    'Got an idea? Capture it in Nex before it slips away.',
    'Any plans for today? Even a quick note is a good place to start.',
    'Something you want to remember later? Let Nex keep it for you.',
    'The best ideas can arrive out of nowhere. Give yours a place to stay!',
    'Nothing in Nex yet? Your first note is only a few seconds away.',
  ];
  static const quietFa = [
    'یه مرور کوتاه روی یادداشت‌هات؛ شاید ایده‌ای آمادهٔ قدم بعدی باشه.',
    'چیزی از امروز هست که بخوای نگهش داری؟ Nex آماده‌ست.',
    'گاهی برگشتن به یک یادداشت، شروع یک ایدهٔ تازه‌ست.',
    'چند لحظه برای فکرهات وقت بذار؛ یادداشت‌هات همین‌جا هستن.',
    'امروز می‌تونی یک فکر نیمه‌کاره رو کمی جلوتر ببری.',
  ];
  static const quietEn = [
    'Take a quick look through your notes. An idea may be ready for its next step.',
    'Anything from today worth keeping? Nex is ready.',
    'Revisiting a note can be the start of a new idea.',
    'Make a little space for your thoughts. Your notes are here when you need them.',
    'Today could be a good day to take one unfinished thought a little further.',
  ];

  /// What the day's notification is about, most pressing first, one per
  /// note or item: overdue, due in the next two days, recurring
  /// items coming up, unfinished checklists.
  static List<_Fact> _facts(
    NexNudgeSnapshot source,
    DateTime at, {
    required bool persian,
    bool includeMissedToday = true,
    DateTime? missedBefore,
    Map<String, List<ChecklistItem>>? itemsById,
  }) {
    final facts = <_Fact>[];
    // Shared reading without subject grouping (clusters are prompt-only and
    // skipped here for ~7x speedup across the 32-day plan).
    final attention = nexAttention(
      source.notes,
      commitments: source.commitments,
      now: at,
      horizon: const Duration(days: 2),
      groupSubjects: false,
      includeMissedToday: includeMissedToday,
      missedBefore: missedBefore,
    );
    final notesById = {for (final note in source.notes) note.id: note};
    final commitmentsById = {
      for (final item in source.commitments) item.id: item,
    };
    void add(
      int rank,
      _Kind kind,
      DateTime when,
      String id,
      String text, {
      String? heading,
    }) => facts.add((
      rank: rank,
      kind: kind,
      when: when,
      id: id,
      text: text,
      heading: heading,
    ));
    // The note's own words are isolated (FSI … PDI): a Persian title inside
    // an English line, or the reverse, used to pull the quotation marks and
    // the ellipsis to the wrong end of the line.
    String quoted(String value) => persian
        ? '«\u2068${short(value, 48)}\u2069»'
        : '“\u2068${short(value, 48)}\u2069”';
    for (final item in attention.items) {
      if (item.source == NexAttentionSource.commitment) {
        final commitment = commitmentsById[item.commitmentId];
        if (commitment == null) continue;
        final gap = commitment.dueAt.difference(at);
        // The nudge's own horizon: a month-old bill belongs in the Recurring
        // page and the brief, not in a notification at eight in the morning.
        if (gap < const Duration(days: -7) || gap > const Duration(days: 2)) {
          continue;
        }
        final local = at.isUtc
            ? commitment.dueAt.toUtc()
            : commitment.dueAt.toLocal();
        final day = DateTime.utc(
          local.year,
          local.month,
          local.day,
        ).difference(DateTime.utc(at.year, at.month, at.day)).inDays;
        final sameDay = day == 0;
        final clock = nexDigits(
          '${local.hour.toString().padLeft(2, '0')}:'
          '${local.minute.toString().padLeft(2, '0')}',
          persian: persian,
        );
        final hasClock = local.hour != 0 || local.minute != 0;
        final tally = commitment.timesPerDay;
        final label = gap.isNegative
            ? (persian
                  ? 'عقب‌افتاده: ${quoted(commitment.title)}'
                  : 'Overdue: ${quoted(commitment.title)}')
            : sameDay
            ? (tally != null && tally > 1
                  ? (persian
                        ? 'امروز ساعت $clock: ${quoted(commitment.title)} (${nexDigits('${commitment.metOn(at)}', persian: true)} از ${nexDigits('$tally', persian: true)})'
                        : 'Today at $clock: ${quoted(commitment.title)} (${commitment.metOn(at)}/$tally)')
                  : hasClock
                  ? (persian
                        ? 'امروز ساعت $clock: ${quoted(commitment.title)}'
                        : 'Today at $clock: ${quoted(commitment.title)}')
                  : (persian
                        ? 'امروز: ${quoted(commitment.title)}'
                        : 'Today: ${quoted(commitment.title)}'))
            : day == 1
            ? (persian
                  ? 'فردا: ${quoted(commitment.title)}'
                  : 'Tomorrow: ${quoted(commitment.title)}')
            : (persian
                  ? 'در راه: ${quoted(commitment.title)}'
                  : 'Coming up: ${quoted(commitment.title)}');
        add(
          gap.isNegative ? 1 : (sameDay ? 2 : 3),
          gap.isNegative
              ? _Kind.overdue
              : sameDay
              ? _Kind.today
              : _Kind.soon,
          commitment.dueAt,
          'commitment:${commitment.id}',
          label,
        );
        continue;
      }
      final note = notesById[item.noteId];
      if (note == null) continue;
      final items = itemsById?[note.id] ?? note.checklistItems;
      if (note.type == NoteType.checklist &&
          (items.isEmpty || items.every((i) => i.done))) {
        continue;
      }
      // What a note is called when it has no words of its own. Every branch
      // below can come out empty — a checklist whose remaining items have
      // blank text, a photo with no caption — and an empty quotation («»)
      // reads as a broken notification, not as a note worth looking at.
      final typeLabel = switch (note.type) {
        NoteType.photo => persian ? 'یادداشت تصویری' : 'Photo note',
        NoteType.voice => persian ? 'یادداشت صوتی' : 'Voice note',
        NoteType.video => persian ? 'ویدئو' : 'Video',
        NoteType.file => persian ? 'فایل' : 'File',
        _ => persian ? 'یادداشت' : 'Note',
      };
      final titled = note.type == NoteType.checklist
          ? items
                .where((item) => !item.done && item.text.trim().isNotEmpty)
                .take(3)
                .map((item) => item.text)
                .join(' · ')
          : (note.displayText?.trim().isNotEmpty == true
                ? note.displayText!
                : note.originalFilename ?? '');
      final title = quoted(titled.trim().isEmpty ? typeLabel : titled);
      // Read from the shared attention engine (`NoteReminderDue`): repeats at
      // their next ring (or today's unanswered slip when live), and answered
      // one-offs as null on every day.
      if (item.dueAt case final due? when !note.reminderAnsweredOn(at)) {
        final kind = item.kind;
        final gap = due.difference(at);
        if (kind == NexAttentionKind.overdue &&
            gap >= const Duration(days: -7)) {
          add(
            1,
            _Kind.overdue,
            due,
            note.id,
            persian ? 'عقب‌افتاده: $title' : 'Overdue: $title',
          );
        } else if (kind == NexAttentionKind.today ||
            (kind == NexAttentionKind.soon && gap <= const Duration(days: 2))) {
          final local = at.isUtc ? due.toUtc() : due.toLocal();
          final day = DateTime.utc(
            local.year,
            local.month,
            local.day,
          ).difference(DateTime.utc(at.year, at.month, at.day)).inDays;
          final word = persian
              ? ['امروز', 'فردا', 'پس‌فردا'][day.clamp(0, 2)]
              : ['Today', 'Tomorrow', 'Day after tomorrow'][day.clamp(0, 2)];
          final clock = nexDigits(
            '${local.hour.toString().padLeft(2, '0')}:${local.minute.toString().padLeft(2, '0')}',
            persian: persian,
          );
          add(
            day == 0 ? 2 : 3,
            day == 0 ? _Kind.today : _Kind.soon,
            due,
            note.id,
            persian ? '$word ساعت $clock · $title' : '$word at $clock · $title',
            heading: persian ? '$word ساعت $clock' : '$word at $clock',
          );
        }
      }
      final left = items.where((i) => !i.done).length;
      if (left > 0 &&
          at.difference(note.updatedAt) <= const Duration(days: 30)) {
        final count = nexDigits('$left', persian: persian);
        add(
          4,
          _Kind.unfinished,
          note.updatedAt,
          note.id,
          persian
              ? '$count مورد ناتمام: $title'
              : '$count unfinished ${left == 1 ? 'item' : 'items'}: $title',
        );
      }
    }
    // Depth, not filler: one note worth reading rides along only on a day
    // that already has something to say and still has room. It never creates
    // a notification on its own — that was the rotating "take a look at your
    // notes" line this feature retired — and it never displaces a fact.
    if (facts.isNotEmpty && facts.length < shownFacts) {
      for (final item in attention.ideas) {
        if (item.score <= 0 || item.noteId == null) continue;
        final note = notesById[item.noteId];
        if (note == null) continue;
        final items = itemsById?[note.id] ?? note.checklistItems;
        if (note.dueAt != null ||
            (note.type == NoteType.checklist &&
                items.every((entry) => entry.done))) {
          continue;
        }
        final text = item.title.trim();
        if (text.runes.length < 16) continue;
        add(
          5,
          _Kind.idea,
          note.updatedAt,
          note.id,
          persian
              ? 'ایده: «\u2068${short(text, 56)}\u2069»'
              : 'Idea: “\u2068${short(text, 56)}\u2069”',
        );
        break;
      }
    }
    facts.sort((a, b) {
      final rank = a.rank.compareTo(b.rank);
      return rank == 0 ? a.when.compareTo(b.when) : rank;
    });
    final seen = <String>{};
    return [
      for (final fact in facts)
        if (seen.add(fact.id)) fact,
    ];
  }

  /// How many lines of facts a nudge shows; the rest are counted.
  static const shownFacts = 4;

  static List<String> local(
    NexNudgeSnapshot source,
    DateTime at, {
    required bool persian,
    bool solarCalendar = false,
    bool includeMissedToday = true,
    Map<String, List<ChecklistItem>>? itemsById,
  }) => _localFromFacts(
    _facts(
      source,
      at,
      persian: persian,
      includeMissedToday: includeMissedToday,
      itemsById: itemsById,
    ),
    source,
    at,
    persian: persian,
    solarCalendar: solarCalendar,
  );

  static List<String> _localFromFacts(
    List<_Fact> facts,
    NexNudgeSnapshot source,
    DateTime at, {
    required bool persian,
    required bool solarCalendar,
  }) {
    if (facts.isEmpty) {
      // A day with nothing due is the day for something old: a line the
      // person wrote on this date, in place of a line anyone could be sent.
      final memory = onThisDay(
        source.memories,
        at,
        persian: persian,
        solarCalendar: solarCalendar,
      );
      if (memory != null) return [memory];
      // Otherwise silence (2.8.1). A rotating "take a look at your notes"
      // was the nudge on most days, and a line that is true of every day
      // teaches a person to swipe the nudge away unread — the days it had
      // something to say included. Only an empty library still hears from
      // it, once a day, with how to begin.
      return source.hasData ? const [] : (persian ? emptyFa : emptyEn);
    }
    // One fact a line, the most pressing first, each starting with what it
    // is; what does not fit is counted rather than dropped without a word.
    final lines = [
      for (final fact in facts.take(shownFacts)) short(fact.text, 90),
    ];
    final more = facts.length - shownFacts;
    if (more > 0) {
      final count = nexDigits('$more', persian: persian);
      lines.add(persian ? '+ $count مورد دیگر' : '+ $count more');
    }
    return [lines.join('\n')];
  }

  /// The nudge's title for [at]: what is waiting, counted — "2 overdue · 3
  /// today" — so the notification says at a glance whether it is worth
  /// opening. Null when nothing is due, and the plan's greeting stands.
  static String? headline(
    NexNudgeSnapshot source,
    DateTime at, {
    required bool persian,
    bool includeMissedToday = true,
    Map<String, List<ChecklistItem>>? itemsById,
  }) => _headline(
    _facts(
      source,
      at,
      persian: persian,
      includeMissedToday: includeMissedToday,
      itemsById: itemsById,
    ),
    persian: persian,
  );

  static String? _headline(List<_Fact> facts, {required bool persian}) {
    final actionable = facts.where((f) => f.kind != _Kind.idea).toList();
    if (actionable.isEmpty) return null;
    if (actionable.length == 1 && actionable.single.heading != null) {
      return actionable.single.heading;
    }
    int count(_Kind kind) => actionable.where((f) => f.kind == kind).length;
    String n(int value) => nexDigits('$value', persian: persian);
    final overdue = count(_Kind.overdue);
    final today = count(_Kind.today);
    final soon = count(_Kind.soon);
    final unfinished = count(_Kind.unfinished);
    final parts = persian
        ? [
            if (overdue > 0) '${n(overdue)} عقب‌افتاده',
            if (today > 0) '${n(today)} برای امروز',
            if (soon > 0) '${n(soon)} در راه',
            if (unfinished > 0) '${n(unfinished)} فهرست ناتمام',
          ]
        : [
            if (overdue > 0) '${n(overdue)} overdue',
            if (today > 0) '${n(today)} today',
            if (soon > 0) '${n(soon)} coming up',
            if (unfinished > 0)
              '${n(unfinished)} unfinished ${unfinished == 1 ? 'list' : 'lists'}',
          ];
    return parts.join(' · ');
  }

  /// "A year ago today you wrote …", from [memories], or null when no note
  /// with words of its own was written on [at]'s date in an earlier year.
  ///
  /// The date is the one the person reads: with [solarCalendar] an
  /// anniversary is the same day of the same Persian month, which the
  /// Gregorian date misses by a day in some years. The nearest year wins —
  /// last year is the memory most likely to still mean something — and the
  /// longest note of that day, which is how the snapshot orders them.
  static String? onThisDay(
    List<Note> memories,
    DateTime at, {
    required bool persian,
    bool solarCalendar = false,
  }) {
    ({int year, int month, int day}) dateOf(DateTime value) => solarCalendar
        ? nexPersianDate(value)
        : (year: value.year, month: value.month, day: value.day);
    final today = dateOf(at);
    ({int years, String text})? best;
    for (final note in memories) {
      if (note.isDeleted || note.isSetAside(at)) continue;
      final text = note.displayText?.trim() ?? '';
      if (text.isEmpty) continue;
      final written = dateOf(
        at.isUtc ? note.createdAt.toUtc() : note.createdAt.toLocal(),
      );
      final years = today.year - written.year;
      if (years < 1 ||
          written.month != today.month ||
          written.day != today.day) {
        continue;
      }
      if (best == null || years < best.years) best = (years: years, text: text);
    }
    if (best == null) return null;
    final quote = short(best.text, 120);
    if (persian) {
      final ago = best.years == 1
          ? 'پارسال'
          : '${nexDigits('${best.years}', persian: true)} سال پیش';
      return short('$ago، همین روز نوشتی: «$quote»', 210);
    }
    final ago = best.years == 1 ? 'A year ago' : '${best.years} years ago';
    return short('$ago today you wrote: “$quote”', 210);
  }

  static bool canUseSummary({
    required bool aiEnabled,
    required bool summaryEnabled,
    required bool sourceMatches,
    required DateTime? writtenAt,
    required DateTime deliveryAt,
    required String? text,
    DateTime? validUntil,
  }) =>
      aiEnabled &&
      summaryEnabled &&
      sourceMatches &&
      writtenAt != null &&
      text != null &&
      text.trim().isNotEmpty &&
      !deliveryAt.isBefore(writtenAt) &&
      deliveryAt.difference(writtenAt) <= const Duration(hours: 1) &&
      dayKey(deliveryAt) == dayKey(writtenAt) &&
      // The instant the app computed the summary's facts to stop being true.
      // A recap written at seven that says nothing is overdue is false at
      // twenty past an item's time, and the nudge must not deliver it at
      // half past even though the hour and the day still match. Absent means
      // "not known" — a cache written before 2.9.0 keeps the behaviour it had.
      (validUntil == null || deliveryAt.isBefore(validUntil));

  // The cache can start with app-written fact lines in the Planner and Blended
  // styles. Drop repeated facts and obvious all-clear filler, not the whole
  // recap: an actionable sentence can follow a quiet opening on the same day.
  static final _recapBreak = RegExp(r'(?<=[.!?؟])\s+|\n+|\s*—\s*');
  static final _copyMarks = RegExp(
    r'[\u200e\u200f\u2066-\u2069\ufe0e\ufe0f\u200d]',
  );
  static final _copyPunctuation = RegExp(
    r'[^\p{L}\p{N}\p{M}\u200c]+',
    unicode: true,
  );
  static final _copySpaces = RegExp(r'\s+');
  static final _quotedFact = RegExp(r'[«“]\u2068(.+?)\u2069[»”]');
  static final _quietRecap = RegExp(
    r"^(?:good morning|good evening|your (?:day|schedule) (?:looks|is) (?:clear|quiet|open)(?: today)?|"
    r"nothing (?:is )?(?:due|overdue|scheduled|pending)(?: today| right now)?|"
    r"nothing urgent(?: today| right now)?|all clear(?: today)?|"
    r"(?:you(?:'re|’re| re| are) )?all caught up(?: today)?|"
    r"everything(?:'s|’s| s| is) (?:done|finished)(?: today)?|"
    r"no (?:urgent notes|reminders|tasks|items|deadlines)(?: or (?:urgent notes|reminders|tasks|items|deadlines))?"
    r"(?: (?:are )?(?:due|waiting|scheduled|pending|overdue))?(?: today| right now)?|"
    r'صبح بخیر|عصر بخیر|امروز (?:کاری|کار فوری|یادآوری|یادآور|موعدی|کار عقب افتاده‌ای) نداری(?:د)?|'
    r'هیچ (?:کاری|یادآوری|یادآور|موعدی|کار فوری) (?:برای امروز )?(?:نداری(?:د)?|نیست)|'
    r'برنامه(?:ٔ|‌ی)? امروز(?:ت|تان)? خالی (?:است|هست))$',
  );

  static String _copyKey(String value) => value
      .toLowerCase()
      .replaceAll('ي', 'ی')
      .replaceAll('ك', 'ک')
      .replaceAll(_copyMarks, '')
      .replaceAll(_copyPunctuation, ' ')
      .replaceAll(_copySpaces, ' ')
      .trim();

  static String? _recapLine(String summary, List<_Fact> facts) {
    final repeats = <String>{};
    final factTokens = <String>{};
    for (final fact in facts) {
      repeats.add(_copyKey(fact.text));
      factTokens.addAll(nexAttentionTokens(fact.text));
      final subject = _quotedFact.firstMatch(fact.text)?.group(1);
      if (subject != null) {
        repeats.add(_copyKey(subject));
        factTokens.addAll(nexAttentionTokens(subject));
      }
    }
    for (final part in summary.split(_recapBreak)) {
      final line = short(part, 211);
      final key = _copyKey(line);
      if (key.isEmpty ||
          nexBriefSaysNothing(line) ||
          _quietRecap.hasMatch(key)) {
        continue;
      }
      if (repeats.any(
        (fact) =>
            fact.isNotEmpty &&
            (key == fact ||
                (fact.runes.length >= 8 && ' $key '.contains(' $fact '))),
      )) {
        continue;
      }
      if (factTokens.isNotEmpty) {
        final tokens = nexAttentionTokens(line);
        if (tokens.isNotEmpty) {
          final covered = tokens.where(factTokens.contains).length;
          if (covered / tokens.length >= 0.7) continue;
        }
      }
      final limit = facts.isEmpty ? 210 : 120;
      return short(line, limit);
    }
    return null;
  }

  static Map<String, Object?> plan({
    required NexNudgeSnapshot source,
    required DateTime now,
    required int minutes,
    required bool persian,
    required String title,
    required bool aiEnabled,
    required bool summaryEnabled,
    required bool sourceMatches,
    required String? summary,
    required DateTime? summaryAt,
    required bool secret,
    bool solarCalendar = false,
    DateTime? summaryValidUntil,
  }) {
    final days = <String, Object?>{};
    final parsed = {
      for (final note in source.notes)
        if (note.type == NoteType.checklist) note.id: note.checklistItems,
    };
    for (var i = 0; i < 32; i++) {
      final at = DateTime(
        now.year,
        now.month,
        now.day + i,
        minutes ~/ 60,
        minutes % 60,
      );
      if (!at.isAfter(now)) continue;
      final eligibleRecap = canUseSummary(
        aiEnabled: aiEnabled,
        summaryEnabled: summaryEnabled,
        sourceMatches: sourceMatches,
        writtenAt: summaryAt,
        deliveryAt: at,
        text: summary,
        validUntil: summaryValidUntil,
      );
      final facts = _facts(
        source,
        at,
        persian: persian,
        includeMissedToday: true,
        missedBefore: now,
        itemsById: parsed,
      );
      final alternatives = _localFromFacts(
        facts,
        source,
        at,
        persian: persian,
        solarCalendar: solarCalendar,
      );
      final recap = eligibleRecap ? _recapLine(summary!, facts) : null;
      final ai = recap != null;
      // Local bodies describe the day they were planned for — "tomorrow at
      // 09:00", "3 unfinished items" — so they stay true until that day ends.
      // They used to expire one hour after the slot, and an alarm Android
      // delivers late (an inexact alarm under Doze, on a phone that refused
      // the exact-alarm permission) then arrived with every dated body
      // rejected: not a stale line sometimes, but the neutral rotation every
      // day on exactly the phones that needed the nudge most.
      final localExpires =
          DateTime(at.year, at.month, at.day + 1).millisecondsSinceEpoch - 1;
      // A recap is a sentence about now rather than about a date, so it keeps
      // its one-hour freshness — and never outlives the day it describes, nor
      // the instant its own facts were computed to stop being true.
      final aiExpires = ai
          ? () {
              final hour = summaryAt!.add(const Duration(hours: 1));
              final until = summaryValidUntil;
              return (until != null && until.isBefore(hour) ? until : hour)
                  .millisecondsSinceEpoch;
            }()
          : localExpires;
      days[dayKey(at)] = {
        'title': ?_headline(facts, persian: persian),
        'ai': ai,
        'zone': at.timeZoneOffset.inMinutes,
        // Put exact local text first, including its times and line breaks.
        // On expiry or revoked consent Android still uses unmodified localBodies.
        'bodies': recap == null
            ? alternatives
            : [
                facts.isEmpty
                    ? recap
                    : '${alternatives.single}\n\n${persian ? 'خلاصه' : 'Recap'}: $recap',
              ],
        'localBodies': alternatives,
        'expires': aiExpires < localExpires ? aiExpires : localExpires,
        'localExpires': localExpires,
      };
    }
    return {
      // Version 1 could contain actionable text based solely on a mark.
      'version': 2,
      'enabled': true,
      'minutes': minutes,
      'title': title,
      'secret': secret,
      'generatedAt': now.millisecondsSinceEpoch,
      'zone': now.timeZoneOffset.inMinutes,
      'channelName': (persian ? NexChannelText.fa : NexChannelText.en).daily,
      'days': days,
      // A plan whose day has gone stale says nothing rather than a line that
      // could be about any day; an empty library still gets how to begin.
      'fallback': source.hasData
          ? const <String>[]
          : (persian ? emptyFa : emptyEn),
    };
  }
}

typedef NexNudgePlanInput = ({
  NexNudgeSnapshot source,
  DateTime now,
  int minutes,
  bool persian,
  String title,
  bool aiEnabled,
  bool summaryEnabled,
  bool sourceMatches,
  String? summary,
  DateTime? summaryAt,
  bool secret,
  bool solarCalendar,
  DateTime? summaryValidUntil,
});

/// Isolate entry point: planning a month's text never runs on the UI thread.
Map<String, Object?> nexBuildDailyNudgePlan(NexNudgePlanInput input) =>
    NexDailyNudgeContent.plan(
      source: input.source,
      now: input.now,
      minutes: input.minutes,
      persian: input.persian,
      title: input.title,
      aiEnabled: input.aiEnabled,
      summaryEnabled: input.summaryEnabled,
      sourceMatches: input.sourceMatches,
      summary: input.summary,
      summaryAt: input.summaryAt,
      secret: input.secret,
      solarCalendar: input.solarCalendar,
      summaryValidUntil: input.summaryValidUntil,
    );

Future<Map<String, Object?>> nexComputeDailyNudgePlan(
  NexNudgePlanInput input,
) => Isolate.run(() => nexBuildDailyNudgePlan(input));

enum _Kind { overdue, today, soon, unfinished, idea }

typedef _Fact = ({
  int rank,
  _Kind kind,
  DateTime when,
  String id,
  String text,
  String? heading,
});
