import 'package:nex_client/modules/module_api.dart';

import 'model.dart';

/// What the editor asks for before a schedule exists.
class ScheduleInput {
  const ScheduleInput({
    required this.totalRial,
    required this.count,
    required this.firstDue,
    required this.mode,
    this.downPaymentRial,
    this.firstPaid = false,
  });

  final BigInt totalRial;
  final int count;
  final DateTime firstDue;
  final String mode;
  final BigInt? downPaymentRial;
  final bool firstPaid;

  /// The amount the rows share. A down payment outside the table is taken
  /// off once, here; the first instalment being paid is not taken off at all,
  /// because its row stays in the table.
  BigInt get principal {
    final rest = totalRial - (downPaymentRial ?? BigInt.zero);
    return rest > BigInt.zero ? rest : BigInt.zero;
  }
}

/// The amount the rows of [input] must add up to.
BigInt scheduleRowsTotal(ScheduleInput input) => input.principal;

/// Builds the editable preview rows. Amounts are whole rials; the remainder
/// of an equal split goes to the last row. A day that does not exist in a
/// short Jalali month is clamped to that month's end, and the following month
/// returns to the original anchor day.
List<InstalmentRow> buildSchedule(
  ScheduleInput input,
  String Function(int index) idFor,
) {
  if (input.count < 1 || input.count > 120) return const [];
  final principal = input.principal;
  if (principal < BigInt.from(input.count)) return const [];
  final n = BigInt.from(input.count);
  final share = principal ~/ n;
  final rows = <InstalmentRow>[];
  final anchor = nexPersianDate(input.firstDue);
  for (var i = 0; i < input.count; i++) {
    final monthIndex = anchor.month - 1 + i;
    final year = anchor.year + monthIndex ~/ 12;
    final month = monthIndex % 12 + 1;
    final days = nexPersianMonthDays(year, month);
    final day = input.mode == 'monthEnd' ? days : anchor.day.clamp(1, days);
    final amount = i == input.count - 1
        ? principal - share * BigInt.from(input.count - 1)
        : share;
    rows.add(
      InstalmentRow(
        id: idFor(i),
        amountRial: amount,
        due: nexGregorianDate(year, month, day),
      ),
    );
  }
  return rows;
}

BigInt rowsTotal(Iterable<InstalmentRow> rows) =>
    rows.fold(BigInt.zero, (sum, row) => sum + row.amountRial);

/// Splits an edited amount across the rows after it, keeping the sum exact.
/// The last row takes the remainder; an impossible split returns null.
List<BigInt>? respread(
  List<BigInt> amounts,
  int changedIndex,
  BigInt newAmount,
  BigInt requiredTotal,
) {
  if (changedIndex < 0 || changedIndex >= amounts.length) return null;
  if (newAmount <= BigInt.zero) return null;
  final after = amounts.length - changedIndex - 1;
  final rest = requiredTotal - newAmount;
  if (rest < BigInt.from(after)) return null;
  final result = [...amounts];
  result[changedIndex] = newAmount;
  if (after == 0) {
    return rest == BigInt.zero ? result : null;
  }
  final share = rest ~/ BigInt.from(after);
  for (var i = changedIndex + 1; i < amounts.length; i++) {
    result[i] = i == amounts.length - 1
        ? rest - share * BigInt.from(after - 1)
        : share;
  }
  return result;
}
