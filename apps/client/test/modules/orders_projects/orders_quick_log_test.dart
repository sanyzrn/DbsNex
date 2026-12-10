import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nex_client/modules/module_api.dart';
import 'package:nex_client/modules/orders_projects/module.dart';

import '../../support/nex_harness.dart';
import '../../support/notebook_test_flows.dart';
import '../../support/text_input.dart' show enterNexText;

/// The quick actions of an order (2.9.18): a payment or a cost logged in
/// one tap from the money story itself — a row written through the form's
/// own fields, so the card, the invoice and the record can never disagree
/// about what was logged.
void main() {
  late NexTestHarness harness;
  late NexModuleStore store;

  setUp(() async {
    harness = await NexTestHarness.create(name: 'orders_quick_');
    await harness.preferences.setModuleOn('orders_projects', true);
    store = NexModuleStore(harness.services, 'orders_projects');
  });
  tearDown(() => harness.dispose());

  Future<void> openEditor(WidgetTester tester, String pageId) async {
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: const OrdersProjectsModule().screen(store),
      ),
    );
    await settleNotebook(tester);
    await tester.tap(
      find.byKey(const ValueKey('notebook-template-order_intake')),
    );
    await settleNotebook(tester);
    final page = find.byKey(ValueKey('notebook-page-$pageId'));
    await tester.ensureVisible(page);
    await tester.tap(page);
    await settleNotebook(tester);
  }

  testWidgets('a payment logged in one tap lands in the record’s rows', (
    tester,
  ) async {
    await tester.runAsync(() async {
      await store.put('page', 'o1', {
        'template': 'order_intake',
        'number': '42',
        'date': '2026-12-06',
        'totalRial': 1000000,
        'depositRial': 200000,
        'status': 'working',
      });
    });
    await openEditor(tester, 'o1');

    // The money story offers the quick action beside the numbers it is
    // about, and the balance it states is the one before the tap: a total
    // of 1,000,000 rial with 200,000 paid as a deposit leaves 800,000.
    expect(find.text('80,000 toman'), findsOneWidget);
    final log = find.byKey(const ValueKey('notebook-log-payment'));
    await tester.ensureVisible(log);
    await tester.tap(log);
    await settleNotebook(tester);

    await enterNexText(
      tester,
      find.byKey(const ValueKey('notebook-quick-log-amountRial')),
      '250000',
    );
    await tester.tap(find.byKey(const ValueKey('notebook-quick-log-save')));
    await settleNotebook(tester);

    // The card follows the form live: the payment is counted, the balance
    // is the one the new row leaves — 450,000 paid, 550,000 still open.
    expect(find.text('45,000 toman'), findsOneWidget);
    expect(find.text('55,000 toman'), findsOneWidget);

    final save = find.byKey(const ValueKey('notebook-save'));
    await scrollNotebook(tester, save);
    await tester.tap(save);
    await settleNotebook(tester);
    final saved = await tester.runAsync(() => store.get('page', 'o1'));
    final payments = notebookRows(saved!['payments']);
    expect(payments, hasLength(1));
    expect(payments.single['amountRial'], 250000);
    final today = DateTime.now();
    expect(
      notebookDay(payments.single['date']),
      DateTime(today.year, today.month, today.day),
    );
  });

  testWidgets('a cost logged in one tap lands in the repair’s parts', (
    tester,
  ) async {
    await tester.runAsync(() async {
      await store.put('page', 'r1', {
        'template': 'repairs',
        'device': 'Curler 3000',
        'date': '2026-12-06',
        'amountRial': 500000,
        'depositRial': 100000,
        'status': 'received',
      });
    });
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: const OrdersProjectsModule().screen(store),
      ),
    );
    await settleNotebook(tester);
    await tester.tap(find.byKey(const ValueKey('notebook-template-repairs')));
    await settleNotebook(tester);
    final page = find.byKey(const ValueKey('notebook-page-r1'));
    await tester.ensureVisible(page);
    await tester.tap(page);
    await settleNotebook(tester);

    final log = find.byKey(const ValueKey('notebook-log-cost'));
    await tester.ensureVisible(log);
    await tester.tap(log);
    await settleNotebook(tester);
    await enterNexText(
      tester,
      find.byKey(const ValueKey('notebook-quick-log-amountRial')),
      '150000',
    );
    await enterNexText(
      tester,
      find.byKey(const ValueKey('notebook-quick-log-description')),
      'Heating element',
    );
    await tester.tap(find.byKey(const ValueKey('notebook-quick-log-save')));
    await settleNotebook(tester);

    final save = find.byKey(const ValueKey('notebook-save'));
    await scrollNotebook(tester, save);
    await tester.tap(save);
    await settleNotebook(tester);
    final saved = await tester.runAsync(() => store.get('page', 'r1'));
    final parts = notebookRows(saved!['parts']);
    expect(parts, hasLength(1));
    expect(parts.single['description'], 'Heating element');
    expect(parts.single['amountRial'], 150000);
  });

  testWidgets('an amount is required, and the sheet says so', (tester) async {
    await tester.runAsync(() async {
      await store.put('page', 'o2', {
        'template': 'order_intake',
        'number': '43',
        'date': '2026-12-06',
        'totalRial': 100000,
        'status': 'working',
      });
    });
    await openEditor(tester, 'o2');
    final log = find.byKey(const ValueKey('notebook-log-payment'));
    await tester.ensureVisible(log);
    await tester.tap(log);
    await settleNotebook(tester);
    await tester.tap(find.byKey(const ValueKey('notebook-quick-log-save')));
    await settleNotebook(tester);
    expect(
      find.byKey(const ValueKey('notebook-quick-log-invalid')),
      findsOneWidget,
    );
    // Nothing was written to the form.
    await tester.tap(find.byKey(const ValueKey('notebook-quick-log-cancel')));
    await settleNotebook(tester);
    final save = find.byKey(const ValueKey('notebook-save'));
    await scrollNotebook(tester, save);
    await tester.tap(save);
    await settleNotebook(tester);
    final saved = await tester.runAsync(() => store.get('page', 'o2'));
    expect(notebookRows(saved!['payments']), isEmpty);
  });
}
