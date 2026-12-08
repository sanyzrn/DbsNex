import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nex_client/modules/installments/detail.dart';
import 'package:nex_client/modules/module_api.dart';

import '../../support/nex_harness.dart';
import 'fixtures.dart';

/// The purchase detail's schedule rows: «Paid» is what was actually paid —
/// a refund or a reduction is its own adjustment beside it, never folded
/// into the paid figure. The stored events and the balance stay untouched;
/// only the display of the same values is corrected here.
void main() {
  late NexTestHarness h;
  late NexModuleStore store;

  setUp(() async {
    h = await NexTestHarness.create(name: 'inst_detail_');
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

  Future<void> showRow(WidgetTester tester, String rowId) async {
    await tester.scrollUntilVisible(
      find.byKey(ValueKey('installments-detail-row-$rowId')),
      300,
      scrollable: find.byType(Scrollable).first,
    );
  }

  testWidgets('paid is the actual payment; the reduction is its own line', (
    tester,
  ) async {
    await store.put(
      'purchase',
      'p1',
      purchaseBody(
        title: 'Coat',
        rows: [rowBody('r1', 600000, due: '2026-01-20')],
        events: [
          eventBody('e1', 'r1', 'payment', '2026-01-10', amount: 200000),
          eventBody('e2', 'r1', 'reduction', '2026-01-11', amount: 100000),
        ],
      ),
    );
    await tester.pumpWidget(
      app(
        InstallmentDetailPage(
          store: store,
          kind: 'purchase',
          id: 'p1',
          now: DateTime(2026, 1, 15),
        ),
      ),
    );
    await settle(tester);
    await showRow(tester, 'r1');
    // What was actually paid, and the adjustment said separately.
    expect(find.textContaining('Paid: 20,000'), findsOneWidget);
    expect(find.textContaining('Reduced: 10,000'), findsOneWidget);
    // The reduction is not inside «Paid».
    expect(find.textContaining('Paid: 30,000'), findsNothing);
  });

  testWidgets('a row closed only by a reduction says reduced, not paid', (
    tester,
  ) async {
    await store.put(
      'purchase',
      'p1',
      purchaseBody(
        title: 'Coat',
        rows: [rowBody('r1', 600000, due: '2026-01-20')],
        events: [
          eventBody('e1', 'r1', 'reduction', '2026-01-10', amount: 600000),
        ],
      ),
    );
    await tester.pumpWidget(
      app(
        InstallmentDetailPage(
          store: store,
          kind: 'purchase',
          id: 'p1',
          now: DateTime(2026, 1, 15),
        ),
      ),
    );
    await settle(tester);
    await showRow(tester, 'r1');
    expect(find.textContaining('Reduced: 60,000'), findsOneWidget);
    expect(find.text('Reduced'), findsOneWidget);
    expect(find.text('Paid'), findsNothing);
    expect(find.textContaining('Paid:'), findsNothing);
  });

  testWidgets('a row paid only in money keeps one paid figure', (tester) async {
    await store.put(
      'purchase',
      'p1',
      purchaseBody(
        title: 'Coat',
        rows: [rowBody('r1', 600000, due: '2026-01-20')],
        events: [
          eventBody('e1', 'r1', 'payment', '2026-01-10', amount: 200000),
        ],
      ),
    );
    await tester.pumpWidget(
      app(
        InstallmentDetailPage(
          store: store,
          kind: 'purchase',
          id: 'p1',
          now: DateTime(2026, 1, 15),
        ),
      ),
    );
    await settle(tester);
    await showRow(tester, 'r1');
    expect(find.textContaining('Paid: 20,000'), findsOneWidget);
    expect(find.textContaining('Reduced:'), findsNothing);
  });
}
