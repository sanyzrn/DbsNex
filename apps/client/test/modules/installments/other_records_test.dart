import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nex_client/modules/installments/home.dart';
import 'package:nex_client/modules/module_api.dart';

import '../../support/nex_harness.dart';
import 'fixtures.dart';

/// The «Other records» shelf of the My Installments dashboard: every purchase
/// appears once, the dashboard's filters are honored at record level — not
/// only by the provider — and a closed record's label comes from its own
/// payment and cancellation state, so a cancelled purchase never reads as
/// paid.
void main() {
  late NexTestHarness h;
  late NexModuleStore store;

  setUp(() async {
    h = await NexTestHarness.create(name: 'inst_other_');
    store = NexModuleStore(h.services, 'installments');
  });
  tearDown(() => h.dispose());

  Widget app(Widget home) => MaterialApp(
    localizationsDelegates: AppLocalizations.localizationsDelegates,
    supportedLocales: AppLocalizations.supportedLocales,
    home: home,
  );

  Future<void> settle(WidgetTester tester) async {
    await tester.pump();
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 50)),
    );
    await tester.pumpAndSettle();
  }

  Future<void> showLine(WidgetTester tester, String rowId) async {
    await tester.scrollUntilVisible(
      find.byKey(ValueKey('installments-line-$rowId')),
      300,
      scrollable: find.byType(Scrollable).first,
    );
  }

  /// The dashboard list is built lazily, so a shelf that exists only below
  /// the fold is not in the tree yet. Dragging past the end lays out
  /// whatever is really there — an absence said afterwards is an absence
  /// that was checked, not one that was never on screen.
  Future<void> reachEnd(WidgetTester tester) async {
    await tester.drag(find.byType(Scrollable).first, const Offset(0, -4000));
    await settle(tester);
  }

  Future<void> showRecord(WidgetTester tester, String key) async {
    await tester.scrollUntilVisible(
      find.byKey(ValueKey(key)),
      300,
      scrollable: find.byType(Scrollable).first,
    );
  }

  Future<void> chooseStatus(WidgetTester tester, String label) async {
    await tester.tap(find.byKey(const ValueKey('installments-filters')));
    await settle(tester);
    await tester.tap(
      find.descendant(
        of: find.byType(NexAdaptiveSegments<String>),
        matching: find.text(label),
      ),
    );
    await settle(tester);
    // Dismiss the sheet the way the redesign tests do.
    await tester.tapAt(const Offset(20, 20));
    await settle(tester);
  }

  Future<void> chooseMonth(WidgetTester tester, String monthKey) async {
    await tester.tap(find.byKey(const ValueKey('installments-filters')));
    await settle(tester);
    await tester.tap(find.byKey(ValueKey(monthKey)));
    await settle(tester);
    await tester.tapAt(const Offset(20, 20));
    await settle(tester);
  }

  Future<void> putPaidPurchase() async {
    await store.put(
      'purchase',
      'p1',
      purchaseBody(
        title: 'Coat',
        rows: [rowBody('r1', 600000, due: '2026-01-20')],
        events: [
          eventBody('e1', 'r1', 'payment', '2026-01-10', amount: 600000),
        ],
      ),
    );
  }

  testWidgets('a closed purchase appears once, not as a line and a record', (
    tester,
  ) async {
    await putPaidPurchase();
    await tester.pumpWidget(
      app(InstallmentsHome(store: store, now: DateTime(2026, 1, 15))),
    );
    await settle(tester);
    await showLine(tester, 'r1');
    // Once: the paid row is a line of the Paid group…
    expect(find.byKey(const ValueKey('installments-line-r1')), findsOneWidget);
    // …and not a second time as an «Other records» tile.
    await reachEnd(tester);
    expect(
      find.byKey(const ValueKey('installments-record-purchase-p1')),
      findsNothing,
    );
    expect(find.text('Other records'), findsNothing);
  });

  testWidgets('an active status filter reaches the closed records', (
    tester,
  ) async {
    await putPaidPurchase();
    await store.put(
      'purchase',
      'p2',
      purchaseBody(
        id: 'p2',
        title: 'Phone',
        rows: [rowBody('r2', 500000, due: '2026-01-05')],
      ),
    );
    await tester.pumpWidget(
      app(InstallmentsHome(store: store, now: DateTime(2026, 1, 15))),
    );
    await settle(tester);
    await chooseStatus(tester, 'Overdue');
    await showLine(tester, 'r2');
    // The overdue purchase is the one thing on the dashboard.
    expect(find.byKey(const ValueKey('installments-line-r2')), findsOneWidget);
    // The paid purchase is neither a line nor an «Other records» tile.
    expect(find.byKey(const ValueKey('installments-line-r1')), findsNothing);
    await reachEnd(tester);
    expect(
      find.byKey(const ValueKey('installments-record-purchase-p1')),
      findsNothing,
    );
    expect(find.text('Other records'), findsNothing);
  });

  testWidgets('an active month filter reaches the closed records', (
    tester,
  ) async {
    await putPaidPurchase();
    await store.put(
      'purchase',
      'p2',
      purchaseBody(
        id: 'p2',
        title: 'Phone',
        rows: [rowBody('r2', 500000, due: '2026-03-20')],
      ),
    );
    await tester.pumpWidget(
      app(InstallmentsHome(store: store, now: DateTime(2026, 1, 15))),
    );
    await settle(tester);
    await chooseMonth(tester, 'installments-month-2026-3');
    await showLine(tester, 'r2');
    expect(find.byKey(const ValueKey('installments-line-r2')), findsOneWidget);
    // A purchase closed in January is not carried into March's shelf.
    await reachEnd(tester);
    expect(
      find.byKey(const ValueKey('installments-record-purchase-p1')),
      findsNothing,
    );
    expect(find.text('Other records'), findsNothing);
  });

  testWidgets('a cancelled record is labelled cancelled, not paid', (
    tester,
  ) async {
    // A debt statement owns both purchases as its details, so neither has a
    // line of its own: the one that was cancelled must not read as paid.
    await store.put(
      'statement',
      's1',
      statementBody(
        mode: 'debt',
        linkedPurchaseIds: const ['p1', 'p2'],
        rows: [rowBody('sr1', 250000, due: '2026-01-25')],
      ),
    );
    await store.put(
      'purchase',
      'p1',
      purchaseBody(
        title: 'Coat',
        rows: [rowBody('r1', 300000, due: '2026-01-20')],
        events: [eventBody('e1', 'r1', 'cancel', '2026-01-10')],
      ),
    );
    await store.put(
      'purchase',
      'p2',
      purchaseBody(
        id: 'p2',
        title: 'Phone',
        rows: [rowBody('r2', 500000, due: '2026-01-20')],
        events: [
          eventBody('e2', 'r2', 'payment', '2026-01-10', amount: 500000),
        ],
      ),
    );
    await tester.pumpWidget(
      app(InstallmentsHome(store: store, now: DateTime(2026, 1, 15))),
    );
    await settle(tester);
    await showRecord(tester, 'installments-record-purchase-p1');
    expect(find.text('Other records'), findsOneWidget);
    // The cancelled one says what happened to it.
    expect(
      find.descendant(
        of: find.byKey(const ValueKey('installments-record-purchase-p1')),
        matching: find.textContaining('Cancelled'),
      ),
      findsOneWidget,
    );
    expect(
      find.descendant(
        of: find.byKey(const ValueKey('installments-record-purchase-p1')),
        matching: find.textContaining('Paid'),
      ),
      findsNothing,
    );
    // The genuinely paid one still says paid.
    await showRecord(tester, 'installments-record-purchase-p2');
    expect(
      find.descendant(
        of: find.byKey(const ValueKey('installments-record-purchase-p2')),
        matching: find.textContaining('Paid'),
      ),
      findsOneWidget,
    );
    expect(
      find.descendant(
        of: find.byKey(const ValueKey('installments-record-purchase-p2')),
        matching: find.textContaining('Cancelled'),
      ),
      findsNothing,
    );
  });

  testWidgets('combined filters must match the same installment', (
    tester,
  ) async {
    await store.put(
      'purchase',
      'mixed',
      purchaseBody(
        rows: [
          rowBody('open-jan', 300000, due: '2026-01-20'),
          rowBody('paid-feb', 300000, due: '2026-02-20'),
        ],
        events: [
          eventBody(
            'payment',
            'paid-feb',
            'payment',
            '2026-01-10',
            amount: 300000,
          ),
        ],
      ),
    );
    await store.put(
      'statement',
      'reference',
      statementBody(
        mode: 'reconcile',
        rows: [rowBody('reference-feb', 250000, due: '2026-02-25')],
      ),
    );
    await tester.pumpWidget(
      app(InstallmentsHome(store: store, now: DateTime(2026, 1, 15))),
    );
    await settle(tester);
    await chooseStatus(tester, 'Open');
    await chooseMonth(tester, 'installments-month-2026-2');
    await showRecord(tester, 'installments-record-statement-reference');
    await reachEnd(tester);
    expect(
      find.byKey(const ValueKey('installments-record-purchase-mixed')),
      findsNothing,
    );
    expect(find.text('Nothing matches these filters.'), findsNothing);
  });

  testWidgets(
    'mixed and adjusted linked purchases have truthful shelf labels',
    (tester) async {
      await store.put(
        'statement',
        's1',
        statementBody(
          mode: 'debt',
          linkedPurchaseIds: const ['mixed', 'adjusted'],
          rows: [rowBody('sr1', 250000, due: '2026-01-25')],
        ),
      );
      await store.put(
        'purchase',
        'mixed',
        purchaseBody(
          rows: [
            rowBody('paid', 300000, due: '2026-01-20'),
            rowBody('cancelled', 300000, due: '2026-02-20'),
          ],
          events: [
            eventBody(
              'paid-event',
              'paid',
              'payment',
              '2026-01-10',
              amount: 300000,
            ),
            eventBody('cancel-event', 'cancelled', 'cancel', '2026-01-10'),
          ],
        ),
      );
      await store.put(
        'purchase',
        'adjusted',
        purchaseBody(
          rows: [rowBody('reduced', 300000, due: '2026-03-20')],
          events: [
            eventBody(
              'reduction',
              'reduced',
              'reduction',
              '2026-01-10',
              amount: 300000,
            ),
          ],
        ),
      );
      await tester.pumpWidget(
        app(InstallmentsHome(store: store, now: DateTime(2026, 1, 15))),
      );
      await settle(tester);

      Future<void> checkLabel(String id, String label) async {
        final tile = 'installments-record-purchase-$id';
        await showRecord(tester, tile);
        expect(
          find.descendant(
            of: find.byKey(ValueKey(tile)),
            matching: find.textContaining(label),
          ),
          findsOneWidget,
        );
      }

      await checkLabel('mixed', 'Settled');
      await checkLabel('adjusted', 'Reduced');
      await tester.drag(find.byType(Scrollable).first, const Offset(0, 4000));
      await settle(tester);
      await chooseMonth(tester, 'installments-month-2026-3');
      await checkLabel('adjusted', 'Reduced');
      await tester.drag(find.byType(Scrollable).first, const Offset(0, 4000));
      await settle(tester);
      await chooseStatus(tester, 'Paid');
      await reachEnd(tester);
      expect(
        find.byKey(const ValueKey('installments-record-purchase-adjusted')),
        findsNothing,
      );
      expect(find.text('Other records'), findsNothing);
    },
  );

  testWidgets('a reconciliation statement stays reachable under the filters', (
    tester,
  ) async {
    await store.put(
      'statement',
      's1',
      statementBody(
        mode: 'reconcile',
        rows: [rowBody('sr1', 100000, due: '2026-02-01')],
      ),
    );
    await tester.pumpWidget(
      app(InstallmentsHome(store: store, now: DateTime(2026, 1, 15))),
    );
    await settle(tester);
    await showRecord(tester, 'installments-record-statement-s1');
    expect(find.text('Other records'), findsOneWidget);
    // Its rows are open, so it survives the open filter — the shelf keeps
    // giving access to what is not a line of its own.
    await chooseStatus(tester, 'Open');
    await showRecord(tester, 'installments-record-statement-s1');
    expect(find.text('Other records'), findsOneWidget);
  });
}
