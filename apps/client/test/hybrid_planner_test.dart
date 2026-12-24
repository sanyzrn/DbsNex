import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nex_client/l10n/app_localizations.dart';
import 'package:nex_client/modules/cheques/module.dart';
import 'package:nex_client/modules/habits/module.dart';
import 'package:nex_client/modules/nex_module_store.dart';
import 'package:nex_client/platform/nex_services.dart';
import 'package:nex_client/widgets/commitments_sheet.dart';
import 'package:nex_client/widgets/plan_calendar_model.dart';
import 'package:nex_client/widgets/planner/plan_hub.dart';
import 'package:nex_client/widgets/planner/planner_logic.dart';
import 'package:nex_client/widgets/planner/planner_module_loader.dart';
import 'package:nex_core/nex_core.dart';
import 'package:nex_ui/nex_ui.dart';

import 'support/nex_harness.dart';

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

  group('PlanHub widget behavior', () {
    testWidgets(
      'shows secondary date by default and respects Settings toggle',
      (tester) async {
        final harness = await NexTestHarness.create(
          preferences: {'appearance.solar_calendar': true},
        );
        addTearDown(harness.dispose);
        final fixed = DateTime(2026, 12, 24, 11, 0); // 3 Dey 1405

        await tester.pumpWidget(
          MaterialApp(
            locale: const Locale('fa'),
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: PlanHub(services: harness.services, clock: () => fixed),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('۲۴ دسامبر'), findsOneWidget);
        expect(harness.preferences.showSecondaryCalendar, isTrue);

        await harness.preferences.setSecondaryCalendar(false);
        await tester.pumpAndSettle();
        expect(find.text('۲۴ دسامبر'), findsNothing);
      },
    );

    testWidgets('Flow is default and switches to Timeline in one tap', (
      tester,
    ) async {
      final harness = await NexTestHarness.create(
        preferences: {'appearance.solar_calendar': false},
      );
      addTearDown(harness.dispose);
      final fixed = DateTime(2026, 12, 24, 11, 0);
      final note = (await harness.services.captureText('Design review'))!;
      await harness.services.setDueAt(
        note.id,
        DateTime(2026, 12, 24, 14, 0).toUtc(),
      );

      await tester.pumpWidget(
        MaterialApp(
          locale: const Locale('en'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: PlanHub(services: harness.services, clock: () => fixed),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Design review'), findsWidgets);
      expect(find.textContaining('Now · 11:00'), findsNothing);

      await tester.tap(find.text('Timeline'));
      await tester.pumpAndSettle();
      expect(find.textContaining('Now · 11:00'), findsOneWidget);
      expect(find.text('Design review'), findsWidgets);
    });

    testWidgets('Quick Add creates a real reminder and updates the day', (
      tester,
    ) async {
      final harness = await NexTestHarness.create(
        preferences: {'appearance.solar_calendar': false},
      );
      addTearDown(harness.dispose);
      final fixed = DateTime(2026, 12, 24, 10, 0);

      await tester.pumpWidget(
        MaterialApp(
          locale: const Locale('en'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: PlanHub(services: harness.services, clock: () => fixed),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const ValueKey('plan-quick-add-fab')));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const ValueKey('planner-quick-add-input')),
        'Buy coffee beans',
      );
      await tester.tap(find.byKey(const ValueKey('planner-quick-add-submit')));
      await tester.pumpAndSettle();

      expect(find.text('Buy coffee beans'), findsWidgets);
      final stored = await harness.services.planNotes(
        DateTime(2026, 12, 24),
        DateTime(2026, 12, 25),
      );
      expect(stored.map((n) => n.content), contains('Buy coffee beans'));
    });

    testWidgets('masks sensitive module dues and connects active modules', (
      tester,
    ) async {
      final harness = await NexTestHarness.create(
        preferences: {'appearance.solar_calendar': false},
      );
      addTearDown(harness.dispose);
      await harness.preferences.setModuleOn(
        const ChequeManagerModule().id,
        true,
      );
      await harness.preferences.setModuleOn(const HabitsModule().id, true);
      final fixed = DateTime(2026, 12, 24, 10, 0);

      final chequeStore = NexModuleStore(
        harness.services,
        const ChequeManagerModule().id,
      );
      await chequeStore.put('cheque', 'ch-secret', {
        'v': 1,
        'bank': 'Mellat',
        'account': '',
        'number': '100200',
        'sayad': '',
        'note': '',
        'direction': 'outgoing',
        'purpose': 'payment',
        'unit': 'toman',
        'status': 'active',
        'sayadState': 'unknown',
        'due': '2026-12-24',
        'followUp': '',
        'amountRial': 98000000,
        'person': {'name': 'Mr. Hidden'},
        'events': <Object?>[],
        'remind': false,
        'reminderDays': <int>[],
        'minutes': 540,
      });

      final habitStore = NexModuleStore(
        harness.services,
        const HabitsModule().id,
      );
      await habitStore.put('habit', 'h-walk', {
        'name': 'Morning walk',
        'schedule': 'daily',
        'createdAt': '2026-12-01T00:00:00.000',
      });

      await tester.pumpWidget(
        MaterialApp(
          locale: const Locale('en'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: PlanHub(services: harness.services, clock: () => fixed),
        ),
      );
      await tester.pumpAndSettle();

      // Sensitive cheque title, person name, and amount must NEVER appear.
      expect(find.textContaining('Secret Cheque'), findsNothing);
      expect(find.textContaining('Mr. Hidden'), findsNothing);
      expect(find.textContaining('98,000'), findsNothing);
      expect(find.textContaining('9,800'), findsNothing);
      expect(
        find.byKey(const ValueKey('plan-private-cheques')),
        findsOneWidget,
      );
      // Non-sensitive habits module shows cleanly.
      expect(find.textContaining('Habits'), findsWidgets);
    });

    testWidgets(
      'shows overlap and overdue review pills requiring confirmation',
      (tester) async {
        final harness = await NexTestHarness.create(
          preferences: {'appearance.solar_calendar': false},
        );
        addTearDown(harness.dispose);
        final fixed = DateTime(2026, 12, 24, 9, 0);

        final a = (await harness.services.captureText('Meeting A'))!;
        await harness.services.setDueAt(
          a.id,
          DateTime(2026, 12, 24, 14, 0).toUtc(),
        );
        final b = (await harness.services.captureText('Meeting B'))!;
        await harness.services.setDueAt(
          b.id,
          DateTime(2026, 12, 24, 14, 15).toUtc(),
        );
        final ov = (await harness.services.captureText('Old errand'))!;
        await harness.services.setDueAt(
          ov.id,
          DateTime(2026, 12, 22, 11, 0).toUtc(),
        );

        await tester.pumpWidget(
          MaterialApp(
            locale: const Locale('en'),
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: PlanHub(services: harness.services, clock: () => fixed),
          ),
        );
        await tester.pumpAndSettle();

        expect(
          find.byKey(const ValueKey('plan-conflict-pill')),
          findsOneWidget,
        );
        expect(find.byKey(const ValueKey('plan-overdue-pill')), findsOneWidget);

        await tester.tap(find.byKey(const ValueKey('plan-conflict-pill')));
        await tester.pumpAndSettle();
        expect(find.text('Time overlaps'), findsOneWidget);
        // Nothing moved merely by opening review.
        expect(
          (await harness.db.getById(b.id))!.dueAt!.toLocal(),
          DateTime(2026, 12, 24, 14, 15),
        );
        await tester.binding.handlePopRoute();
        await tester.pumpAndSettle();

        await tester.tap(find.byKey(const ValueKey('plan-overdue-pill')));
        await tester.pumpAndSettle();
        expect(find.text('Overdue review'), findsOneWidget);
        expect(find.text('Old errand'), findsOneWidget);
      },
    );

    testWidgets('renders cleanly on 320px Persian RTL Jalali across themes', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(320, 640);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);

      final harness = await NexTestHarness.create(
        preferences: {'appearance.solar_calendar': true},
      );
      addTearDown(harness.dispose);
      final fixed = DateTime(2026, 12, 24, 11, 0);

      for (final theme in [
        nexSoftLightTheme(fontFamily: nexPersianFont),
        nexSoftDarkTheme(fontFamily: nexPersianFont),
        nexOledNightTheme(fontFamily: nexPersianFont),
      ]) {
        await tester.pumpWidget(
          MaterialApp(
            theme: theme,
            locale: const Locale('fa'),
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: RecurringScreen(services: harness.services, asPlan: true),
          ),
        );
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        expect(
          find.byKey(const ValueKey('plan-quick-add-fab')),
          findsOneWidget,
        );
      }
      expect(fixed.year, 2026);
    });

    testWidgets(
      'Quick Add preserves weekly/monthly cadence and manual repeat override',
      (tester) async {
        final harness = await NexTestHarness.create(
          preferences: {'appearance.solar_calendar': false},
        );
        addTearDown(harness.dispose);
        final fixed = DateTime(2026, 12, 24, 10, 0);

        await tester.pumpWidget(
          MaterialApp(
            locale: const Locale('en'),
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: PlanHub(services: harness.services, clock: () => fixed),
          ),
        );
        await tester.pumpAndSettle();

        // Weekly phrase -> NexCadence.weeks
        await tester.tap(find.byKey(const ValueKey('plan-quick-add-fab')));
        await tester.pumpAndSettle();
        await tester.enterText(
          find.byKey(const ValueKey('planner-quick-add-input')),
          'Team sync weekly',
        );
        await tester.pumpAndSettle();
        await tester.tap(
          find.byKey(const ValueKey('planner-quick-add-submit')),
        );
        await tester.pumpAndSettle();

        // Monthly phrase -> NexCadence.months
        await tester.tap(find.byKey(const ValueKey('plan-quick-add-fab')));
        await tester.pumpAndSettle();
        await tester.enterText(
          find.byKey(const ValueKey('planner-quick-add-input')),
          'Building fee monthly',
        );
        await tester.pumpAndSettle();
        await tester.tap(
          find.byKey(const ValueKey('planner-quick-add-submit')),
        );
        await tester.pumpAndSettle();

        // Daily phrase manually overridden to Monthly -> NexCadence.months
        await tester.tap(find.byKey(const ValueKey('plan-quick-add-fab')));
        await tester.pumpAndSettle();
        await tester.enterText(
          find.byKey(const ValueKey('planner-quick-add-input')),
          'Stretch daily',
        );
        await tester.pumpAndSettle();
        await tester.tap(
          find.byKey(const ValueKey('planner-quick-add-repeat')),
        );
        await tester.pumpAndSettle();
        await tester.tap(
          find.byKey(const ValueKey('planner-quick-add-repeat')),
        );
        await tester.pumpAndSettle();
        await tester.tap(
          find.byKey(const ValueKey('planner-quick-add-submit')),
        );
        await tester.pumpAndSettle();

        final commitments = await harness.services.commitments();
        final byTitle = {for (final c in commitments) c.title: c.cadence};
        expect(byTitle['Team sync weekly'], NexCadence.weeks);
        expect(byTitle['Building fee monthly'], NexCadence.months);
        expect(byTitle['Stretch daily'], NexCadence.months);
      },
    );

    testWidgets(
      'bulk overdue move skips items when target day is full instead of forcing past/conflicting times',
      (tester) async {
        final harness = await NexTestHarness.create(
          preferences: {'appearance.solar_calendar': false},
        );
        addTearDown(harness.dispose);
        // Late evening with only 21:00..22:00 remaining, already blocked.
        final fixed = DateTime(2026, 12, 24, 21, 0);
        final blocker = (await harness.services.captureText('Late block'))!;
        await harness.services.setDueAt(
          blocker.id,
          DateTime(2026, 12, 24, 21, 15).toUtc(),
        );
        final blocker2 = (await harness.services.captureText('Late block 2'))!;
        await harness.services.setDueAt(
          blocker2.id,
          DateTime(2026, 12, 24, 21, 30).toUtc(),
        );
        final overdue = (await harness.services.captureText('Unmoved task'))!;
        final originalAt = DateTime(2026, 12, 22, 10, 0);
        await harness.services.setDueAt(overdue.id, originalAt.toUtc());

        await tester.pumpWidget(
          MaterialApp(
            locale: const Locale('en'),
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: PlanHub(services: harness.services, clock: () => fixed),
          ),
        );
        await tester.pumpAndSettle();

        await tester.tap(find.byKey(const ValueKey('plan-overdue-pill')));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Move selected to today'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Move'));
        await tester.pumpAndSettle();

        // Must stay on its original overdue time (never forced into past/overlap).
        expect(
          (await harness.db.getById(overdue.id))!.dueAt!.toLocal(),
          originalAt,
        );
        expect(find.textContaining('0 moved; 1 stayed'), findsOneWidget);
      },
    );

    testWidgets(
      'PlanModuleDuesLoader clears disabled modules immediately and preserves active ones on partial refresh',
      (tester) async {
        final harness = await NexTestHarness.create(
          preferences: {'appearance.solar_calendar': false},
        );
        addTearDown(harness.dispose);
        await harness.preferences.setModuleOn(
          const ChequeManagerModule().id,
          true,
        );
        await harness.preferences.setModuleOn(const HabitsModule().id, true);

        final chequeStore = NexModuleStore(
          harness.services,
          const ChequeManagerModule().id,
        );
        await chequeStore.put('cheque', 'ch-live', {
          'v': 1,
          'bank': 'Mellat',
          'account': '',
          'number': '100200',
          'sayad': '',
          'note': '',
          'direction': 'outgoing',
          'purpose': 'payment',
          'unit': 'toman',
          'status': 'active',
          'sayadState': 'unknown',
          'due': '2026-12-24',
          'followUp': '',
          'amountRial': 50000000,
          'person': {'name': 'Private Party'},
          'events': <Object?>[],
          'remind': false,
          'reminderDays': <int>[],
          'minutes': 540,
        });

        List<PlanModuleDue> latest = const [];
        await tester.pumpWidget(
          MaterialApp(
            locale: const Locale('en'),
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: PlanModuleDuesLoader(
              services: harness.services,
              from: DateTime(2026, 12, 1),
              to: DateTime(2026, 12, 31),
              builder: (context, dues, hasErrors, retry) {
                latest = dues;
                return const SizedBox.shrink();
              },
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(latest.where((d) => d.moduleId == 'cheques'), hasLength(1));
        expect(latest.single.title, isEmpty);
        expect(latest.single.isSensitive, isTrue);

        // Trigger a write in habits while cheques stays enabled.
        final habitStore = NexModuleStore(
          harness.services,
          const HabitsModule().id,
        );
        await habitStore.put('habit', 'h1', {
          'name': 'Read',
          'schedule': 'daily',
          'createdAt': '2026-12-01T00:00:00.000',
        });
        await tester.pump(const Duration(milliseconds: 350));
        await tester.pumpAndSettle();
        // Cheques must NOT be dropped by a partial habits update.
        expect(latest.where((d) => d.moduleId == 'cheques'), hasLength(1));

        // Disabling cheques clears its entries immediately.
        await harness.preferences.setModuleOn(
          const ChequeManagerModule().id,
          false,
        );
        await tester.pump();
        expect(latest.where((d) => d.moduleId == 'cheques'), isEmpty);
      },
    );
  });
}
