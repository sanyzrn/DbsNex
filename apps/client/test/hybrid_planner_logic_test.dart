import 'package:flutter_test/flutter_test.dart';
import 'package:nex_client/widgets/plan_calendar_model.dart';
import 'package:nex_client/widgets/planner/planner_logic.dart';
import 'package:nex_core/nex_core.dart';

void main() {
  Note makeNote({
    required String id,
    required String content,
    DateTime? dueAt,
    NoteRepeat dueRepeat = NoteRepeat.once,
  }) => Note(
    id: id,
    type: NoteType.text,
    content: content,
    createdAt: DateTime.utc(2026, 3, 1),
    updatedAt: DateTime.utc(2026, 3, 1),
    deviceId: 'test',
    rev: 1,
    syncState: SyncState.pending,
    dueAt: dueAt,
    dueRepeat: dueRepeat,
  );

  group('planner_logic unit rules', () {
    test(
      'sensitive module set covers finance and health including instalments',
      () {
        expect(
          nexSensitivePlanModuleIds,
          containsAll([
            'assets',
            'cheques',
            'expenses',
            'family_fund',
            'gold',
            'installments',
            'lent_borrowed',
            'medicine',
            'smoke_free',
          ]),
        );
      },
    );

    test('sensitive, payment-bearing, and module entries are excluded from bulk moves', () {
      final now = DateTime(2026, 12, 24, 10);
      final normalRecurring = PlanAgendaEntry(
        id: 'r1',
        kind: PlanEntryKind.recurring,
        at: now,
        title: 'Water plants',
        isNextOccurrence: true,
        commitment: NexCommitment(
          id: 'c1',
          title: 'Water plants',
          cadence: NexCadence.days,
          every: 2,
          dueAt: now,
          createdAt: now,
          updatedAt: now,
        ),
      );
      final paidRecurring = PlanAgendaEntry(
        id: 'r2',
        kind: PlanEntryKind.recurring,
        at: now,
        title: 'Rent',
        isNextOccurrence: true,
        commitment: NexCommitment(
          id: 'c2',
          title: 'Rent',
          cadence: NexCadence.months,
          every: 1,
          dueAt: now,
          createdAt: now,
          updatedAt: now,
          details: const {'amountMinor': 15000000},
        ),
      );
      final chequeDue = PlanAgendaEntry(
        id: 'm1',
        kind: PlanEntryKind.moduleDue,
        at: now,
        title: '',
        moduleDue: PlanModuleDue(
          id: 'ch1',
          moduleId: 'cheques',
          moduleTitle: 'Cheques',
          recordKind: 'cheque',
          recordId: 'ch1',
          at: now,
          kind: 'cheque-out',
          title: 'Secret cheque',
          isSensitive: true,
        ),
      );
      final medicineDue = PlanAgendaEntry(
        id: 'm2',
        kind: PlanEntryKind.moduleDue,
        at: now,
        title: '',
        moduleDue: PlanModuleDue(
          id: 'med1',
          moduleId: 'medicine',
          moduleTitle: 'Medicine',
          recordKind: 'dose',
          recordId: 'med1',
          at: now,
          kind: 'dose',
          title: 'Prescription',
          isSensitive: true,
        ),
      );
      final installmentDue = PlanAgendaEntry(
        id: 'm3',
        kind: PlanEntryKind.moduleDue,
        at: now,
        title: '',
        moduleDue: PlanModuleDue(
          id: 'inst1',
          moduleId: 'installments',
          moduleTitle: 'Installments',
          recordKind: 'statement',
          recordId: 'inst1',
          at: now,
          kind: 'instalment',
          title: 'SnappPay',
          isSensitive: true,
        ),
      );
      final oneTimeNote = PlanAgendaEntry(
        id: 'n1',
        kind: PlanEntryKind.noteReminder,
        at: now,
        title: 'Call Sam',
        note: makeNote(id: 'n1', content: 'Call Sam', dueAt: now.toUtc()),
      );
      final dailyNote = PlanAgendaEntry(
        id: 'n2',
        kind: PlanEntryKind.noteReminder,
        at: now,
        title: 'Read',
        repeat: NoteRepeat.daily,
        note: makeNote(
          id: 'n2',
          content: 'Read',
          dueAt: now.toUtc(),
          dueRepeat: NoteRepeat.daily,
        ),
      );

      expect(canRescheduleInBulk(normalRecurring), isTrue);
      expect(canRescheduleInBulk(oneTimeNote), isTrue);
      expect(canRescheduleInBulk(paidRecurring), isFalse);
      expect(canRescheduleInBulk(chequeDue), isFalse);
      expect(canRescheduleInBulk(medicineDue), isFalse);
      expect(canRescheduleInBulk(installmentDue), isFalse);
      expect(canRescheduleInBulk(dailyNote), isFalse);
    });

    test('module dues strip sensitive titles and skip passed day markers', () {
      final today = DateTime(2026, 12, 24);
      final byDay = buildPlanCalendarEntries(
        PlanCalendarData(
          moduleDues: [
            PlanModuleDue(
              id: 'c1',
              moduleId: 'cheques',
              moduleTitle: 'Cheques',
              recordKind: 'cheque',
              recordId: 'r1',
              at: DateTime(2026, 12, 24, 10),
              kind: 'cheque-out',
              title: 'Rent to Mr. Karimi 18,500,000',
              isSensitive: true,
              isDateOnly: false,
            ),
            PlanModuleDue(
              id: 'o1',
              moduleId: 'occasions',
              moduleTitle: 'Occasions',
              recordKind: 'occasion',
              recordId: 'r2',
              at: DateTime(2026, 12, 20),
              kind: 'birthday',
              title: 'Past birthday',
              passes: true,
            ),
          ],
        ),
        from: DateTime(2026, 12, 1),
        to: DateTime(2026, 12, 31),
        now: today,
      );
      final dec24 = byDay[DateTime(2026, 12, 24)]!;
      expect(dec24, hasLength(1));
      expect(dec24.single.title, isEmpty);
      expect(dec24.single.isPrivateModuleItem, isTrue);
      expect(byDay[DateTime(2026, 12, 20)], isNull);
    });

    test('free slots round up fractional starts and busy ends', () {
      final ten = DateTime(2026, 12, 24, 10);
      expect(planFindFirstFreeSlot([], day: ten, after: ten), ten);
      for (final offset in const [
        Duration(seconds: 1),
        Duration(milliseconds: 1),
        Duration(microseconds: 1),
      ]) {
        final start = ten.add(offset);
        expect(
          planFindFirstFreeSlot([], day: ten, after: start),
          DateTime(2026, 12, 24, 10, 15),
        );
        final busy = PlanAgendaEntry(
          id: 'busy',
          kind: PlanEntryKind.noteReminder,
          at: start,
          title: 'Meeting',
          note: makeNote(id: 'busy', content: 'Meeting'),
        );
        expect(
          planFindFirstFreeSlot([busy], day: ten, after: ten),
          DateTime(2026, 12, 24, 10, 45),
        );
      }
    });

    test('detects genuine overlaps without false back-to-back flags', () {
      final day = DateTime(2026, 12, 24);
      final a = PlanAgendaEntry(
        id: 'a',
        kind: PlanEntryKind.noteReminder,
        at: DateTime(2026, 12, 24, 10, 0),
        title: 'Design sync',
        note: makeNote(id: 'a', content: 'Design sync'),
      );
      final b = PlanAgendaEntry(
        id: 'b',
        kind: PlanEntryKind.noteReminder,
        at: DateTime(2026, 12, 24, 10, 15),
        title: 'Call bank',
        note: makeNote(id: 'b', content: 'Call bank'),
      );
      final c = PlanAgendaEntry(
        id: 'c',
        kind: PlanEntryKind.noteReminder,
        at: DateTime(2026, 12, 24, 10, 45),
        title: 'Back to back',
        note: makeNote(id: 'c', content: 'Back to back'),
      );

      final conflicts = planDetectConflicts([a, b, c], day: day);
      expect(conflicts.pairs, hasLength(1));
      expect(conflicts.pairs.single.movable?.id, 'b');
      expect(
        conflicts.pairs.single.suggestedAt,
        DateTime(2026, 12, 24, 11, 15),
      );
      expect(conflicts.entryIds, containsAll(['a', 'b']));
      expect(conflicts.entryIds, isNot(contains('c')));
    });

    test('parses Persian and English quick-add phrases cleanly', () {
      final now = DateTime(2026, 12, 24, 9, 0);
      final fa = planParseQuickEntry(
        'فردا ساعت ۱۷:۳۰ تماس با علی',
        anchorDay: now,
        now: now,
      );
      expect(fa.day, DateTime(2026, 12, 25));
      expect(fa.hour, 17);
      expect(fa.minute, 30);

      final en = planParseQuickEntry(
        'Tomorrow 5pm call Sam weekly',
        anchorDay: now,
        now: now,
      );
      expect(en.day, DateTime(2026, 12, 25));
      expect(en.hour, 17);
      expect(en.minute, 0);
      expect(en.suggestRecurring, isTrue);
      expect(en.repeat, NoteRepeat.weekly);
    });

    test('parses compound Persian weekdays before plain Saturday', () {
      // Thursday 2026-12-24
      final now = DateTime(2026, 12, 24, 9, 0);
      final cases = <(String, DateTime)>[
        ('جمعه ساعت ۱۰', DateTime(2026, 12, 25)),
        ('شنبه ساعت ۱۰', DateTime(2026, 12, 26)),
        ('یکشنبه ساعت ۱۰', DateTime(2026, 12, 27)),
        ('یک‌شنبه ساعت ۱۰', DateTime(2026, 12, 27)),
        ('دوشنبه ساعت ۱۰', DateTime(2026, 12, 28)),
        ('سه‌شنبه ساعت ۱۰', DateTime(2026, 12, 29)),
        ('سه شنبه ساعت ۱۰', DateTime(2026, 12, 29)),
        ('چهارشنبه ساعت ۱۰', DateTime(2026, 12, 30)),
        ('پنجشنبه ساعت ۱۰', DateTime(2026, 12, 31)),
        ('پنج‌شنبه ساعت ۱۰', DateTime(2026, 12, 31)),
      ];
      for (final (phrase, expectedDay) in cases) {
        final parsed = planParseQuickEntry(phrase, anchorDay: now, now: now);
        expect(parsed.day, expectedDay, reason: 'phrase: $phrase');
        expect(parsed.hour, 10, reason: 'hour for: $phrase');
      }
      final monthlyFa = planParseQuickEntry(
        'هر ماه پرداخت شارژ',
        anchorDay: now,
        now: now,
      );
      expect(monthlyFa.recurrence, PlannerRecurrence.monthly);
      expect(monthlyFa.suggestRecurring, isTrue);

      final monthlyEn = planParseQuickEntry(
        'monthly rent check',
        anchorDay: now,
        now: now,
      );
      expect(monthlyEn.recurrence, PlannerRecurrence.monthly);
      expect(monthlyEn.suggestRecurring, isTrue);

      expect(
        planParseQuickEntry('12am alarm', anchorDay: now, now: now).hour,
        0,
      );
      expect(
        planParseQuickEntry('12pm lunch', anchorDay: now, now: now).hour,
        12,
      );
    });

    test('conflict suggestion respects notBefore and protected first item', () {
      final day = DateTime(2026, 12, 24);
      final a = PlanAgendaEntry(
        id: 'a',
        kind: PlanEntryKind.noteReminder,
        at: DateTime(2026, 12, 24, 9, 0),
        title: 'Flexible call',
        note: makeNote(id: 'a', content: 'Flexible call'),
      );
      final b = PlanAgendaEntry(
        id: 'b',
        kind: PlanEntryKind.moduleDue,
        at: DateTime(2026, 12, 24, 9, 15),
        title: '',
        moduleDue: PlanModuleDue(
          id: 'ch1',
          moduleId: 'cheques',
          moduleTitle: 'Cheques',
          recordKind: 'cheque',
          recordId: 'ch1',
          at: DateTime(2026, 12, 24, 9, 15),
          kind: 'cheque-out',
          isSensitive: true,
          isDateOnly: false,
        ),
      );

      final conflicts = planDetectConflicts(
        [a, b],
        day: day,
        notBefore: DateTime(2026, 12, 24, 15, 0),
      );
      expect(conflicts.pairs, hasLength(1));
      expect(conflicts.pairs.single.movable?.id, 'a');
      expect(conflicts.pairs.single.suggestedAt, DateTime(2026, 12, 24, 15, 0));
    });

    test('formats secondary dates accurately between Jalali and Gregorian', () {
      final dec24 = DateTime(2026, 12, 24);
      expect(
        planSecondaryDateLabel(dec24, primarySolar: true, persian: true),
        '۲۴ دسامبر',
      );
      expect(
        planSecondaryDateLabel(dec24, primarySolar: false, persian: false),
        '3 Dey',
      );
    });
  });
}
