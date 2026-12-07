import 'package:nex_client/modules/module_api.dart';

import 'dues.dart';

/// The three dashboard numbers. They overlap on purpose: an overdue payment
/// is part of this month's remaining and of the total, so they are never
/// added together.
class InstallmentTotals {
  InstallmentTotals._(this.lines, this.today, this.solar, this.month)
    : overdue = _sum(lines, 'overdue'),
      thisMonth = _sumWhere(lines, (line) => _inMonth(line.due, month)),
      total = lines.fold(BigInt.zero, (sum, line) => sum + line.remaining),
      next = lines.isEmpty ? null : lines.first,
      providers = {for (final line in lines) line.provider}.length;

  factory InstallmentTotals.of(
    List<InstallmentLine> lines, {
    required DateTime today,
    required bool solar,
    NexModuleMonth? month,
  }) => InstallmentTotals._(
    lines,
    today,
    solar,
    month ?? NexModuleMonth.of(today, solar: solar),
  );

  final List<InstallmentLine> lines;
  final DateTime today;
  final bool solar;
  final NexModuleMonth month;
  final BigInt overdue, thisMonth, total;
  final InstallmentLine? next;
  final int providers;

  static BigInt _sum(List<InstallmentLine> lines, String status) =>
      _sumWhere(lines, (line) => line.standing.status == status);

  static BigInt _sumWhere(
    List<InstallmentLine> lines,
    bool Function(InstallmentLine) test,
  ) => lines.fold(
    BigInt.zero,
    (sum, line) => test(line) ? sum + line.remaining : sum,
  );

  static bool _inMonth(DateTime day, NexModuleMonth month) =>
      NexModuleMonth.of(day, solar: month.solar) == month;

  int openCount(Iterable<InstallmentLine> source) => source.length;

  List<InstallmentLine> inGroup(InstallmentGroup group) => [
    for (final line in lines)
      if (instalmentGroup(line.standing, today) == group) line,
  ];
}
