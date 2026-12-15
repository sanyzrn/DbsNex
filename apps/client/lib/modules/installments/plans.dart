import 'package:nex_client/modules/module_api.dart';

import 'dues.dart';
import 'model.dart';

/// One purchase or counted statement read as a whole: how much of it is
/// paid, what is still open, which instalment comes first and when the last
/// one falls due. The dashboard's purchase view, the summary and the record
/// page all read this same shape, so a progress bar cannot disagree with the
/// rows below it.
class InstallmentPlan {
  InstallmentPlan(this.record, {required DateTime today})
    : standings = record.standings(today),
      today = DateTime(today.year, today.month, today.day);

  final InstalmentRecord record;
  final List<RowStanding> standings;
  final DateTime today;

  /// The agreed price: every row plus a down payment outside the table.
  BigInt get agreedTotal =>
      record.total ??
      standings.fold(BigInt.zero, (sum, row) => sum + row.row.amountRial) +
          (record.downPayment ?? BigInt.zero);

  /// Confirmed money the person has already paid: the down payment and the
  /// payments recorded against rows. A refund, a reduction and a cancelled
  /// row are not payments and stay out of this figure.
  BigInt get paidTotal =>
      (record.downPayment ?? BigInt.zero) +
      standings.fold(BigInt.zero, (sum, row) => sum + row.paid);

  BigInt get reducedTotal =>
      standings.fold(BigInt.zero, (sum, row) => sum + row.adjusted);

  BigInt get remaining =>
      standings.fold(BigInt.zero, (sum, row) => sum + row.remaining);

  /// Payments that are open or settled, in the table's order.
  int get totalCount => standings.length;

  /// Rows that owe nothing any more — paid or reduced to zero. A cancelled
  /// row is closed but was never paid, so it is not counted here.
  int get doneCount => standings
      .where((row) => !row.cancelled && row.remaining == BigInt.zero)
      .length;

  int get openCount => standings
      .where((row) => !row.cancelled && row.remaining > BigInt.zero)
      .length;

  int get overdueCount =>
      standings.where((row) => !row.cancelled && row.isOverdue).length;

  /// The earliest open row, not the first one in the table: a reschedule can
  /// move a later row ahead of an earlier one.
  RowStanding? get next {
    RowStanding? found;
    for (final row in standings) {
      if (row.cancelled || row.remaining <= BigInt.zero) continue;
      if (found == null || row.due.isBefore(found.due)) found = row;
    }
    return found;
  }

  /// The last day this plan asks for money. Cancelled rows ask for nothing.
  DateTime? get lastDue {
    DateTime? found;
    for (final row in standings) {
      if (row.cancelled) continue;
      if (found == null || row.due.isAfter(found)) found = row.due;
    }
    return found;
  }

  bool get settled => remaining <= BigInt.zero;

  /// What the bar draws: everything that no longer owes, over the agreed
  /// price. A cancellation lowers the agreed total through [remaining], so a
  /// fully settled plan reaches the end of the bar instead of stopping at
  /// the cancelled rows.
  double get progress {
    final total = agreedTotal;
    if (total <= BigInt.zero) return 0;
    final cleared = total - remaining;
    if (cleared <= BigInt.zero) return 0;
    if (cleared >= total) return 1;
    return cleared.toDouble() / total.toDouble();
  }

  bool hasDueIn(NexModuleMonth month, {required bool solar}) => standings.any(
    (row) =>
        !row.cancelled && NexModuleMonth.of(row.due, solar: solar) == month,
  );

  /// Whether the plan matches the dashboard's status filter. The same words
  /// select the same plans as the rows the schedule view shows.
  bool matchesStatus(String status) => switch (status) {
    'open' => remaining > BigInt.zero,
    'overdueFilter' => overdueCount > 0,
    'paidFilter' => settled && paidTotal > BigInt.zero,
    _ => true,
  };
}

/// Every record that owns debt, as a plan, in the order a person needs to
/// look at them: what is late or next first, then what is far away. A
/// purchase that a counted statement already carries is a detail, not a
/// second plan.
List<InstallmentPlan> instalmentPlans(InstallmentDues dues) {
  final plans = [
    for (final record in dues.counted)
      InstallmentPlan(record, today: dues.today),
  ];
  plans.sort((a, b) {
    final aNext = a.next?.due, bNext = b.next?.due;
    if (aNext == null && bNext == null) return _byTitle(a, b);
    if (aNext == null) return 1;
    if (bNext == null) return -1;
    final day = aNext.compareTo(bNext);
    return day == 0 ? _byTitle(a, b) : day;
  });
  return plans;
}

int _byTitle(InstallmentPlan a, InstallmentPlan b) {
  final byTitle = a.record.title.compareTo(b.record.title);
  return byTitle == 0 ? a.record.id.compareTo(b.record.id) : byTitle;
}
