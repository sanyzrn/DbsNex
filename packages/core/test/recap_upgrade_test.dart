import 'package:nex_core/nex_core.dart';
import 'package:test/test.dart';

void main() {
  Note makeNote(
    String id, {
    String? title,
    String content = 'note',
    NoteType type = NoteType.text,
    DateTime? dueAt,
    NoteRepeat repeat = NoteRepeat.once,
    DateTime? ackedAt,
    DateTime? updatedAt,
    DateTime? pinnedAt,
    DateTime? setAsideAt,
    DateTime? setAsideUntil,
    int attachmentCount = 0,
    List<Tag> tags = const [],
  }) => Note(
    id: id,
    type: type,
    title: title,
    content: content,
    createdAt: DateTime(2026, 10, 1, 9),
    updatedAt: updatedAt ?? DateTime(2026, 11, 3, 8),
    dueAt: dueAt,
    dueRepeat: repeat,
    reminderAckedAt: ackedAt,
    pinnedAt: pinnedAt,
    setAsideAt: setAsideAt,
    setAsideUntil: setAsideUntil,
    attachmentCount: attachmentCount,
    tags: tags,
    deviceId: 'test',
    rev: 1,
    syncState: SyncState.pending,
  );

  group('shared reminder reading', () {
    test('daily repeat: before ring, after ring, answered today, next day', () {
      final start = DateTime(2026, 10, 20, 9);
      final pill = makeNote(
        'pill',
        content: 'take pill',
        dueAt: start,
        repeat: NoteRepeat.daily,
      );

      final before = DateTime(2026, 11, 3, 8, 59);
      expect(pill.reminderDueAt(before)!.toLocal(), DateTime(2026, 11, 3, 9));
      final beforeAttention = nexAttention([pill], now: before);
      expect(beforeAttention.overdue, isEmpty);
      expect(beforeAttention.today.single.repeat, NoteRepeat.daily);

      final missed = DateTime(2026, 11, 3, 10, 30);
      expect(pill.reminderDueAt(missed)!.toLocal(), DateTime(2026, 11, 3, 9));
      expect(
        pill.reminderDueAt(missed, includeMissedToday: false)!.toLocal(),
        DateTime(2026, 11, 4, 9),
      );
      final missedAttention = nexAttention([pill], now: missed);
      expect(missedAttention.overdue.single.stale, isFalse);
      expect(
        missedAttention.overdue.single.dueAt!.toLocal(),
        DateTime(2026, 11, 3, 9),
      );
      expect(nexAttentionLedger(missedAttention), contains('repeats daily'));

      final answered = pill.copyWith(
        reminderAckedAt: DateTime(2026, 11, 3, 9, 5),
      );
      expect(
        answered.reminderDueAt(missed)!.toLocal(),
        DateTime(2026, 11, 4, 9),
      );
      expect(nexAttention([answered], now: missed).overdue, isEmpty);
      expect(
        answered.reminderDueAt(DateTime(2026, 11, 4, 8))!.toLocal(),
        DateTime(2026, 11, 4, 9),
      );
    });

    test('multi-year daily series advances by arithmetic', () {
      final start = DateTime(2020, 1, 1, 9);
      final now = DateTime(2026, 11, 3, 10);
      expect(
        nexNextOccurrence(start, NoteRepeat.daily, now).toLocal(),
        DateTime(2026, 11, 4, 9),
      );
    });

    test('weekly repeat resolves today slip or next week', () {
      final start = DateTime(2026, 10, 20, 9); // Tuesday
      final weekly = makeNote(
        'bins',
        content: 'bins out',
        dueAt: start,
        repeat: NoteRepeat.weekly,
      );
      final tuesdayLate = DateTime(2026, 11, 3, 11); // Tuesday
      expect(
        weekly.reminderDueAt(tuesdayLate)!.toLocal(),
        DateTime(2026, 11, 3, 9),
      );
      expect(
        weekly.reminderDueAt(tuesdayLate, includeMissedToday: false)!.toLocal(),
        DateTime(2026, 11, 10, 9),
      );
    });

    test('answered one-off returns null on all days', () {
      final done = makeNote(
        'bank',
        content: 'call bank',
        dueAt: DateTime(2026, 11, 1, 10),
        ackedAt: DateTime(2026, 11, 2, 9),
      );
      for (final day in [2, 3, 10, 30]) {
        expect(done.reminderDueAt(DateTime(2026, 11, day, 8)), isNull);
      }
      expect(
        nexRecapSource([done], now: DateTime(2026, 11, 2, 12)),
        contains('reminder answered today'),
      );
    });

    test('nexAttentionNextBoundary uses local midnight after UTC instant', () {
      final attention = nexAttention(
        const [],
        now: DateTime.utc(2026, 11, 3, 23, 30),
      );
      final boundary = nexAttentionNextBoundary(attention)!;
      expect(boundary.isAfter(attention.at), isTrue);
      expect(boundary.hour, 0);
      expect(boundary.minute, 0);
    });
  });

  group('recap source redesign', () {
    final now = DateTime(2026, 11, 3, 10);

    test('excludes set-aside notes, keeps title and attachment count', () {
      final aside = makeNote(
        'aside',
        content: 'hidden for now',
        dueAt: now.add(const Duration(hours: 2)),
        setAsideAt: now.subtract(const Duration(hours: 1)),
        setAsideUntil: now.add(const Duration(days: 2)),
      );
      final titled = makeNote(
        'titled',
        title: 'Lease renewal',
        content: 'Check clause 4 before signing',
        attachmentCount: 2,
      );
      final text = nexRecapSource([aside, titled], now: now);
      expect(text, isNot(contains('hidden for now')));
      expect(text, contains('Lease renewal — Check clause 4'));
      expect(text, contains('text +2 files'));
    });

    test('merges commitments and due notes earliest-first and keeps dueLater behind open checklists', () {
      final lateNote = makeNote(
        'late',
        content: 'pay plumber',
        dueAt: now.subtract(const Duration(days: 2)),
      );
      final futureNote = makeNote(
        'future',
        content: 'book summer trip',
        dueAt: now.add(const Duration(days: 25)),
      );
      final openList = makeNote(
        'list',
        type: NoteType.checklist,
        content: '- [ ] milk\n- [ ] bread',
        updatedAt: now.subtract(const Duration(hours: 1)),
      );
      final commitment = NexCommitment(
        id: 'rent',
        title: 'rent',
        cadence: NexCadence.months,
        every: 1,
        dueAt: now.add(const Duration(days: 1)),
        createdAt: now,
        updatedAt: now,
      );
      final lines = nexRecapSource(
        [futureNote, openList, lateNote],
        commitments: [commitment],
        now: now,
      ).split('\n');
      expect(lines[0], contains('pay plumber'));
      expect(lines[1], contains('rent'));
      expect(lines[2], contains('milk'));
      expect(lines[3], contains('book summer trip'));
    });

    test('topic-diverse round-robin prevents single-tag burst from starving others', () {
      final shop = Tag(id: 't1', name: 'shopping', createdAt: now);
      final health = Tag(id: 't2', name: 'health', createdAt: now);
      final notes = [
        for (var i = 0; i < 8; i++)
          makeNote(
            's$i',
            content: 'buy shopping item $i',
            tags: [shop],
            updatedAt: now.subtract(Duration(minutes: i)),
          ),
        makeNote(
          'h1',
          content: 'annual blood test results',
          tags: [health],
          updatedAt: now.subtract(const Duration(minutes: 20)),
        ),
        makeNote(
          'pinned',
          content: 'north star roadmap',
          pinnedAt: now.subtract(const Duration(days: 3)),
          updatedAt: now.subtract(const Duration(days: 3)),
        ),
      ];
      final text = nexRecapSource(notes, now: now, limit: 4);
      expect(text, contains('north star roadmap'));
      expect(text, contains('annual blood test results'));
      expect(text, contains('buy shopping item 0'));
    });

    test(
      'short, standard, and long depth profiles scale budgets and horizons',
      () {
        final notes = [
          for (var i = 0; i < 30; i++)
            makeNote(
              'n$i',
              content: 'Topic $i ${'detail ' * 40}',
              updatedAt: now.subtract(Duration(hours: i * 4)),
            ),
          makeNote(
            'd5',
            content: 'dentist next week',
            dueAt: now.add(const Duration(days: 5)),
          ),
          makeNote(
            'd10',
            content: 'passport check',
            dueAt: now.add(const Duration(days: 10)),
          ),
        ];
        final shortReq = nexRecapRequest(
          notes,
          now: now,
          depth: NexRecapDepth.short,
        );
        final stdReq = nexRecapRequest(
          notes,
          now: now,
          depth: NexRecapDepth.standard,
        );
        final longReq = nexRecapRequest(
          notes,
          now: now,
          depth: NexRecapDepth.long,
        );

        expect(shortReq.text.length, lessThan(stdReq.text.length));
        expect(stdReq.text.length, lessThan(longReq.text.length));
        expect(shortReq.text, isNot(contains('DUE')));
        expect(stdReq.text, contains('dentist next week'));
        expect(stdReq.text, contains('DUE Sunday 10:00, in 5 days'));
        expect(longReq.text, contains('passport check'));
        expect(longReq.text, contains('DUE next Friday 10:00, in 10 days'));
      },
    );

    test('fingerprint changes when reminder is answered or repeat changes', () {
      final base = makeNote(
        'r1',
        content: 'medicine',
        dueAt: now.add(const Duration(hours: 2)),
      );
      final fpBase = nexRecapSource([base], now: now, forFingerprint: true);
      final fpAcked = nexRecapSource(
        [base.copyWith(reminderAckedAt: now)],
        now: now,
        forFingerprint: true,
      );
      final fpRepeat = nexRecapSource(
        [base.copyWith(dueRepeat: NoteRepeat.daily)],
        now: now,
        forFingerprint: true,
      );
      expect(fpAcked, isNot(fpBase));
      expect(fpRepeat, isNot(fpBase));
    });

    test('nexAttentionLedger includes topic clusters when requested', () {
      final notes = [
        makeNote(
          'a',
          content: 'trip hotel booking',
          tags: [Tag(id: 't', name: 'trip', createdAt: now)],
        ),
        makeNote(
          'b',
          content: 'trip flight tickets',
          tags: [Tag(id: 't', name: 'trip', createdAt: now)],
        ),
      ];
      final attention = nexAttention(notes, now: now);
      expect(
        nexAttentionLedger(attention, includeSubjects: true),
        contains('Topic clusters:\n- trip (2 items)'),
      );
      expect(
        nexAttentionLedger(attention, includeSubjects: false),
        isNot(contains('Topic clusters:')),
      );
    });
  });

  group('silence and join helpers', () {
    test(
      'nexBriefSaysNothing matches EN/FA refusals and rejects real lines',
      () {
        expect(nexBriefSaysNothing('Nothing to add.'), isTrue);
        expect(nexBriefSaysNothing('✨ You’re all caught up!'), isTrue);
        expect(nexBriefSaysNothing('☀️ چیز قابل‌توجهی نیست.'), isTrue);
        expect(nexBriefSaysNothing('امروز کاری نداری'), isTrue);
        expect(
          nexBriefSaysNothing('Nothing about the rent has been paid yet.'),
          isFalse,
        );
        expect(
          nexBriefSaysNothing('Nothing to add.\nCall the dentist.'),
          isFalse,
        );
      },
    );

    test(
      'nexJoinBrief filters exact and near-duplicate lines and caps maxLines',
      () {
        const written =
            '⏰ Renew the passport — overdue by 2 days\n'
            '📅 Call the dentist — tomorrow at 09:00';
        const answer =
            '💡 Renew the passport overdue by 2 days\n'
            '💡 Tomorrow dentist call at 09:00\n'
            '📝 Bring your signed forms to the dentist.';
        expect(
          nexJoinBrief(written, answer),
          '$written\n📝 Bring your signed forms to the dentist.',
        );
        expect(nexJoinBrief(written, answer, maxLines: 2), written);
      },
    );
  });
}
