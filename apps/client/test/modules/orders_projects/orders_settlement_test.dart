import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nex_client/l10n/app_localizations.dart';
import 'package:nex_client/modules/module_api.dart';
import 'package:nex_client/modules/orders_projects/module.dart';

import '../../support/nex_harness.dart';
import '../../support/notebook_test_flows.dart'
    show enterNotebook, scrollNotebook, settleNotebook;

/// The journey of a partially paid order: find it in the list, understand
/// what was paid and what is left, edit it, save, reopen. The settlement card
/// has to tell that story once, live from the form, and the money logic has
/// to come back exactly as it went in.
void main() {
  final en = lookupAppLocalizations(const Locale('en'));
  final fa = lookupAppLocalizations(const Locale('fa'));
  String tomanEn(BigInt rial) => nexTomanText(rial, en);
  String tomanFa(BigInt rial) => nexTomanText(rial, fa);

  const partial = <String, Object?>{
    'template': 'order_intake',
    'number': '1042',
    'person': {'name': 'Sara'},
    'date': '2026-12-06',
    'items': [
      {'item': 'Custom cake', 'quantity': 1, 'priceRial': 10000000},
      {'item': 'Gift box', 'quantity': 1, 'priceRial': 2000000},
    ],
    'depositRial': 4000000,
    'payments': [
      {'date': '2026-12-07', 'amountRial': 2000000, 'note': 'card'},
    ],
    'status': 'working',
  };

  group('the settlement of a record, from the stored sums alone', () {
    test('a partially paid order counts its pieces', () {
      final settlement = notebookOrderSettlement(partial);
      expect(settlement.state, NotebookOrderState.partial);
      expect(settlement.total, BigInt.from(12000000));
      expect(settlement.paid, BigInt.from(6000000));
      expect(settlement.balance, BigInt.from(6000000));
      expect(settlement.deposit, BigInt.from(4000000));
      expect(settlement.paymentRows, 1);
      expect(settlement.paymentsSum, BigInt.from(2000000));
      expect(settlement.itemRows, 2);
      expect(settlement.manualTotal, isFalse);
    });

    test('nothing recorded as paid is a state, not a balance of the total', () {
      expect(
        notebookOrderSettlement({'totalRial': 10000000}).state,
        NotebookOrderState.unpaid,
      );
      // A deposit recorded as zero still says nothing was paid.
      expect(
        notebookOrderSettlement({'totalRial': 10000000, 'depositRial': 0})
            .state,
        NotebookOrderState.unpaid,
      );
    });

    test('a full payment settles and an excess says overpaid', () {
      expect(
        notebookOrderSettlement({
          'totalRial': 10000000,
          'depositRial': 5000000,
          'payments': [
            {'amountRial': 5000000},
          ],
        }).state,
        NotebookOrderState.settled,
      );
      final overpaid = notebookOrderSettlement({
        'totalRial': 2000000,
        'depositRial': 3000000,
      });
      expect(overpaid.state, NotebookOrderState.overpaid);
      expect(overpaid.balance, BigInt.from(-1000000));
    });

    test('a manual total stands in for unpriceable items', () {
      final manual = notebookOrderSettlement({
        'items': [
          {'item': 'Cake'},
        ],
        'totalRial': 3000000,
        'depositRial': 1000000,
      });
      expect(manual.total, BigInt.from(3000000));
      expect(manual.manualTotal, isTrue);
      expect(manual.state, NotebookOrderState.partial);
      // The same items without one are the reason, not a smaller number.
      expect(
        notebookOrderSettlement({
          'items': [
            {'item': 'Cake'},
          ],
        }).state,
        NotebookOrderState.itemsUnpriced,
      );
    });

    test('an agreed amount is the total where nothing else prices it', () {
      // Tailoring / confectionery shape: `amountRial` is the agreed total
      // and the deposit is the only paid piece. It fills in last, so a
      // manual total or a priced item list still stands in front of it.
      final agreed = notebookOrderSettlement({
        'amountRial': 8000000,
        'depositRial': 3000000,
      });
      expect(agreed.state, NotebookOrderState.partial);
      expect(agreed.total, BigInt.from(8000000));
      expect(agreed.paid, BigInt.from(3000000));
      expect(agreed.balance, BigInt.from(5000000));
      expect(agreed.manualTotal, isFalse);
      expect(agreed.amountTotal, isTrue);

      final manual = notebookOrderSettlement({
        'amountRial': 8000000,
        'totalRial': 9000000,
        'depositRial': 3000000,
      });
      expect(manual.total, BigInt.from(9000000));
      expect(manual.amountTotal, isFalse);

      final items = notebookOrderSettlement({
        'amountRial': 8000000,
        'items': [
          {'quantity': 2, 'priceRial': 2000000},
        ],
        'depositRial': 1000000,
      });
      expect(items.total, BigInt.from(4000000));
      expect(items.amountTotal, isFalse);
    });

    test('a payment row without an amount is unfinished, and says so', () {
      final awaiting = notebookOrderSettlement({
        'totalRial': 1000000,
        'depositRial': 200000,
        'payments': [
          {'note': 'card'},
        ],
      });
      expect(awaiting.state, NotebookOrderState.awaitingAmount);
      expect(awaiting.paymentsSum, isNull);
      expect(awaiting.paid, isNull);
      expect(notebookOrderSettlement({}).state, NotebookOrderState.noTotal);
    });
  });

  group('the journey of a partially paid order', () {
    late NexTestHarness harness;
    setUp(() async {
      harness = await NexTestHarness.create(name: 'orders_settlement_');
    });
    tearDown(() => harness.dispose());

    Future<void> openOrderIntake(
      WidgetTester tester,
      OrdersProjectsModule module,
      NexModuleStore store, {
      String language = 'en',
      Size size = const Size(720, 1280),
    }) async {
      await tester.pumpWidget(
        MaterialApp(
          locale: Locale(language),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: module.screen(store),
        ),
      );
      await settleNotebook(tester);
      await tester.tap(
        find.byKey(const ValueKey('notebook-template-order_intake')),
      );
      await settleNotebook(tester);
    }

    Future<void> openTemplate(
      WidgetTester tester,
      OrdersProjectsModule module,
      NexModuleStore store,
      String templateKey, {
      String language = 'en',
    }) async {
      await tester.pumpWidget(
        MaterialApp(
          locale: Locale(language),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: module.screen(store),
        ),
      );
      await settleNotebook(tester);
      await tester.tap(find.byKey(ValueKey('notebook-template-$templateKey')));
      await settleNotebook(tester);
    }

    testWidgets('shelf counts orders owed even without a recorded payment', (
      tester,
    ) async {
      const module = OrdersProjectsModule();
      final store = NexModuleStore(harness.services, module.id);
      const records = <String, Map<String, Object?>>{
        'unpaid': {},
        'explicit-zero': {'depositRial': 0},
        'partial': {'depositRial': 1000000},
        'paid': {'depositRial': 2000000},
        'overpaid': {'depositRial': 3000000},
        'free': {'totalRial': 0},
        'missing-total': {'totalRial': null},
        'invalid-payment': {
          'payments': [
            {'note': 'Missing amount'},
          ],
        },
        'archived': {'archived': true},
        'other-template': {'template': 'tailoring'},
      };
      for (final entry in records.entries) {
        await store.put('page', entry.key, {
          'template': 'order_intake',
          'totalRial': 2000000,
          ...entry.value,
        });
      }
      await tester.pumpWidget(
        MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: module.screen(store),
        ),
      );
      await settleNotebook(tester);

      final tile = find.byKey(const ValueKey('notebook-template-order_intake'));
      expect(
        find.descendant(of: tile, matching: find.textContaining('3 open')),
        findsOneWidget,
      );
    });

    testWidgets('the card tells the whole story where the record opens', (
      tester,
    ) async {
      const module = OrdersProjectsModule();
      final store = NexModuleStore(harness.services, module.id);
      await store.put('page', 'a', partial);
      await openOrderIntake(tester, module, store);

      // The row carries the open balance, marked as the thing to find.
      expect(
        find.text('Balance ${tomanEn(BigInt.from(6000000))}'),
        findsOneWidget,
      );
      await tester.tap(find.byKey(const ValueKey('notebook-page-a')));
      await settleNotebook(tester);

      // One card, where the record opens — and no static recap behind it.
      expect(
        find.byKey(const ValueKey('notebook-order-settlement')),
        findsOneWidget,
      );
      expect(find.byKey(const ValueKey('notebook-recap-orders')), findsNothing);
      expect(find.text('Partially paid'), findsOneWidget);
      expect(find.text('Total'), findsOneWidget);
      expect(find.text('Paid'), findsOneWidget);
      expect(find.text('Balance'), findsOneWidget);
      expect(find.text(tomanEn(BigInt.from(12000000))), findsOneWidget);
      // Paid and balance, and nothing else: the footnote that repeated the
      // same two numbers at the end of the form is gone.
      expect(find.text(tomanEn(BigInt.from(6000000))), findsNWidgets(2));
      expect(find.textContaining('Order total ·'), findsNothing);
      expect(find.text('Counted from 2 items'), findsOneWidget);
      expect(
        find.textContaining(
          'Deposit ${tomanEn(BigInt.from(4000000))} · '
          '1 payment ${tomanEn(BigInt.from(2000000))}',
        ),
        findsOneWidget,
      );
      expect(find.text('Edit payments'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('edit, save and reopen: one record, the right amounts', (
      tester,
    ) async {
      const module = OrdersProjectsModule();
      final store = NexModuleStore(harness.services, module.id);
      await store.put('page', 'a', partial);
      await openOrderIntake(tester, module, store);
      await tester.tap(find.byKey(const ValueKey('notebook-page-a')));
      await settleNotebook(tester);

      // The card's promise: the fields it is talking about are one tap away.
      // The details finish opening, then the form lands on the payment rows.
      await tester.tap(find.byKey(const ValueKey('notebook-order-settlement')));
      await settleNotebook(tester);
      await tester.pump(const Duration(milliseconds: 500));
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey('notebook-field-payments')),
        findsOneWidget,
      );
      final paymentsRect = tester.getRect(
        find.byKey(const ValueKey('notebook-field-payments')),
      );
      expect(paymentsRect.top, lessThan(400), reason: 'scrolled into view');

      // Record one more payment.
      await scrollNotebook(
        tester,
        find.byKey(const ValueKey('notebook-add-payments')),
      );
      await tester.tap(find.byKey(const ValueKey('notebook-add-payments')));
      await settleNotebook(tester);
      // An unfinished payment row says so, before it says anything else.
      expect(find.text('Incomplete payment'), findsOneWidget);
      await enterNotebook(tester, 'payments.1.date', '2026-12-08');
      await enterNotebook(tester, 'payments.1.amountRial', '1000000');
      await settleNotebook(tester);
      expect(find.text('Partially paid'), findsOneWidget);

      // The card follows the form: paid 700,000, balance 500,000 — and the
      // numbers from before saving are not still on the screen.
      expect(find.text(tomanEn(BigInt.from(7000000))), findsOneWidget);
      expect(find.text(tomanEn(BigInt.from(5000000))), findsOneWidget);
      expect(find.text(tomanEn(BigInt.from(6000000))), findsNothing);

      final save = find.byKey(const ValueKey('notebook-save'));
      await scrollNotebook(tester, save);
      await tester.tap(save);
      await settleNotebook(tester);

      // Editing saved one record, not a second one.
      final records = await tester.runAsync(() => store.list('page'));
      expect(records, hasLength(1));
      final payments = notebookRows(records!.single.body['payments']);
      expect(payments, hasLength(2));
      expect(payments.last['amountRial'], 1000000);
      expect(records.single.body['number'], '1042');

      // Reopening tells the same story the card told before saving.
      await tester.tap(find.byKey(const ValueKey('notebook-page-a')));
      await settleNotebook(tester);
      expect(
        find.byKey(const ValueKey('notebook-order-settlement')),
        findsOneWidget,
      );
      expect(find.text(tomanEn(BigInt.from(5000000))), findsOneWidget);
      expect(find.text(tomanEn(BigInt.from(7000000))), findsOneWidget);
      expect(find.textContaining('2 payments'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('a list of orders reads as states, not arithmetic', (
      tester,
    ) async {
      const module = OrdersProjectsModule();
      final store = NexModuleStore(harness.services, module.id);
      await store.put('page', 'a', partial);
      await store.put('page', 'b', {
        ...partial,
        'number': '1043',
        'items': [
          {'item': 'Torte', 'quantity': 1, 'priceRial': 10000000},
        ],
        'depositRial': 5000000,
        'payments': [
          {'date': '2026-12-07', 'amountRial': 5000000},
        ],
      });
      await store.put('page', 'c', {
        ...partial,
        'number': '1044',
        'items': [
          {'item': 'Biscotti', 'quantity': 1, 'priceRial': 3000000},
        ],
        'depositRial': null,
        'payments': <Object?>[],
      });
      await store.put('page', 'd', {
        ...partial,
        'number': '1045',
        'items': [],
        'totalRial': 2000000,
        'depositRial': 3000000,
        'payments': [],
      });
      await openOrderIntake(tester, module, store);

      expect(
        find.text('Balance ${tomanEn(BigInt.from(6000000))}'),
        findsOneWidget,
      );
      expect(find.text('Paid in full'), findsOneWidget);
      expect(find.text('Not paid yet'), findsOneWidget);
      expect(
        find.text('Overpaid ${tomanEn(BigInt.from(1000000))}'),
        findsOneWidget,
      );
      // No order says its balance with a zero.
      expect(find.textContaining('Balance 0'), findsNothing);
      expect(tester.takeException(), isNull);
    });

    testWidgets('Persian, narrow, right to left: the card mirrors', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(360, 640);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      const module = OrdersProjectsModule();
      final store = NexModuleStore(harness.services, module.id);
      await store.put('page', 'a', partial);
      await openOrderIntake(tester, module, store, language: 'fa');
      await tester.tap(find.byKey(const ValueKey('notebook-page-a')));
      await settleNotebook(tester);

      expect(
        Directionality.of(
          tester.element(
            find.byKey(const ValueKey('notebook-order-settlement')),
          ),
        ),
        TextDirection.rtl,
      );
      expect(find.text('پرداخت و مانده'), findsOneWidget);
      expect(find.text('پرداخت جزئی'), findsOneWidget);
      expect(find.text('ویرایش پرداخت‌ها'), findsOneWidget);
      expect(find.text('از مجموع ۲ قلم'), findsOneWidget);
      expect(find.text(tomanFa(BigInt.from(12000000))), findsOneWidget);
      // Paid and balance — in Persian digits, in an RTL line.
      expect(find.text(tomanFa(BigInt.from(6000000))), findsNWidgets(2));
      expect(find.textContaining('بیعانه'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('large text on a narrow English screen wraps, not clips', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(320, 640);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      const module = OrdersProjectsModule();
      final store = NexModuleStore(harness.services, module.id);
      await store.put('page', 'a', partial);
      await tester.pumpWidget(
        MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          builder: (context, child) => MediaQuery.withClampedTextScaling(
            maxScaleFactor: 3.0,
            child: child!,
          ),
          home: module.screen(store),
        ),
      );
      await settleNotebook(tester);
      await tester.tap(
        find.byKey(const ValueKey('notebook-template-order_intake')),
      );
      await settleNotebook(tester);
      await tester.tap(find.byKey(const ValueKey('notebook-page-a')));
      await settleNotebook(tester);
      expect(
        find.byKey(const ValueKey('notebook-order-settlement')),
        findsOneWidget,
      );
      expect(find.text(tomanEn(BigInt.from(6000000))), findsNWidgets(2));
      expect(tester.takeException(), isNull);
    });

    testWidgets('notebooks without amounts keep the shell they had', (
      tester,
    ) async {
      const module = OrdersProjectsModule();
      final store = NexModuleStore(harness.services, module.id);
      // The content planner is the family's notebook without amounts: its
      // story is the work, not the money, and it keeps the static recap.
      final content = module.templates.firstWhere(
        (template) => template.key == 'content',
      );
      await store.put('page', 'a', {
        'template': content.key,
        'idea': 'Launch video',
        'planned': '2026-12-01',
      });
      await tester.pumpWidget(
        MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: module.screen(store),
        ),
      );
      await settleNotebook(tester);
      await tester.tap(find.byKey(const ValueKey('notebook-template-content')));
      await settleNotebook(tester);
      await tester.tap(find.byKey(const ValueKey('notebook-page-a')));
      await settleNotebook(tester);
      // A notebook that stores no amounts keeps the shell it always had:
      // the static recap stays, and no settlement card appears.
      expect(
        find.byKey(const ValueKey('notebook-recap-orders')),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey('notebook-order-settlement')),
        findsNothing,
      );
      expect(tester.takeException(), isNull);
    });

    testWidgets('tailoring: the agreed amount settles like any order', (
      tester,
    ) async {
      const module = OrdersProjectsModule();
      final store = NexModuleStore(harness.services, module.id);
      await store.put('page', 't1', {
        'template': 'tailoring',
        'person': {'name': 'Sara'},
        'measured': '2026-12-06',
        'amountRial': 8000000,
        'depositRial': 3000000,
      });
      await openTemplate(tester, module, store, 'tailoring');

      // Finding it: the row carries the open balance, like an order does.
      expect(
        find.text('Balance ${tomanEn(BigInt.from(5000000))}'),
        findsOneWidget,
      );
      await tester.tap(find.byKey(const ValueKey('notebook-page-t1')));
      await settleNotebook(tester);

      // The settlement card, not the static recap — and the total says
      // where it came from: the agreed amount this template stores.
      expect(
        find.byKey(const ValueKey('notebook-order-settlement')),
        findsOneWidget,
      );
      expect(find.byKey(const ValueKey('notebook-recap-orders')), findsNothing);
      expect(find.text('Agreed amount'), findsOneWidget);
      expect(find.text('Partially paid'), findsOneWidget);
      final progress = tester.widget<LinearProgressIndicator>(
        find.byKey(const ValueKey('notebook-order-settlement-progress')),
      );
      expect(progress.value, closeTo(0.375, 1e-9));
      // The deposit is in the primary flow, with the details still shut.
      expect(
        find.byKey(const ValueKey('notebook-field-depositRial')),
        findsOneWidget,
      );

      // Paying the rest in full moves the card, the fill and the chip.
      await enterNotebook(tester, 'depositRial', '8000000');
      await settleNotebook(tester);
      expect(find.text('Paid in full'), findsOneWidget);
      expect(
        tester
            .widget<LinearProgressIndicator>(
              find.byKey(const ValueKey('notebook-order-settlement-progress')),
            )
            .value,
        1.0,
      );

      final save = find.byKey(const ValueKey('notebook-save'));
      await scrollNotebook(tester, save);
      await tester.tap(save);
      await settleNotebook(tester);

      // One record, the amounts it was saved with — reopening agrees.
      final records = await tester.runAsync(() => store.list('page'));
      expect(records, hasLength(1));
      expect(records!.single.id, 't1');
      expect(records.single.body['amountRial'], 8000000);
      expect(records.single.body['depositRial'], 8000000);
      await tester.tap(find.byKey(const ValueKey('notebook-page-t1')));
      await settleNotebook(tester);
      expect(find.text('Paid in full'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('Persian, narrow: a settled tailoring order mirrors', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(320, 640);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      const module = OrdersProjectsModule();
      final store = NexModuleStore(harness.services, module.id);
      await store.put('page', 't1', {
        'template': 'tailoring',
        'person': {'name': 'سارا'},
        'measured': '2026-12-06',
        'amountRial': 8000000,
        'depositRial': 8000000,
      });
      await openTemplate(tester, module, store, 'tailoring', language: 'fa');
      await tester.tap(find.byKey(const ValueKey('notebook-page-t1')));
      await settleNotebook(tester);

      expect(
        Directionality.of(
          tester.element(
            find.byKey(const ValueKey('notebook-order-settlement')),
          ),
        ),
        TextDirection.rtl,
      );
      expect(find.text('تسویه شد'), findsOneWidget);
      expect(find.text('مبلغ توافق‌شده'), findsOneWidget);
      expect(
        tester
            .widget<LinearProgressIndicator>(
              find.byKey(const ValueKey('notebook-order-settlement-progress')),
            )
            .value,
        1.0,
      );
      expect(tester.takeException(), isNull);
    });

    testWidgets('a large Persian balance fits the compact confectionery list', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(320, 640);
      tester.view.devicePixelRatio = 1.0;
      tester.platformDispatcher.textScaleFactorTestValue = 2.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      const module = OrdersProjectsModule();
      final store = NexModuleStore(harness.services, module.id);
      await store.put('page', 'cake', {
        'template': 'confectionery',
        'product': 'کیک',
        'amountRial': 160000000,
        'depositRial': 30000000,
      });
      await openTemplate(
        tester,
        module,
        store,
        'confectionery',
        language: 'fa',
      );

      final balance = find.text('مانده ${tomanFa(BigInt.from(130000000))}');
      expect(balance, findsOneWidget);
      final paragraph = tester.renderObject<RenderParagraph>(balance);
      expect(paragraph.textScaler.scale(14), 28);
      expect(paragraph.didExceedMaxLines, isFalse);
      final row = find.byKey(const ValueKey('notebook-page-cake'));
      expect(tester.getRect(row).contains(tester.getCenter(balance)), isTrue);
      expect(
        tester.getTopLeft(balance).dy,
        greaterThan(tester.getBottomLeft(find.text('کیک')).dy),
      );
      expect(tester.takeException(), isNull);
    });
  });
}
