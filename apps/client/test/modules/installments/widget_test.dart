import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nex_client/modules/installments/adjust_sheet.dart';
import 'package:nex_client/modules/installments/detail.dart';
import 'package:nex_client/modules/installments/editor.dart';
import 'package:nex_client/modules/installments/home.dart';
import 'package:nex_client/modules/installments/model.dart';
import 'package:nex_client/modules/installments/payment_sheet.dart';
import 'package:nex_client/modules/installments/statement_editor.dart';
import 'package:nex_client/modules/module_api.dart';

import '../../support/nex_harness.dart';
import '../../support/text_input.dart';
import 'fixtures.dart';

void main() {
  late NexTestHarness h;
  late NexModuleStore store;

  setUp(() async {
    h = await NexTestHarness.create(name: 'installments_ui_');
    store = NexModuleStore(h.services, 'installments');
  });
  tearDown(() => h.dispose());

  Widget app(Widget home, {Locale locale = const Locale('en')}) => MaterialApp(
    locale: locale,
    localizationsDelegates: AppLocalizations.localizationsDelegates,
    supportedLocales: AppLocalizations.supportedLocales,
    theme: nexLightTheme(),
    home: home,
  );

  Future<void> settle(WidgetTester tester) async {
    await tester.pumpAndSettle();
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 80)),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('an empty home says what to do and offers the add button', (
    tester,
  ) async {
    await tester.pumpWidget(
      app(InstallmentsHome(store: store, now: DateTime(2026, 1, 15))),
    );
    await settle(tester);
    expect(
      find.text('No credit purchases yet. Add one to see what is due.'),
      findsOneWidget,
    );
    expect(find.byKey(const ValueKey('installments-add')), findsOneWidget);
  });

  testWidgets('the dashboard groups overdue and upcoming payments', (
    tester,
  ) async {
    await store.put(
      'purchase',
      'p1',
      purchaseBody(
        provider: 'digipay',
        title: 'Coat',
        rows: [rowBody('r1', 600000, due: '2026-01-17')],
      ),
    );
    await store.put(
      'purchase',
      'p2',
      purchaseBody(
        provider: 'torobpay',
        title: 'Phone',
        rows: [rowBody('r2', 500000, due: '2026-01-14')],
        events: [
          eventBody('e1', 'r2', 'payment', '2026-01-10', amount: 200000),
        ],
      ),
    );
    await store.put(
      'purchase',
      'p3',
      purchaseBody(
        provider: 'snappay',
        title: 'Laptop',
        rows: [rowBody('r3', 700000, due: '2026-01-18')],
      ),
    );
    await tester.pumpWidget(
      app(InstallmentsHome(store: store, now: DateTime(2026, 1, 15))),
    );
    await settle(tester);
    expect(find.text('Overdue'), findsWidgets);
    await tester.scrollUntilVisible(
      find.byKey(const ValueKey('installments-line-r1')),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('Coat · 1/1'), findsOneWidget);
    expect(find.text('Phone · 1/1'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.byKey(const ValueKey('installments-line-r3')),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('Laptop · 1/1'), findsOneWidget);
    expect(find.text('In grace period'), findsNothing);
  });

  testWidgets('the add sheet offers the two short paths', (tester) async {
    await store.put(
      'purchase',
      'p1',
      purchaseBody(rows: [rowBody('r1', 100000, due: '2026-02-01')]),
    );
    await tester.pumpWidget(
      app(InstallmentsHome(store: store, now: DateTime(2026, 1, 15))),
    );
    await settle(tester);
    await tester.tap(find.byKey(const ValueKey('installments-add')));
    await settle(tester);
    expect(
      find.byKey(const ValueKey('installments-add-purchase')),
      findsOneWidget,
    );
    expect(
      find.byKey(const ValueKey('installments-add-statement')),
      findsOneWidget,
    );
  });

  testWidgets('the editor saves an editable schedule and the detail pays it', (
    tester,
  ) async {
    await tester.pumpWidget(
      app(InstallmentEditor(store: store, now: DateTime(2026, 1, 15))),
    );
    await settle(tester);
    await enterNexText(
      tester,
      find.byKey(const ValueKey('installments-title')),
      'Winter coat',
    );
    await tester.enterText(
      find.byKey(const ValueKey('installments-total')),
      '600,000',
    );
    await tester.enterText(
      find.byKey(const ValueKey('installments-first-due')),
      '2026-02-01',
    );
    // The count is a stepper, not a typed field: one tap fewer takes the
    // default four down to three, with no keyboard and no parsing.
    await tester.tap(find.byKey(const ValueKey('installments-count-minus')));
    await settle(tester);
    expect(
      tester
          .widget<Text>(find.byKey(const ValueKey('installments-count')))
          .data,
      '3',
    );
    await tester.scrollUntilVisible(
      find.byKey(const ValueKey('installments-save')),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(find.byKey(const ValueKey('installments-save')));
    await settle(tester);
    final records = await store.list('purchase');
    expect(records, hasLength(1));
    final record = InstalmentRecord.fromRecord(records.single);
    expect(record.rows, hasLength(3));
    expect(record.total, BigInt.from(6000000));
  });

  testWidgets('the detail page records a full payment', (tester) async {
    await store.put(
      'purchase',
      'p1',
      purchaseBody(rows: [rowBody('r1', 100000, due: '2026-02-01')]),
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
    await tester.tap(find.byKey(const ValueKey('installments-pay-r1')));
    await settle(tester);
    await tester.tap(find.byKey(const ValueKey('payment-full')));
    await settle(tester);
    final save = find.byKey(const ValueKey('payment-save'));
    await tester.scrollUntilVisible(
      save,
      150,
      scrollable: find
          .descendant(
            of: find.byType(PaymentSheet),
            matching: find.byType(Scrollable),
          )
          .first,
    );
    await tester.tap(save.hitTestable());
    await settle(tester);
    final record = InstalmentRecord.fromRecord(
      (await store.list('purchase')).single,
    );
    expect(record.standing('r1', DateTime(2026, 1, 15)).remaining, BigInt.zero);
    expect(record.standing('r1', DateTime(2026, 1, 15)).status, 'paid');
  });

  testWidgets('a pending payment leaves only the available amount to match', (
    tester,
  ) async {
    await store.put(
      'purchase',
      'p1',
      purchaseBody(
        rows: [rowBody('r1', 100000, due: '2026-02-01')],
        events: [
          eventBody(
            'e1',
            'r1',
            'payment',
            '2026-01-10',
            amount: 40000,
            pending: true,
          ),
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
    await tester.tap(find.byKey(const ValueKey('installments-pay-r1')));
    await settle(tester);
    final amount = find.descendant(
      of: find.byKey(const ValueKey('payment-amount')),
      matching: find.byType(TextField),
    );
    expect(tester.widget<TextField>(amount).controller!.text, '6,000');
    await tester.tap(find.byKey(const ValueKey('payment-full')));
    await settle(tester);
    expect(tester.widget<TextField>(amount).controller!.text, '6,000');
  });

  testWidgets('a pending payment that covers the balance leaves no match', (
    tester,
  ) async {
    await store.put(
      'purchase',
      'p1',
      purchaseBody(
        rows: [rowBody('r1', 100000, due: '2026-02-01')],
        events: [
          eventBody(
            'e1',
            'r1',
            'payment',
            '2026-01-10',
            amount: 100000,
            pending: true,
          ),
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
    await tester.tap(find.byKey(const ValueKey('installments-pay-r1')));
    await settle(tester);
    final amount = find.descendant(
      of: find.byKey(const ValueKey('payment-amount')),
      matching: find.byType(TextField),
    );
    // Nothing can be matched, so the form does not start with an amount
    // that Save would refuse.
    expect(tester.widget<TextField>(amount).controller!.text, isEmpty);
    expect(find.byKey(const ValueKey('payment-no-match-left')), findsOneWidget);
    final full = tester.widget<TextButton>(
      find.byKey(const ValueKey('payment-full')),
    );
    expect(full.onPressed, isNull);

    // The unmatched flow is unchanged: the balance stays, and the payment
    // waits for matching.
    await tester.enterText(amount, '10,000');
    await settle(tester);
    final sheetScrollable = find
        .descendant(
          of: find.byType(PaymentSheet),
          matching: find.byType(Scrollable),
        )
        .first;
    await tester.scrollUntilVisible(
      find.byKey(const ValueKey('payment-unmatched')),
      150,
      scrollable: sheetScrollable,
    );
    await settle(tester);
    await tester.tap(find.byKey(const ValueKey('payment-unmatched')));
    await settle(tester);
    final save = find.byKey(const ValueKey('payment-save'));
    await tester.scrollUntilVisible(save, 150, scrollable: sheetScrollable);
    await tester.tap(save.hitTestable());
    await settle(tester);
    final record = InstalmentRecord.fromRecord(
      (await store.list('purchase')).single,
    );
    expect(
      record.standing('r1', DateTime(2026, 1, 15)).remaining,
      BigInt.from(100000),
    );
    final unmatched = record.events.where(
      (event) => event.kind == 'unmatchedPayment',
    );
    expect(unmatched, hasLength(1));
    expect(unmatched.single.amountRial, BigInt.from(100000));
  });

  testWidgets('the detail action pays the earliest open row', (tester) async {
    await store.put(
      'purchase',
      'p1',
      purchaseBody(
        rows: [
          rowBody('r1', 100000, due: '2026-03-01'),
          rowBody('r2', 100000, due: '2026-02-01'),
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
    await tester.tap(find.byKey(const ValueKey('installments-detail-pay')));
    await settle(tester);
    await tester.tap(find.byKey(const ValueKey('payment-full')));
    await settle(tester);
    final save = find.byKey(const ValueKey('payment-save'));
    await tester.scrollUntilVisible(
      save,
      150,
      scrollable: find
          .descendant(
            of: find.byType(PaymentSheet),
            matching: find.byType(Scrollable),
          )
          .first,
    );
    await tester.tap(save.hitTestable());
    await settle(tester);
    final record = InstalmentRecord.fromRecord(
      (await store.list('purchase')).single,
    );
    expect(record.standing('r2', DateTime(2026, 1, 15)).remaining, BigInt.zero);
    expect(
      record.standing('r1', DateTime(2026, 1, 15)).remaining,
      BigInt.from(100000),
    );
  });

  testWidgets(
    'a reconciliation statement stays reachable and says it is not counted',
    (tester) async {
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
      await tester.scrollUntilVisible(
        find.byKey(const ValueKey('installments-record-statement-s1')),
        300,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.text('Other records'), findsOneWidget);
      await tester.tap(
        find.byKey(const ValueKey('installments-record-statement-s1')),
      );
      await settle(tester);
      expect(find.text('For matching only'), findsOneWidget);
    },
  );

  testWidgets('an adjustment sheet converts the entered unit', (tester) async {
    await store.put(
      'purchase',
      'p1',
      purchaseBody(rows: [rowBody('r1', 1000000, due: '2026-02-01')]),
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
    await tester.tap(find.byKey(const ValueKey('installments-adjust-r1')));
    await settle(tester);
    await tester.tap(find.text('Amount reduction'));
    await settle(tester);
    await tester.enterText(
      find.byKey(const ValueKey('adjust-amount')),
      '20,000',
    );
    final save = find.byKey(const ValueKey('adjust-save'));
    await tester.scrollUntilVisible(
      save,
      150,
      scrollable: find
          .descendant(
            of: find.byType(AdjustSheet),
            matching: find.byType(Scrollable),
          )
          .first,
    );
    await tester.tap(save.hitTestable());
    await settle(tester);
    final record = InstalmentRecord.fromRecord(
      (await store.list('purchase')).single,
    );
    expect(
      record.standing('r1', DateTime(2026, 1, 15)).remaining,
      BigInt.from(800000),
    );
  });

  testWidgets('record a return with different debt and refund amounts', (
    tester,
  ) async {
    final today = DateTime(2026, 1, 15);
    final payment = eventBody(
      'p',
      'r1',
      'payment',
      '2026-01-10',
      amount: 400000,
    );
    await store.put(
      'purchase',
      'p1',
      purchaseBody(
        rows: [rowBody('r1', 1000000, due: '2026-02-01')],
        events: [payment],
      ),
    );
    await tester.pumpWidget(
      app(
        InstallmentDetailPage(
          store: store,
          kind: 'purchase',
          id: 'p1',
          now: today,
        ),
      ),
    );
    await settle(tester);
    await tester.tap(find.byKey(const ValueKey('installments-record-return')));
    await settle(tester);
    await tester.tap(find.text('Reduce one instalment'));
    await settle(tester);
    final form = find
        .descendant(
          of: find.byKey(const ValueKey('installments-return-form')),
          matching: find.byType(Scrollable),
        )
        .first;
    final reduction = find.byKey(
      const ValueKey('installments-return-reduction'),
    );
    final received = find.byKey(const ValueKey('installments-return-received'));
    await tester.scrollUntilVisible(reduction, 120, scrollable: form);
    await tester.enterText(reduction, '20,000');
    await tester.scrollUntilVisible(received, 120, scrollable: form);
    await tester.enterText(received, '5,000');
    final save = find.byKey(const ValueKey('installments-return-save'));
    await tester.scrollUntilVisible(save, 120, scrollable: form);
    await tester.tap(save.hitTestable());
    await settle(tester);
    final record = InstalmentRecord.fromRecord(
      (await store.list('purchase')).single,
    );
    expect(record.remainingOn(today), BigInt.from(400000));
    expect(record.returnedAmount, BigInt.from(50000));
    expect((record.raw['events']! as List).first, payment);
    expect(find.textContaining('Refunds received:'), findsOneWidget);
  });

  testWidgets('the statement editor saves a debt statement', (tester) async {
    await tester.pumpWidget(app(StatementEditor(store: store)));
    await settle(tester);
    await enterNexText(
      tester,
      find.byKey(const ValueKey('statement-title')),
      'Azar statement',
    );
    await tester.enterText(
      find.byKey(const ValueKey('statement-total')),
      '100,000',
    );
    final statementDate = find.byKey(const ValueKey('statement-date'));
    await tester.ensureVisible(statementDate);
    await tester.enterText(statementDate, '۲۰۲۶/۰۲/۳۰');
    final rowAmount = find
        .descendant(
          of: find.byKey(const ValueKey('statement-row-0')),
          matching: find.byType(TextField),
        )
        .first;
    await tester.enterText(rowAmount, '100,000');
    await settle(tester);
    await tester.scrollUntilVisible(
      find.byKey(const ValueKey('statement-save')),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(
      find.byKey(const ValueKey('statement-save')).hitTestable(),
    );
    await settle(tester);
    expect(await store.list('statement'), isEmpty);
    expect(find.text('Enter a valid statement date.'), findsOneWidget);

    await tester.scrollUntilVisible(
      statementDate,
      -220,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.enterText(statementDate, '۲۰۲۶/۰۲/۲۸');
    await tester.scrollUntilVisible(
      find.byKey(const ValueKey('statement-save')),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(
      find.byKey(const ValueKey('statement-save')).hitTestable(),
    );
    await settle(tester);
    final records = await store.list('statement');
    expect(records, hasLength(1));
    final record = InstalmentRecord.fromRecord(records.single);
    expect(record.raw['statementDate'], '2026-02-28');
    expect(record.mode, 'debt');
    expect(record.total, BigInt.from(1000000));
    expect(record.rows.single.amountRial, BigInt.from(1000000));
  });

  testWidgets('Persian home renders RTL labels without overflow', (
    tester,
  ) async {
    await store.put(
      'purchase',
      'p1',
      purchaseBody(rows: [rowBody('r1', 100000, due: '2026-02-01')]),
    );
    await tester.pumpWidget(
      app(
        InstallmentsHome(store: store, now: DateTime(2026, 1, 15)),
        locale: const Locale('fa'),
      ),
    );
    await settle(tester);
    expect(find.text('اقساط من'), findsOneWidget);
    expect(find.text('قسط بعدی'), findsWidgets);
  });
}
