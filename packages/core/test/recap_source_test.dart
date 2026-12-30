import 'package:nex_core/nex_core.dart';
import 'package:test/test.dart';

/// The recap used to be handed the plain text of the twenty newest notes.
/// What is tested here is the two things that changed: that it is now told
/// facts a reminder can be built out of, and that the twenty it picks are
/// chosen rather than merely recent.
void main() {
  final now = DateTime.utc(2026, 7, 28, 9);

  Note note({
    required String id,
    String? content,
    NoteType type = NoteType.text,
    Duration age = Duration.zero,
    Duration? due,
    DateTime? deletedAt,
    List<String> tags = const [],
    bool urgent = false,
  }) {
    final written = now.subtract(age);
    return Note(
      id: id,
      type: type,
      content: content,
      createdAt: written,
      updatedAt: written,
      deletedAt: deletedAt,
      deviceId: 'test',
      rev: 1,
      syncState: SyncState.pending,
      dueAt: due == null ? null : now.add(due),
      emoji: urgent ? '🔥' : null,
      tags: [
        for (final name in tags) Tag(id: name, name: name, createdAt: now),
      ],
    );
  }

  List<String> linesOf(List<Note> notes, {int limit = 20}) => nexRecapSource(
    notes,
    now: now,
    limit: limit,
  ).split('\n').where((line) => line.isNotEmpty).toList();

  test('a full request skips empty lines and reserves the recent slots', () {
    final notes = [
      note(id: 'empty', content: '   ', due: Duration.zero),
      for (var i = 1; i <= 100; i++)
        note(
          id: 'due$i',
          content: 'task $i',
          due: Duration(minutes: i),
        ),
      for (var i = 0; i < 20; i++)
        note(
          id: 'recent$i',
          content: 'idea $i',
          age: Duration(minutes: i),
        ),
    ];
    final request = nexRecapRequest(notes, now: now);
    expect(request.noteIds, [
      for (var i = 1; i <= 48; i++) 'due$i',
      for (var i = 0; i < 16; i++) 'recent$i',
    ]);
    expect(request.text, nexRecapSource(notes, now: now));
    expect(request.noteIds, nexRecapNoteIds(notes, now: now));
    expect(
      nexRecapSource(notes, now: now, forFingerprint: true).split('\n'),
      hasLength(64),
    );
  });

  test(
    'cache input ignores relative ages but tracks content, tags and due status',
    () {
      final notes = [
        note(id: 'a', content: 'read this', due: const Duration(hours: 6)),
      ];
      String signature(List<Note> value, DateTime time) =>
          nexRecapSource(value, now: time, forFingerprint: true);
      expect(
        signature(notes, now),
        signature(notes, now.add(const Duration(hours: 2))),
      );
      // The text the model reads says the day and the clock, so two hours
      // later it is the same text; the next morning it is not.
      expect(
        nexRecapSource(notes, now: now),
        nexRecapSource(notes, now: now.add(const Duration(hours: 2))),
      );
      expect(
        nexRecapSource(notes, now: now.subtract(const Duration(days: 1))),
        isNot(nexRecapSource(notes, now: now)),
      );
      expect(
        signature(notes, now),
        isNot(signature(notes, now.add(const Duration(hours: 7)))),
      );
      expect(
        signature(notes, now),
        isNot(signature([note(id: 'a', content: 'edited')], now)),
      );
      expect(
        signature(notes, now),
        isNot(
          signature([
            note(id: 'a', content: 'read this', tags: ['work']),
          ], now),
        ),
      );
      expect(
        signature([
          note(id: 'b', content: 'same'),
          note(id: 'c', content: 'other'),
        ], now),
        signature([
          note(id: 'c', content: 'other'),
          note(id: 'b', content: 'same'),
        ], now),
      );
    },
  );

  test('marks do not outrank reminders, even beyond the horizon', () {
    final notes = [
      note(id: 'ordinary', content: 'a new thought'),
      note(
        id: 'urgent',
        content: 'call the supplier',
        urgent: true,
        age: const Duration(days: 30),
      ),
      note(
        id: 'reminder',
        content: 'the appointment',
        due: const Duration(days: 90),
        age: const Duration(days: 10),
      ),
    ];
    expect(nexRecapNoteIds(notes, now: now), [
      'reminder',
      'ordinary',
      'urgent',
    ]);
    expect(linesOf(notes).join('\n'), isNot(contains('URGENT')));
    expect(nexRecapNoteIds(notes, now: now, limit: 1), ['reminder']);
  });

  test('all decorative marks preserve the source fingerprint', () {
    final ordinary = note(id: 'one', content: 'the same note');
    for (final mark in NoteEmoji.all) {
      final marked = ordinary.copyWith(emoji: mark);
      expect(
        nexRecapSource([ordinary], now: now, forFingerprint: true),
        nexRecapSource([marked], now: now, forFingerprint: true),
      );
    }
  });

  test('a note that is due is first, however old it is', () {
    // The case the old source could not represent at all. A reminder set last
    // month for tomorrow morning is the single most worth mentioning thing in
    // a library, and "the twenty newest notes" would never have included it.
    final notes = [
      for (var i = 0; i < 25; i++)
        note(
          id: 'recent$i',
          content: 'something $i',
          age: Duration(hours: i),
        ),
      note(
        id: 'appointment',
        content: 'pick up the prescription',
        age: const Duration(days: 40),
        due: const Duration(hours: 6),
      ),
    ];

    final lines = linesOf(notes);
    expect(lines.first, 'DUE today 15:00 | text | pick up the prescription');
  });

  test('overdue comes before merely due, and both before the rest', () {
    final lines = linesOf([
      note(
        id: 'later',
        content: 'water the plants',
        due: const Duration(days: 3),
      ),
      note(id: 'fresh', content: 'written this morning'),
      note(
        id: 'missed',
        content: 'call the plumber back',
        due: const Duration(days: -2),
      ),
    ]);

    expect(
      lines[0],
      'DUE overdue 2 days, was Sunday 09:00 | text | call the plumber back',
    );
    expect(lines[1], 'DUE Friday 09:00, in 3 days | text | water the plants');
    expect(lines[2], 'today | text | written this morning');
  });

  test('days are counted by the calendar, with the day and the clock', () {
    // 2.1.6. Friday evening, a reminder for Wednesday at 9: four days and
    // fifteen hours by the clock, five by the calendar. The brief said "four
    // days", and with only a span to go on it also called the reminder a
    // deadline. Local time, the way the app calls it.
    final friday = DateTime(2026, 10, 16, 18);
    Note at(String id, String text, {DateTime? due, DateTime? written}) => Note(
      id: id,
      type: NoteType.text,
      content: text,
      createdAt: written ?? friday,
      updatedAt: written ?? friday,
      deviceId: 'test',
      rev: 1,
      syncState: SyncState.pending,
      dueAt: due,
    );
    final lines = nexRecapSource([
      at('tax', 'edit the tax file', due: DateTime(2026, 10, 21, 9)),
      at('call', 'call the plumber', due: DateTime(2026, 10, 17, 9)),
      at('booth', 'booth overtime', due: DateTime(2026, 10, 16, 21, 30)),
      at('week', 'renew the lease', due: DateTime(2026, 10, 23, 8)),
      at(
        'late',
        'written last night: tomorrow at 5',
        written: DateTime(2026, 10, 15, 23),
      ),
    ], now: friday).split('\n');

    expect(lines, [
      'DUE today 21:30 | text | booth overtime',
      'DUE tomorrow 09:00 | text | call the plumber',
      'DUE Wednesday 09:00, in 5 days | text | edit the tax file',
      'DUE next Friday 08:00, in 7 days | text | renew the lease',
      // Calendar days for when a note was written as well: the "tomorrow" in
      // a note from eleven last night is today.
      'yesterday | text | written last night: tomorrow at 5',
    ]);
  });

  test('a brief with something due is written again when the day turns', () {
    // "Tomorrow at 9" in a cached brief is wrong after midnight, so the
    // calendar day of what is waiting is part of the cache identity, and
    // nothing else about the clock is.
    final evening = DateTime(2026, 10, 16, 22);
    final morning = DateTime(2026, 10, 17, 1);
    String signature(List<Note> notes, DateTime time) =>
        nexRecapSource(notes, now: time, forFingerprint: true);
    Note at(String id, {DateTime? due}) => Note(
      id: id,
      type: NoteType.text,
      content: id,
      createdAt: evening,
      updatedAt: evening,
      deviceId: 'test',
      rev: 1,
      syncState: SyncState.pending,
      dueAt: due,
    );
    final waiting = [at('dentist', due: DateTime(2026, 10, 17, 9))];
    expect(signature(waiting, evening), isNot(signature(waiting, morning)));
    final quiet = [at('a thought')];
    expect(signature(quiet, evening), signature(quiet, morning));
  });

  test('a distant reminder keeps priority without being called due soon', () {
    // Past the horizon it is a note with a date on it. Somebody opening the
    // app this morning does not need told about something due in three
    // months, and putting it at the top would push out what is.
    final lines = linesOf([
      note(
        id: 'someday',
        content: 'renew the passport',
        age: const Duration(days: 3),
        due: const Duration(days: 90),
      ),
      note(id: 'today', content: 'the boiler man is coming'),
    ]);

    // A reminder has priority, but its distant date is still stated as a
    // later reminder rather than an imminent deadline.
    expect(lines[1], 'today | text | the boiler man is coming');
    // Not DUE, but the reminder is said: without it the brief advised
    // setting one that was already set.
    expect(
      lines.first,
      '3 days ago · reminder in 90 days | text | renew the passport',
    );
  });

  test('an unfinished checklist says how much of it is left', () {
    // The one fact about a checklist that says whether it is finished
    // business, and the reason it outranks a plain note written later.
    final lines = linesOf([
      note(id: 'newer', content: 'a thought', age: const Duration(hours: 1)),
      note(
        id: 'shopping',
        type: NoteType.checklist,
        content: '- [x] milk\n- [ ] bread\n- [ ] call the plumber',
        age: const Duration(days: 2),
      ),
    ]);

    expect(
      lines.first,
      '2 days ago | checklist 2/3 left | milk · bread · call the plumber',
    );
    expect(lines[1], 'today | text | a thought');
  });

  test('a finished checklist is not unfinished business', () {
    final lines = linesOf([
      note(id: 'newer', content: 'a thought', age: const Duration(hours: 1)),
      note(
        id: 'done',
        type: NoteType.checklist,
        content: '- [x] milk\n- [x] bread',
        age: const Duration(days: 2),
      ),
    ]);

    expect(lines.first, 'today | text | a thought');
    expect(lines[1], '2 days ago | checklist done | milk · bread');
  });

  test('a deleted note is not part of anything', () {
    final lines = linesOf([
      note(
        id: 'gone',
        content: 'thrown away',
        due: const Duration(hours: 2),
        deletedAt: now,
      ),
      note(id: 'kept', content: 'still here'),
    ]);

    expect(lines, ['today | text | still here']);
  });

  test('the source is bounded, in lines and in each line', () {
    // Every character here is a token spent on every recap, on a provider the
    // user is paying for. A long note would otherwise take the budget the
    // other nineteen were meant to share.
    final long = 'a' * 500;
    final lines = linesOf([
      note(id: 'long', content: long),
      for (var i = 0; i < 40; i++)
        note(
          id: 'n$i',
          content: 'note $i',
          age: Duration(hours: i + 1),
        ),
    ], limit: 20);

    expect(lines, hasLength(20));
    expect(lines.first.length, lessThan(200));
    expect(lines.first, endsWith('…'));
  });

  test('a note with nothing readable in it is left out', () {
    // A photo with no caption and no OCR yet has no line to contribute, and
    // an empty one would read to the model as a note about nothing.
    final lines = linesOf([
      note(id: 'blank', type: NoteType.photo),
      note(id: 'said', content: 'something'),
    ]);

    expect(lines, ['today | text | something']);
  });

  test('what was just written still gets lines on a busy morning', () {
    // Thirty reminders due this week used to take every line, and the plan
    // written an hour ago never reached the recap at all.
    final lines = linesOf([
      for (var i = 0; i < 30; i++)
        note(
          id: 'due$i',
          content: 'errand $i',
          due: Duration(hours: i + 1),
        ),
      note(
        id: 'idea',
        content: 'book the hall for Sara on the 14th',
        age: const Duration(hours: 1),
      ),
      note(id: 'old', content: 'an old thought', age: const Duration(days: 9)),
    ]);

    expect(lines, hasLength(20));
    expect(lines.first, 'DUE today 10:00 | text | errand 0');
    expect(
      lines,
      contains('today | text | book the hall for Sara on the 14th'),
    );
    // Kept for the recent ones only: an old note does not displace a
    // reminder.
    expect(lines.where((l) => l.contains('an old thought')), isEmpty);
  });

  test('no lines are held back when nothing is recent', () {
    final lines = linesOf([
      for (var i = 0; i < 30; i++)
        note(
          id: 'due$i',
          content: 'errand $i',
          due: Duration(hours: i + 1),
        ),
      note(id: 'old', content: 'an old thought', age: const Duration(days: 9)),
    ]);

    expect(lines, hasLength(20));
    expect(lines.every((l) => l.startsWith('DUE')), isTrue);
  });

  test("a note's tags ride in the middle column", () {
    final lines = linesOf([
      note(
        id: 'tickets',
        content: 'the plane tickets',
        tags: ['trip', 'summer plans'],
      ),
      note(id: 'plain', content: 'no tags here', age: const Duration(hours: 1)),
    ]);

    expect(lines, [
      'today | text #trip #summer_plans | the plane tickets',
      'today | text | no tags here',
    ]);
  });

  group('the standing commitments', () {
    NexCommitment commitment({
      required String title,
      required NexCadence cadence,
      int every = 1,
      required Duration until,
      Duration? lead,
      int? windowStart,
      int? windowEnd,
      int metToday = 0,
      String? metTodayOn,
    }) => NexCommitment(
      id: title,
      title: title,
      cadence: cadence,
      every: every,
      dueAt: now.add(until),
      lead: lead,
      windowStart: windowStart,
      windowEnd: windowEnd,
      metToday: metToday,
      metTodayOn: metTodayOn,
      createdAt: now,
      updatedAt: now,
    );

    List<String> withCommitments(List<NexCommitment> all, {int limit = 20}) =>
        nexRecapSource(
          const [],
          commitments: all,
          now: now,
          limit: limit,
        ).split('\n').where((line) => line.isNotEmpty).toList();

    test('only the ones close enough to matter are sent', () {
      // The whole reason a commitment carries a lead time. An insurance
      // renewal eleven months out costs a token on every single brief between
      // now and then and tells nobody anything.
      final lines = withCommitments([
        commitment(
          title: 'car insurance',
          cadence: NexCadence.years,
          until: const Duration(days: 300),
        ),
        commitment(
          title: 'rent',
          cadence: NexCadence.months,
          until: const Duration(days: 1),
        ),
      ]);

      expect(lines, hasLength(1));
      expect(lines.single, contains('rent'));
    });

    test('they come before the notes, soonest first', () {
      // Everything that reaches the source is already past its lead time, so
      // it is by construction more pressing than a note somebody wrote on
      // Tuesday.
      final source = nexRecapSource(
        [note(id: 'n1', content: 'a thought', age: const Duration(hours: 2))],
        commitments: [
          commitment(
            title: 'rent',
            cadence: NexCadence.months,
            until: const Duration(days: 1),
          ),
          commitment(
            title: 'tablet',
            cadence: NexCadence.hours,
            every: 8,
            until: const Duration(minutes: 30),
          ),
        ],
        now: now,
      );
      final lines = source.split('\n');

      expect(lines[0], contains('tablet'), reason: 'due in half an hour');
      expect(lines[1], contains('rent'), reason: 'due tomorrow');
      expect(lines[2], contains('a thought'));
    });

    test('the middle column says how often, not what type', () {
      // It is the fact that tells the model how to talk about it: "the rent
      // is due on Friday" and "you have had three glasses today" are
      // different sentences, and the difference is the cadence.
      expect(
        withCommitments([
          commitment(
            title: 'rent',
            cadence: NexCadence.months,
            until: const Duration(hours: 20),
          ),
        ]).single,
        'DUE tomorrow 05:00 | every month | rent',
      );
      expect(
        withCommitments([
          commitment(
            title: 'insurance',
            cadence: NexCadence.years,
            until: const Duration(days: 3),
            lead: const Duration(days: 7),
          ),
        ]).single,
        'DUE Friday 09:00, in 3 days | every year | insurance',
      );
    });

    test('an hourly one is a single line with its tally, not six lines', () {
      // Six identical entries saying water is due is not a brief, it is a
      // broken one.
      final lines = withCommitments([
        commitment(
          title: 'drink water',
          cadence: NexCadence.hours,
          every: 2,
          until: Duration.zero,
          windowStart: 8 * 60,
          windowEnd: 23 * 60,
          metToday: 3,
          metTodayOn: nexDayKey(now),
        ),
      ]);

      expect(lines, hasLength(1));
      expect(lines.single, 'DUE now | every 2h · 3 of 7 today | drink water');
    });

    test('something missed says so, and says for how long', () {
      expect(
        withCommitments([
          commitment(
            title: 'rent',
            cadence: NexCadence.months,
            until: const Duration(days: -2),
          ),
        ]).single,
        'DUE overdue 2 days, was Sunday 09:00 | every month | rent',
      );
    });
  });

  // 1.99.96 reviews, SEC-01: the brief is now logged with the notes it was
  // written from, and those are exactly the ones its lines came from.
  test('the notes named are the notes the lines came from', () {
    final notes = [
      note(
        id: 'due',
        content: 'call the plumber',
        due: const Duration(hours: 3),
      ),
      note(id: 'old', content: 'an old thought', age: const Duration(days: 40)),
      note(id: 'empty', content: '   '),
      note(id: 'gone', content: 'deleted', deletedAt: now),
    ];
    final ids = nexRecapNoteIds(notes, now: now, limit: 2);
    expect(ids, ['due', 'old']);
    expect(linesOf(notes, limit: 2), hasLength(ids.length));
  });

  group('the derived budget', () {
    // With no explicit limit the source sizes itself from what is waiting:
    // a quiet library keeps the old footprint, a busy one is given more
    // lines and more characters, and the per-note share moves the other
    // way so one long note cannot take what the others were meant to share.
    test('a quiet library keeps the fixed footprint', () {
      final lines = nexRecapSource([
        note(id: 'one', content: 'a single thought'),
      ], now: now).split('\n');
      expect(lines, ['today | text | a single thought']);
    });

    test('a busy waiting set is given more lines than twenty', () {
      final notes = [
        for (var i = 0; i < 40; i++)
          note(
            id: 'due$i',
            content: 'errand $i',
            due: Duration(hours: i + 1),
          ),
      ];
      final lines = nexRecapSource(
        notes,
        now: now,
      ).split('\n').where((l) => l.isNotEmpty).toList();
      expect(lines.length, greaterThan(20));
      expect(lines.length, lessThanOrEqualTo(64));
      expect(lines.first, 'DUE today 10:00 | text | errand 0');
      // The disclosure log names exactly the same set.
      expect(nexRecapNoteIds(notes, now: now), hasLength(lines.length));
    });

    test('the whole source stays inside the character ceiling', () {
      final notes = [
        for (var i = 0; i < 200; i++)
          note(
            id: 'due$i',
            content: 'a long errand $i ${'x' * 300}',
            due: Duration(hours: i + 1),
          ),
      ];
      final source = nexRecapSource(notes, now: now);
      expect(source.length, lessThanOrEqualTo(12000));
    });

    test('few notes are read deeply, many broadly', () {
      final long = 'a' * 500;
      final alone = nexRecapSource([
        note(id: 'one', content: long),
      ], now: now).split('\n').single;
      final crowded = nexRecapSource([
        note(id: 'one', content: long),
        for (var i = 0; i < 40; i++)
          note(
            id: 'due$i',
            content: 'errand $i',
            due: Duration(hours: i + 1),
          ),
      ], now: now).split('\n');
      // Alone, the note gets the deep share (240); crowded, the per-note
      // share shrinks — but never below the floor that keeps a line useful.
      expect(alone.length, greaterThan(200));
      final one = crowded.firstWhere((l) => l.contains('aaaa'));
      expect(one.length, lessThan(alone.length));
      expect(one, endsWith('…'));
    });

    test('the fingerprint variant selects the same set', () {
      final notes = [
        for (var i = 0; i < 40; i++)
          note(
            id: 'due$i',
            content: 'errand $i ${'y' * 200}',
            due: Duration(hours: i + 1),
          ),
        note(id: 'recent', content: 'a thought', age: const Duration(hours: 1)),
      ];
      final readable = nexRecapNoteIds(notes, now: now);
      final fingerprint = nexRecapSource(
        notes,
        now: now,
        forFingerprint: true,
      ).split('\n').where((l) => l.isNotEmpty).toList();
      expect(fingerprint, hasLength(readable.length));
      for (final id in readable) {
        expect(fingerprint.any((line) => line.startsWith('$id|')), isTrue);
      }
    });
  });
}
