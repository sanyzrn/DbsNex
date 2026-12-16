import 'package:nex_client/modules/module_api.dart';

import 'totals.dart';

typedef InstallmentOutlookMonth = ({
  NexModuleMonth month,
  BigInt remaining,
  int count,
});

/// Today's remaining obligations, by effective due date, in the chosen
/// calendar. The dashboard already supplies the counted open rows (linked
/// purchases cannot also count as their statement's debt).
List<InstallmentOutlookMonth> installmentOutlook(InstallmentTotals totals) {
  final today = DateTime(
    totals.today.year,
    totals.today.month,
    totals.today.day,
  );
  final current = NexModuleMonth.of(today, solar: totals.solar);
  final months = List.generate(6, current.shift);
  final amounts = List.filled(months.length, BigInt.zero);
  final counts = List.filled(months.length, 0);
  final end = current.shift(months.length).first;
  for (final line in totals.lines) {
    if (line.due.isBefore(today) ||
        !line.due.isBefore(end) ||
        line.standing.cancelled ||
        line.remaining <= BigInt.zero) {
      continue;
    }
    final month = NexModuleMonth.of(line.due, solar: totals.solar);
    final index =
        (month.year - current.year) * 12 + month.month - current.month;
    amounts[index] += line.remaining;
    counts[index]++;
  }
  return [
    for (final (i, month) in months.indexed)
      (month: month, remaining: amounts[i], count: counts[i]),
  ];
}
