import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nex_client/modules/installments/detail.dart';
import 'package:nex_client/modules/installments/home.dart';
import 'package:nex_client/modules/installments/model.dart';
import 'package:nex_client/modules/installments/payment_sheet.dart';
import 'package:nex_client/modules/installments/strings.dart';
import 'package:nex_client/modules/installments/widgets.dart';
import 'package:nex_client/modules/module_api.dart';

import '../../support/nex_harness.dart';
import 'fixtures.dart';

/// The purchase view, the payment path from the dashboard, a corrected
/// payment and the purchases a statement includes.
void main() {
  late NexTestHarness h;
  late NexModuleStore store;

  setUp(() async {
    h = await NexTestHarness.create(name: 'inst_upgrade_');
    store = NexModuleStore(h.services, 'installments');
  });
  tearDown(() => h.dispose());

  Widget app(Widget home) => MaterialApp(
    localizationsDelegates: AppLocalizations.localizationsDelegates,
    supportedLocales: AppLocalizations.supportedLocales,
    home: home,
  );

  Future<void> settle(WidgetTester tester) async {
    await tester.pumpAndSettle();
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 80)),
    );
    await tester.pumpAndSettle();
  }

  Future<void> scrollSheetTo(
    WidgetTester tester,
    Finder target,
    Finder sheet,
  ) async {
    await tester.scrollUntilVisible(
      target,
      160,
      scrollable: find
          .descendant(of: sheet, matching: find.byType(Scrollable))
          .first,
    );
  }

  testWidgets('a pending payment does not lower the balance preview', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(480, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      app(
        Scaffold(
          body: PaymentSheet(
            remaining: BigInt.from(100000),
            available: BigInt.from(60000),
            unit: 'rial',
            today: DateTime(2026, 1, 15),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final preview = find.byKey(const ValueKey('payment-after'));
    String remainingLine(int balance) {
      final ctx = tester.element(preview);
      return installmentsStrings(ctx, 'paymentRemainingAfter', {
        'amount': instalmentMoney(ctx, BigInt.from(balance), 'rial'),
      });
    }

    expect(tester.widget<Text>(preview).data, remainingLine(40000));
    final pending = find.byKey(const ValueKey('payment-pending'));
    await tester.ensureVisible(pending);
    await tester.tap(pending);
    await tester.pumpAndSettle();
    expect(tester.widget<Text>(preview).data, remainingLine(100000));
  });

  testWidgets('the dashboard reads the same records as purchases', (
    tester,
  ) async {
    await store.put(
      'purchase',
      'p1',
      purchaseBody(
        title: 'Coat',
        total: 100000,
        rows: [rowBody('r1', 100000, due: '2026-02-01')],
      ),
    );
    await store.put(
      'purchase',
      'p2',
      purchaseBody(
        id: 'p2',
        title: 'Phone',
        total: 200000,
        rows: [rowBody('r2', 200000, due: '2026-01-20')],
      ),
    );
    await tester.pumpWidget(
      app(InstallmentsHome(store: store, now: DateTime(2026, 1, 15))),
    );
    await settle(tester);

    expect(find.byKey(const ValueKey('installments-view')), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('installments-view')));
    await settle(tester);

    expect(
      find.byKey(const ValueKey('installments-plan-purchase-p2')),
      findsOneWidget,
    );
    expect(find.text('By date'), findsOneWidget);

    final pay = find.byKey(const ValueKey('installments-plan-pay-r1'));
    await tester.scrollUntilVisible(
      pay.hitTestable(),
      150,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(pay.hitTestable());
    await settle(tester);
    expect(find.byType(PaymentSheet), findsOneWidget);
    expect(find.textContaining('Instalment 1 of 1'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('payment-full')));
    final save = find.byKey(const ValueKey('payment-save'));
    await scrollSheetTo(tester, save, find.byType(PaymentSheet));
    await tester.tap(save.hitTestable());
    await settle(tester);

    final record = InstalmentRecord.fromRecord(
      (await store.list('purchase')).firstWhere((row) => row.id == 'p1'),
    );
    expect(record.standing('r1', DateTime(2026, 1, 15)).remaining, BigInt.zero);
  });

  testWidgets('the oldest late payment is one tap from the top', (
    tester,
  ) async {
    await store.put(
      'purchase',
      'p1',
      purchaseBody(
        total: 100000,
        rows: [rowBody('r1', 100000, due: '2026-01-05')],
      ),
    );
    await tester.pumpWidget(
      app(InstallmentsHome(store: store, now: DateTime(2026, 1, 15))),
    );
    await settle(tester);
    final payOldest = find.byKey(const ValueKey('installments-overdue-pay'));
    expect(payOldest, findsOneWidget);
    await tester.tap(payOldest);
    await settle(tester);
    expect(find.byType(PaymentSheet), findsOneWidget);
    expect(find.textContaining('Instalment 1 of 1'), findsOneWidget);
  });

  testWidgets('a recorded payment is corrected without losing history', (
    tester,
  ) async {
    await store.put(
      'purchase',
      'p1',
      purchaseBody(
        rows: [rowBody('r1', 100000, due: '2026-02-01')],
        events: [eventBody('e1', 'r1', 'payment', '2026-01-10', amount: 40000)],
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
    final correct = find.byKey(const ValueKey('installments-correct-e1'));
    await tester.scrollUntilVisible(
      correct,
      250,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(correct);
    await settle(tester);
    expect(find.byType(PaymentSheet), findsOneWidget);
    expect(find.byKey(const ValueKey('payment-correct-hint')), findsOneWidget);

    final amount = find.descendant(
      of: find.byKey(const ValueKey('payment-amount')),
      matching: find.byType(TextField),
    );
    expect(tester.widget<TextField>(amount).controller!.text, '4,000');
    await tester.enterText(amount, '6,000');
    final save = find.byKey(const ValueKey('payment-save'));
    await scrollSheetTo(tester, save, find.byType(PaymentSheet));
    await tester.tap(save.hitTestable());
    await settle(tester);

    final record = InstalmentRecord.fromRecord(
      (await store.list('purchase')).single,
    );
    expect(
      record.standing('r1', DateTime(2026, 1, 15)).remaining,
      BigInt.from(40000),
    );
    final old = record.events.firstWhere((event) => event.id == 'e1');
    expect(old.voided, isTrue);
    expect(old.amountRial, BigInt.from(40000));
    expect(record.events.last.kind, 'payment');
    expect(record.events.last.amountRial, BigInt.from(60000));
  });

  testWidgets('a statement opens the purchases it includes', (tester) async {
    await store.put(
      'purchase',
      'p2',
      purchaseBody(
        id: 'p2',
        title: 'Linked coat',
        total: 100000,
        rows: [rowBody('r1', 100000, due: '2026-02-01')],
      ),
    );
    await store.put(
      'statement',
      's1',
      statementBody(
        linkedPurchaseIds: ['p2'],
        rows: [rowBody('sr1', 250000, due: '2026-01-25')],
      ),
    );
    await tester.pumpWidget(
      app(
        InstallmentDetailPage(
          store: store,
          kind: 'statement',
          id: 's1',
          now: DateTime(2026, 1, 15),
        ),
      ),
    );
    await settle(tester);
    final linked = find.byKey(const ValueKey('installments-linked-p2'));
    await tester.scrollUntilVisible(
      linked,
      250,
      scrollable: find.byType(Scrollable).first,
    );
    expect(linked, findsOneWidget);
    await tester.tap(linked);
    await settle(tester);
    expect(find.text('Linked coat'), findsWidgets);
  });
}
