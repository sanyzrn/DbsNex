import 'dart:convert';

import 'package:nex_client/modules/module_api.dart';

import 'dues.dart';
import 'model.dart';
import 'reminders.dart';
import 'schedule.dart';

class InstallmentFailure implements Exception {
  const InstallmentFailure(this.code);
  final String code;
  @override
  String toString() => 'InstallmentFailure($code)';
}

/// The reminder settings a person can change from a detail screen, and the
/// only fields [InstallmentRepository.saveReminderFields] will ever write.
const _reminderFields = {
  'remind',
  'reminderDays',
  'remindDeadline',
  'privateAlert',
};

/// Every write goes through here, one at a time: a record is saved whole,
/// its balance is always derived from its events, and its reminders are
/// reconciled after the write rather than before it.
class InstallmentRepository {
  InstallmentRepository(this.store);
  final NexModuleStore store;

  /// Whether the last write could also update its alarms. A failed alarm
  /// never rolls back a saved record; the screen says so instead.
  bool lastReminderOk = true;

  Future<void> _updateAlarms(AppLocalizations l10n) async {
    try {
      lastReminderOk = await reconcileInstallmentAlarms(store, l10n);
    } catch (_) {
      lastReminderOk = false;
    }
  }

  Future<InstalmentRecord> _put(
    InstalmentRecord record,
    AppLocalizations l10n,
  ) async {
    await store.put(record.kind, record.id, record.toBody());
    await _updateAlarms(l10n);
    if (!record.archived) return record;
    final saved = await store.get(record.kind, record.id);
    return saved == null
        ? record
        : InstalmentRecord(record.id, record.kind, saved);
  }

  Future<void> _fresh(
    InstalmentRecord record,
    Map<String, Object?>? expected,
  ) async {
    final current = await store.get(record.kind, record.id);
    if (expected == null) {
      if (current != null) throw const InstallmentFailure('conflict');
      return;
    }
    if (jsonEncode(current) != jsonEncode(expected)) {
      throw const InstallmentFailure('conflict');
    }
  }

  Future<InstalmentRecord> save(
    InstalmentRecord record, {
    Map<String, Object?>? expected,
    required AppLocalizations l10n,
  }) => serializeInstallments(() async {
    await _fresh(record, expected);
    if (!record.valid) throw const InstallmentFailure('validation');
    final rows = rowsTotal(record.rows);
    if (record.kind == 'purchase') {
      final down = record.downPayment ?? BigInt.zero;
      if (down > record.total!) throw const InstallmentFailure('validation');
      if (rows + down != record.total!) {
        throw const InstallmentFailure('rows');
      }
    } else {
      if (rows != record.total!) throw const InstallmentFailure('rows');
      await _validateLinks(
        record,
        retainedLinks: expected == null
            ? const []
            : InstalmentRecord(
                record.id,
                record.kind,
                expected,
              ).linkedPurchaseIds,
      );
    }
    return _put(record, l10n);
  });

  /// Saves only the reminder fields the person just changed, rebased onto
  /// the record as it exists right now. A detail screen takes a field or two
  /// at a time — often while its previous save is still in the air — so
  /// this keeps the newest choice for those fields without touching a
  /// concurrent payment, deadline, reschedule or any other setting another
  /// writer added in between: only [_reminderFields] are written.
  ///
  /// [base] is the record the screen last saw. When one of the same
  /// reminder fields has moved since — a real external edit, not this
  /// screen's own save — nothing is written: 'reminderConflict' says so,
  /// and the caller shows the stored state instead of guessing.
  Future<InstalmentRecord> saveReminderFields(
    String kind,
    String id,
    Map<String, Object?> base,
    Map<String, Object?> changes, {
    required AppLocalizations l10n,
  }) => serializeInstallments(() async {
    final fields = <String, Object?>{
      for (final key in changes.keys)
        if (_reminderFields.contains(key)) key: changes[key],
    };
    final current = await store.get(kind, id);
    if (current == null) throw const InstallmentFailure('missing');
    if (fields.isEmpty) return InstalmentRecord(id, kind, current);
    for (final key in fields.keys) {
      if (jsonEncode(current[key]) != jsonEncode(base[key])) {
        throw const InstallmentFailure('reminderConflict');
      }
    }
    final next = InstalmentRecord(id, kind, {...current, ...fields});
    if (!next.valid) throw const InstallmentFailure('validation');
    final debts = InstallmentDues([
      next,
      if (next.kind == 'purchase')
        for (final statement in await store.list('statement'))
          InstalmentRecord.fromRecord(statement),
    ]);
    if (!debts.counted.contains(next)) {
      throw const InstallmentFailure('reminderUnavailable');
    }
    await store.put(kind, id, next.toBody());
    await _updateAlarms(l10n);
    return next;
  });

  Future<void> _validateLinks(
    InstalmentRecord record, {
    Iterable<String> retainedLinks = const [],
  }) async {
    if (record.kind != 'statement' || record.mode != 'debt') return;
    final purchases = {for (final row in await store.list('purchase')) row.id};
    final others = await store.list('statement');
    for (final id in record.linkedPurchaseIds) {
      if (!purchases.contains(id) && !retainedLinks.contains(id)) {
        throw const InstallmentFailure('linked');
      }
      for (final other in others) {
        if (other.id == record.id) continue;
        final parsed = InstalmentRecord.fromRecord(other);
        if (parsed.valid &&
            parsed.mode == 'debt' &&
            parsed.linkedPurchaseIds.contains(id)) {
          throw const InstallmentFailure('linked');
        }
      }
    }
  }

  Future<InstalmentRecord> addEvent(
    InstalmentRecord record,
    InstalmentEvent event, {
    required AppLocalizations l10n,
  }) => serializeInstallments(() async {
    await _fresh(record, record.raw);
    if (!record.valid) throw const InstallmentFailure('validation');
    _checkEvent(record, event);
    final updated = _withEvents(record, [
      ...record.events.map((e) => e.toBody()),
      event.toBody(),
    ]);
    if (!updated.valid) throw const InstallmentFailure('validation');
    return _put(updated, l10n);
  });

  /// Records a return and its confirmed effects together. A refund received
  /// belongs in the record's history and never changes the open balance.
  Future<InstalmentRecord> recordReturn(
    InstalmentRecord record, {
    required DateTime day,
    required AppLocalizations l10n,
    bool cancelOpen = false,
    String? rowId,
    BigInt? reduction,
    BigInt? received,
  }) => serializeInstallments(() async {
    await _fresh(record, record.raw);
    if (!record.valid ||
        (rowId == null) != (reduction == null) ||
        (cancelOpen && rowId != null) ||
        (record.isStatement && record.mode != 'debt')) {
      throw const InstallmentFailure('validation');
    }
    if (received != null && received <= BigInt.zero) {
      throw const InstallmentFailure('amount');
    }
    if (rowId != null && record.isCancelled(rowId)) {
      throw const InstallmentFailure('validation');
    }
    if ((cancelOpen || rowId != null) && record.kind == 'purchase') {
      final debt = InstallmentDues([
        record,
        for (final statement in await store.list('statement'))
          InstalmentRecord.fromRecord(statement),
      ]);
      if (!debt.counted.contains(record)) {
        throw const InstallmentFailure('returnOnStatement');
      }
    }

    final returned = InstalmentEvent(
      id: store.newId(),
      rowId: '',
      kind: 'return',
      day: day,
      amountRial: received,
    );
    final entries = [
      if (cancelOpen)
        for (final row in record.standings(day))
          if (row.remaining > BigInt.zero)
            InstalmentEvent(
              id: store.newId(),
              rowId: row.row.id,
              kind: 'cancel',
              day: day,
              amountRial: row.remaining,
              targetId: returned.id,
            ),
      if (rowId != null)
        InstalmentEvent(
          id: store.newId(),
          rowId: rowId,
          kind: 'reduction',
          day: day,
          amountRial: reduction,
          targetId: returned.id,
        ),
    ];
    for (final event in entries) {
      _checkEvent(record, event);
    }
    final rawEvents = record.raw['events'];
    final updated = _withEvents(record, [
      if (rawEvents is List) ...rawEvents,
      ...entries.map((event) => event.toBody()),
      returned.toBody(),
    ]);
    if (!updated.valid) throw const InstallmentFailure('validation');
    return _put(updated, l10n);
  });

  void _checkEvent(InstalmentRecord record, InstalmentEvent event) {
    final row = record.row(event.rowId);
    if (row == null) throw const InstallmentFailure('validation');
    if ([
      'payment',
      'unmatchedPayment',
      'refund',
      'reduction',
      'fee',
    ].contains(event.kind)) {
      final amount = event.amountRial;
      if (amount == null || amount <= BigInt.zero) {
        throw const InstallmentFailure('amount');
      }
      final standing = record.standing(event.rowId, DateTime.now());
      final confirmed = standing.paid + standing.adjusted;
      final pending = standing.pending;
      if (event.kind == 'unmatchedPayment') {
        if (!event.pending) throw const InstallmentFailure('validation');
      } else if (event.kind != 'fee') {
        final total = confirmed + pending + amount;
        if (total > row.amountRial + standing.fees) {
          throw const InstallmentFailure('overpay');
        }
      }
    } else if (event.kind == 'cancel') {
      if (record.isCancelled(event.rowId)) {
        throw const InstallmentFailure('validation');
      }
    } else if (event.kind == 'reschedule') {
      if (event.newDue == null && event.newDeadline == null) {
        throw const InstallmentFailure('validation');
      }
      // Compare against the dates the row has now, after any earlier
      // reschedule — not the original row, which a second change no longer
      // describes.
      final due = event.newDue ?? record.effectiveDue(event.rowId);
      final deadline = event.newDeadline == null
          ? record.effectiveDeadline(event.rowId)
          : instalmentDay(event.newDeadline!);
      if (due != null && deadline != null && deadline.isBefore(due)) {
        throw const InstallmentFailure('deadline');
      }
    } else {
      throw const InstallmentFailure('validation');
    }
  }

  InstalmentRecord _withEvents(InstalmentRecord record, List<Object?> events) =>
      InstalmentRecord(record.id, record.kind, {
        ...record.raw,
        'events': events,
      });

  Future<InstalmentRecord> voidEvent(
    InstalmentRecord record,
    String eventId, {
    required AppLocalizations l10n,
    String note = '',
  }) => serializeInstallments(() async {
    await _fresh(record, record.raw);
    final target = record.events.where((e) => e.id == eventId).firstOrNull;
    if (target == null || target.voided || target.kind == 'reversal') {
      throw const InstallmentFailure('validation');
    }
    final reversedIds = {
      eventId,
      if (target.kind == 'return')
        for (final event in record.events)
          if (event.targetId == eventId &&
              (event.kind == 'cancel' || event.kind == 'reduction'))
            event.id,
    };
    final rawEvents = record.raw['events']! as List;
    final events = [
      for (final entry in rawEvents)
        if (entry is Map && reversedIds.contains(entry['id']))
          {...Map<String, Object?>.from(entry), 'voided': true}
        else
          entry,
      InstalmentEvent(
        id: store.newId(),
        rowId: target.rowId,
        kind: 'reversal',
        day: DateTime.now(),
        note: note,
        targetId: eventId,
      ).toBody(),
    ];
    final updated = _withEvents(record, events);
    if (!updated.valid) throw const InstallmentFailure('validation');
    return _put(updated, l10n);
  });

  Future<InstalmentRecord> confirmPending(
    InstalmentRecord record,
    String eventId, {
    required AppLocalizations l10n,
  }) => serializeInstallments(() async {
    await _fresh(record, record.raw);
    final target = record.events.where((e) => e.id == eventId).firstOrNull;
    if (target == null || target.voided || !target.pending) {
      throw const InstallmentFailure('validation');
    }
    if (target.kind == 'unmatchedPayment') {
      final standing = record.standing(target.rowId, DateTime.now());
      if (target.amountRial! > standing.remaining - standing.pending) {
        throw const InstallmentFailure('overpay');
      }
    }
    final events = [
      for (final event in record.events)
        if (event.id == eventId)
          InstalmentEvent(
            id: event.id,
            rowId: event.rowId,
            kind: event.kind == 'unmatchedPayment' ? 'payment' : event.kind,
            day: event.day!,
            amountRial: event.amountRial,
            pending: false,
            voided: event.voided,
            note: event.note,
            receiptRef: event.receiptRef,
            targetId: event.targetId,
            newDue: event.newDue,
            newDeadline: event.newDeadline,
          ).toBody()
        else
          event.toBody(),
    ];
    final updated = _withEvents(record, events);
    if (!updated.valid) throw const InstallmentFailure('validation');
    return _put(updated, l10n);
  });

  Future<InstalmentRecord> discardPending(
    InstalmentRecord record,
    String eventId, {
    required AppLocalizations l10n,
  }) => voidEvent(record, eventId, l10n: l10n, note: 'discarded');

  /// Replaces a recorded payment with a corrected amount, date or note. The
  /// old entry is kept and reversed and the corrected one is added in the
  /// same write, so the history stays complete and the balance never shows
  /// a correction that was only half applied.
  Future<InstalmentRecord> correctPayment(
    InstalmentRecord record,
    String eventId, {
    required BigInt amountRial,
    required DateTime day,
    String note = '',
    String receiptRef = '',
    bool pending = false,
    required AppLocalizations l10n,
  }) => serializeInstallments(() async {
    await _fresh(record, record.raw);
    final target = record.events.where((e) => e.id == eventId).firstOrNull;
    if (target == null ||
        target.voided ||
        target.kind != 'payment' ||
        target.day == null) {
      throw const InstallmentFailure('validation');
    }
    if (amountRial <= BigInt.zero) {
      throw const InstallmentFailure('amount');
    }
    // Reverse the old entry first, then check the new amount against the
    // balance the row really has without it.
    final reversed = _withEvents(record, [
      for (final event in record.events)
        if (event.id == eventId)
          InstalmentEvent(
            id: event.id,
            rowId: event.rowId,
            kind: event.kind,
            day: event.day!,
            amountRial: event.amountRial,
            pending: event.pending,
            voided: true,
            note: event.note,
            receiptRef: event.receiptRef,
            targetId: event.targetId,
            newDue: event.newDue,
            newDeadline: event.newDeadline,
          ).toBody()
        else
          event.toBody(),
      InstalmentEvent(
        id: store.newId(),
        rowId: target.rowId,
        kind: 'reversal',
        day: DateTime.now(),
        note: 'corrected',
        targetId: eventId,
      ).toBody(),
    ]);
    if (!reversed.valid) throw const InstallmentFailure('validation');
    final corrected = InstalmentEvent(
      id: store.newId(),
      rowId: target.rowId,
      kind: 'payment',
      day: day,
      amountRial: amountRial,
      pending: pending,
      note: note,
      receiptRef: receiptRef,
    );
    _checkEvent(reversed, corrected);
    final updated = _withEvents(reversed, [
      ...reversed.events.map((e) => e.toBody()),
      corrected.toBody(),
    ]);
    if (!updated.valid) throw const InstallmentFailure('validation');
    return _put(updated, l10n);
  });

  Future<InstalmentRecord> archive(
    InstalmentRecord record,
    bool archived, {
    required AppLocalizations l10n,
  }) => serializeInstallments(() async {
    await _fresh(record, record.raw);
    final updated = InstalmentRecord(record.id, record.kind, {
      ...record.raw,
      'archived': archived,
    });
    if (!updated.valid) throw const InstallmentFailure('validation');
    if (archived && record.remainingOn(DateTime.now()) > BigInt.zero) {
      throw const InstallmentFailure('archiveOpen');
    }
    return _put(updated, l10n);
  });

  Future<Map<String, Object?>> delete(
    InstalmentRecord record, {
    required AppLocalizations l10n,
  }) => serializeInstallments(() async {
    await _fresh(record, record.raw);
    await store.deleteRecords([
      (kind: record.kind, id: record.id),
      (kind: 'draft', id: '${record.kind}:${record.id}'),
    ]);
    await _updateAlarms(l10n);
    return record.toBody();
  });

  Future<void> restore(
    String kind,
    String id,
    Map<String, Object?> raw, {
    required AppLocalizations l10n,
  }) => serializeInstallments(() async {
    if (await store.get(kind, id) != null) {
      throw const InstallmentFailure('conflict');
    }
    final record = InstalmentRecord(id, kind, raw);
    if (!record.valid) throw const InstallmentFailure('validation');
    // A deleted purchase can leave a reference in a statement. Restore may
    // reuse it; restoring a statement must not claim another's purchase.
    await _validateLinks(record, retainedLinks: record.linkedPurchaseIds);
    await _put(record, l10n);
  });

  Future<void> clearDrafts(String kind, String id) async {
    await store.delete('draft', '$kind:$id');
  }
}
