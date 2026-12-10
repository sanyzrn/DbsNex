import '../platform/display_date.dart' show nexDigits, nexReadableDate;
import 'module_notebooks.dart';
import 'module_notebooks_amounts.dart';

/// The record of an order as the text a customer keeps: what it is, who it
/// is for, when it was taken, what it holds and what is still owed — in the
/// language and on the calendar asked for, with every amount either said in
/// tomans or masked when the copy is made with the amounts hidden, the way
/// every other money figure on a notebook screen is. A field the person
/// has hidden stays out: an invoice that shares what the form does not
/// show would be a leak.
///
/// Nothing is invented here: the total, the paid pieces and the balance
/// come from the shared [notebookOrderSettlement] sums, so the invoice and
/// the card on the record can never disagree about what an order is.
String notebookInvoiceText(
  NotebookTemplate template,
  Map<String, Object?> body, {
  required bool persian,
  required bool solar,
  bool maskAmounts = false,
  bool unsaved = false,
}) {
  bool hidden(String key) =>
      template.fields.any((field) => field.key == key && field.hidden);
  String money(BigInt rial) =>
      maskAmounts ? '••••' : notebookMoneyText(rial, persian: persian);
  String day(DateTime value) =>
      nexReadableDate(value, persian: persian, solar: solar);
  final lines = <String>[
    if (unsaved) persian ? 'پیش‌نویس ذخیره‌نشده' : 'Unsaved draft',
    '${persian ? 'فاکتور' : 'Invoice'} — ${template.title(body)}',
    if (!hidden('person') && notebookText(body['person']).isNotEmpty)
      '${persian ? 'مشتری' : 'Client'}: ${notebookText(body['person'])}',
    if (template.dateKey case final dateKey?)
      if (!hidden(dateKey))
        if (notebookDay(body[dateKey]) case final taken?)
          '${persian ? 'تاریخ سفارش' : 'Order date'}: ${day(taken)}',
    for (final field in template.fields)
      if (field.due && !field.hidden)
        if (notebookDay(body[field.key]) case final due?)
          '${persian ? field.fa : field.en}: ${day(due)}',
  ];
  final visibleBody = <String, Object?>{
    for (final entry in body.entries)
      if (!hidden(entry.key)) entry.key: entry.value,
  };
  final settlement = notebookOrderSettlement(visibleBody);
  final total = settlement.total;
  if (total != null) {
    if (!hidden('items')) {
      final items = notebookRows(visibleBody['items']);
      if (items.isNotEmpty) {
        lines.add(persian ? 'اقلام:' : 'Items:');
        for (final row in items) {
          final name = notebookText(row['item']);
          final quantity = notebookWholeRial(
            notebookText(row['quantity']),
            money: false,
          );
          final price = notebookMoneyAmount(row['priceRial']);
          if (name.isEmpty) continue;
          final count = quantity == null
              ? ''
              : ' × ${nexDigits('$quantity', persian: persian)}';
          final line = price == null
              ? ''
              : ' = ${money(price * BigInt.from(quantity ?? 1))}';
          lines.add('  $name$count$line');
        }
      }
    }
    lines.add(
      '${persian ? 'مجموع' : 'Total'}: ${money(total)}'
      '${settlement.manualTotal || settlement.amountTotal || settlement.itemRows == 0 ? '' : ' (${nexDigits('${settlement.itemRows}', persian: persian)} ${persian ? 'قلم' : 'items'})'}',
    );
    if (!hidden('depositRial') &&
        settlement.deposit != null &&
        settlement.deposit != BigInt.zero) {
      lines.add(
        '${persian ? 'بیعانه' : 'Deposit'}: ${money(settlement.deposit!)}',
      );
    }
    if (settlement.paid != null && settlement.paid != BigInt.zero) {
      lines.add(
        '${persian ? 'پرداخت‌شده' : 'Paid'}: ${money(settlement.paid!)}',
      );
    }
    final balance = settlement.balance;
    if (balance == null) {
      lines.add(
        persian
            ? 'پرداخت ناتمام ثبت شده است.'
            : 'An incomplete payment row is recorded.',
      );
    } else if (balance.isNegative) {
      lines.add(
        '${persian ? 'بیش‌پرداخت' : 'Overpaid'}: ${money(balance.abs())}',
      );
    } else if (balance != BigInt.zero) {
      lines.add('${persian ? 'مانده' : 'Balance'}: ${money(balance)}');
    } else {
      lines.add(persian ? 'تسویه شد.' : 'Paid in full.');
    }
  }
  return lines.join('\n');
}
