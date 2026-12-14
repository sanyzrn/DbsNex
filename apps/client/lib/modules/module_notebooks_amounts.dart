import 'package:nex_data/nex_data.dart' show ModuleRecord;

import '../platform/display_date.dart' show nexDigits, nexReadableDate;
import 'module_notebooks.dart';

/// A money figure a record holds, as whole rials — null when the field is
/// empty or holds something that is not a whole number. The one place a
/// screen reads a single stored amount, so a list row and the record itself
/// can never disagree about what was written.
BigInt? notebookMoneyAmount(Object? raw) {
  final parsed = notebookWholeRial(notebookText(raw), money: true);
  return parsed == null ? null : BigInt.from(parsed);
}

({BigInt? total, BigInt? balance}) notebookOrderAmounts(
  Map<String, Object?> body,
) {
  BigInt? number(Object? raw) {
    final parsed = notebookWholeRial(notebookText(raw), money: true);
    return parsed == null ? null : BigInt.from(parsed);
  }

  BigInt? total = number(body['totalRial']);
  final items = notebookRows(body['items']);
  if (total == null && items.isNotEmpty) {
    final amounts = [
      for (final row in items)
        if (number(row['quantity']) case final quantity?)
          if (number(row['priceRial']) case final price?) quantity * price,
    ];
    if (amounts.length == items.length) {
      total = amounts.fold<BigInt>(BigInt.zero, (sum, amount) => sum + amount);
    }
  }
  // Tailoring and confectionery call the agreed total `amountRial` and
  // record only a deposit against it. Reading it last — the manual total
  // and the item sum keep their precedence and their sums — makes the
  // balance those templates already store readable on every screen that
  // reads amounts, without rewriting either field on save.
  total ??= number(body['amountRial']);
  final deposit = number(body['depositRial']);
  final payments = notebookRows(body['payments']);
  final paid = [
    ?deposit,
    for (final row in payments) ?number(row['amountRial']),
  ];
  return (
    total: total,
    balance:
        total != null &&
            paid.isNotEmpty &&
            paid.length == payments.length + (deposit == null ? 0 : 1)
        ? total - paid.fold(BigInt.zero, (sum, amount) => sum + amount)
        : null,
  );
}

// --- The strip's figures and the shared summary ---------------------------

/// One figure of the summary strip: a count, and — for a progress figure —
/// what it is a share of, and for a money figure — the amount it stands for.
class NotebookMetric {
  const NotebookMetric(
    this.key,
    this.value,
    this.label, {
    this.total,
    this.amountRial,
    this.alert = false,
  });

  final String key;
  final int value;
  final NotebookWords label;
  final int? total;
  final BigInt? amountRial;
  final bool alert;
}

/// The earliest visible due date on an unfinished page. Count the page
/// once in summaries even if it has several dates on the calendar.
DateTime? notebookFirstDueDay(
  NotebookTemplate template,
  Map<String, Object?> body,
) {
  if (template.complete(body)) return null;
  DateTime? earliest;
  for (final field in template.fields) {
    if (!field.due ||
        field.hidden ||
        notebookDueFieldDone(template, field.key, body)) {
      continue;
    }
    final day = notebookDay(body[field.key]);
    if (day != null && (earliest == null || day.isBefore(earliest))) {
      earliest = day;
    }
  }
  return earliest;
}

/// The figures a notebook's strip says, read from the records it holds:
/// the active count, the pages past a due day, the progress a finished
/// state counts, and the orders still owing. Nothing here invents a rule —
/// each figure is the same one the family's own screens already tell.
List<NotebookMetric> notebookSummaryMetrics(
  NotebookTemplate template,
  List<ModuleRecord> records,
  DateTime now,
) {
  final active = [
    for (final record in records)
      if (record.body['template'] == template.key &&
          record.body['archived'] != true)
        record,
  ];
  final metrics = <NotebookMetric>[
    NotebookMetric('active', active.length, notebookWords('Active', 'فعال')),
  ];
  final today = DateTime(now.year, now.month, now.day);
  final overdue = active.where((record) {
    final due = notebookFirstDueDay(template, record.body);
    return due != null && due.isBefore(today);
  }).length;
  if (overdue > 0) {
    metrics.add(
      NotebookMetric(
        'overdue',
        overdue,
        notebookWords('Overdue', 'سرسید گذشته'),
        alert: true,
      ),
    );
  }
  if (template.finished.isNotEmpty) {
    final done = active
        .where((record) => template.complete(record.body))
        .length;
    if (done > 0) {
      metrics.add(
        NotebookMetric(
          'done',
          done,
          notebookWords('Done', 'انجام‌شده'),
          total: active.length,
        ),
      );
    }
  }
  if (template.orderAmounts) {
    var count = 0;
    var sum = BigInt.zero;
    for (final record in active) {
      final settlement = notebookOrderSettlement(record.body);
      final outstanding = settlement.state == NotebookOrderState.unpaid
          ? settlement.total
          : settlement.balance;
      if (outstanding == null || outstanding <= BigInt.zero) continue;
      count++;
      sum += outstanding;
    }
    if (count > 0) {
      metrics.add(
        NotebookMetric(
          'open',
          count,
          notebookWords('Open', 'باز'),
          amountRial: sum,
        ),
      );
    }
  }
  return metrics;
}

/// The record as one text a person can hand to someone — bilingual by the
/// language it is asked in, dated on the calendar it is asked in, and with
/// every amount either said in tomans or masked when the copy is made with
/// the amounts hidden. Fields the person has hidden stay out of the summary
/// too: a summary that shares what the form does not show would be a leak.
String notebookSummaryText(
  NotebookTemplate template,
  Map<String, Object?> body, {
  required bool persian,
  required bool solar,
  bool maskAmounts = false,
  bool unsaved = false,
}) {
  final title = template.title(body);
  final lines = <String>[
    if (unsaved) persian ? 'پیش‌نویس ذخیره‌نشده' : 'Unsaved draft',
    if (title.isNotEmpty) title else (persian ? template.fa : template.en),
  ];
  String valueOf(NotebookField field, Object? value) {
    String? optionWords(Object? key) {
      for (final option in field.options) {
        if (option.key == key) return persian ? option.fa : option.en;
      }
      return null;
    }

    return switch (field.input) {
      NotebookInput.date =>
        notebookDay(value) == null
            ? ''
            : nexReadableDate(
                notebookDay(value)!,
                persian: persian,
                solar: solar,
              ),
      NotebookInput.time => nexDigits(
        notebookAscii(notebookText(value)),
        persian: persian,
      ),
      NotebookInput.count => nexDigits(notebookText(value), persian: persian),
      NotebookInput.money =>
        maskAmounts
            ? (notebookText(value).isEmpty ? '' : '••••')
            : (notebookMoneyAmount(value) == null
                  ? ''
                  : _notebookSummaryMoney(
                      notebookMoneyAmount(value)!,
                      persian,
                    )),
      NotebookInput.person => notebookText(value),
      NotebookInput.choice =>
        optionWords(notebookText(value)) ?? notebookText(value),
      NotebookInput.checks =>
        value is List
            ? [
                for (final entry in value)
                  optionWords(entry) ?? notebookText(entry),
              ].join(' · ')
            : '',
      NotebookInput.reference || NotebookInput.photo => notebookText(value),
      _ => _summaryExcerpt(value),
    };
  }

  for (final field in template.fields) {
    if (field.hidden || !template.shows(field, body)) continue;
    final value = valueOf(field, body[field.key]);
    if (value.trim().isEmpty) continue;
    lines.add('${persian ? field.fa : field.en}: $value');
  }
  return lines.join('\n');
}

/// A money figure as the words a person hands over: whole tomans, grouped
/// in thousands, the same in a summary, an invoice and the strip — so no
/// two readings of one amount can spell it two ways. Persian reads the
/// same digits in its own.
String notebookMoneyText(BigInt rial, {required bool persian}) {
  final negative = rial.isNegative;
  final abs = rial.abs();
  final whole = (abs ~/ BigInt.from(10)).toString().replaceAllMapped(
    RegExp(r'\B(?=(\d{3})+(?!\d))'),
    (_) => ',',
  );
  final tenth = abs % BigInt.from(10);
  final figure =
      '${negative ? '−' : ''}$whole${tenth == BigInt.zero ? '' : '.${tenth.toString()}'}';
  return '${nexDigits(figure, persian: persian)} ${persian ? 'تومان' : 'toman'}';
}

String _notebookSummaryMoney(BigInt rial, bool persian) =>
    notebookMoneyText(rial, persian: persian);

/// Total, paid and balance, together with the facts behind them — the
/// deposit, the payment rows and where the total came from — through the
/// shared [notebookOrderAmounts] sums, so no screen that tells this story
/// invents its own arithmetic.
typedef NotebookOrderSettlement = ({
  NotebookOrderState state,
  BigInt? total,
  BigInt? paid,
  BigInt? balance,
  BigInt? deposit,
  int paymentRows,
  BigInt? paymentsSum,
  int itemRows,
  bool manualTotal,
  bool amountTotal,
});

NotebookOrderSettlement notebookOrderSettlement(Map<String, Object?> body) {
  BigInt? number(Object? raw) {
    final parsed = notebookWholeRial(notebookText(raw), money: true);
    return parsed == null ? null : BigInt.from(parsed);
  }

  final (:total, :balance) = notebookOrderAmounts(body);
  final deposit = number(body['depositRial']);
  final payments = notebookRows(body['payments']);
  final amounts = [for (final row in payments) number(row['amountRial'])];
  final paymentsSum = amounts.any((amount) => amount == null)
      ? null
      : amounts.fold<BigInt>(BigInt.zero, (sum, amount) => sum + amount!);
  final paid = total == null || balance == null ? null : total - balance;
  final itemRows = notebookRows(body['items']);
  final itemsPriced =
      itemRows.isNotEmpty &&
      itemRows.every(
        (row) =>
            number(row['quantity']) != null && number(row['priceRial']) != null,
      );
  final state = () {
    if (total == null) {
      // With no total, an empty items table and one with rows are different
      // problems: nothing recorded yet, against rows that cannot be summed.
      return itemRows.isEmpty
          ? NotebookOrderState.noTotal
          : NotebookOrderState.itemsUnpriced;
    }
    if (balance == null) {
      // A null balance with nothing recorded as paid is unpaid; with any
      // payment row present it is unfinished — and saying which is the
      // difference between «nothing to do» and «fix this row».
      return deposit == null && payments.isEmpty
          ? NotebookOrderState.unpaid
          : NotebookOrderState.awaitingAmount;
    }
    if (balance == BigInt.zero) return NotebookOrderState.settled;
    if (balance.isNegative) return NotebookOrderState.overpaid;
    // A balance equal to the whole total is a record that has never been
    // paid, not a partial payment of nothing to show as arithmetic.
    if (paid == BigInt.zero) return NotebookOrderState.unpaid;
    return NotebookOrderState.partial;
  }();
  return (
    state: state,
    total: total,
    paid: paid,
    balance: balance,
    deposit: deposit,
    paymentRows: payments.length,
    paymentsSum: paymentsSum,
    itemRows: itemRows.length,
    manualTotal: number(body['totalRial']) != null,
    // The agreed `amountRial` stands in for the total only where neither
    // a manual total nor a priced item list already does — the same
    // precedence `notebookOrderAmounts` reads them in.
    amountTotal:
        total != null &&
        number(body['totalRial']) == null &&
        !itemsPriced &&
        number(body['amountRial']) != null,
  );
}

/// One paragraph of free text in the summary, cut at a word boundary: a
/// summary is a copy a person can hand over, not a copy of everything.
String _summaryExcerpt(Object? value, {int max = 200}) {
  final clean = notebookText(value).replaceAll(RegExp(r'\s+'), ' ').trim();
  if (clean.length <= max) return clean;
  final cut = clean.substring(0, max);
  final space = cut.lastIndexOf(' ');
  return '${(space > max ~/ 2 ? cut.substring(0, space) : cut).trimRight()}…';
}
