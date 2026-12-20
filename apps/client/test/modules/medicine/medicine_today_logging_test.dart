import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nex_client/modules/medicine/medicine_glance.dart';
import 'package:nex_client/modules/medicine/medicine_models.dart';
import 'package:nex_client/modules/medicine/medicine_repository.dart';
import 'package:nex_client/modules/medicine/medicine_screen.dart';
import 'package:nex_client/modules/medicine/medicine_shared.dart';
import 'package:nex_client/modules/medicine/medicine_today_page.dart';
import 'package:nex_client/modules/module_api.dart';

import 'medicine_upgrade_support.dart';

void main() {
  final today = DateTime(2026, 11, 27);
  final planned = DateTime(2026, 11, 27, 8);
  final nextPlanned = DateTime(2026, 11, 27, 18);
  final recorded = DateTime(2026, 11, 27, 12, 34, 20);
  const routine = {
    'v': 3,
    'name': 'Example medicine',
    'times': ['08:00', '18:00'],
    'quantity': 8,
    'doseUnits': 2,
    'stockEpoch': 'inventory',
  };
  final morningPanel = find.byKey(
    const ValueKey('medicine-today-panel-2026-11-27-m1-08:00'),
  );

  testWidgets(
    'cabinet, glance and Today agree throughout the scheduled minute',
    (tester) async {
      final h = await upgradeHarness();
      final store = NexModuleStore(h.services, 'medicine');
      await store.put('medicine', 'm1', routine);
      for (final (offset, time) in [
        (const Duration(seconds: 30), '08:00'),
        (const Duration(minutes: 1), '18:00'),
      ]) {
        final now = planned.add(offset);
        await pumpMedicine(
          tester,
          MedicineScreen(store: store, clock: () => now),
        );
        expect(find.text('Next at $time'), findsOneWidget);
        final l10n = AppLocalizations.of(
          tester.element(find.byType(MedicineScreen)),
        );
        expect(
          (await medicineGlance(store, l10n, now))?.detail,
          'Next at $time',
        );
        await tester.tap(find.byKey(const ValueKey('medicine-today-button')));
        await tester.pumpAndSettle();
        expect(
          find.descendant(
            of: find.byKey(const ValueKey('medicine-today-next')),
            matching: find.text(time),
          ),
          findsOneWidget,
        );
        await tester.pumpWidget(const SizedBox());
      }
    },
  );

  testWidgets('a double tap logs once and the receipt undoes that dose', (
    tester,
  ) async {
    final h = await upgradeHarness();
    final store = NexModuleStore(h.services, 'medicine');
    await store.put('medicine', 'm1', routine);
    await pumpMedicine(
      tester,
      MedicineTodayPage(store: store, clock: () => recorded),
    );
    final snapshot = await store.get('medicine', 'm1');
    final morning = find.byKey(
      const ValueKey('medicine-today-taken-2026-11-27-m1-08:00'),
    );
    await tester.ensureVisible(morning);
    await tester.tap(morning);
    await tester.tap(morning);
    await tester.pumpAndSettle();

    final dose = (await store.list('dose')).single;
    expect(MedicineModels.readDate(dose.body, 'at')?.toLocal(), planned);
    expect(MedicineModels.readDoseRecordedAt(dose.body)?.toLocal(), recorded);
    expect(await store.get('medicine', 'm1'), {...snapshot!, 'quantity': 6});
    expect(
      find.descendant(
        of: morningPanel,
        matching: find.text('Scheduled · 08:00'),
      ),
      findsOneWidget,
    );
    expect(
      find.descendant(
        of: morningPanel,
        matching: find.text('Recorded · 12:34'),
      ),
      findsOneWidget,
    );
    final next = find.byKey(const ValueKey('medicine-today-next'));
    await tester.scrollUntilVisible(
      next,
      -140,
      scrollable: find.byType(Scrollable).first,
    );
    expect(
      find.descendant(of: next, matching: find.text('18:00')),
      findsOneWidget,
    );

    await tester.tap(find.byKey(const ValueKey('medicine-today-undo')));
    await tester.pumpAndSettle();
    expect(await store.list('dose'), isEmpty);
    expect(await store.get('medicine', 'm1'), snapshot);
    expect(find.text('0 of 2 logged'), findsOneWidget);
    expect(
      find.descendant(of: next, matching: find.text('18:00')),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);
  });

  test('two stores cannot log the same moment or deduct stock twice', () async {
    final h = await upgradeHarness();
    final first = NexModuleStore(h.services, 'medicine');
    final second = NexModuleStore(h.services, 'medicine');
    await first.put('medicine', 'm1', routine);
    final writes = await Future.wait([
      MedicineRepository.log(
        first,
        'm1',
        'taken',
        at: planned,
        slot: '08:00',
        recordedAt: recorded,
      ),
      MedicineRepository.log(
        second,
        'm1',
        'taken',
        at: planned,
        slot: '08:00',
        recordedAt: recorded,
      ),
    ]);
    final dose = (await first.list('dose')).single;
    expect(writes.whereType<String>(), [dose.id]);
    expect((await first.get('medicine', 'm1'))!['quantity'], 6);
    await MedicineRepository.log(
      second,
      'm1',
      'skipped',
      at: nextPlanned,
      slot: '18:00',
      recordedAt: recorded,
    );
    await MedicineRepository.deleteDose(first, 'm1', dose.id);
    expect((await first.get('medicine', 'm1'))!['quantity'], 8);
    final remaining = (await first.list('dose')).single;
    expect(remaining.body['slot'], '18:00');
    expect(remaining.body['action'], 'skipped');
  });

  test(
    'an after-midnight entry still answers the earlier planned day',
    () async {
      final h = await upgradeHarness();
      final store = NexModuleStore(h.services, 'medicine');
      await store.put('medicine', 'm1', routine);
      final tomorrow = DateTime(2026, 11, 28, 1, 25);
      await MedicineRepository.log(
        store,
        'm1',
        'taken',
        at: nextPlanned,
        slot: '18:00',
        recordedAt: tomorrow,
      );
      final dose = (await store.list('dose')).single;
      expect(MedicineShared.answers(dose, 'm1', nextPlanned, '18:00'), isTrue);
      expect(MedicineShared.answers(dose, 'm1', tomorrow, '18:00'), isFalse);
      final due = MedicineShared(
        medicines: await store.list('medicine'),
        doses: [dose],
      ).duesBetween(today, DateTime(2026, 11, 28, 23, 59));
      expect(due.map((entry) => entry.done), [false, true, false, false]);
      expect(MedicineModels.readDoseRecordedAt(dose.body)?.toLocal(), tomorrow);
    },
  );

  testWidgets(
    'cancel keeps history and stock; confirm removes only the named slot',
    (tester) async {
      final h = await upgradeHarness();
      final store = NexModuleStore(h.services, 'medicine');
      await store.put('medicine', 'm1', routine);
      await MedicineRepository.log(
        store,
        'm1',
        'taken',
        at: planned,
        slot: '08:00',
      );
      final retainedId = await MedicineRepository.log(
        store,
        'm1',
        'taken',
        at: nextPlanned,
        slot: '18:00',
        recordedAt: recorded,
      );
      final stockBefore = await store.get('medicine', 'm1');
      final historyBefore = {
        for (final dose in await store.list('dose')) dose.id: dose.body,
      };
      await pumpMedicine(
        tester,
        MedicineTodayPage(store: store, clock: () => recorded),
      );
      expect(find.text('Scheduled · 08:00'), findsOneWidget);
      expect(find.text('Recording time unavailable'), findsOneWidget);
      expect(find.text('Recorded · 08:00'), findsNothing);

      final delete = find.byKey(
        const ValueKey('medicine-today-correct-2026-11-27-m1-08:00'),
      );
      final dialog = find.byType(NexAlertDialog);
      final confirm = find.byKey(
        const ValueKey('medicine-today-delete-confirm'),
      );
      await tester.ensureVisible(delete);
      await tester.tap(delete);
      await tester.pumpAndSettle();
      expect(
        find.descendant(
          of: dialog,
          matching: find.text('Example medicine\nScheduled · 08:00'),
        ),
        findsOneWidget,
      );
      await tester.tap(
        find.descendant(of: dialog, matching: find.text('Cancel')),
      );
      await tester.pumpAndSettle();
      expect(await store.get('medicine', 'm1'), stockBefore);
      expect({
        for (final dose in await store.list('dose')) dose.id: dose.body,
      }, historyBefore);

      await tester.tap(delete);
      await tester.pumpAndSettle();
      await tester.tap(confirm);
      await tester.pumpAndSettle();
      final retained = (await store.list('dose')).single;
      expect(retained.id, retainedId);
      expect(retained.body, historyBefore[retainedId]);
      expect(await store.get('medicine', 'm1'), {
        ...stockBefore!,
        'quantity': 6,
      });
    },
  );

  testWidgets('same-time rows stay in place when one person logs a dose', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(800, 900));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final h = await upgradeHarness();
    final store = NexModuleStore(h.services, 'medicine');
    await store.put('medicine', 'm1', {
      ...routine,
      'person': {'name': 'Sara'},
      'times': ['18:00'],
    });
    await store.put('medicine', 'm2', {
      ...routine,
      'person': {'name': 'Omid'},
      'times': ['18:00'],
    });
    await pumpMedicine(
      tester,
      MedicineTodayPage(store: store, clock: () => recorded),
    );
    final first = find.byKey(
      const ValueKey('medicine-today-panel-2026-11-27-m1-18:00'),
    );
    final second = find.byKey(
      const ValueKey('medicine-today-panel-2026-11-27-m2-18:00'),
    );
    expect(tester.getTopLeft(first).dy, lessThan(tester.getTopLeft(second).dy));
    final action = find.byKey(
      const ValueKey('medicine-today-taken-2026-11-27-m2-18:00'),
    );
    await tester.tap(action);
    await tester.pumpAndSettle();
    expect(tester.getTopLeft(first).dy, lessThan(tester.getTopLeft(second).dy));
    expect((await store.list('dose')).single.body['medicineId'], 'm2');
    expect((await store.get('medicine', 'm1'))!['quantity'], 8);
    expect((await store.get('medicine', 'm2'))!['quantity'], 6);
  });
}
