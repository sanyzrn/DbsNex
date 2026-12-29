import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nex_client/l10n/app_localizations.dart';
import 'package:nex_client/platform/nex_services.dart';
import 'package:nex_client/screens/note_detail_sheet.dart';
import 'package:nex_client/widgets/commitments_sheet.dart';
import 'package:nex_client/widgets/plan_calendar_model.dart';
import 'package:nex_client/widgets/planner/plan_hub.dart';
import 'package:nex_client/widgets/planner/planner_month_sheet.dart';
import 'package:nex_client/modules/nex_module_store.dart';
import 'package:nex_client/widgets/recurring_calendar.dart';
import 'package:nex_core/nex_core.dart';

import 'support/nex_harness.dart';

void main() {
  testWidgets(
    'month reads SQLite without delivering notes or running recurring actions',
    (t) async {
      final h = await NexTestHarness.create();
      addTearDown(h.dispose);
      final s = h.services;
      final year = DateTime.now().year + 1;
      final first = DateTime(year, 1);
      final end = DateTime(year, 1, 31);
      final now = DateTime(year, 1, 3);
      final reminder = (await s.captureText('Daily alarm'))!;
      await s.setDueAt(
        reminder.id,
        DateTime(year - 1, 12, 30, 8).toUtc(),
        repeat: NoteRepeat.daily,
      );
      final waiting = (await s.captureText('Wait for delivery'))!;
      await s.worker.scheduleNote(waiting.id, DateTime(year, 1, 2, 11).toUtc());
      final archived = (await s.captureText('Return to Home'))!;
      await s.setAside(
        archived.id,
        until: DateTime(year, 1, 31, 23, 59).toUtc(),
      );
      final next = (await s.captureText('February'))!;
      await s.setDueAt(next.id, DateTime(year, 2).toUtc());
      await h.preferences.setDailyNudge(true);
      await s.worker.saveCommitment(
        NexCommitment(
          id: 'work',
          title: 'Hourly',
          cadence: NexCadence.hours,
          every: 1,
          dueAt: first,
          lead: Duration.zero,
          createdAt: first,
          updatedAt: first,
        ),
      );
      final l = await AppLocalizations.delegate.load(const Locale('en'));
      final days = await loadPlannerMonth(s, l, from: first, to: end, now: now);
      final all = days.values.expand((list) => list).toList();
      expect(days, hasLength(31));
      expect(
        all.where((e) => e.kind == PlanEntryKind.recurring),
        hasLength(31 * 24),
      );
      expect(
        all.where((e) => e.kind == PlanEntryKind.noteReminder),
        hasLength(31),
      );
      expect(all.where((e) => e.kind == PlanEntryKind.dailyNudge), isEmpty);
      expect(all.where((e) => e.title == 'February'), isEmpty);
      expect(
        days[end]!.where((e) => e.kind == PlanEntryKind.archiveReturn),
        hasLength(1),
      );
      expect(
        all.singleWhere((e) => e.kind == PlanEntryKind.scheduledNote).isOverdue,
        isTrue,
      );
      expect((await s.scheduledNotes()).single.id, waiting.id);
      expect((await s.commitments()).single.dueAt, first);
      expect((await s.listSetAside()).single.id, archived.id);
    },
  );

  testWidgets(
    'open month refreshes for note changes, undo, enabled modules and resume',
    (t) async {
      final h = await NexTestHarness.create(
        preferences: {'appearance.solar_calendar': false},
      );
      addTearDown(h.dispose);
      final s = h.services;
      final start = DateTime(DateTime.now().year + 1, 1, 1, 8);
      final n = (await s.captureText('January meeting'))!;
      await s.setDueAt(n.id, start.toUtc());
      await NexModuleStore(s, 'habits').put('habit', 'walk', {
        'name': 'Daily walk',
        'schedule': 'daily',
        'createdAt': DateUtils.dateOnly(start).toIso8601String(),
      });
      t.view.physicalSize = const Size(410, 920);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.reset);
      await t.pumpWidget(
        MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: PlanHub(services: s, clock: () => start),
        ),
      );
      await t.pumpAndSettle();
      await t.tap(find.byKey(const ValueKey('plan-month-button')));
      await t.pumpAndSettle();
      await t.drag(
        find.byKey(const ValueKey('plan-month-viewport')),
        const Offset(0, -170),
      );
      await t.pumpAndSettle();
      final list = find.byKey(const ValueKey('plan-month-scroll'));
      Finder inMonth(String title) =>
          find.descendant(of: list, matching: find.textContaining(title));
      Future<void> refresh() async {
        await t.pump();
        await t.pump(const Duration(milliseconds: 400));
        await t.pumpAndSettle();
      }

      expect(inMonth('January meeting'), findsOneWidget);
      await s.deleteNote(n.id);
      await refresh();
      expect(inMonth('No events this month'), findsOneWidget);
      await s.undeleteNotes([n.id]);
      await refresh();
      expect(inMonth('January meeting'), findsOneWidget);
      await h.preferences.setModuleOn('habits', true);
      await refresh();
      expect(inMonth('Daily walk'), findsWidgets);
      await h.preferences.setModuleOn('habits', false);
      await refresh();
      expect(inMonth('Daily walk'), findsNothing);
      await s.worker.setDueAt(n.id, DateTime(start.year, 2).toUtc());
      t.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
      t.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await refresh();
      expect(inMonth('No events this month'), findsOneWidget);
      await t.tap(find.byTooltip('Next'));
      await t.pumpAndSettle();
      expect(inMonth('January meeting'), findsOneWidget);
      await t.tap(inMonth('January meeting'));
      await t.pumpAndSettle();
      expect(find.byType(NoteDetailSheet), findsOneWidget);
      await t.binding.handlePopRoute();
      await t.pumpAndSettle();
      expect(inMonth('January meeting'), findsOneWidget);
      expect(find.text('February ${start.year}'), findsOneWidget);
      await t.pumpWidget(const SizedBox.shrink());
    },
  );

  Note makeNote({
    required String id,
    required String content,
    DateTime? dueAt,
    NoteRepeat dueRepeat = NoteRepeat.once,
    bool dueClears = false,
    DateTime? reminderAckedAt,
    DateTime? setAsideAt,
    DateTime? setAsideUntil,
    DateTime? deletedAt,
  }) => Note(
    id: id,
    type: NoteType.text,
    content: content,
    createdAt: DateTime.utc(2026, 3, 1),
    updatedAt: DateTime.utc(2026, 3, 1),
    deletedAt: deletedAt,
    deviceId: 'test',
    rev: 1,
    syncState: SyncState.pending,
    dueAt: dueAt,
    dueRepeat: dueRepeat,
    dueClears: dueClears,
    reminderAckedAt: reminderAckedAt,
    setAsideAt: setAsideAt,
    setAsideUntil: setAsideUntil,
  );

  group('buildPlanCalendarEntries', () {
    test('combines all five core Nex types in chronological order without duplicates', () {
      final now = DateTime(2026, 3, 10, 7, 30);
      final commitment = NexCommitment(
        id: 'c-rent',
        title: 'Pay rent',
        cadence: NexCadence.months,
        every: 1,
        dueAt: DateTime(2026, 3, 10, 14, 0),
        lead: Duration.zero,
        createdAt: DateTime.utc(2026, 1, 1),
        updatedAt: DateTime.utc(2026, 3, 1),
      );
      final scheduled = ScheduledNote(
        id: 's-1',
        content: 'Send quarterly report',
        releaseAt: DateTime(2026, 3, 10, 10, 0).toUtc(),
        writtenAt: DateTime(2026, 3, 8, 9, 0).toUtc(),
      );
      final oneTimeReminder = makeNote(
        id: 'r-once',
        content: 'Call dentist',
        dueAt: DateTime(2026, 3, 10, 11, 30).toUtc(),
      );
      final dailyReminder = makeNote(
        id: 'r-daily',
        content: 'Take vitamins',
        dueAt: DateTime(2026, 3, 8, 8, 0).toUtc(),
        dueRepeat: NoteRepeat.daily,
      );
      final weeklyReminder = makeNote(
        id: 'r-weekly',
        content: 'Backup photos',
        // Tuesday March 3 -> repeats on Tuesday March 10, 17, 24, 31.
        dueAt: DateTime(2026, 3, 3, 16, 0).toUtc(),
        dueRepeat: NoteRepeat.weekly,
      );
      final archiveReturn = makeNote(
        id: 'a-1',
        content: 'Tax documents',
        setAsideAt: DateTime.utc(2026, 3, 1),
        setAsideUntil: DateTime(2026, 3, 10, 12, 0).toUtc(),
      );
      final archiveIndefinite = makeNote(
        id: 'a-indef',
        content: 'Someday idea',
        setAsideAt: DateTime.utc(2026, 3, 1),
      );

      final byDay = buildPlanCalendarEntries(
        PlanCalendarData(
          commitments: [commitment, commitment],
          scheduledNotes: [scheduled, scheduled],
          reminderNotes: [
            oneTimeReminder,
            dailyReminder,
            weeklyReminder,
            // A duplicate id matching a scheduled note must never double up.
            makeNote(
              id: 's-1',
              content: 'Send quarterly report',
              dueAt: DateTime(2026, 3, 10, 10, 0).toUtc(),
            ),
          ],
          archiveReturns: [archiveReturn, archiveIndefinite],
          dailyNudgeEnabled: true,
          dailyNudgeMinutes: 9 * 60,
        ),
        from: DateTime(2026, 3, 1),
        to: DateTime(2026, 3, 31),
        now: now,
      );

      final march10 = byDay[DateTime(2026, 3, 10)]!;
      expect(march10.map((e) => e.kind).toList(), [
        PlanEntryKind.noteReminder, // 08:00 Take vitamins (daily)
        PlanEntryKind.dailyNudge, // 09:00 Daily nudge (optional)
        PlanEntryKind.scheduledNote, // 10:00 Send quarterly report
        PlanEntryKind.noteReminder, // 11:30 Call dentist (once)
        PlanEntryKind.archiveReturn, // 12:00 Tax documents
        PlanEntryKind.recurring, // 14:00 Pay rent
        PlanEntryKind.noteReminder, // 16:00 Backup photos (weekly)
      ]);
      // Daily reminder must not appear before its start date (March 8).
      expect(
        byDay[DateTime(2026, 3, 7)]?.where((e) => e.note?.id == 'r-daily'),
        isNull,
      );
      // Weekly reminder repeats on Tuesdays March 3, 10, 17, 24, 31.
      for (final day in [3, 10, 17, 24, 31]) {
        expect(
          byDay[DateTime(2026, 3, day)]!.any((e) => e.note?.id == 'r-weekly'),
          isTrue,
          reason: 'weekly reminder on March $day',
        );
      }
      // Daily nudge is optional and never appears on past days (before March 10).
      expect(
        byDay[DateTime(2026, 3, 9)]?.any(
          (e) => e.kind == PlanEntryKind.dailyNudge,
        ),
        isNot(isTrue),
      );
      expect(
        byDay[DateTime(2026, 3, 11)]!.any(
          (e) => e.kind == PlanEntryKind.dailyNudge && e.isOptional,
        ),
        isTrue,
      );
      // Marker count ignores Daily Nudge in All view, counts it when filtered.
      final march12 = byDay[DateTime(2026, 3, 12)]!; // daily reminder + nudge
      expect(planDayMarkerCount(march12), 1);
      expect(
        planDayMarkerCount(
          march12.where((e) => e.kind == PlanEntryKind.dailyNudge).toList(),
          filter: PlanEntryKind.dailyNudge,
        ),
        1,
      );
    });

    test('distinguishes advance alerts from actual due times without duplicating same-day items', () {
      final now = DateTime(2026, 3, 10, 8, 0);
      // Earlier-day lead: due March 20 at 09:00 with 7-day lead -> heads-up on March 13.
      final insurance = NexCommitment(
        id: 'c-ins',
        title: 'Car insurance',
        cadence: NexCadence.years,
        every: 1,
        dueAt: DateTime(2026, 3, 20, 9, 0),
        lead: const Duration(days: 7),
        createdAt: DateTime.utc(2026, 1, 1),
        updatedAt: DateTime.utc(2026, 3, 1),
      );
      // Same-day lead: due March 15 at 18:00 with 6-hour lead -> stays single entry.
      final pills = NexCommitment(
        id: 'c-pills',
        title: 'Evening dose',
        cadence: NexCadence.days,
        every: 1,
        dueAt: DateTime(2026, 3, 15, 18, 0),
        lead: const Duration(hours: 6),
        createdAt: DateTime.utc(2026, 1, 1),
        updatedAt: DateTime.utc(2026, 3, 1),
      );

      final byDay = buildPlanCalendarEntries(
        PlanCalendarData(commitments: [insurance, pills]),
        from: DateTime(2026, 3, 1),
        to: DateTime(2026, 3, 31),
        now: now,
      );

      final march13 = byDay[DateTime(2026, 3, 13)]!;
      expect(march13, hasLength(1));
      expect(march13.single.isAdvanceAlert, isTrue);
      expect(march13.single.actualDueAt, DateTime(2026, 3, 20, 9, 0));

      final march20Ins = byDay[DateTime(2026, 3, 20)]!
          .where((e) => e.commitment?.id == 'c-ins')
          .toList();
      expect(march20Ins, hasLength(1));
      expect(march20Ins.single.isAdvanceAlert, isFalse);
      expect(march20Ins.single.isNextOccurrence, isTrue);

      final march15Pills = byDay[DateTime(2026, 3, 15)]!
          .where((e) => e.commitment?.id == 'c-pills')
          .toList();
      expect(march15Pills, hasLength(1));
      expect(march15Pills.single.isAdvanceAlert, isFalse);
      expect(
        march15Pills.single.sameDayAdvanceAt,
        DateTime(2026, 3, 15, 12, 0),
      );
    });

    test('hourly occurrences continue through the end of the month', () {
      final from = DateTime(2026, 6);
      final lastDay = DateTime(2026, 6, 30);
      final byDay = buildPlanCalendarEntries(
        PlanCalendarData(
          commitments: [
            NexCommitment(
              id: 'hourly',
              title: 'Hourly check',
              cadence: NexCadence.hours,
              every: 1,
              dueAt: from,
              createdAt: from,
              updatedAt: from,
            ),
          ],
        ),
        from: from,
        to: lastDay,
        now: from,
      );
      expect(byDay.keys, hasLength(30));
      expect(byDay[lastDay], hasLength(24));
    });

    test('reflects recurring skips, snoozes, and paused state accurately', () {
      final now = DateTime(2026, 3, 2, 7, 0);
      final base = NexCommitment(
        id: 'c-gym',
        title: 'Gym',
        cadence: NexCadence.weeks,
        every: 1,
        dueAt: DateTime(2026, 3, 2, 8, 0),
        lead: Duration.zero,
        createdAt: DateTime.utc(2026, 1, 1),
        updatedAt: DateTime.utc(2026, 3, 1),
      );

      // Skipped March 2 -> moves to March 9, nothing on March 2.
      final skipped = base.skipped(now);
      final afterSkip = buildPlanCalendarEntries(
        PlanCalendarData(commitments: [skipped]),
        from: DateTime(2026, 3, 1),
        to: DateTime(2026, 3, 31),
        now: now,
      );
      expect(afterSkip[DateTime(2026, 3, 2)], isNull);
      expect(afterSkip[DateTime(2026, 3, 9)], hasLength(1));

      // Snoozed March 2 -> March 4; March 9 stays on schedule.
      final snoozed = base.copyWith(
        dueAt: DateTime(2026, 3, 4, 18, 0),
        details: {'scheduledDue': DateTime(2026, 3, 2, 8, 0).toIso8601String()},
      );
      final afterSnooze = buildPlanCalendarEntries(
        PlanCalendarData(commitments: [snoozed]),
        from: DateTime(2026, 3, 1),
        to: DateTime(2026, 3, 31),
        now: now,
      );
      expect(afterSnooze[DateTime(2026, 3, 2)], isNull);
      expect(afterSnooze[DateTime(2026, 3, 4)]!.single.isSnoozed, isTrue);
      expect(
        afterSnooze[DateTime(2026, 3, 4)]!.single.originalDueAt,
        DateTime(2026, 3, 2, 8, 0),
      );
      expect(afterSnooze[DateTime(2026, 3, 9)], hasLength(1));

      // Paused -> no occurrences.
      final paused = buildPlanCalendarEntries(
        PlanCalendarData(commitments: [base.copyWith(paused: true)]),
        from: DateTime(2026, 3, 1),
        to: DateTime(2026, 3, 31),
        now: now,
      );
      expect(paused, isEmpty);
    });
  });

  // Select a future fixture day via the expandable month calendar sheet.
  Future<void> selectPlanDay(
    WidgetTester tester,
    DateTime day,
    int markerCount,
  ) async {
    await tester.tap(find.byKey(const ValueKey('plan-month-button')));
    await tester.pumpAndSettle();
    if (day.month != DateTime.now().month) {
      await tester.tap(find.byTooltip('Next'));
      await tester.pumpAndSettle();
    }
    final cell = find.byKey(
      ValueKey('plan-month-day-${DateUtils.dateOnly(day).toIso8601String()}'),
    );
    final label = tester.widget<Semantics>(cell).properties.label!;
    expect(label, contains(nexDisplayDate(day)));
    expect(label, endsWith(', $markerCount'));
    await tester.tap(cell);
    await tester.pumpAndSettle();
  }

  group('Plan screen widget & live data changes', () {
    testWidgets('Plan from the dock shows reminders beyond the old cap', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(400, 1200);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final harness = await NexTestHarness.create(
        preferences: {'appearance.solar_calendar': false},
      );
      addTearDown(harness.dispose);

      final now = DateTime.now();
      final today = DateUtils.dateOnly(now);
      final old = DateTime(today.year, today.month - 3, 1);
      for (var i = 0; i < 501; i++) {
        final note = (await harness.db.captureText('Old reminder $i'))!;
        await harness.db.setDueAt(note.id, old);
      }
      final recent = (await harness.db.captureText('Recent reminder'))!;
      await harness.db.setDueAt(
        recent.id,
        today.add(const Duration(hours: 1)),
        clears: true,
      );
      final repeating = (await harness.db.captureText('Older daily reminder'))!;
      await harness.db.setDueAt(
        repeating.id,
        old.add(const Duration(days: 1)),
        repeat: NoteRepeat.daily,
      );
      final nextMonth = DateTime(today.year, today.month + 1);
      final future = (await harness.db.captureText('Next month reminder'))!;
      await harness.db.setDueAt(future.id, nextMonth);

      await tester.pumpWidget(harness.app());
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Plan'));
      await tester.pumpAndSettle();
      expect(find.byType(PlanHub), findsOneWidget);
      final notes = await harness.services.planNotes(
        DateTime(today.year, today.month),
        nextMonth,
      );
      expect(
        notes.map((note) => note.id),
        containsAll([recent.id, repeating.id]),
      );
      await tester.pumpAndSettle();
      expect(find.text('Recent reminder'), findsWidgets);
      expect(find.text('Older daily reminder'), findsWidgets);
      expect(find.text('Next month reminder'), findsNothing);

      await selectPlanDay(tester, nextMonth, 2);
      expect(find.text('Next month reminder'), findsWidgets);
      expect(find.text('Older daily reminder'), findsWidgets);
      expect(find.text('Recent reminder'), findsNothing);
    });

    testWidgets(
      'shows mixed agenda, filters by type, and opens items without executing actions',
      (tester) async {
        tester.view.physicalSize = const Size(400, 1200);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);

        final harness = await NexTestHarness.create(
          name: 'nex_plan_cal_',
          onboarded: true,
        );
        try {
          final now = DateTime.now();
          final today = DateUtils.dateOnly(now);
          // A same-day deadline can already be past when CI runs at night.
          final agendaTime = DateTime(
            today.year,
            today.month,
            today.day + 1,
            14,
          );

          // 1. Recurring item due on the selected day.
          await harness.services.worker.saveCommitment(
            NexCommitment(
              id: 'plan-rec',
              title: 'Evening stretch',
              cadence: NexCadence.days,
              every: 1,
              dueAt: agendaTime,
              lead: Duration.zero,
              createdAt: now,
              updatedAt: now,
            ),
          );
          // 2. Scheduled note arriving on the selected day.
          final schedSource = await harness.services.captureText(
            'Publish release notes',
          );
          expect(
            await harness.services.scheduleNote(
              schedSource!.id,
              agendaTime.subtract(const Duration(minutes: 20)).toUtc(),
            ),
            isNotNull,
          );
          // 3. Note reminder on the selected day.
          final reminderNote = await harness.services.captureText('Call Sam');
          await harness.services.setDueAt(
            reminderNote!.id,
            agendaTime.subtract(const Duration(minutes: 10)).toUtc(),
          );
          // 4. Archived note returning on the selected day.
          final archivedNote = await harness.services.captureText(
            'Draft invoice',
          );
          await harness.services.setAside(
            archivedNote!.id,
            until: agendaTime.subtract(const Duration(minutes: 5)).toUtc(),
          );
          // 5. Daily nudge enabled.
          await harness.preferences.setDailyNudge(true);
          await harness.preferences.setDailyNudgeMinutes(8 * 60);

          await tester.pumpWidget(harness.app());
          await tester.pumpAndSettle();
          await tester.tap(find.byTooltip('Plan'));
          await tester.pumpAndSettle();

          await selectPlanDay(tester, agendaTime, 4);

          // Concrete items appear together on the selected day's agenda (Daily Nudge is optional in menu).
          expect(find.text('Evening stretch'), findsWidgets);
          expect(find.text('Publish release notes'), findsWidgets);
          expect(find.text('Call Sam'), findsWidgets);
          expect(find.text('Draft invoice'), findsWidgets);

          Future<void> tapVisible(Finder finder) async {
            final target = finder.last;
            await tester.ensureVisible(target);
            await tester.pumpAndSettle();
            await tester.tap(target);
            await tester.pumpAndSettle();
          }

          // Tapping a recurring item opens the editor WITHOUT marking it done.
          await tapVisible(find.text('Evening stretch'));
          expect(find.byType(CommitmentEditor), findsOneWidget);
          expect(
            (await harness.services.commitments()).single.dueAt,
            agendaTime,
          );
          await tester.binding.handlePopRoute();
          await tester.pumpAndSettle();

          // Filter by Scheduled notes: only scheduled note remains.
          await tapVisible(
            find.byKey(const ValueKey('plan-filter-kind:scheduledNote')),
          );
          expect(find.text('Publish release notes'), findsWidgets);
          expect(find.text('Call Sam'), findsNothing);
          expect(find.text('Draft invoice'), findsNothing);

          // Tapping the scheduled note opens controls WITHOUT sending it now.
          await tapVisible(find.text('Publish release notes'));
          expect(find.text('Change time'), findsOneWidget);
          expect(find.text('Deliver now'), findsOneWidget);
          expect((await harness.services.scheduledNotes()).length, 1);
          await tester.binding.handlePopRoute();
          await tester.pumpAndSettle();

          // Filter by Archive: tapping archived note opens details WITHOUT bringing it back.
          await tapVisible(
            find.byKey(const ValueKey('plan-filter-kind:archiveReturn')),
          );
          expect(find.text('Draft invoice'), findsWidgets);
          await tapVisible(find.text('Draft invoice'));
          expect(find.byType(NoteDetailSheet), findsOneWidget);
          final calendarDepth = find.ancestor(
            of: find.byType(PlanHub),
            matching: find.byKey(const ValueKey('note-depth-source')),
          );
          expect(
            tester.widget<Transform>(calendarDepth).transform.entry(0, 0),
            closeTo(.965, .0001),
          );
          expect((await harness.services.listSetAside()).length, 1);
          await tester.binding.handlePopRoute();
          await tester.pumpAndSettle();

          // Filter by Reminders: tapping reminder opens note details WITHOUT clearing it.
          await tapVisible(
            find.byKey(const ValueKey('plan-filter-kind:noteReminder')),
          );
          expect(find.text('Call Sam'), findsWidgets);
          await tapVisible(find.text('Call Sam'));
          expect(find.byType(NoteDetailSheet), findsOneWidget);
          expect((await harness.db.getById(reminderNote.id))!.dueAt, isNotNull);
          await tester.binding.handlePopRoute();
          await tester.pumpAndSettle();

          // Daily nudge controls remain reachable from the Plan overflow menu.
          await tester.tap(find.byTooltip('More actions'));
          await tester.pumpAndSettle();
          await tester.tap(find.text('Daily nudge'));
          await tester.pumpAndSettle();
          expect(find.byType(SwitchListTile), findsWidgets);

          // Turning Daily nudge off updates preference cleanly.
          await tester.tap(find.byType(SwitchListTile).first);
          await tester.pumpAndSettle();
          await tester.binding.handlePopRoute();
          await tester.pumpAndSettle();
          expect(harness.preferences.dailyNudge, isFalse);
          await tapVisible(find.byKey(const ValueKey('plan-filter-all')));
          expect(find.text('Evening stretch'), findsWidgets);
        } finally {
          await harness.dispose();
        }
      },
    );

    testWidgets('reflects date changes and cancellations when records update', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(400, 1200);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);

      final harness = await NexTestHarness.create(
        name: 'nex_plan_changes_',
        onboarded: true,
      );
      try {
        final now = DateTime.now();
        final today = DateUtils.dateOnly(now);
        final dayA = DateTime(today.year, today.month, today.day + 1, 14);
        final dayB = DateTime(today.year, today.month, today.day + 2, 14);

        final schedNote = await harness.services.captureText('Moveable note');
        expect(
          await harness.services.scheduleNote(schedNote!.id, dayA.toUtc()),
          isNotNull,
        );
        final remNote = await harness.services.captureText(
          'Cancellable reminder',
        );
        await harness.services.setDueAt(remNote!.id, dayA.toUtc());
        final archNote = await harness.services.captureText(
          'Archive return note',
        );
        await harness.services.setAside(archNote!.id, until: dayA.toUtc());

        await tester.pumpWidget(
          MaterialApp(
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: RecurringScreen(services: harness.services, asPlan: true),
          ),
        );
        await tester.pumpAndSettle();

        await selectPlanDay(tester, dayA, 3);
        expect(find.text('Moveable note'), findsWidgets);
        expect(find.text('Cancellable reminder'), findsWidgets);
        expect(find.text('Archive return note'), findsWidgets);

        // Reschedule scheduled note to the following day, clear reminder, bring back archive.
        await harness.services.rescheduleNote(schedNote.id, dayB.toUtc());
        await harness.services.setDueAt(remNote.id, null);
        await harness.services.bringBack(archNote.id);

        // Simulate returning to the app to trigger live reload.
        tester.binding.handleAppLifecycleStateChanged(
          AppLifecycleState.resumed,
        );
        await tester.pumpAndSettle();

        expect(find.text('Moveable note'), findsNothing);
        expect(find.text('Cancellable reminder'), findsNothing);
        expect(find.text('Archive return note'), findsNothing);

        // Selecting the following day shows the moved note.
        await selectPlanDay(tester, dayB, 1);
        expect(find.text('Moveable note'), findsWidgets);
      } finally {
        await harness.dispose();
      }
    });

    testWidgets(
      'renders cleanly on narrow 320px phone in Persian RTL Jalali with busy day',
      (tester) async {
        tester.view.physicalSize = const Size(320, 640);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);

        final today = DateTime(2026, 3, 15, 8, 0); // 24 Esfand 1404
        final commitments = [
          NexCommitment(
            id: 'c-1',
            title: 'پرداخت اجارهٔ ماهانهٔ آپارتمان',
            cadence: NexCadence.months,
            every: 1,
            dueAt: DateTime(2026, 3, 15, 10, 0),
            lead: const Duration(hours: 2),
            createdAt: DateTime.utc(2026, 1, 1),
            updatedAt: DateTime.utc(2026, 3, 1),
          ),
          NexCommitment(
            id: 'c-2',
            title: 'تمدید بیمهٔ خودرو',
            cadence: NexCadence.years,
            every: 1,
            dueAt: DateTime(2026, 3, 18, 9, 0),
            lead: const Duration(days: 3), // advance alert on March 15
            createdAt: DateTime.utc(2026, 1, 1),
            updatedAt: DateTime.utc(2026, 3, 1),
          ),
        ];
        final scheduled = [
          ScheduledNote(
            id: 's-1',
            content: 'ارسال گزارش هفتگی به تیم فنی',
            releaseAt: DateTime(2026, 3, 15, 11, 30).toUtc(),
            writtenAt: DateTime(2026, 3, 10, 9, 0).toUtc(),
          ),
        ];
        final reminders = [
          makeNote(
            id: 'r-1',
            content: 'تماس با پزشک برای جواب آزمایش',
            dueAt: DateTime(2026, 3, 15, 13, 0).toUtc(),
          ),
          makeNote(
            id: 'r-2',
            content: 'مطالعهٔ روزانه',
            dueAt: DateTime(2026, 3, 1, 20, 0).toUtc(),
            dueRepeat: NoteRepeat.daily,
          ),
        ];
        final archives = [
          makeNote(
            id: 'a-1',
            content: 'فهرست خرید سفر نوروزی',
            setAsideAt: DateTime.utc(2026, 3, 1),
            setAsideUntil: DateTime(2026, 3, 15, 16, 0).toUtc(),
          ),
        ];

        await tester.pumpWidget(
          MaterialApp(
            locale: const Locale('fa'),
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: Scaffold(
              body: SingleChildScrollView(
                padding: const EdgeInsets.all(16),
                child: RecurringCalendar(
                  commitments: commitments,
                  scheduledNotes: scheduled,
                  reminderNotes: reminders,
                  archiveReturns: archives,
                  dailyNudgeEnabled: true,
                  dailyNudgeMinutes: 9 * 60,
                  solar: true,
                  today: DateTime(2026, 3, 15),
                  now: today,
                  onActions: (_) {},
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        // Persian Jalali month heading and all busy-day items render cleanly.
        expect(find.text('اسفند ۱۴۰۴'), findsOneWidget);
        expect(find.text('پرداخت اجارهٔ ماهانهٔ آپارتمان'), findsOneWidget);
        expect(find.text('تمدید بیمهٔ خودرو'), findsOneWidget);
        expect(find.text('پیش‌آگاهی'), findsOneWidget);
        expect(find.text('ارسال گزارش هفتگی به تیم فنی'), findsOneWidget);
        expect(find.text('تماس با پزشک برای جواب آزمایش'), findsOneWidget);
        expect(find.text('فهرست خرید سفر نوروزی'), findsOneWidget);
        expect(find.text('اختیاری'), findsOneWidget);

        // Step to next Jalali month (Farvardin 1405) and jump back to Today.
        await tester.tap(find.byTooltip('بعدی'));
        await tester.pumpAndSettle();
        expect(find.text('فروردین ۱۴۰۵'), findsOneWidget);
        await tester.tap(find.byKey(const ValueKey('plan-jump-today')));
        await tester.pumpAndSettle();
        expect(find.text('اسفند ۱۴۰۴'), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );
  });
}
