import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:nex_core/nex_core.dart';

import 'package:nex_client/l10n/app_localizations.dart';
import 'package:nex_ai/cloud.dart';
import 'package:nex_client/platform/brief_report.dart';

/// The brief nobody is asked for.
///
/// Every line here is a fact already in the database, put into the reader's
/// language and nothing else — no provider, no key, no request. That is the
/// whole claim of the plain-report style, and it is also what the two styles
/// with a model in them state before the model is asked for anything, so a
/// mistake in here is a mistake in three of the five.
void main() {
  late AppLocalizations en;
  final now = DateTime(2026, 3, 10, 9);

  setUp(() async {
    en = await AppLocalizations.delegate.load(const Locale('en'));
    // What the app's Material localizations do on startup; the weekday in
    // a line is the locale's own.
    await initializeDateFormatting('en');
  });

  Note note({
    required String id,
    required String text,
    DateTime? dueAt,
    NoteType type = NoteType.text,
    bool urgent = false,
  }) => Note(
    id: id,
    type: type,
    content: text,
    createdAt: now,
    updatedAt: now,
    dueAt: dueAt,
    emoji: urgent ? '🔥' : null,
    deviceId: 'test',
    rev: 1,
    syncState: SyncState.pending,
  );

  test('the local report gives dated notes priority regardless of marks', () {
    final notes = [
      note(id: 'normal', text: 'a new thought'),
      note(
        id: 'reminder',
        text: 'the appointment',
        dueAt: now.add(const Duration(days: 1)),
      ),
      note(id: 'urgent', text: 'call the supplier', urgent: true),
      note(
        id: 'both',
        text: 'pay the bill',
        urgent: true,
        dueAt: now.subtract(const Duration(days: 1)),
      ),
    ];
    final report = nexBriefReport(
      nexBriefFacts(notes, now: now),
      en,
      notes: notes,
      now: now,
      maxLines: 4,
    )!;
    final lines = report.split('\n');
    expect(lines, hasLength(4));
    expect(lines[0], contains('pay the bill'));
    expect(lines[1], contains('the appointment'));
    expect(report, contains('call the supplier'));
    expect(report, contains('a new thought'));
    expect(report, isNot(contains('🔥')));
    final unmarked = notes
        .map((note) => note.copyWith(clearEmoji: true))
        .toList();
    expect(
      report,
      nexBriefReport(
        nexBriefFacts(unmarked, now: now),
        en,
        notes: unmarked,
        now: now,
        maxLines: 4,
      ),
    );
    expect('pay the bill'.allMatches(report), hasLength(1));
  });

  test('each line knows the note it was written from', () {
    // What a tap on a line of the home screen's brief opens (2.8.0).
    final notes = [
      note(id: 'plain', text: 'a new thought'),
      note(
        id: 'due',
        text: 'the appointment',
        dueAt: now.add(const Duration(days: 1)),
      ),
    ];
    final lines = nexBriefReportLines(
      nexBriefFacts(notes, now: now),
      en,
      notes: notes,
      now: now,
    );
    expect({
      for (final line in lines) line.noteId,
    }, containsAll(<String>['plain', 'due']));
    expect(
      lines.firstWhere((line) => line.noteId == 'due').text,
      contains('the appointment'),
    );
    // The joined report is exactly these lines, in this order.
    expect(
      nexBriefReport(
        nexBriefFacts(notes, now: now),
        en,
        notes: notes,
        now: now,
      ),
      lines.map((line) => line.text).join('\n'),
    );
  });

  test('a note written over two lines is still one line of the brief', () {
    // It used to break its own line in two, the second half with no mark —
    // and no way to say which note either half was about.
    final notes = [
      note(
        id: 'two',
        text: 'Call the landlord about the heating.\nAsk about the boiler.',
        dueAt: now.add(const Duration(hours: 3)),
      ),
    ];
    final lines = nexBriefReportLines(
      nexBriefFacts(notes, now: now),
      en,
      notes: notes,
      now: now,
    );
    expect(lines, hasLength(1));
    expect(lines.single.text, isNot(contains('\n')));
    expect(lines.single.text, contains('heating. Ask about the boiler.'));
    expect(lines.single.noteId, 'two');
  });

  test('a quiet day is not filled in', () {
    final report = nexBriefReport(
      nexBriefFacts([note(id: '1', text: 'a thought')], now: now),
      en,
      now: now,
    );
    // Null rather than "you have 1 note". The card has a line for a day with
    // nothing on it, and manufacturing a sentence to cover the silence is the
    // habit this whole setting exists to break.
    expect(report, isNull);
  });

  test('what is waiting is said, in the order it matters', () {
    final report = nexBriefReport(
      nexBriefFacts([
        note(
          id: '1',
          text: 'call the plumber',
          dueAt: now.subtract(const Duration(days: 2)),
        ),
        note(id: '2', text: 'dentist', dueAt: now.add(const Duration(days: 1))),
        note(
          id: '3',
          text: '- [ ] milk\n- [x] bread',
          type: NoteType.checklist,
        ),
      ], now: now),
      en,
      now: now,
    );
    final lines = report!.split('\n');
    expect(lines, hasLength(3));
    expect(lines[0], contains('call the plumber'));
    expect(lines[0], contains('overdue'));
    expect(lines[1], contains('dentist'));
    expect(lines[2], contains('1 of 2 left'));
  });

  test('a reminder coming up is said by its day and time, not a countdown', () {
    // 2.1.6. "Call the plumber — due in 9 hours" read as a deadline, and most
    // reminders are simply when somebody means to do the thing. Days by the
    // calendar: Tuesday at 9 to Sunday at midnight is four days and fifteen
    // hours by the clock and five on the calendar.
    final report = nexBriefReport(
      nexBriefFacts(
        [
          note(
            id: '1',
            text: 'call the plumber',
            dueAt: DateTime(2026, 3, 10, 18, 30),
          ),
          note(id: '2', text: 'dentist', dueAt: DateTime(2026, 3, 11, 9)),
          note(id: '3', text: 'tax file', dueAt: DateTime(2026, 3, 14, 9)),
        ],
        commitments: [
          NexCommitment(
            id: 'c1',
            title: 'rent',
            cadence: NexCadence.months,
            every: 1,
            dueAt: DateTime(2026, 3, 15),
            lead: const Duration(days: 7),
            createdAt: now,
            updatedAt: now,
          ),
        ],
        now: now,
      ),
      en,
      now: now,
    );
    expect(report!.split('\n'), [
      '📅 call the plumber — today at 18:30',
      '📅 dentist — tomorrow at 09:00',
      '📅 tax file — Saturday at 09:00',
      // A standing commitment by how far off it is: its time of day is
      // mostly the hour it was entered.
      '📅 rent — due in 5 days',
    ]);
  });

  test('at 10:30 nothing due later today is called missed or done', () {
    // The mandatory case of 2.9.0. Two reminders at 11:20 and 11:46 are two
    // plans for the same morning: the report says so by the clock, uses the
    // calendar symbol and not the overdue one, and states no count of things
    // that have not happened yet.
    final at = DateTime(2026, 3, 10, 10, 30);
    final report = nexBriefReport(
      nexBriefFacts([
        note(
          id: '1',
          text: 'call the bank',
          dueAt: DateTime(2026, 3, 10, 11, 20),
        ),
        note(
          id: '2',
          text: 'send the file',
          dueAt: DateTime(2026, 3, 10, 11, 46),
        ),
      ], now: at),
      en,
      now: at,
    );
    final lines = report!.split('\n');
    expect(lines, [
      '📅 call the bank — today at 11:20',
      '📅 send the file — today at 11:46',
    ]);
    expect(report, isNot(contains('⏰')));
    expect(report.toLowerCase(), isNot(contains('overdue')));
    expect(report.toLowerCase(), isNot(contains('missed')));
    expect(report.toLowerCase(), isNot(contains('done')));
  });

  test('the budget is spent from the top', () {
    final report = nexBriefReport(
      nexBriefFacts([
        for (var i = 0; i < 5; i++)
          note(
            id: 'overdue-$i',
            text: 'bill $i',
            dueAt: now.subtract(Duration(days: 5 - i)),
          ),
        note(id: 'list', text: '- [ ] milk', type: NoteType.checklist),
      ], now: now),
      en,
      now: now,
      maxLines: 2,
    );
    // Two overdue bills rather than one bill and a shopping list. A brief
    // that drops the third unpaid thing to make room for an unticked item has
    // its priorities the wrong way round.
    final lines = report!.split('\n');
    expect(lines, hasLength(2));
    expect(lines.every((line) => line.contains('bill')), isTrue);
  });

  test('a standing commitment is said like the notes beside it', () {
    final report = nexBriefReport(
      nexBriefFacts(
        const [],
        commitments: [
          NexCommitment(
            id: 'c1',
            title: 'rent',
            cadence: NexCadence.months,
            every: 1,
            dueAt: now.subtract(const Duration(days: 3)),
            createdAt: now,
            updatedAt: now,
          ),
        ],
        now: now,
      ),
      en,
      now: now,
    );
    expect(report, contains('rent'));
    expect(report, contains('3 days overdue'));
  });

  group('what a brief was made from', () {
    // The bug this group is for: the recap is cached against a fingerprint of
    // what it was written from, and that fingerprint was the notes alone. So
    // changing the style, the tone, the length or the language left the old
    // brief on the card until somebody happened to write a note — every one
    // of those settings appeared to do nothing.
    //
    // The headline beside the brief has always keyed its own cache on the
    // language, which is exactly how an English greeting ended up sitting
    // over a Persian brief on the same screen.
    String signature({
      String source = 'today | text | a note',
      NexBriefStyle style = NexBriefStyle.assistant,
      AiResponseStyle tone = AiResponseStyle.natural,
      NexBriefLength length = NexBriefLength.medium,
      AiOutputLanguage language = AiOutputLanguage.auto,
      String instruction = '',
    }) => nexBriefSignature(
      source: source,
      style: style,
      tone: tone,
      length: length,
      language: language,
      instruction: instruction,
    );

    test('the same settings over the same notes ask nothing new', () {
      expect(signature(), signature());
    });

    test('every setting that shapes it is part of it', () {
      final base = signature();
      expect(signature(style: NexBriefStyle.planner), isNot(base));
      expect(signature(tone: AiResponseStyle.formal), isNot(base));
      expect(signature(length: NexBriefLength.short), isNot(base));
      expect(signature(language: AiOutputLanguage.english), isNot(base));
      expect(signature(instruction: 'only what is overdue'), isNot(base));
      expect(signature(source: 'today | text | another note'), isNot(base));
    });

    test('whitespace around a custom instruction is not a change', () {
      // Otherwise a trailing space typed into the field would spend a
      // provider call on a brief identical to the one already showing.
      expect(
        signature(instruction: '  only what is overdue  '),
        signature(instruction: 'only what is overdue'),
      );
    });
  });
}
