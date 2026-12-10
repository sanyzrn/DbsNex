import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nex_client/modules/module_api.dart';
import 'package:nex_client/modules/orders_projects/module.dart';
import 'package:nex_client/modules/sessions_learning/module.dart';
import 'package:nex_client/modules/my_library/module.dart';

import '../support/nex_harness.dart';
import '../support/notebook_test_flows.dart' show settleNotebook;

/// A page leaving the app as clean text: an order a receipt, an appointment
/// a card, a book its quotes — with amounts able to stay behind.
void main() {
  const orders = OrdersProjectsModule();
  final intake = orders.templates.firstWhere(
    (template) => template.key == 'order_intake',
  );
  final appointments = const SessionsLearningModule().templates.firstWhere(
        (template) => template.key == 'appointments',
      );
  final books = const MyLibraryModule().templates.single;

  group('the text a page becomes', () {
    test('an order becomes a receipt: items, total, balance', () {
      final text = notebookShareText(
        intake,
        {
          'number': '1042',
          'person': {'name': 'Sara'},
          'date': '2026-12-06',
          'items': [
            {'item': 'Custom cake', 'quantity': 1, 'priceRial': 10000000},
            {'item': 'Gift box', 'quantity': 2, 'priceRial': 2000000},
          ],
          'delivery': '2026-12-18',
          'depositRial': 4000000,
          'payments': [
            {'date': '2026-12-07', 'amountRial': 2000000, 'note': 'card'},
          ],
          'status': 'working',
        },
        persian: false,
      );
      expect(text, startsWith('Order intake\n1042\n'));
      expect(text, contains('Client: Sara'));
      expect(text, contains('Date: 2026-12-06'));
      expect(text, contains('Order items:'));
      expect(text, contains('1. Item: Custom cake · Quantity: 1 · Unit price: 1,000,000'));
      expect(text, contains('Delivery due: 2026-12-18'));
      expect(text, contains('Total: 1,400,000'));
      expect(text, contains('Balance: 800,000'));
      // A stage word, not a number, closes it.
      expect(text, contains('Stage: In progress'));
      // Nothing the page does not hold is invented.
      expect(text, isNot(contains('Notes:')));
    });

    test('an appointment card names its hour', () {
      final text = notebookShareText(
        appointments,
        {
          'person': {'name': 'Sara'},
          'date': '2026-12-18',
          'start': '14:30',
          'end': '16:00',
          'service': 'Keratin touch-up',
          'amountRial': 5000000,
        },
        persian: false,
      );
      expect(text, startsWith('Appointment log\nSara\n'));
      expect(text, contains('Date: 2026-12-18'));
      expect(text, contains('Start time: 14:30'));
      expect(text, contains('Service: Keratin touch-up'));
      expect(text, contains('Amount: 500,000'));
    });

    test('a book carries its quotes, with their pages', () {
      final text = notebookShareText(
        books,
        {
          'title': 'The Art of Doing Science',
          'author': 'Someone',
          'state': 'reading',
          'currentPage': 120,
          'pages': 340,
          'quotes': [
            {'page': 42, 'quote': 'Begin before you are ready.'},
            {'page': 118, 'quote': 'A model is a simplification.'},
          ],
        },
        persian: false,
      );
      expect(text, startsWith('My Library\nThe Art of Doing Science\n'));
      expect(text, contains('1. Page number: 42 · Excerpt or note: Begin before you are ready.'));
      expect(text, contains('Current page: 120'));
    });

    test('Persian reads in Persian, whole', () {
      final text = notebookShareText(
        appointments,
        {
          'person': {'name': 'سارا'},
          'date': '2026-12-18',
          'start': '14:30',
          'service': 'ترمیم کراتین',
        },
        persian: true,
      );
      expect(text, startsWith('دفتر نوبت‌دهی\nسارا\n'));
      expect(text, contains('تاریخ: 2026-12-18'));
      expect(text, contains('ساعت شروع: 14:30'));
      expect(text, contains('خدمت: ترمیم کراتین'));
    });

    test('hidden amounts leave as dots, on the page and in the total', () {
      final text = notebookShareText(
        intake,
        {
          'number': '1042',
          'totalRial': 10000000,
          'depositRial': 4000000,
          'status': 'received',
        },
        persian: false,
        hideAmounts: true,
      );
      expect(text, isNot(contains('1,000,000')));
      expect(text, contains('Manual total: ••••'));
      expect(text, contains('Balance: ••••'));
    });

    test('a settled order says so in words, not in a zero', () {
      final text = notebookShareText(
        intake,
        {
          'number': '1042',
          'totalRial': 10000000,
          'depositRial': 10000000,
          'status': 'delivered',
        },
        persian: false,
      );
      expect(text, contains('Total: 1,000,000'));
      expect(text, contains('Paid in full'));
      expect(text, isNot(contains('Balance:')));
    });
  });

  group('the share action itself', () {
    late NexTestHarness harness;
    setUp(() async {
      harness = await NexTestHarness.create(name: 'nb_share_flow_');
      await harness.preferences.setModuleOn('orders_projects', true);
    });
    tearDown(() => harness.dispose());

    testWidgets('a saved page opens as text, ready to copy', (tester) async {
      final store = NexModuleStore(harness.services, orders.id);
      await store.put('page', 'order', {
        'template': 'order_intake',
        'number': '1042',
        'date': '2026-12-06',
        'totalRial': 10000000,
        'depositRial': 4000000,
        'status': 'working',
      });
      await tester.pumpWidget(
        MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: orders.screen(store),
        ),
      );
      await settleNotebook(tester);
      await tester.tap(find.byKey(const ValueKey('notebook-template-order_intake')));
      await settleNotebook(tester);

      // From the row itself, with a long press. A plain settle here: the
      // clipboard call the copy makes is answered by the test's own mock,
      // and a real-time wait in between leaves that answer undelivered.
      await tester.longPress(find.byKey(const ValueKey('notebook-page-order')));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('notebook-share-text')), findsOneWidget);
      final preview = tester.widget<SelectableText>(
        find.byKey(const ValueKey('notebook-share-text')),
      ).data!;
      expect(preview, contains('1042'));
      expect(preview, contains('Total: 1,000,000'));

      // Copy closes the sheet; the text itself was on screen to be read,
      // exactly as it will arrive.
      await tester.tap(find.byKey(const ValueKey('notebook-share-copy')));
      await settleNotebook(tester);
      expect(find.byKey(const ValueKey('notebook-share-text')), findsNothing);
    });
  });
}
