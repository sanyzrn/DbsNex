import 'dart:async';

import 'package:shared_preferences/shared_preferences.dart';
import 'package:nex_client/platform/backup_policy.dart';

import 'support/in_process_db.dart';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nex_client/l10n/app_localizations.dart';
import 'package:nex_client/platform/nex_services.dart';
import 'package:nex_client/screens/note_detail_sheet.dart';
import 'package:nex_client/modules/medicine/medicine_models.dart';
import 'package:nex_client/widgets/planner/planner_module_loader.dart';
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
      await t.fling(
        find.byKey(const ValueKey('plan-month-viewport')),
        const Offset(-230, 0),
        1100,
      );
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
  testWidgets(
    'monthly habit history uses real check-ins, respects rests and weekly goals, and keeps Home unchanged',
    (t) async {
      final h = await NexTestHarness.create();
      addTearDown(h.dispose);
      final s = h.services;
      await h.preferences.setModuleOn('habits', true);
      final store = NexModuleStore(s, 'habits');
      final from = DateTime(2026, 1),
          to = DateTime(2026, 1, 31),
          now = DateTime(2026, 1, 12, 10);
      final l = await AppLocalizations.delegate.load(const Locale('en'));
      await store.put('habit', 'walk', {
        'name': 'Walk',
        'schedule': 'daily',
        'createdAt': '2026-01-03',
        'goal': 3,
        'pauses': [
          {'from': '2026-01-13', 'to': '2026-01-14'},
        ],
      });
      await store.put('habit', 'week', {
        'name': 'Practice',
        'schedule': 'weekly',
        'target': 1,
        'createdAt': '2026-01-05',
      });
      await store.put('habit', 'archived', {
        'name': 'Old',
        'archived': true,
        'createdAt': '2026-01-01',
      });
      Future<void> check(String id, int day, int amount) async {
        final key = '2026-01-${day.toString().padLeft(2, '0')}';
        await store.put('check', '$id:$key', {
          'habit': id,
          'date': key,
          'at': '${key}T08:30:00',
          'amount': amount,
        });
      }

      await check('walk', 7, 3);
      await check('walk', 9, 1);
      await check('week', 11, 1);
      await check('archived', 6, 1);
      final days = await loadPlannerMonth(s, l, from: from, to: to, now: now);
      List<PlanAgendaEntry> items(String id) => days.values
          .expand((e) => e)
          .where((e) => e.moduleDue?.recordId == id)
          .toList();
      expect(
        items('walk').map((e) => e.at.day),
        unorderedEquals([7, 9, 12, for (var i = 15; i <= 31; i++) i]),
      );
      expect(items('walk').singleWhere((e) => e.isDone).at.day, 7);
      expect(items('walk').any((e) => e.isOverdue), isFalse);
      expect(items('week').single.at.day, 11);
      expect(items('archived').single.at.day, 6);
      final regular = await nexLoadPlanModuleDues(
        s,
        l,
        from: from,
        to: to,
        now: now,
      );
      expect(regular.single.recordId, 'walk');
      expect(regular.single.at, DateTime(2026, 1, 12));
      await h.preferences.setModuleOn('habits', false);
      expect(
        await loadPlannerMonth(s, l, from: from, to: to, now: now),
        isEmpty,
      );
    },
  );

  testWidgets(
    'past medicine uses logged slots, never an edited schedule or a private title',
    (t) async {
      final h = await NexTestHarness.create();
      addTearDown(h.dispose);
      await h.preferences.setModuleOn('medicine', true);
      final store = NexModuleStore(h.services, 'medicine');
      await store.put('medicine', 'm', {
        'v': 3,
        'name': 'Sensitive name',
        'times': ['10:00', '19:00'],
      });
      for (final id in ['a', 'b']) {
        await store.put(
          'dose',
          id,
          MedicineModels.doseBody(
            medicineId: 'm',
            action: MedicineModels.taken,
            at: DateTime(2026, 1, 4, 0, 10),
            slot: '00:00',
          ),
        );
      }
      final l = await AppLocalizations.delegate.load(const Locale('en'));
      final days = await loadPlannerMonth(
        h.services,
        l,
        from: DateTime(2026),
        to: DateTime(2026, 1, 31),
        now: DateTime(2026, 2, 1),
      );
      final dose = days.values.single.single;
      expect(dose.at, DateTime(2026, 1, 4));
      expect(dose.isDone, isTrue);
      expect(dose.isDateOnly, isFalse);
      expect(dose.isPrivateModuleItem, isTrue);
      expect(dose.title, isEmpty);
      expect(dose.moduleDue!.title, isEmpty);
    },
  );

  testWidgets(
    'word reviews keep the actual due day and deduplicate existing log entries',
    (t) async {
      final h = await NexTestHarness.create();
      addTearDown(h.dispose);
      await h.preferences.setModuleOn('words', true);
      final store = NexModuleStore(h.services, 'words');
      await store.put('card', 'w', {
        'headword': 'Test word',
        'due': '2026-01-31',
        'reps': 2,
        'lastReview': '2026-01-05T13:00:00',
        'log': [
          for (final hour in [12, 13])
            {'at': '2026-01-05T$hour:00:00', 'g': 'good'},
        ],
      });
      final l = await AppLocalizations.delegate.load(const Locale('en'));
      final days = await loadPlannerMonth(
        h.services,
        l,
        from: DateTime(2026),
        to: DateTime(2026, 1, 31),
        now: DateTime(2026, 1, 25),
      );
      expect(
        days.keys,
        unorderedEquals([DateTime(2026, 1, 5), DateTime(2026, 1, 31)]),
      );
      expect(days[DateTime(2026, 1, 5)]!.single.isDone, isTrue);
      expect(days[DateTime(2026, 1, 31)]!.single.isDone, isFalse);
    },
  );
  testWidgets(
    'opening during a stalled refresh never seeds stale commitments',
    (t) async {
      final h = await NexTestHarness.create(
        preferences: {'appearance.solar_calendar': false},
      );
      addTearDown(h.dispose);
      final db = _SlowRefreshDb('${h.root.path}/slow.sqlite');
      final services = NexServices.forTest(
        worker: db,
        deviceId: 'test',
        preferences: h.preferences,
        backupPolicy: BackupPolicy(await SharedPreferences.getInstance()),
        dbPath: db.dbPath,
        mediaDir: h.mediaDir,
        backupDir: h.backupDir,
      );
      addTearDown(services.dispose);
      final now = DateTime(2028, 1, 1, 8);
      final item = NexCommitment(
        id: 'changed',
        title: 'Original name',
        cadence: NexCadence.months,
        every: 1,
        dueAt: DateTime(2028, 1, 2, 9),
        lead: Duration.zero,
        createdAt: now,
        updatedAt: now,
      );
      await db.saveCommitment(item);
      await t.pumpWidget(
        MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: PlanHub(services: services, clock: () => now),
        ),
      );
      await t.pumpAndSettle();
      await db.saveCommitment(item.copyWith(title: 'Changed name'));
      db.holdNext = true;
      t.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
      t.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await t.pump();
      expect(db.holdNext, isFalse);
      await t.tap(find.byKey(const ValueKey('plan-month-button')));
      await t.pumpAndSettle();
      await t.drag(
        find.byKey(const ValueKey('plan-month-heading')),
        const Offset(0, -150),
      );
      await t.pumpAndSettle();
      final list = find.byKey(const ValueKey('plan-month-scroll'));
      expect(
        find.descendant(of: list, matching: find.text('Changed name')),
        findsOneWidget,
      );
      expect(
        find.descendant(of: list, matching: find.text('Original name')),
        findsNothing,
      );
      db.finish.complete();
      await t.pumpAndSettle();
      await t.pumpWidget(const SizedBox.shrink());
    },
  );
}

class _SlowRefreshDb extends InProcessDb {
  _SlowRefreshDb(String path) : super(dbPath: path, deviceId: 'test');
  bool holdNext = false;
  final finish = Completer<void>();
  @override
  Future<List<NexCommitment>> listCommitments() async {
    if (holdNext) {
      holdNext = false;
      await finish.future;
    }
    return super.listCommitments();
  }
}
