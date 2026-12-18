import 'package:nex_client/modules/module_api.dart';

/// The providers this module knows. A brand is a shortcut for entry,
/// filtering and a name — never a contract: dates, amounts and penalties
/// come from the person's own statement. A custom provider is entered as
/// `other` plus its own `providerName` (and the managed entry's stable
/// `providerId` when there was one), so every older record stays valid.
const instalmentProviders = ['snappay', 'digipay', 'torobpay', 'other'];

const instalmentKinds = ['purchase', 'statement'];
const instalmentEventKinds = [
  'payment',
  'unmatchedPayment',
  'refund',
  'return',
  'reduction',
  'fee',
  'cancel',
  'reschedule',
  'reversal',
];
const instalmentStatuses = [
  'future',
  'dueToday',
  'inGrace',
  'overdue',
  'paid',
  'cancelled',
];

BigInt? instalmentAmount(Object? raw) {
  if (raw is int) raw = '$raw';
  if (raw is! String || !RegExp(r'^[1-9][0-9]{0,23}$').hasMatch(raw)) {
    return null;
  }
  return BigInt.tryParse(raw);
}

DateTime? instalmentDay(Object? raw) {
  if (raw is! String || !RegExp(r'^\d{4}-\d{2}-\d{2}$').hasMatch(raw)) {
    return null;
  }
  final p = raw.split('-').map(int.parse).toList();
  if (p[0] < 1900 || p[0] > 2100) return null;
  final day = DateTime(p[0], p[1], p[2]);
  return day.year == p[0] && day.month == p[1] && day.day == p[2] ? day : null;
}

/// The editor and its date preview accept the same civil and Jalali input.
DateTime? instalmentTypedDay(Object? raw) => nexModuleTypedDay(raw);

/// A draft compares the actual day while retaining unfinished date input.
String instalmentDraftDayText(String text) {
  final day = instalmentTypedDay(text);
  return day == null ? text : instalmentDayKey(day);
}

String instalmentDayKey(DateTime day) =>
    '${day.year.toString().padLeft(4, '0')}-'
    '${day.month.toString().padLeft(2, '0')}-'
    '${day.day.toString().padLeft(2, '0')}';

int instalmentDaysBetween(DateTime a, DateTime b) => DateTime.utc(
  b.year,
  b.month,
  b.day,
).difference(DateTime.utc(a.year, a.month, a.day)).inDays;

bool instalmentSameDay(DateTime a, DateTime b) =>
    a.year == b.year && a.month == b.month && a.day == b.day;

/// One row of a schedule or a statement. Its [id] is stable for its whole
/// life, which is what reminders and the shared calendar hang off.
class InstalmentRow {
  const InstalmentRow({
    required this.id,
    required this.amountRial,
    required this.due,
    this.deadline,
  });

  factory InstalmentRow.fromBody(Object? raw) {
    if (raw is! Map) return InstalmentRow.empty();
    final id = raw['id'];
    final amount = instalmentAmount(raw['amountRial']);
    final due = instalmentDay(raw['due']);
    if (id is! String || id.isEmpty || amount == null || due == null) {
      return InstalmentRow.empty();
    }
    final deadlineRaw = raw['deadline'];
    final deadline = deadlineRaw == null || deadlineRaw == ''
        ? null
        : instalmentDay(deadlineRaw);
    if (deadlineRaw != null && deadlineRaw != '' && deadline == null) {
      return InstalmentRow.empty();
    }
    return InstalmentRow(
      id: id,
      amountRial: amount,
      due: due,
      deadline: deadline,
    );
  }

  InstalmentRow.empty()
    : id = '',
      amountRial = BigInt.zero,
      due = null,
      deadline = null;

  final String id;
  final BigInt amountRial;
  final DateTime? due;
  final DateTime? deadline;

  bool get valid => id.isNotEmpty && amountRial > BigInt.zero && due != null;
  Map<String, Object?> toBody() => {
    'id': id,
    'amountRial': amountRial.toString(),
    'due': due == null ? '' : instalmentDayKey(due!),
    if (deadline != null) 'deadline': instalmentDayKey(deadline!),
  };
}

/// A dated change to a row, or a return on the record as a whole. A reversal
/// keeps the entry it reverses and marks it voided.
class InstalmentEvent {
  const InstalmentEvent({
    required this.id,
    required this.rowId,
    required this.kind,
    required this.day,
    this.amountRial,
    this.pending = false,
    this.voided = false,
    this.note = '',
    this.receiptRef = '',
    this.targetId,
    this.newDue,
    this.newDeadline,
  });

  factory InstalmentEvent.fromBody(Object? raw) {
    if (raw is! Map) return InstalmentEvent.empty();
    final id = raw['id'], rowId = raw['rowId'], kind = raw['kind'];
    final day = instalmentDay(raw['day']);
    if (id is! String ||
        id.isEmpty ||
        rowId is! String ||
        kind is! String ||
        day == null) {
      return InstalmentEvent.empty();
    }
    final newDueRaw = raw['newDue'];
    if (newDueRaw is String &&
        newDueRaw.isNotEmpty &&
        instalmentDay(newDueRaw) == null) {
      return InstalmentEvent.empty();
    }
    final newDue = newDueRaw == null || newDueRaw == ''
        ? null
        : instalmentDay(newDueRaw);
    final newDeadlineRaw = raw['newDeadline'];
    final parsedDeadline = newDeadlineRaw is String && newDeadlineRaw.isNotEmpty
        ? instalmentDay(newDeadlineRaw)
        : null;
    if (newDeadlineRaw is String &&
        newDeadlineRaw.isNotEmpty &&
        parsedDeadline == null) {
      return InstalmentEvent.empty();
    }
    final newDeadline = newDeadlineRaw is! String
        ? null
        : newDeadlineRaw.isEmpty
        ? ''
        : instalmentDayKey(parsedDeadline!);
    if (raw['pending'] is! bool ||
        raw['voided'] is! bool ||
        raw['note'] is! String ||
        raw['receiptRef'] is! String) {
      return InstalmentEvent.empty();
    }
    if (kind == 'return' &&
        raw.containsKey('amountRial') &&
        instalmentAmount(raw['amountRial']) == null) {
      return InstalmentEvent.empty();
    }
    return InstalmentEvent(
      id: id,
      rowId: rowId,
      kind: kind,
      day: day,
      amountRial: instalmentAmount(raw['amountRial']),
      pending: raw['pending'] == true,
      voided: raw['voided'] == true,
      note: raw['note'] is String ? raw['note'] as String : '',
      receiptRef: raw['receiptRef'] is String
          ? raw['receiptRef'] as String
          : '',
      targetId: raw['targetId'] is String ? raw['targetId'] as String : null,
      newDue: newDue,
      newDeadline: newDeadline,
    );
  }

  InstalmentEvent.empty()
    : id = '',
      rowId = '',
      kind = '',
      day = null,
      amountRial = null,
      pending = false,
      voided = false,
      note = '',
      receiptRef = '',
      targetId = null,
      newDue = null,
      newDeadline = null;

  final String id, rowId, kind;
  final DateTime? day;
  final BigInt? amountRial;
  final bool pending, voided;
  final String note, receiptRef;
  final String? targetId;

  /// A reschedule's new dates; null means "unchanged" and an empty string
  /// means "no deadline".
  final DateTime? newDue;
  final String? newDeadline;

  bool get active => !voided && kind != 'reversal';
  bool get confirmed => active && !pending;
  Map<String, Object?> toBody() => {
    'id': id,
    'rowId': rowId,
    'kind': kind,
    'day': day == null ? '' : instalmentDayKey(day!),
    if (amountRial != null) 'amountRial': amountRial.toString(),
    'pending': pending,
    'voided': voided,
    'note': note,
    'receiptRef': receiptRef,
    if (targetId != null) 'targetId': targetId,
    if (newDue != null) 'newDue': instalmentDayKey(newDue!),
    if (newDeadline != null) 'newDeadline': newDeadline,
  };
}

/// What a row looks like today, derived from its events. The stored amount
/// is never rewritten by a payment.
class RowStanding {
  const RowStanding({
    required this.row,
    required this.paid,
    required this.adjusted,
    required this.fees,
    required this.pending,
    required this.remaining,
    required this.cancelled,
    required this.due,
    required this.deadline,
    required this.status,
  });

  final InstalmentRow row;
  final BigInt paid, adjusted, fees, pending, remaining;
  final bool cancelled;
  final DateTime due;
  final DateTime? deadline;
  final String status;

  bool get isPaid => remaining == BigInt.zero && !cancelled;
  bool get isPartial => paid > BigInt.zero && remaining > BigInt.zero;
  bool get isPending => pending > BigInt.zero;
  bool get isOverdue => status == 'overdue';
  BigInt get reducible =>
      remaining > pending ? remaining - pending : BigInt.zero;
}

/// A credit purchase or a provider statement. Every field the module does
/// not know is kept on [raw] and written back untouched.
class InstalmentRecord {
  InstalmentRecord(this.id, this.kind, Map<String, Object?> body)
    : raw = Map.unmodifiable(body);

  factory InstalmentRecord.fromRecord(ModuleRecord record) =>
      InstalmentRecord(record.id, record.kind, record.body);

  final String id, kind;
  final Map<String, Object?> raw;

  String text(String key) => raw[key] is String ? raw[key] as String : '';
  bool flag(String key, [bool fallback = false]) =>
      raw[key] is bool ? raw[key] as bool : fallback;

  String get provider => text('provider');
  String get title => text('title');

  /// The name a person gave an "other" provider, kept on the record itself
  /// so it reads the same even after the managed entry is renamed or gone.
  String get providerName => text('providerName');

  /// The stable id of the managed provider entry this was saved with, or
  /// '' for the built-in providers and a one-off name.
  String get providerId => text('providerId');

  /// Dashboard identity. Managed providers survive a rename; one-off names
  /// group by the same spelling fold used by the module search.
  String get providerFilterKey {
    if (provider != 'other') return provider;
    final id = providerId.trim();
    if (id.isNotEmpty) return 'custom:$id';
    final name = nexSearchFold(providerName).trim().toLowerCase();
    return name.isEmpty ? 'other' : 'name:$name';
  }

  String get unit => text('unit');
  String get scheduleMode => text('scheduleMode');
  String get mode => text('mode');
  bool get archived => flag('archived');
  bool get remind => flag('remind');
  bool get remindDeadline => flag('remindDeadline');
  bool get privateAlert => flag('privateAlert');
  BigInt? get total => instalmentAmount(raw['totalRial']);
  BigInt? get downPayment => instalmentAmount(raw['downPaymentRial']);
  DateTime? get purchaseDate => instalmentDay(raw['purchaseDate']);
  DateTime? get statementDate => instalmentDay(raw['statementDate']);

  bool get isStatement => kind == 'statement';

  List<InstalmentRow> get rows {
    final rawRows = raw['rows'];
    if (rawRows is! List) return const [];
    return [
      for (final r in rawRows)
        if (r is Map) InstalmentRow.fromBody(r),
    ];
  }

  List<InstalmentEvent> get events {
    final rawEvents = raw['events'];
    if (rawEvents is! List) return const [];
    return [
      for (final e in rawEvents)
        if (e is Map) InstalmentEvent.fromBody(e),
    ];
  }

  List<String> get linkedPurchaseIds {
    final rawIds = raw['linkedPurchaseIds'];
    if (rawIds is! List) return const [];
    return [
      for (final id in rawIds)
        if (id is String && id.isNotEmpty) id,
    ];
  }

  bool get valid {
    if (raw['v'] != 1 || raw['kind'] != kind) return false;
    if (!instalmentKinds.contains(kind)) return false;
    if (!instalmentProviders.contains(provider)) return false;
    if (title.length > 120) return false;
    // A custom provider name is shown in lists, details and reminders, so
    // it must be a real name; an absent one is the old generic "other".
    final ownName = raw['providerName'];
    if (ownName is! String? ||
        (ownName != null && (ownName.trim().isEmpty || ownName.length > 40))) {
      return false;
    }
    final ownId = raw['providerId'];
    if (ownId is! String? || (ownId != null && ownId.trim().isEmpty)) {
      return false;
    }
    if (!['rial', 'toman'].contains(unit)) return false;
    if (total == null) return false;
    final parsedRows = rows;
    if (parsedRows.isEmpty || parsedRows.length > 120) return false;
    final ids = <String>{};
    for (final row in parsedRows) {
      if (!row.valid || !ids.add(row.id)) return false;
      if (row.deadline != null && row.deadline!.isBefore(row.due!)) {
        return false;
      }
    }
    final parsedEvents = events;
    final returnIds = {
      for (final event in parsedEvents)
        if (event.kind == 'return') event.id,
    };
    final eventIds = <String>{};
    for (final event in parsedEvents) {
      final recordLevel =
          event.kind == 'return' ||
          (event.kind == 'reversal' && returnIds.contains(event.targetId));
      if (!instalmentEventKinds.contains(event.kind) ||
          (recordLevel ? event.rowId.isNotEmpty : !ids.contains(event.rowId)) ||
          !eventIds.add(event.id)) {
        return false;
      }
      if (event.kind == 'return' && event.pending) return false;
      if ([
            'payment',
            'unmatchedPayment',
            'refund',
            'reduction',
            'fee',
          ].contains(event.kind) &&
          (event.amountRial == null || event.amountRial! <= BigInt.zero)) {
        return false;
      }
      if (event.kind == 'unmatchedPayment' && !event.pending) return false;
      if (event.kind == 'reversal' &&
          (event.targetId == null || event.targetId!.isEmpty)) {
        return false;
      }
      if (event.kind == 'reschedule' &&
          event.newDue == null &&
          event.newDeadline == null) {
        return false;
      }
    }
    for (final row in parsedRows) {
      var confirmed = BigInt.zero, pending = BigInt.zero, fees = BigInt.zero;
      for (final event in parsedEvents) {
        if (event.rowId != row.id || !event.active) continue;
        final amount = event.amountRial ?? BigInt.zero;
        if (event.kind == 'fee') {
          if (!event.pending) fees += amount;
        } else if (event.kind == 'payment' ||
            event.kind == 'refund' ||
            event.kind == 'reduction') {
          if (event.pending) {
            pending += amount;
          } else {
            confirmed += amount;
          }
        }
      }
      if (confirmed + pending > row.amountRial + fees) return false;
      final due = effectiveDue(row.id)!;
      final deadline = effectiveDeadline(row.id);
      if (deadline != null && deadline.isBefore(due)) return false;
    }
    if (isStatement) {
      if (!['debt', 'reconcile'].contains(mode)) return false;
      if (total! <= BigInt.zero) return false;
      if (_rowsSum(parsedRows) != total) return false;
    } else {
      if (total! <= BigInt.zero) return false;
      if (downPayment != null && downPayment! < BigInt.zero) return false;
      if (_rowsSum(parsedRows) + (downPayment ?? BigInt.zero) != total) {
        return false;
      }
    }
    if (raw['remind'] is! bool ||
        raw['remindDeadline'] is! bool ||
        raw['privateAlert'] is! bool) {
      return false;
    }
    final days = raw['reminderDays'];
    return days is List &&
        days.length <= 4 &&
        days.every((d) => d is int && d >= 0 && d <= 30) &&
        days.toSet().length == days.length;
  }

  static BigInt _rowsSum(Iterable<InstalmentRow> rows) =>
      rows.fold(BigInt.zero, (sum, row) => sum + row.amountRial);

  InstalmentRow? row(String id) {
    for (final row in rows) {
      if (row.id == id) return row;
    }
    return null;
  }

  /// The latest confirmed reschedule for [rowId], or null.
  InstalmentEvent? _reschedule(String rowId) {
    InstalmentEvent? found;
    for (final event in events) {
      if (event.rowId == rowId &&
          event.kind == 'reschedule' &&
          event.confirmed) {
        found = event;
      }
    }
    return found;
  }

  DateTime? effectiveDue(String rowId) {
    final base = row(rowId)?.due;
    final change = _reschedule(rowId);
    return change?.newDue ?? base;
  }

  DateTime? effectiveDeadline(String rowId) {
    final base = row(rowId)?.deadline;
    final change = _reschedule(rowId);
    if (change == null || change.newDeadline == null) return base;
    if (change.newDeadline!.isEmpty) return null;
    return instalmentDay(change.newDeadline!);
  }

  bool isCancelled(String rowId) =>
      events.any((e) => e.rowId == rowId && e.kind == 'cancel' && e.confirmed);

  RowStanding standing(String rowId, DateTime today) {
    final base = row(rowId);
    var payments = BigInt.zero,
        adjustments = BigInt.zero,
        fees = BigInt.zero,
        pending = BigInt.zero;
    for (final event in events) {
      if (event.rowId != rowId || !event.active) continue;
      final amount = event.amountRial ?? BigInt.zero;
      if (event.kind == 'payment') {
        if (event.pending) {
          pending += amount;
        } else {
          payments += amount;
        }
      } else if (event.kind == 'refund' || event.kind == 'reduction') {
        if (event.pending) {
          pending += amount;
        } else {
          adjustments += amount;
        }
      } else if (event.kind == 'fee' && !event.pending) {
        fees += amount;
      }
    }
    final cancelled = isCancelled(rowId);
    final amount = base?.amountRial ?? BigInt.zero;
    final remaining = cancelled
        ? BigInt.zero
        : (amount - payments - adjustments + fees) > BigInt.zero
        ? amount - payments - adjustments + fees
        : BigInt.zero;
    final due = effectiveDue(rowId) ?? base?.due ?? today;
    final deadline = effectiveDeadline(rowId);
    final status = _status(due, deadline, remaining, cancelled, today);
    return RowStanding(
      row: base ?? InstalmentRow.empty(),
      paid: payments,
      adjusted: adjustments,
      fees: fees,
      pending: pending,
      remaining: remaining,
      cancelled: cancelled,
      due: due,
      deadline: deadline,
      status: status,
    );
  }

  String _status(
    DateTime due,
    DateTime? deadline,
    BigInt remaining,
    bool cancelled,
    DateTime today,
  ) {
    if (cancelled) return 'cancelled';
    if (remaining == BigInt.zero) return 'paid';
    final delta = instalmentDaysBetween(today, due);
    if (delta < 0) {
      final end = deadline;
      if (end != null &&
          !instalmentSameDay(end, due) &&
          instalmentDaysBetween(today, end) >= 0) {
        return 'inGrace';
      }
      return 'overdue';
    }
    if (delta == 0) return 'dueToday';
    return 'future';
  }

  List<RowStanding> standings(DateTime today) => [
    for (final row in rows) standing(row.id, today),
  ];

  BigInt remainingOn(DateTime today) =>
      standings(today).fold(BigInt.zero, (sum, s) => sum + s.remaining);

  BigInt paidOn(DateTime today) =>
      standings(today).fold(BigInt.zero, (sum, s) => sum + s.paid);

  BigInt get returnedAmount => events
      .where((event) => event.kind == 'return' && event.confirmed)
      .fold(
        BigInt.zero,
        (sum, event) => sum + (event.amountRial ?? BigInt.zero),
      );

  Map<String, Object?> toBody() => Map<String, Object?>.from(raw);
}
