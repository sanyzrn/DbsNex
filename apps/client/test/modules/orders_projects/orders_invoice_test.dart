import 'package:flutter_test/flutter_test.dart';
import 'package:nex_client/modules/module_api.dart';
import 'package:nex_client/modules/orders_projects/templates.dart';

/// The invoice formatter (2.9.18): the record of an order as the text a
/// customer keeps, in both languages, with amounts that hide together the
/// way they do on the screens — and numbers that come from the same shared
/// settlement sums the card on the record reads.
void main() {
  final intake = ordersProjectsTemplates.firstWhere(
    (template) => template.key == 'order_intake',
  );
  final order = <String, Object?>{
    'template': 'order_intake',
    'number': '42',
    'person': {'name': 'Sara', 'id': 'sara'},
    'date': '2026-12-06',
    'delivery': '2026-12-20',
    'items': [
      {'item': 'Widget', 'quantity': 2, 'priceRial': 200000},
      {'item': 'Service', 'quantity': 1, 'priceRial': 100000},
    ],
    'depositRial': 100000,
    'payments': [
      {'date': '2026-12-07', 'amountRial': 50000, 'note': 'Cash'},
    ],
    'status': 'working',
  };

  test('an invoice in English reads like a receipt', () {
    final text = notebookInvoiceText(
      intake,
      order,
      persian: false,
      solar: false,
    );
    expect(text, contains('Invoice — 42'));
    expect(text, contains('Client: Sara'));
    expect(text, contains('Order date: 6 December 2026'));
    expect(text, contains('Delivery due: 20 December 2026'));
    expect(text, contains('Items:'));
    expect(text, contains('Widget × 2 = 40,000 toman'));
    expect(text, contains('Service × 1 = 10,000 toman'));
    expect(text, contains('Total: 50,000 toman (2 items)'));
    expect(text, contains('Deposit: 10,000 toman'));
    expect(text, contains('Paid: 15,000 toman'));
    expect(text, contains('Balance: 35,000 toman'));
  });

  test('an invoice in Persian says the same in its own words', () {
    final text = notebookInvoiceText(intake, order, persian: true, solar: true);
    expect(text, contains('فاکتور — 42'));
    expect(text, contains('مشتری: Sara'));
    expect(text, contains('اقلام:'));
    expect(text, contains('مجموع: ۵۰,۰۰۰ تومان (۲ قلم)'));
    expect(text, contains('بیعانه: ۱۰,۰۰۰ تومان'));
    expect(text, contains('پرداخت‌شده: ۱۵,۰۰۰ تومان'));
    expect(text, contains('مانده: ۳۵,۰۰۰ تومان'));
  });

  test('an order agreed by amount and deposit, without item rows', () {
    final tailoring = ordersProjectsTemplates.firstWhere(
      (template) => template.key == 'tailoring',
    );
    final text = notebookInvoiceText(
      tailoring,
      {'person': 'Ali', 'amountRial': 200000, 'depositRial': 50000},
      persian: false,
      solar: false,
    );
    expect(text, contains('Total: 20,000 toman'));
    expect(text, contains('Deposit: 5,000 toman'));
    expect(text, contains('Balance: 15,000 toman'));
    expect(text, isNot(contains('Items:')));
  });

  test('the amounts hide together, the way the screens hide them', () {
    final text = notebookInvoiceText(
      intake,
      order,
      persian: false,
      solar: false,
      maskAmounts: true,
    );
    expect(text, isNot(contains('toman')));
    expect(text, contains('••••'));
    // The person and the days are not amounts; they stay.
    expect(text, contains('Client: Sara'));
    expect(text, contains('Order date: 6 December 2026'));
  });

  test('a settled order says so instead of a zero', () {
    final text = notebookInvoiceText(
      intake,
      {
        'number': '7',
        'date': '2026-12-06',
        'totalRial': 100000,
        'depositRial': 100000,
      },
      persian: false,
      solar: false,
    );
    expect(text, contains('Paid in full.'));
  });

  test('an incomplete payment row says so instead of guessing', () {
    final text = notebookInvoiceText(
      intake,
      {
        'number': '9',
        'date': '2026-12-06',
        'totalRial': 100000,
        'payments': [
          {'date': '2026-12-07'},
        ],
      },
      persian: false,
      solar: false,
    );
    expect(text, contains('An incomplete payment row is recorded.'));
  });

  test('a field the person hid stays out of the copy', () {
    NotebookField hide(NotebookField field) => NotebookField(
      field.key,
      field.en,
      field.fa,
      input: field.input,
      required: field.required,
      featured: field.featured,
      visibleForStatus: field.visibleForStatus,
      requiredForStatus: field.requiredForStatus,
      options: field.options,
      columns: field.columns,
      due: field.due,
      hidden: true,
    );
    final hidden = NotebookTemplate.rewrite(
      intake,
      fields: [
        for (final field in intake.fields)
          field.key == 'person' ? hide(field) : field,
      ],
    );
    final text = notebookInvoiceText(
      hidden,
      order,
      persian: false,
      solar: false,
    );
    expect(text, isNot(contains('Client: Sara')));
  });
}
