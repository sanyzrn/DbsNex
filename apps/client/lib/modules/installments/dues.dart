import 'package:nex_client/modules/module_api.dart';

import 'model.dart';

/// One open instalment, with the record it belongs to and its place in the
/// schedule. The dashboard, the totals and the shared calendar all read this
/// same shape, so the numbers cannot disagree.
class InstallmentLine {
  const InstallmentLine({
    required this.record,
    required this.standing,
    required this.index,
  });

  final InstalmentRecord record;
  final RowStanding standing;
  final int index;

  String get title {
    final own = record.title.trim();
    final base = own.isEmpty ? record.provider : own;
    return '$base · ${index + 1}/${record.rows.length}';
  }

  DateTime get due => standing.due;
  BigInt get remaining => standing.remaining;
  String get provider => record.providerFilterKey;
}

/// Everything this module has falling due — the one function its own
/// screens, the home dates card and the reminders share.
class InstallmentDues {
  InstallmentDues(Iterable<InstalmentRecord> records, {DateTime? today})
    : records = List.unmodifiable(records),
      today = today ?? DateTime.now();

  factory InstallmentDues.fromRecords(
    Iterable<ModuleRecord> records, {
    DateTime? today,
  }) => InstallmentDues([
    for (final record in records)
      if (record.module == 'installments' &&
          instalmentKinds.contains(record.kind))
        InstalmentRecord.fromRecord(record),
  ], today: today);

  final List<InstalmentRecord> records;
  final DateTime today;

  /// The purchases a counted statement owns as details. They are not a
  /// second debt, so their rows never enter the totals or the calendar.
  Set<String> get detailPurchaseIds => {
    for (final record in records)
      if (record.kind == 'statement' && record.valid && record.mode == 'debt')
        ...record.linkedPurchaseIds,
  };

  /// The records whose rows are the debt: a purchase that is not a
  /// statement's detail, or a statement counted as the debt. Archiving does
  /// not remove an open debt from this list.
  Iterable<InstalmentRecord> get counted sync* {
    final details = detailPurchaseIds;
    for (final record in records) {
      if (!record.valid) continue;
      if (record.kind == 'purchase' && !details.contains(record.id)) {
        yield record;
      } else if (record.kind == 'statement' && record.mode == 'debt') {
        yield record;
      }
    }
  }

  /// Open rows, in due order. Paid and cancelled rows are not lines.
  List<InstallmentLine> lines({bool includeClosed = false}) {
    final result = <InstallmentLine>[];
    for (final record in counted) {
      final rows = record.rows;
      for (final (index, row) in rows.indexed) {
        final standing = record.standing(row.id, today);
        if (includeClosed ||
            (standing.remaining > BigInt.zero && !standing.cancelled)) {
          result.add(
            InstallmentLine(record: record, standing: standing, index: index),
          );
        }
      }
    }
    return result..sort((a, b) {
      final day = a.due.compareTo(b.due);
      return day == 0 ? a.standing.row.id.compareTo(b.standing.row.id) : day;
    });
  }

  /// Inclusive civil days. Time-of-day is ignored, without converting to UTC.
  List<ModuleDue> duesBetween(DateTime from, DateTime to) {
    final start = DateTime(from.year, from.month, from.day),
        end = DateTime(to.year, to.month, to.day);
    if (end.isBefore(start)) return const [];
    final result = <ModuleDue>[];
    for (final record in counted) {
      final rows = record.rows;
      for (final (index, row) in rows.indexed) {
        final standing = record.standing(row.id, today);
        final at = standing.due;
        if (standing.remaining <= BigInt.zero ||
            standing.cancelled ||
            at.isBefore(start) ||
            at.isAfter(end)) {
          continue;
        }
        final line = InstallmentLine(
          record: record,
          standing: standing,
          index: index,
        );
        result.add(
          ModuleDue(
            id: row.id,
            recordKind: record.kind,
            recordId: record.id,
            at: DateTime(at.year, at.month, at.day),
            title: line.title,
            kind: 'instalment',
            amountRial: int.tryParse(standing.remaining.toString()) == null
                ? null
                : -int.parse(standing.remaining.toString()),
            done: standing.remaining == BigInt.zero,
            private: true,
          ),
        );
      }
    }
    return result..sort((a, b) {
      final day = a.at.compareTo(b.at);
      return day == 0 ? a.id.compareTo(b.id) : day;
    });
  }
}

/// Where a line sits in the dashboard's scan order.
enum InstallmentGroup {
  overdue,
  grace,
  today,
  next7,
  later,
  paid,
  reduced,
  cancelled,
}

InstallmentGroup instalmentGroup(RowStanding standing, DateTime today) {
  switch (standing.status) {
    case 'paid':
      return standing.paid > BigInt.zero
          ? InstallmentGroup.paid
          : InstallmentGroup.reduced;
    case 'overdue':
      return InstallmentGroup.overdue;
    case 'inGrace':
      return InstallmentGroup.grace;
    case 'dueToday':
      return InstallmentGroup.today;
    case 'cancelled':
      // A closed row is not an upcoming payment; it never belongs under
      // «Later» with a countdown of its own.
      return InstallmentGroup.cancelled;
  }
  final delta = instalmentDaysBetween(today, standing.due);
  return delta > 0 && delta <= 7
      ? InstallmentGroup.next7
      : InstallmentGroup.later;
}
