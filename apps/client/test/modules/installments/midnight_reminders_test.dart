import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nex_client/l10n/app_localizations.dart';
import 'package:nex_client/modules/installments/day_clock.dart';
import 'package:nex_client/modules/installments/detail.dart';
import 'package:nex_client/modules/installments/home.dart';
import 'package:nex_client/modules/installments/repository.dart';
import 'package:nex_client/modules/installments/strings.dart';
import 'package:nex_client/modules/module_api.dart';

import '../../support/nex_harness.dart';
import 'fixtures.dart';

/// Two focused regressions:
///
/// 1. **Midnight and resume.** A dashboard or detail screen left open
///    across local midnight — or resumed the next day — turns its civil day
///    once: due-today becomes overdue or in-grace, and the month figures
///    follow, all without reopening the route and without touching the
///    person's filters. Exactly one midnight timer is armed at a time, and
///    a date change alone never reschedules it.
/// 2. **Rapid reminder edits.** Changing reminder settings again while the
///    previous save is still pending keeps the newest choice; saves are
///    serialized and coalesced, only the changed fields are rebased onto the
///    current record, concurrent payments and settings are kept, and a real
///    external edit of the same fields is refused out loud rather than
///    overwritten.
void main() {
  final l10n = lookupAppLocalizations(const Locale('en'));

  Widget app(Widget home) => MaterialApp(
    localizationsDelegates: AppLocalizations.localizationsDelegates,
    supportedLocales: AppLocalizations.supportedLocales,
    home: home,
  );

  Future<void> settle(WidgetTester tester) async {
    await tester.pumpAndSettle();
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 50)),
    );
    await tester.pumpAndSettle();
  }

  Future<void> showRow(WidgetTester tester, String rowId) async =>
      tester.scrollUntilVisible(
        find.byKey(ValueKey('installments-detail-row-$rowId')),
        300,
        scrollable: find.byType(Scrollable).first,
      );

  group('midnight and resume', () {
    late NexTestHarness h;
    late NexModuleStore store;

    setUp(() async {
      h = await NexTestHarness.create(name: 'inst_midnight_');
      store = NexModuleStore(h.services, 'installments');
    });
    tearDown(() => h.dispose());

    testWidgets(
      'the dashboard turns its day at midnight and keeps the filters',
      (tester) async {
        await store.put(
          'purchase',
          'coat',
          purchaseBody(
            id: 'coat',
            provider: 'torobpay',
            title: 'Coat',
            rows: [rowBody('r1', 600000, due: '2026-01-15')],
          ),
        );
        await store.put(
          'purchase',
          'phone',
          purchaseBody(
            id: 'phone',
            provider: 'digipay',
            title: 'Phone',
            rows: [
              rowBody('r2', 500000, due: '2026-01-15', deadline: '2026-01-25'),
            ],
          ),
        );
        var current = DateTime(2026, 1, 15, 23, 30);
        await tester.pumpWidget(
          app(InstallmentsHome(store: store, clock: () => current)),
        );
        await settle(tester);
        expect(find.widgetWithText(NexShelfHeading, 'Today'), findsOneWidget);
        expect(find.widgetWithText(NexShelfHeading, 'Overdue'), findsNothing);

        // One filter, chosen once: TorobPay only.
        await tester.tap(find.byKey(const ValueKey('installments-filters')));
        await settle(tester);
        await tester.tap(find.text('TorobPay').last);
        await settle(tester);
        await tester.tapAt(const Offset(20, 20));
        await settle(tester);
        expect(
          find.byKey(const ValueKey('installments-filter-chip-provider')),
          findsOneWidget,
        );
        expect(find.text('Coat · 1/1'), findsOneWidget);
        expect(find.text('Phone · 1/1'), findsNothing);

        // Midnight passes with the screen open.
        current = DateTime(2026, 1, 16, 8);
        await tester.pump(const Duration(minutes: 31));
        await settle(tester);

        // The same row is now overdue, not due today — and the person's
        // provider filter survived the night.
        expect(find.widgetWithText(NexShelfHeading, 'Overdue'), findsOneWidget);
        expect(find.widgetWithText(NexShelfHeading, 'Today'), findsNothing);
        expect(
          find.byKey(const ValueKey('installments-filter-chip-provider')),
          findsOneWidget,
        );
        expect(find.text('Coat · 1/1'), findsOneWidget);
        expect(find.text('Phone · 1/1'), findsNothing);

        // Taking the filter off shows the grace the night produced.
        // Removing the chip means its delete mark, not the chip's body.
        await tester.tap(
          find
              .descendant(
                of: find.byKey(
                  const ValueKey('installments-filter-chip-provider'),
                ),
                matching: find.byType(Icon),
              )
              .first,
        );
        await settle(tester);
        // The grace group sits below the fold: scroll it into the built
        // part of the list before asserting on it.
        await tester.scrollUntilVisible(
          find.byKey(const ValueKey('installments-line-r2')),
          300,
          scrollable: find.byType(Scrollable).first,
        );
        expect(
          find.widgetWithText(NexShelfHeading, 'In grace period'),
          findsOneWidget,
        );
        expect(find.text('Phone · 1/1'), findsOneWidget);

        await tester.pumpWidget(const SizedBox.shrink());
      },
    );

    testWidgets('the month choices turn at a month boundary', (tester) async {
      await store.put(
        'purchase',
        'coat',
        purchaseBody(
          id: 'coat',
          rows: [rowBody('r1', 100000, due: '2026-01-31')],
        ),
      );
      await store.put(
        'purchase',
        'phone',
        purchaseBody(
          id: 'phone',
          rows: [rowBody('r2', 100000, due: '2026-02-05')],
        ),
      );
      var current = DateTime(2026, 1, 31, 23, 30);
      await tester.pumpWidget(
        app(InstallmentsHome(store: store, clock: () => current)),
      );
      await settle(tester);

      // January: its own month is «This month»; February is a choice.
      await tester.tap(find.byKey(const ValueKey('installments-filters')));
      await settle(tester);
      expect(
        find.byKey(const ValueKey('installments-month-this')),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey('installments-month-2026-1')),
        findsNothing,
      );
      expect(
        find.byKey(const ValueKey('installments-month-2026-2')),
        findsOneWidget,
      );
      await tester.tapAt(const Offset(20, 20));
      await settle(tester);

      // The night of the 31st passes.
      current = DateTime(2026, 2, 1, 7);
      await tester.pump(const Duration(minutes: 31));
      await settle(tester);

      await tester.tap(find.byKey(const ValueKey('installments-filters')));
      await settle(tester);
      // February now: the same dues, but «This month» is February, and
      // January became an ordinary choice.
      expect(
        find.byKey(const ValueKey('installments-month-2026-2')),
        findsNothing,
      );
      expect(
        find.byKey(const ValueKey('installments-month-2026-1')),
        findsOneWidget,
      );
      await tester.tapAt(const Offset(20, 20));
      await settle(tester);

      await tester.pumpWidget(const SizedBox.shrink());
    });

    testWidgets(
      'a resumed dashboard rereads the day without waiting for midnight',
      (tester) async {
        await store.put(
          'purchase',
          'coat',
          purchaseBody(
            id: 'coat',
            provider: 'torobpay',
            title: 'Coat',
            rows: [rowBody('r1', 100000, due: '2026-01-15')],
          ),
        );
        var current = DateTime(2026, 1, 15, 22);
        await tester.pumpWidget(
          app(InstallmentsHome(store: store, clock: () => current)),
        );
        await settle(tester);
        expect(find.widgetWithText(NexShelfHeading, 'Today'), findsOneWidget);

        // The phone sleeps through midnight and comes back the next
        // morning. No clock time passes in the test: the resume alone must
        // refresh the day.
        tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
        current = DateTime(2026, 1, 16, 9);
        tester.binding.handleAppLifecycleStateChanged(
          AppLifecycleState.resumed,
        );
        await tester.pump();

        expect(find.widgetWithText(NexShelfHeading, 'Overdue'), findsOneWidget);
        expect(find.widgetWithText(NexShelfHeading, 'Today'), findsNothing);

        await tester.pumpWidget(const SizedBox.shrink());
      },
    );

    testWidgets('the detail page turns its day at midnight', (tester) async {
      await store.put(
        'purchase',
        'coat',
        purchaseBody(
          id: 'coat',
          provider: 'torobpay',
          title: 'Coat',
          rows: [
            rowBody('r1', 100000, due: '2026-01-15'),
            rowBody('r2', 100000, due: '2026-01-15', deadline: '2026-01-25'),
          ],
        ),
      );
      var current = DateTime(2026, 1, 15, 23, 30);
      await tester.pumpWidget(
        app(
          InstallmentDetailPage(
            store: store,
            kind: 'purchase',
            id: 'coat',
            clock: () => current,
          ),
        ),
      );
      await settle(tester);
      await showRow(tester, 'r1');
      await showRow(tester, 'r2');
      expect(find.text('Due today'), findsWidgets);
      expect(find.text('Overdue'), findsNothing);
      expect(find.text('In grace period'), findsNothing);

      // Midnight passes with the page open.
      current = DateTime(2026, 1, 16, 8);
      await tester.pump(const Duration(minutes: 31));
      await settle(tester);

      // Row r1 has no deadline: overdue. Row r2 is still inside its
      // payment deadline: in grace. No row is «due today» any more.
      expect(
        find.descendant(
          of: find.byKey(const ValueKey('installments-detail-row-r1')),
          matching: find.text('Overdue'),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: find.byKey(const ValueKey('installments-detail-row-r2')),
          matching: find.text('In grace period'),
        ),
        findsOneWidget,
      );
      expect(find.text('Due today'), findsNothing);

      await tester.pumpWidget(const SizedBox.shrink());
    });

    testWidgets(
      'the day clock turns once per civil day and re-arms only from its handler',
      (tester) async {
        var now = DateTime(2026, 1, 15, 23, 30);
        var turns = 0;
        final clock = InstalmentDayClock(
          onDayChanged: () => turns++,
          now: () => now,
        );
        clock.start();
        expect(clock.day, DateTime(2026, 1, 15));

        // A resume that finds the day already turned: one turn.
        now = DateTime(2026, 1, 16, 8);
        clock.checkNow();
        expect(turns, 1);
        // A second resume on the same day adds nothing.
        clock.checkNow();
        expect(turns, 1);

        // The midnight armed before the resume still fires — late — and
        // does nothing more: the day has already turned, and a second turn
        // for the same day would be a duplicate alarm.
        await tester.pump(const Duration(minutes: 31));
        expect(turns, 1);

        // Between midnights nothing fires at all.
        await tester.pump(const Duration(hours: 15));
        expect(turns, 1);

        // The next midnight belongs to the handler alone to arm.
        now = DateTime(2026, 1, 17, 9);
        await tester.pump(const Duration(hours: 2));
        expect(turns, 2);
        clock.dispose();
      },
    );
  });

  group('rapid reminder edits', () {
    late NexTestHarness h;
    late NexModuleStore store;

    setUp(() async {
      h = await NexTestHarness.create(name: 'inst_save_race_');
      store = NexModuleStore(h.services, 'installments');
    });
    tearDown(() => h.dispose());

    testWidgets(
      'a second edit waits for the pending save and keeps the newest choice',
      (tester) async {
        // The reminder controls sit far down the detail page; a tall surface
        // keeps them reachable without scroll fiddling.
        tester.view.physicalSize = const Size(800, 1800);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        await store.put(
          'purchase',
          'coat',
          purchaseBody(
            id: 'coat',
            rows: [rowBody('r1', 100000, due: '2026-02-01')],
          ),
        );
        final held = _HeldStore(store)..holdWrites = true;
        addTearDown(held.releaseAll);
        await tester.pumpWidget(
          app(
            InstallmentDetailPage(
              store: held,
              kind: 'purchase',
              id: 'coat',
              now: DateTime(2026, 1, 15),
            ),
          ),
        );
        await settle(tester);

        // First choice: reminders on. Its save is now in the air.
        await tester.tap(find.byKey(const ValueKey('installments-remind')));
        await tester.pump();
        expect(held.writes, hasLength(1));

        // A second choice while the first save is still pending: also
        // three days before. It queues behind the pending save rather
        // than racing it, and the screen keeps showing it.
        await tester.tap(find.byKey(const ValueKey('installments-day-3')));
        await tester.pump();
        expect(
          held.writes,
          hasLength(1),
          reason: 'the second edit must wait for the pending save',
        );
        var stored = (await store.get('purchase', 'coat'))!;
        expect(stored['remind'], isFalse, reason: 'the first save is pending');

        // The pending save lands, and the queued choice is coalesced into
        // exactly one more save — never a second racing one.
        held.release();
        for (var i = 0; i < 10 && held.heldWrites < 2; i++) {
          await tester.pump(const Duration(milliseconds: 100));
        }
        expect(held.heldWrites, 2);
        held.release();
        await settle(tester);

        stored = (await store.get('purchase', 'coat'))!;
        expect(stored['remind'], isTrue);
        expect(stored['reminderDays'], [0, 2, 3]);
        // No conflict was invented between the screen's own two saves.
        expect(
          find.text('This record changed elsewhere. Reopen it and try again.'),
          findsNothing,
        );
        expect(
          find.text(
            'The record was saved, but its reminders could not be updated. Check notification permission.',
          ),
          findsNothing,
        );

        await tester.pumpWidget(const SizedBox.shrink());
      },
    );

    testWidgets(
      'an external edit of the same reminder fields is refused out loud',
      (tester) async {
        tester.view.physicalSize = const Size(800, 1800);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        final seeded = purchaseBody(
          id: 'coat',
          rows: [rowBody('r1', 100000, due: '2026-02-01')],
        );
        await store.put('purchase', 'coat', seeded);
        final held = _HeldStore(store)..holdWrites = true;
        addTearDown(held.releaseAll);
        await tester.pumpWidget(
          app(
            InstallmentDetailPage(
              store: held,
              kind: 'purchase',
              id: 'coat',
              now: DateTime(2026, 1, 15),
            ),
          ),
        );
        await settle(tester);

        // The person turns reminders on; the save is reading the record.
        held.holdReads = true;
        await tester.tap(find.byKey(const ValueKey('installments-remind')));
        await tester.pump();
        expect(held.reads, isNotEmpty);

        // While that read is held open, another writer changes the same
        // reminder fields directly in storage.
        await store.put('purchase', 'coat', {
          ...seeded,
          'remind': true,
          'remindDeadline': true,
        });
        await tester.pump();

        // Let the save's read finish: it sees the external record and
        // must refuse — not overwrite it — and say so.
        held.holdReads = false;
        while (held.reads.isNotEmpty) {
          held.releaseRead();
          await tester.pump();
        }
        await settle(tester);

        expect(
          find.text('This record changed elsewhere. Reopen it and try again.'),
          findsOneWidget,
        );
        final stored = (await store.get('purchase', 'coat'))!;
        expect(stored['remind'], isTrue);
        expect(stored['remindDeadline'], isTrue);
        // The screen followed the stored record: the deadline switch the
        // person never touched now says on.
        expect(
          tester
              .widget<SwitchListTile>(
                find.byKey(const ValueKey('installments-remind-deadline')),
              )
              .value,
          isTrue,
        );
        // And nothing of ours was written over the external edit.
        expect(held.writes, isEmpty);

        await tester.pumpWidget(const SizedBox.shrink());
      },
    );

    Future<void> seedQueue() => store.put(
      'purchase',
      'coat',
      purchaseBody(rows: [rowBody('r1', 100000, due: '2026-02-01')]),
    );

    Widget detail(_HeldStore held) => InstallmentDetailPage(
      store: held,
      kind: 'purchase',
      id: 'coat',
      now: DateTime(2026, 1, 15),
    );

    void tallViewport(WidgetTester tester) {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(800, 1800);
      addTearDown(tester.view.reset);
    }

    Future<void> tapReminder(WidgetTester tester, String key) async {
      await tester.tap(find.byKey(ValueKey('installments-$key')).hitTestable());
      await tester.pump();
    }

    testWidgets('queued reminder edits still save after Back during a write', (
      tester,
    ) async {
      tallViewport(tester);
      await seedQueue();
      final held = _HeldStore(store)..holdWrites = true;
      addTearDown(held.releaseAll);
      await tester.pumpWidget(
        app(
          Builder(
            builder: (context) => Scaffold(
              body: TextButton(
                onPressed: () => Navigator.of(
                  context,
                ).push<void>(MaterialPageRoute(builder: (_) => detail(held))),
                child: const Text('Open purchase'),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Open purchase'));
      await settle(tester);
      await tapReminder(tester, 'remind');
      expect(held.writes, hasLength(1));
      await tapReminder(tester, 'day-3');
      await tester.pageBack();
      await settle(tester);
      expect(find.byType(InstallmentDetailPage), findsNothing);
      held.releaseAll();
      await settle(tester);
      final saved = (await store.get('purchase', 'coat'))!;
      expect(saved['remind'], isTrue);
      expect(saved['reminderDays'], [0, 2, 3]);
    });

    testWidgets('repeated edits to the held field save its latest value', (
      tester,
    ) async {
      tallViewport(tester);
      await seedQueue();
      final original = (await store.get('purchase', 'coat'))!;
      await store.put('purchase', 'coat', {...original, 'remind': true});
      final held = _HeldStore(store)..holdWrites = true;
      addTearDown(held.releaseAll);
      await tester.pumpWidget(app(detail(held)));
      await settle(tester);
      await tapReminder(tester, 'day-3');
      expect(held.writes, hasLength(1));
      await tapReminder(tester, 'day-7');
      await tapReminder(tester, 'day-3');
      held.releaseAll();
      await settle(tester);
      expect((await store.get('purchase', 'coat'))!['reminderDays'], [0, 2, 7]);
      expect(
        find.text('This record changed elsewhere. Reopen it and try again.'),
        findsNothing,
      );
    });

    for (final failedRead in [true, false]) {
      testWidgets(
        'storage ${failedRead ? 'read' : 'write'} failure reports and drains newer choices',
        (tester) async {
          tallViewport(tester);
          await seedQueue();
          final held = _HeldStore(store);
          addTearDown(held.releaseAll);
          await tester.pumpWidget(app(detail(held)));
          await settle(tester);

          held.holdReads = failedRead;
          held.holdWrites = !failedRead;
          held.failNextHeldRead = failedRead;
          held.failNextHeldWrite = !failedRead;
          await tapReminder(tester, 'remind');
          expect(failedRead ? held.reads : held.writes, hasLength(1));
          await tapReminder(tester, 'day-3');
          held.releaseAll();
          await settle(tester);

          final saved = (await store.get('purchase', 'coat'))!;
          expect(saved['remind'], isFalse);
          expect(saved['reminderDays'], [0, 2, 3]);
          final toggle = find.byKey(const ValueKey('installments-remind'));
          expect(tester.widget<SwitchListTile>(toggle).value, isFalse);
          expect(
            find.text(installmentsStrings.text(l10n, 'writeFailed')),
            findsOneWidget,
          );
          await tapReminder(tester, 'remind');
          await settle(tester);
          expect((await store.get('purchase', 'coat'))!['remind'], isTrue);
        },
      );
    }

    testWidgets(
      'a field conflict keeps external data and drains another field',
      (tester) async {
        tallViewport(tester);
        await seedQueue();
        final seeded = {
          ...(await store.get('purchase', 'coat'))!,
          'remind': true,
        };
        await store.put('purchase', 'coat', seeded);
        final held = _HeldStore(store);
        addTearDown(held.releaseAll);
        await tester.pumpWidget(app(detail(held)));
        await settle(tester);
        held.holdReads = true;
        await tapReminder(tester, 'day-3');
        expect(held.reads, hasLength(1));
        await tapReminder(tester, 'remind-deadline');

        final events = [
          eventBody(
            'external-payment',
            'r1',
            'payment',
            '2026-01-10',
            amount: 40000,
          ),
        ];
        await store.put('purchase', 'coat', {
          ...seeded,
          'reminderDays': [1, 7],
          'privateAlert': true,
          'events': events,
        });
        held.releaseAll();
        await settle(tester);

        final saved = (await store.get('purchase', 'coat'))!;
        expect(saved['remind'], isTrue);
        expect(saved['privateAlert'], isTrue);
        expect(saved['events'], events);
        expect(saved['remindDeadline'], isTrue);
        expect(saved['reminderDays'], [1, 7]);
        expect(
          find.text('This record changed elsewhere. Reopen it and try again.'),
          findsOneWidget,
        );
      },
    );

    test(
      'rebasing keeps a concurrent payment and only writes its fields',
      () async {
        final repo = InstallmentRepository(store);
        final record = await repo.save(
          purchase(
            id: 'p1',
            rows: [rowBody('r1', 100000, due: '2027-02-10')],
          ),
          l10n: l10n,
        );
        // A payment lands through another surface while the screen is busy.
        await store.put('purchase', 'p1', {
          ...record.raw,
          'events': [
            eventBody('e1', 'r1', 'payment', '2026-01-05', amount: 40000),
          ],
        });
        final saved = await repo.saveReminderFields(
          'purchase',
          'p1',
          record.raw,
          {
            'remind': true,
            'reminderDays': [0, 3],
          },
          l10n: l10n,
        );
        expect(saved.remind, isTrue);
        expect(saved.raw['reminderDays'], [0, 3]);
        // The concurrent payment survived the reminder save.
        expect(saved.events, hasLength(1));
        expect(
          saved.standing('r1', DateTime(2026, 1, 15)).paid,
          BigInt.from(40000),
        );
      },
    );

    test(
      'an external edit of the same fields is a conflict, not a clobber',
      () async {
        final repo = InstallmentRepository(store);
        final record = await repo.save(
          purchase(
            id: 'p1',
            rows: [rowBody('r1', 100000, due: '2027-02-10')],
          ),
          l10n: l10n,
        );
        await store.put('purchase', 'p1', {...record.raw, 'remind': true});
        await expectLater(
          repo.saveReminderFields('purchase', 'p1', record.raw, {
            'remind': false,
          }, l10n: l10n),
          throwsA(
            isA<InstallmentFailure>().having(
              (e) => e.code,
              'code',
              'reminderConflict',
            ),
          ),
        );
        // The external value stands.
        expect((await store.get('purchase', 'p1'))!['remind'], isTrue);
      },
    );

    test(
      'a missing record fails as missing and other keys are never written',
      () async {
        final repo = InstallmentRepository(store);
        final record = await repo.save(
          purchase(
            id: 'p1',
            rows: [rowBody('r1', 100000, due: '2027-02-10')],
          ),
          l10n: l10n,
        );
        final untouched = await repo.saveReminderFields(
          'purchase',
          'p1',
          record.raw,
          {'title': 'not mine to write'},
          l10n: l10n,
        );
        expect(untouched.title, record.title);
        await expectLater(
          repo.saveReminderFields('purchase', 'gone', record.raw, {
            'remind': true,
          }, l10n: l10n),
          throwsA(
            isA<InstallmentFailure>().having((e) => e.code, 'code', 'missing'),
          ),
        );
      },
    );
  });
}

/// A store that stands in for a slow device: record writes (and, when
/// asked, record reads) are held until the test releases them, in order,
/// so a save can be observed still pending while a second edit happens.
class _HeldStore implements NexModuleStore {
  _HeldStore(this._inner);

  final NexModuleStore _inner;
  final writes = <Completer<void>>[];
  final reads = <Completer<void>>[];
  bool holdWrites = false;
  bool holdReads = false;
  bool failNextHeldRead = false;
  bool failNextHeldWrite = false;

  /// How many record writes have been held in total — the released ones
  /// leave [writes], so this is the count that says how many saves ran.
  int heldWrites = 0;

  Future<void> _hold(List<Completer<void>> pool) {
    final gate = Completer<void>();
    pool.add(gate);
    if (identical(pool, writes)) heldWrites++;
    return gate.future;
  }

  /// Lets the oldest held write go through.
  void release() {
    if (writes.isNotEmpty) writes.removeAt(0).complete();
  }

  /// Lets the oldest held read go through.
  void releaseRead() {
    if (reads.isNotEmpty) reads.removeAt(0).complete();
  }

  /// Lets every held call go through — a teardown must never leave a save
  /// parked, or the module's global write queue waits on it forever.
  void releaseAll() {
    holdWrites = false;
    holdReads = false;
    while (writes.isNotEmpty) {
      writes.removeAt(0).complete();
    }
    while (reads.isNotEmpty) {
      reads.removeAt(0).complete();
    }
  }

  static bool _isRecord(String kind) =>
      kind == 'purchase' || kind == 'statement';

  @override
  Future<void> put(String kind, String id, Map<String, Object?> body) async {
    if (holdWrites && _isRecord(kind)) {
      await _hold(writes);
      if (failNextHeldWrite) {
        failNextHeldWrite = false;
        throw StateError('Storage write failed');
      }
    }
    await _inner.put(kind, id, body);
  }

  @override
  Future<Map<String, Object?>?> get(String kind, String id) async {
    if (holdReads && _isRecord(kind)) {
      await _hold(reads);
      if (failNextHeldRead) {
        failNextHeldRead = false;
        throw StateError('Storage read failed');
      }
    }
    return _inner.get(kind, id);
  }

  @override
  String get module => _inner.module;

  @override
  Future<List<ModuleRecord>> list(String kind) => _inner.list(kind);

  @override
  Future<void> delete(String kind, String id) => _inner.delete(kind, id);

  @override
  Future<void> deleteRecords(List<({String kind, String id})> records) =>
      _inner.deleteRecords(records);

  @override
  Future<void> quarantine(ModuleRecord record) => _inner.quarantine(record);

  @override
  Stream<void> get draftChanges => _inner.draftChanges;

  @override
  bool get remindersEnabled => _inner.remindersEnabled;

  @override
  bool get solarCalendar => _inner.solarCalendar;

  @override
  Future<bool> setReminder(
    String key, {
    required String sourceKind,
    required String sourceId,
    required DateTime at,
    required String title,
    required String body,
  }) => _inner.setReminder(
    key,
    sourceKind: sourceKind,
    sourceId: sourceId,
    at: at,
    title: title,
    body: body,
  );

  @override
  Future<bool> setDailyReminder(
    String key, {
    required String sourceKind,
    required String sourceId,
    required DateTime at,
    required String title,
    required String body,
  }) => _inner.setDailyReminder(
    key,
    sourceKind: sourceKind,
    sourceId: sourceId,
    at: at,
    title: title,
    body: body,
  );

  @override
  Future<void> clearReminder(String key) => _inner.clearReminder(key);

  @override
  Future<void> withdrawReminder(String key) => _inner.withdrawReminder(key);

  @override
  String newId() => _inner.newId();

  @override
  Stream<void> get changes => _inner.changes;
}
