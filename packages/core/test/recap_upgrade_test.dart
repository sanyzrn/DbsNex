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

    test('nexBriefSaysNothing rejects actionable lines opening with all-clear phrases', () {
      expect(nexBriefSaysNothing('All clear today!'), isTrue);
      expect(nexBriefSaysNothing('Nothing to add for now.'), isTrue);
      expect(
        nexBriefSaysNothing('All clear today — call the dentist at 3.'),
        isFalse,
      );
      expect(nexBriefSaysNothing('Nothing urgent today, buy milk.'), isFalse);
      expect(nexBriefSaysNothing('Everything is done, pay rent.'), isFalse);
      expect(
        nexBriefSaysNothing('امروز کاری نداری اما قبض برق را چک کن'),
        isFalse,
      );
      expect(
        nexBriefSaysNothing('همه چیز آرام است، فقط تماس بانک را فراموش نکن'),
        isFalse,
      );
    });
  });

  group('balanced coverage, disclosure ledger, and DST recurrence', () {
    final now = DateTime(2026, 11, 3, 9);

    test('many pinned notes and stale overdue items never starve today or diverse recent notes', () {
      final pinned = [
        for (var i = 0; i < 15; i++)
          makeNote(
            'pin$i',
            content: 'old pinned strategy $i',
            pinnedAt: now.subtract(Duration(days: 5 + i)),
            updatedAt: now.subtract(Duration(days: 5 + i)),
          ),
      ];
      final stale = [
        for (var i = 0; i < 15; i++)
          makeNote(
            'stale$i',
            content: 'stale bill $i ${'x' * 180}',
            dueAt: now.subtract(Duration(days: 12 + i)),
            updatedAt: now.subtract(Duration(days: 12 + i)),
          ),
      ];
      final todayCommit = NexCommitment(
        id: 'today-commit',
        title: 'Evening pharmacy pickup',
        cadence: NexCadence.days,
        every: 1,
        dueAt: DateTime(2026, 11, 3, 14),
        createdAt: now.subtract(const Duration(days: 5)),
        updatedAt: now.subtract(const Duration(days: 1)),
      );
      final todayNote = makeNote(
        'today-note',
        content: 'Dentist appointment at 15:00',
        dueAt: DateTime(2026, 11, 3, 15),
      );
      final recent = [
        makeNote(
          'r-health',
          content: 'blood lab summary ready',
          tags: [Tag(id: 'th', name: 'health', createdAt: now)],
          updatedAt: now.subtract(const Duration(minutes: 20)),
        ),
        makeNote(
          'r-work',
          content: 'quarterly release checklist review',
          tags: [Tag(id: 'tw', name: 'work', createdAt: now)],
          updatedAt: now.subtract(const Duration(minutes: 30)),
        ),
        makeNote(
          'r-home',
          content: 'call plumber for kitchen sink',
          tags: [Tag(id: 'thm', name: 'home', createdAt: now)],
          updatedAt: now.subtract(const Duration(minutes: 40)),
        ),
      ];

      final allNotes = [...pinned, ...stale, todayNote, ...recent];
      final req = nexRecapRequest(
        allNotes,
        commitments: [todayCommit],
        now: now,
        depth: NexRecapDepth.short,
      );
      expect(req.text, contains('Dentist appointment at 15:00'));
      expect(req.text, contains('Evening pharmacy pickup'));
      expect(req.text, contains('blood lab summary ready'));
      expect(req.text, contains('quarterly release checklist review'));
      expect(req.text, contains('call plumber for kitchen sink'));
      expect(
        req.text.indexOf('Dentist appointment at 15:00'),
        lessThan(req.text.indexOf('stale bill')),
      );
    });

    test('saturated short char budget reserves space for today and matches fingerprint selection', () {
      final recentOverdue = [
        for (var i = 0; i < 15; i++)
          makeNote(
            'ov$i',
            content: 'recent overdue task $i ${'longdetail ' * 20}',
            dueAt: now.subtract(Duration(hours: 6 + i * 4)),
          ),
      ];
      final todayCommit = NexCommitment(
        id: 'c-today',
        title: 'Submit payroll today',
        cadence: NexCadence.months,
        every: 1,
        dueAt: DateTime(2026, 11, 3, 17),
        createdAt: now.subtract(const Duration(days: 30)),
        updatedAt: now.subtract(const Duration(days: 1)),
      );
      final recent = [
        makeNote(
          'rec1',
          content: 'fresh travel itinerary note',
          tags: [Tag(id: 't1', name: 'travel', createdAt: now)],
          updatedAt: now.subtract(const Duration(minutes: 15)),
        ),
        makeNote(
          'rec2',
          content: 'new recipe ideas for dinner',
          tags: [Tag(id: 't2', name: 'food', createdAt: now)],
          updatedAt: now.subtract(const Duration(minutes: 25)),
        ),
      ];
      final notes = [...recentOverdue, ...recent];
      final req = nexRecapRequest(
        notes,
        commitments: [todayCommit],
        now: now,
        depth: NexRecapDepth.short,
      );
      expect(req.text.length, lessThanOrEqualTo(NexRecapDepth.short.maxChars));
      expect(req.text, contains('Submit payroll today'));
      expect(req.text, contains('fresh travel itinerary note'));
      expect(req.text, contains('new recipe ideas for dinner'));

      final fp = nexRecapSource(
        notes,
        commitments: [todayCommit],
        now: now,
        forFingerprint: true,
        depth: NexRecapDepth.short,
      );
      final fpLines = fp.split('\n').where((l) => l.isNotEmpty).toList();
      expect(fpLines, hasLength(req.text.split('\n').length));
      for (final id in req.noteIds) {
        expect(fpLines.any((l) => l.startsWith('$id|')), isTrue);
      }
      expect(fpLines.any((l) => l.startsWith('c-today|')), isTrue);
    });

    test('large library with 2500 discarded candidates completes quickly and stays bounded', () {
      final notes = [
        for (var i = 0; i < 20; i++)
          makeNote(
            'wait$i',
            content: 'waiting reminder $i ${'w' * 80}',
            dueAt: now.add(Duration(hours: i + 1)),
          ),
        for (var i = 0; i < 2500; i++)
          makeNote(
            'bulk$i',
            content: 'ordinary note $i ${'z' * 400}',
            updatedAt: now.subtract(Duration(hours: i + 2)),
          ),
      ];
      final sw = Stopwatch()..start();
      final req = nexRecapRequest(notes, now: now, depth: NexRecapDepth.short);
      sw.stop();
      expect(
        req.noteIds.length,
        lessThanOrEqualTo(NexRecapDepth.short.maxLines),
      );
      expect(req.text.length, lessThanOrEqualTo(NexRecapDepth.short.maxChars));
      expect(sw.elapsedMilliseconds, lessThan(2000));
    });

    test('nexAttentionLedgerWithNotes captures waiting and cluster IDs and excludes omitted ones', () {
      final notes = [
        makeNote(
          'n1',
          title: 'Tax invoice alpha',
          dueAt: now.add(const Duration(hours: 2)),
          tags: [Tag(id: 'tf', name: 'finance', createdAt: now)],
        ),
        makeNote(
          'n2',
          title: 'Tax invoice beta',
          dueAt: now.add(const Duration(hours: 4)),
          tags: [Tag(id: 'tf', name: 'finance', createdAt: now)],
        ),
        makeNote(
          'n3',
          title: 'Very long omitted checklist ${'a' * 200}',
          dueAt: now.add(const Duration(hours: 8)),
        ),
      ];
      final attention = nexAttention(notes, now: now);
      final full = nexAttentionLedgerWithNotes(
        attention,
        budget: 4000,
        includeSubjects: true,
      );
      expect(full.noteIds, containsAll(['n1', 'n2', 'n3']));

      final tight = nexAttentionLedgerWithNotes(
        attention,
        budget: 210,
        includeSubjects: false,
      );
      expect(tight.noteIds, contains('n1'));
      expect(tight.noteIds, isNot(contains('n3')));
      expect(tight.text, contains('more waiting and not listed here'));
    });

    test('calendar-date DST recurrence never skips a day or week across fall-back or spring-forward', () {
      // Simulate America/New_York: EDT (UTC-4) before 2026-11-01 06:00Z,
      // EST (UTC-5) from 2026-11-01 06:00Z onward.
      final fallBackUtc = DateTime.utc(2026, 11, 1, 6);
      DateTime toNyWall(DateTime utc) {
        final u = utc.toUtc();
        final offset = u.isBefore(fallBackUtc) ? -4 : -5;
        final shifted = u.add(Duration(hours: offset));
        return DateTime.utc(
          shifted.year,
          shifted.month,
          shifted.day,
          shifted.hour,
          shifted.minute,
          shifted.second,
        );
      }

      DateTime nyWallToUtc(int y, int m, int d, int h, int min) {
        final asEst = DateTime.utc(y, m, d, h + 5, min);
        final asEdt = DateTime.utc(y, m, d, h + 4, min);
        return asEdt.isBefore(fallBackUtc) ? asEdt : asEst;
      }

      // 25-hour fall-back day: Nov 1 00:30 EDT -> Nov 1 23:45 EST (24h15m elapsed).
      final dailyStart = DateTime.utc(2026, 11, 1, 4, 30);
      final dailyNow = DateTime.utc(2026, 11, 2, 4, 45);
      final nextDaily = nexNextOccurrenceInZone(
        dailyStart,
        NoteRepeat.daily,
        dailyNow,
        toWallClock: toNyWall,
        wallToUtc: nyWallToUtc,
      );
      expect(toNyWall(nextDaily), DateTime.utc(2026, 11, 2, 0, 30));

      // Weekly across fall-back: Oct 25 23:50 EDT -> Nov 1 23:10 EST (7d0h20m elapsed).
      final weeklyStart = DateTime.utc(2026, 10, 26, 3, 50);
      final weeklyNow = DateTime.utc(2026, 11, 2, 4, 10);
      final nextWeekly = nexNextOccurrenceInZone(
        weeklyStart,
        NoteRepeat.weekly,
        weeklyNow,
        toWallClock: toNyWall,
        wallToUtc: nyWallToUtc,
      );
      expect(toNyWall(nextWeekly), DateTime.utc(2026, 11, 1, 23, 50));

      // Simulate spring-forward: EST (UTC-5) before 2026-03-08 07:00Z, EDT (UTC-4) after.
      final springUtc = DateTime.utc(2026, 3, 8, 7);
      DateTime toSpringWall(DateTime utc) {
        final u = utc.toUtc();
        final offset = u.isBefore(springUtc) ? -5 : -4;
        final shifted = u.add(Duration(hours: offset));
        return DateTime.utc(
          shifted.year,
          shifted.month,
          shifted.day,
          shifted.hour,
          shifted.minute,
          shifted.second,
        );
      }

      DateTime springWallToUtc(int y, int m, int d, int h, int min) {
        final asEdt = DateTime.utc(y, m, d, h + 4, min);
        final asEst = DateTime.utc(y, m, d, h + 5, min);
        return asEst.isBefore(springUtc) ? asEst : asEdt;
      }

      final springStart = DateTime.utc(2026, 3, 8, 5, 30); // Mar 8 00:30 EST
      final springNow = DateTime.utc(
        2026,
        3,
        9,
        4,
        15,
      ); // Mar 9 00:15 EDT (22h45m elapsed)
      final nextSpring = nexNextOccurrenceInZone(
        springStart,
        NoteRepeat.daily,
        springNow,
        toWallClock: toSpringWall,
        wallToUtc: springWallToUtc,
      );
      expect(toSpringWall(nextSpring), DateTime.utc(2026, 3, 9, 0, 30));
    });

    test('reminderDueAt respects missedBefore cutoff without predicting future misses', () {
      final earlyPill = makeNote(
        'early',
        content: 'morning pill',
        dueAt: DateTime(2026, 10, 20, 7),
        repeat: NoteRepeat.daily,
      );
      final laterPill = makeNote(
        'later',
        content: '830 pill',
        dueAt: DateTime(2026, 10, 20, 8, 30),
        repeat: NoteRepeat.daily,
      );
      final answeredPill = makeNote(
        'done',
        content: 'answered pill',
        dueAt: DateTime(2026, 10, 20, 7),
        repeat: NoteRepeat.daily,
        ackedAt: DateTime(2026, 11, 3, 7, 10),
      );
      final planningNow = DateTime(2026, 11, 3, 8);
      final deliveryAt = DateTime(2026, 11, 3, 9);

      expect(
        earlyPill
            .reminderDueAt(
              deliveryAt,
              includeMissedToday: true,
              missedBefore: planningNow,
            )
            ?.toLocal(),
        DateTime(2026, 11, 3, 7),
      );
      expect(
        laterPill
            .reminderDueAt(
              deliveryAt,
              includeMissedToday: true,
              missedBefore: planningNow,
            )
            ?.toLocal(),
        DateTime(2026, 11, 4, 8, 30),
      );
      expect(
        answeredPill
            .reminderDueAt(
              deliveryAt,
              includeMissedToday: true,
              missedBefore: planningNow,
            )
            ?.toLocal(),
        DateTime(2026, 11, 4, 7),
      );
    });
  });
}
