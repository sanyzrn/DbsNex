import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nex_client/l10n/app_localizations.dart';
import 'package:nex_client/platform/nex_services.dart';
import 'package:nex_client/screens/note_detail_sheet.dart';
import 'package:nex_client/modules/medicine/medicine_models.dart';
import 'package:nex_client/widgets/plan_calendar_model.dart';
import 'package:nex_client/widgets/planner/plan_hub.dart';
import 'package:nex_client/widgets/planner/planner_month_sheet.dart';
import 'package:nex_client/modules/nex_module_store.dart';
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

  for (final midnight in [false, true]) {
    testWidgets(
      midnight
          ? 'midnight dose is timed, expiry is all-day'
          : 'all 62 timed doses through 23:59 on the last day',
      (t) async {
        final h = await NexTestHarness.create();
        addTearDown(h.dispose);
        await h.preferences.setModuleOn('medicine', true);
        final pharmacy = NexModuleStore(h.services, 'medicine');
        final year = DateTime.now().year + 1;
        final first = DateTime(year);
        final end = DateTime(year, 1, 31);
        await pharmacy.put('medicine', 'm1', {
          'v': 3,
          'name': 'Private prescription',
          'times': [midnight ? '00:00' : '08:00', '23:59'],
        });
        await pharmacy.put(
          'box',
          'b1',
          MedicineModels.boxBody(
            medicineId: 'm1',
            expiresAt: first,
            addedAt: first,
          ),
        );
        final l = await AppLocalizations.delegate.load(const Locale('en'));
        final days = await loadPlannerMonth(
          h.services,
          l,
          from: first,
          to: end,
          now: first,
        );
        final all = days.values
            .expand((e) => e)
            .where((e) => e.moduleDue?.moduleId == 'medicine');
        final doses = all.where((e) => e.moduleDue!.kind == 'dose');
        if (midnight) {
          expect(doses.firstWhere((e) => e.at == first).isDateOnly, isFalse);
        }
        expect(
          all.singleWhere((e) => e.moduleDue!.kind == 'expiry').isDateOnly,
          isTrue,
        );
        expect(doses, hasLength(62));
        expect(doses.map((e) => e.at).toSet(), hasLength(62));
        expect(doses.any((e) => e.at == DateTime(year, 1, 31, 23, 59)), isTrue);
        expect(
          all.every((e) => e.title.isEmpty && e.moduleDue!.title.isEmpty),
          isTrue,
        );
        expect(days.containsKey(DateTime(year, 2)), isFalse);
      },
    );
  }
}
