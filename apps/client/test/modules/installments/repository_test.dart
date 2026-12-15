import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nex_client/l10n/app_localizations.dart';
import 'package:nex_client/modules/installments/model.dart';
import 'package:nex_client/modules/installments/repository.dart';
import 'package:nex_client/modules/installments/dues.dart';
import 'package:nex_client/modules/installments/totals.dart';
import 'package:nex_client/modules/module_api.dart';

import '../../support/nex_harness.dart';
import 'fixtures.dart';

void main() {
  late NexTestHarness h;
  late NexModuleStore store;
  late InstallmentRepository repo;
  final l10n = lookupAppLocalizations(const Locale('en'));
  final today = DateTime(2026, 1, 15);

  setUp(() async {
    h = await NexTestHarness.create(name: 'installments_repo_');
    store = NexModuleStore(h.services, 'installments');
    repo = InstallmentRepository(store);
  });
  tearDown(() => h.dispose());

  Future<InstalmentRecord> savedPurchase({List<Map<String, Object?>>? rows}) =>
      repo.save(
        purchase(rows: rows ?? [rowBody('r1', 100000, due: '2026-02-01')]),
        l10n: l10n,
      );

  test('a saved purchase is read back whole, with unknown fields', () async {
    final record = InstalmentRecord('p1', 'purchase', {
      ...purchaseBody(rows: [rowBody('r1', 100000, due: '2026-02-01')]),
      'futureField': 'kept',
    });
    await repo.save(record, l10n: l10n);
    final back = InstalmentRecord.fromRecord(
      (await store.list('purchase')).single,
    );
    expect(back.id, 'p1');
    expect(back.raw['futureField'], 'kept');
    expect(back.rows.single.amountRial, BigInt.from(100000));
  });

  test('a partial then full payment closes the row exactly', () async {
    var record = await savedPurchase();
    record = await repo.addEvent(
      record,
      InstalmentEvent(
        id: 'e1',
        rowId: 'r1',
        kind: 'payment',
        day: DateTime(2026, 1, 10),
        amountRial: BigInt.from(40000),
      ),
      l10n: l10n,
    );
    expect(record.standing('r1', today).remaining, BigInt.from(60000));
    expect(record.standing('r1', today).isPartial, isTrue);
    record = await repo.addEvent(
      record,
      InstalmentEvent(
        id: 'e2',
        rowId: 'r1',
        kind: 'payment',
        day: DateTime(2026, 1, 11),
        amountRial: BigInt.from(60000),
      ),
      l10n: l10n,
    );
    final standing = record.standing('r1', today);
    expect(standing.remaining, BigInt.zero);
    expect(standing.status, 'paid');
    expect(record.events, hasLength(2));
  });

  test('a pending payment changes nothing until confirmed', () async {
    var record = await savedPurchase();
    record = await repo.addEvent(
      record,
      InstalmentEvent(
        id: 'e1',
        rowId: 'r1',
        kind: 'payment',
        day: DateTime(2026, 1, 10),
        amountRial: BigInt.from(100000),
        pending: true,
      ),
      l10n: l10n,
    );
    expect(record.standing('r1', today).remaining, BigInt.from(100000));
    expect(record.standing('r1', today).isPending, isTrue);
    record = await repo.confirmPending(record, 'e1', l10n: l10n);
    expect(record.standing('r1', today).remaining, BigInt.zero);
  });

  test('discarding a pending payment keeps its history', () async {
    var record = await savedPurchase();
    record = await repo.addEvent(
      record,
      InstalmentEvent(
        id: 'e1',
        rowId: 'r1',
        kind: 'payment',
        day: DateTime(2026, 1, 10),
        amountRial: BigInt.from(100000),
        pending: true,
      ),
      l10n: l10n,
    );
    record = await repo.discardPending(record, 'e1', l10n: l10n);
    expect(record.standing('r1', today).remaining, BigInt.from(100000));
    expect(record.events.where((e) => e.kind == 'reversal'), hasLength(1));
  });

  test(
    'a refund is pending until confirmed; a reduction adjusts the balance',
    () async {
      var record = await savedPurchase();
      record = await repo.addEvent(
        record,
        InstalmentEvent(
          id: 'e1',
          rowId: 'r1',
          kind: 'refund',
          day: DateTime(2026, 1, 10),
          amountRial: BigInt.from(20000),
          pending: true,
        ),
        l10n: l10n,
      );
      expect(record.standing('r1', today).remaining, BigInt.from(100000));
      record = await repo.confirmPending(record, 'e1', l10n: l10n);
      expect(record.standing('r1', today).remaining, BigInt.from(80000));
      record = await repo.addEvent(
        record,
        InstalmentEvent(
          id: 'e2',
          rowId: 'r1',
          kind: 'reduction',
          day: DateTime(2026, 1, 11),
          amountRial: BigInt.from(30000),
        ),
        l10n: l10n,
      );
      expect(record.standing('r1', today).remaining, BigInt.from(50000));
    },
  );

  test(
    'reversing a payment restores the balance and keeps both entries',
    () async {
      var record = await savedPurchase();
      record = await repo.addEvent(
        record,
        InstalmentEvent(
          id: 'e1',
          rowId: 'r1',
          kind: 'payment',
          day: DateTime(2026, 1, 10),
          amountRial: BigInt.from(40000),
        ),
        l10n: l10n,
      );
      record = await repo.voidEvent(record, 'e1', l10n: l10n);
      expect(record.standing('r1', today).remaining, BigInt.from(100000));
      expect(record.events.first.voided, isTrue);
      expect(record.events.last.kind, 'reversal');
      expect(record.events.last.targetId, 'e1');
    },
  );

  test('a reschedule is dated and reversible', () async {
    var record = await savedPurchase();
    record = await repo.addEvent(
      record,
      InstalmentEvent(
        id: 'e1',
        rowId: 'r1',
        kind: 'reschedule',
        day: DateTime(2026, 1, 10),
        newDue: DateTime(2026, 3, 1),
        newDeadline: '2026-03-05',
      ),
      l10n: l10n,
    );
    expect(record.standing('r1', today).due, DateTime(2026, 3, 1));
    expect(record.standing('r1', today).deadline, DateTime(2026, 3, 5));
    record = await repo.voidEvent(record, 'e1', l10n: l10n);
    expect(record.standing('r1', today).due, DateTime(2026, 2, 1));
  });

  test('a second reschedule compares against the moved due date', () async {
    var record = await savedPurchase();
    record = await repo.addEvent(
      record,
      InstalmentEvent(
        id: 'e1',
        rowId: 'r1',
        kind: 'reschedule',
        day: DateTime(2026, 1, 10),
        newDue: DateTime(2026, 3, 1),
        newDeadline: '2026-03-05',
      ),
      l10n: l10n,
    );
    await expectLater(
      repo.addEvent(
        record,
        InstalmentEvent(
          id: 'e2',
          rowId: 'r1',
          kind: 'reschedule',
          day: DateTime(2026, 1, 11),
          newDeadline: '2026-02-01',
        ),
        l10n: l10n,
      ),
      throwsA(
        isA<InstallmentFailure>().having(
          (error) => error.code,
          'code',
          'deadline',
        ),
      ),
    );
  });

  test('overpaying is refused and the record is unchanged', () async {
    final record = await savedPurchase();
    await expectLater(
      repo.addEvent(
        record,
        InstalmentEvent(
          id: 'e1',
          rowId: 'r1',
          kind: 'payment',
          day: DateTime(2026, 1, 10),
          amountRial: BigInt.from(100001),
        ),
        l10n: l10n,
      ),
      throwsA(isA<InstallmentFailure>()),
    );
    final back = InstalmentRecord.fromRecord(
      (await store.list('purchase')).single,
    );
    expect(back.events, isEmpty);
  });

  test('a stale save is refused', () async {
    final record = await savedPurchase();
    final changed = InstalmentRecord('p1', 'purchase', {
      ...record.raw,
      'title': 'Changed elsewhere',
    });
    await store.put('purchase', 'p1', changed.raw);
    await expectLater(
      repo.save(
        InstalmentRecord('p1', 'purchase', {
          ...record.raw,
          'title': 'Stale edit',
        }),
        expected: record.raw,
        l10n: l10n,
      ),
      throwsA(isA<InstallmentFailure>()),
    );
  });

  test(
    'delete removes the record and reminders; restore puts it back',
    () async {
      final record = await savedPurchase();
      await h.services.worker.modulePut(
        'installments',
        '__reminder',
        'instalment:r1:due:0',
        {
          'sourceKind': 'purchase',
          'sourceId': 'p1',
          'at': DateTime.now().add(const Duration(days: 1)).toIso8601String(),
          'title': 'x',
          'body': 'y',
        },
      );
      final raw = await repo.delete(record, l10n: l10n);
      expect(await store.get('purchase', 'p1'), isNull);
      expect(await store.list('__reminder'), isEmpty);
      await repo.restore('purchase', 'p1', raw, l10n: l10n);
      expect(await store.get('purchase', 'p1'), isNotNull);
    },
  );

  test('a counted statement and its detail purchase never sum twice', () async {
    final purchaseRecord = await repo.save(
      purchase(
        id: 'p1',
        rows: [rowBody('r1', 100000, due: '2026-02-01')],
      ),
      l10n: l10n,
    );
    await repo.save(
      statement(
        id: 's1',
        mode: 'debt',
        linkedPurchaseIds: const ['p1'],
        rows: [rowBody('sr1', 300000, due: '2026-02-01')],
      ),
      l10n: l10n,
    );
    final records = [
      ...await store.list('purchase'),
      ...await store.list('statement'),
    ];
    final lines = InstallmentDues.fromRecords(records, today: today).lines();
    final totals = InstallmentTotals.of(lines, today: today, solar: true);
    expect(totals.total, BigInt.from(300000));
    expect(lines.any((l) => l.record.id == purchaseRecord.id), isFalse);
  });

  test('a purchase cannot be a detail of two counted statements', () async {
    await repo.save(
      purchase(
        id: 'p1',
        rows: [rowBody('r1', 100000, due: '2026-02-01')],
      ),
      l10n: l10n,
    );
    await repo.save(
      statement(
        id: 's1',
        mode: 'debt',
        linkedPurchaseIds: const ['p1'],
        rows: [rowBody('sr1', 300000, due: '2026-02-01')],
      ),
      l10n: l10n,
    );
    await expectLater(
      repo.save(
        statement(
          id: 's2',
          mode: 'debt',
          linkedPurchaseIds: const ['p1'],
          rows: [rowBody('sr2', 300000, due: '2026-02-01')],
        ),
        l10n: l10n,
      ),
      throwsA(isA<InstallmentFailure>()),
    );
  });

  test('active debt cannot be archived', () async {
    final record = await savedPurchase();
    await expectLater(
      repo.archive(record, true, l10n: l10n),
      throwsA(
        isA<InstallmentFailure>().having(
          (error) => error.code,
          'code',
          'archiveOpen',
        ),
      ),
    );
    final records = await store.list('purchase');
    final lines = InstallmentDues.fromRecords(records, today: today).lines();
    expect(lines.single.remaining, BigInt.from(100000));
  });
  test(
    'unmatched payments remain off the ledger until explicitly matched',
    () async {
      var record = await savedPurchase();
      record = await repo.addEvent(
        record,
        InstalmentEvent(
          id: 'unmatched',
          rowId: 'r1',
          kind: 'unmatchedPayment',
          day: today,
          amountRial: BigInt.from(110000),
          pending: true,
          receiptRef: 'receipt 123',
        ),
        l10n: l10n,
      );
      expect(record.remainingOn(today), BigInt.from(100000));
      expect(record.standing('r1', today).pending, BigInt.zero);
      await expectLater(
        repo.confirmPending(record, 'unmatched', l10n: l10n),
        throwsA(
          isA<InstallmentFailure>().having((e) => e.code, 'code', 'overpay'),
        ),
      );
      record = await repo.addEvent(
        record,
        InstalmentEvent(
          id: 'fee',
          rowId: 'r1',
          kind: 'fee',
          day: today,
          amountRial: BigInt.from(10000),
        ),
        l10n: l10n,
      );
      record = await repo.confirmPending(record, 'unmatched', l10n: l10n);
      expect(record.events.first.receiptRef, 'receipt 123');
      expect(record.remainingOn(today), BigInt.zero);
      await expectLater(
        repo.voidEvent(record, 'fee', l10n: l10n),
        throwsA(isA<InstallmentFailure>()),
      );
      record = await repo.voidEvent(record, 'unmatched', l10n: l10n);
      expect(record.remainingOn(today), BigInt.from(110000));
    },
  );

  test('a payment is corrected without losing the old entry', () async {
    var record = await savedPurchase();
    record = await repo.addEvent(
      record,
      InstalmentEvent(
        id: 'e1',
        rowId: 'r1',
        kind: 'payment',
        day: DateTime(2026, 1, 10),
        amountRial: BigInt.from(80000),
        note: 'mistyped',
      ),
      l10n: l10n,
    );
    record = await repo.correctPayment(
      record,
      'e1',
      amountRial: BigInt.from(50000),
      day: DateTime(2026, 1, 11),
      note: 'corrected',
      receiptRef: 'receipt 9',
      l10n: l10n,
    );
    expect(record.standing('r1', today).remaining, BigInt.from(50000));
    final old = record.events.firstWhere((event) => event.id == 'e1');
    expect(old.voided, isTrue);
    expect(old.amountRial, BigInt.from(80000));
    expect(old.note, 'mistyped');
    final reversal = record.events.lastWhere(
      (event) => event.kind == 'reversal',
    );
    expect(reversal.targetId, 'e1');
    final corrected = record.events.lastWhere(
      (event) => event.kind == 'payment' && !event.voided,
    );
    expect(corrected.amountRial, BigInt.from(50000));
    expect(corrected.day, DateTime(2026, 1, 11));
    expect(corrected.note, 'corrected');
    expect(corrected.receiptRef, 'receipt 9');
  });

  test('an impossible correction changes nothing', () async {
    var record = await savedPurchase();
    record = await repo.addEvent(
      record,
      InstalmentEvent(
        id: 'e1',
        rowId: 'r1',
        kind: 'payment',
        day: DateTime(2026, 1, 10),
        amountRial: BigInt.from(80000),
      ),
      l10n: l10n,
    );
    await expectLater(
      repo.correctPayment(
        record,
        'e1',
        amountRial: BigInt.from(120000),
        day: DateTime(2026, 1, 11),
        l10n: l10n,
      ),
      throwsA(
        isA<InstallmentFailure>().having((e) => e.code, 'code', 'overpay'),
      ),
    );
    final stored = InstalmentRecord.fromRecord(
      (await store.list('purchase')).single,
    );
    expect(stored.events.single.voided, isFalse);
    expect(stored.standing('r1', today).remaining, BigInt.from(20000));
  });

  test('only a recorded payment can be corrected', () async {
    var record = await savedPurchase();
    record = await repo.addEvent(
      record,
      InstalmentEvent(
        id: 'unmatched',
        rowId: 'r1',
        kind: 'unmatchedPayment',
        day: DateTime(2026, 1, 10),
        amountRial: BigInt.from(30000),
        pending: true,
      ),
      l10n: l10n,
    );
    await expectLater(
      repo.correctPayment(
        record,
        'unmatched',
        amountRial: BigInt.from(20000),
        day: DateTime(2026, 1, 11),
        l10n: l10n,
      ),
      throwsA(isA<InstallmentFailure>()),
    );
  });
}
