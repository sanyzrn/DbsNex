import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nex_client/l10n/app_localizations.dart'
    show lookupAppLocalizations;
import 'package:nex_client/modules/installments/outlook.dart';
import 'package:nex_client/modules/installments/plans.dart';
import 'package:nex_client/modules/installments/reminders.dart';
import 'package:nex_client/modules/installments/repository.dart';
import 'package:nex_client/modules/installments/totals.dart';
import 'package:nex_client/modules/module_api.dart';

import '../../support/nex_harness.dart';
import 'fixtures.dart';

void main() {
  final today = DateTime(2026, 1, 15);
  final l10n = lookupAppLocalizations(const Locale('en'));
  final schedule = [
    rowBody('r1', 10000000, due: '2026-01-20'),
    rowBody('r2', 10000000, due: '2026-02-20'),
    rowBody('r3', 10000000, due: '2026-03-20'),
  ];
  late NexTestHarness harness;
  late NexModuleStore store;
  late InstallmentRepository repo;

  setUp(() async {
    harness = await NexTestHarness.create(name: 'installments_returns_');
    store = NexModuleStore(harness.services, 'installments');
    repo = InstallmentRepository(store);
  });
  tearDown(() => harness.dispose());

  Future<void> expectDebt({
    required List<int> months,
    String? nextRecord,
    String? nextRow,
    int? nextAmount,
  }) async {
    final dues = await loadInstallmentDues(store, today: today);
    final plans = instalmentPlans(dues);
    final totals = InstallmentTotals.of(
      dues.lines(),
      today: today,
      solar: false,
    );
    final total = BigInt.from(months.reduce((a, b) => a + b));
    expect(totals.total, total);
    expect(totals.thisMonth, BigInt.from(months.first));
    expect(plans.fold(BigInt.zero, (sum, plan) => sum + plan.remaining), total);
    expect(totals.next?.record.id, nextRecord);
    expect(totals.next?.standing.row.id, nextRow);
    expect(
      totals.next?.remaining,
      nextAmount == null ? null : BigInt.from(nextAmount),
    );
    expect(plans.first.next?.row.id, nextRow);
    expect(
      installmentOutlook(totals).map((month) => month.remaining),
      months.map(BigInt.from),
    );
  }

  for (final paid in [false, true]) {
    test('partial and full returns with prior payment = $paid', () async {
      final payment = {
        ...eventBody('p', 'r1', 'payment', '2026-01-05', amount: 6500000),
        'receiptRef': 'payment-receipt',
        'futureEventField': 'preserve',
      };
      var record = await repo.save(
        purchase(
          total: paid ? 40000000 : 30000000,
          downPayment: paid ? 10000000 : 0,
          rows: schedule,
          events: [if (paid) payment],
        ),
        l10n: l10n,
      );
      final paidBefore = InstallmentPlan(record, today: today).paidTotal;
      record = await repo.recordReturn(
        record,
        day: today,
        rowId: 'r1',
        reduction: BigInt.from(3500000),
        // The refund received is independent of the debt reduction.
        received: paid ? BigInt.from(1250000) : null,
        l10n: l10n,
      );
      expect(
        record.remainingOn(today),
        BigInt.from(paid ? 20000000 : 26500000),
      );
      expect(record.returnedAmount, BigInt.from(paid ? 1250000 : 0));
      expect(record.downPayment, paid ? BigInt.from(10000000) : isNull);
      expect(record.raw['rows'], schedule);
      if (paid) expect((record.raw['events']! as List).first, payment);
      await expectDebt(
        months: [paid ? 0 : 6500000, 10000000, 10000000, 0, 0, 0],
        nextRecord: record.id,
        nextRow: paid ? 'r2' : 'r1',
        nextAmount: paid ? 10000000 : 6500000,
      );

      record = await repo.recordReturn(
        record,
        day: today,
        cancelOpen: true,
        l10n: l10n,
      );
      expect(record.isCancelled('r1'), !paid);
      expect(record.isCancelled('r2'), isTrue);
      expect(record.isCancelled('r3'), isTrue);
      expect(record.remainingOn(today), BigInt.zero);
      expect(InstallmentPlan(record, today: today).paidTotal, paidBefore);
      if (paid) expect((record.raw['events']! as List).first, payment);
      await expectDebt(months: [0, 0, 0, 0, 0, 0]);

      record = await repo.voidEvent(record, record.events.last.id, l10n: l10n);
      expect(
        record.remainingOn(today),
        BigInt.from(paid ? 20000000 : 26500000),
      );
      expect(record.returnedAmount, BigInt.from(paid ? 1250000 : 0));
      expect(record.isCancelled('r2'), isFalse);
      expect(record.isCancelled('r3'), isFalse);
      if (paid) expect((record.raw['events']! as List).first, payment);
    });
  }

  test(
    'a refund received after settlement keeps payments and balances intact',
    () async {
      final payment = eventBody(
        'p',
        'r1',
        'payment',
        '2026-01-05',
        amount: 10000000,
      );
      var record = await repo.save(
        purchase(rows: [schedule.first], events: [payment]),
        l10n: l10n,
      );
      record = await repo.recordReturn(record, day: today, l10n: l10n);
      expect(record.events.last.kind, 'return');
      expect(record.returnedAmount, BigInt.zero);

      record = await repo.recordReturn(
        record,
        day: today.add(const Duration(days: 3)),
        received: BigInt.from(2500000),
        l10n: l10n,
      );
      expect(record.returnedAmount, BigInt.from(2500000));
      expect(record.paidOn(today), BigInt.from(10000000));
      expect((record.raw['events']! as List).first, payment);
      await expectDebt(months: [0, 0, 0, 0, 0, 0]);

      record = await repo.voidEvent(record, record.events.last.id, l10n: l10n);
      expect(record.returnedAmount, BigInt.zero);
      expect(record.paidOn(today), BigInt.from(10000000));
      expect(record.remainingOn(today), BigInt.zero);
      expect(record.events.last.kind, 'reversal');
    },
  );

  test(
    'linked statement controls the counted debt and excludes the purchase',
    () async {
      var detail = await repo.save(purchase(rows: schedule), l10n: l10n);
      var bill = await repo.save(
        statement(
          linkedPurchaseIds: [detail.id],
          rows: [
            rowBody('bill1', 13000000, due: '2026-01-20'),
            rowBody('bill2', 12000000, due: '2026-02-20'),
          ],
        ),
        l10n: l10n,
      );
      await expectLater(
        repo.recordReturn(detail, day: today, cancelOpen: true, l10n: l10n),
        throwsA(
          isA<InstallmentFailure>().having(
            (e) => e.code,
            'code',
            'returnOnStatement',
          ),
        ),
      );
      detail = await repo.recordReturn(
        detail,
        day: today,
        received: BigInt.from(1000000),
        l10n: l10n,
      );
      expect(detail.returnedAmount, BigInt.from(1000000));
      expect((await loadInstallmentDues(store)).counted.single.id, bill.id);
      expect(await store.get('statement', bill.id), bill.raw);

      bill = await repo.recordReturn(
        bill,
        day: today,
        rowId: 'bill2',
        reduction: BigInt.from(9000000),
        l10n: l10n,
      );
      expect(bill.remainingOn(today), BigInt.from(16000000));
      expect(bill.returnedAmount, BigInt.zero);
      await expectDebt(
        months: [13000000, 3000000, 0, 0, 0, 0],
        nextRecord: bill.id,
        nextRow: 'bill1',
        nextAmount: 13000000,
      );
    },
  );

  test('an invalid or stale reduction cannot leave a receipt or cancellation behind', () async {
    final record = await repo.save(
      purchase(
        rows: schedule,
        events: [
          eventBody(
            'p',
            'r1',
            'payment',
            '2026-01-05',
            amount: 4000000,
            pending: true,
          ),
        ],
      ),
      l10n: l10n,
    );
    await expectLater(
      repo.recordReturn(
        record,
        day: today,
        rowId: 'r1',
        reduction: BigInt.from(6000001),
        received: BigInt.from(2000000),
        l10n: l10n,
      ),
      throwsA(
        isA<InstallmentFailure>().having((e) => e.code, 'code', 'overpay'),
      ),
    );
    expect(await store.get(record.kind, record.id), record.raw);

    final updated = await repo.recordReturn(
      record,
      day: today,
      cancelOpen: true,
      l10n: l10n,
    );
    await expectLater(
      repo.recordReturn(record, day: today, cancelOpen: true, l10n: l10n),
      throwsA(
        isA<InstallmentFailure>().having((e) => e.code, 'code', 'conflict'),
      ),
    );
    expect(await store.get(record.kind, record.id), updated.raw);
    expect(updated.events.first.pending, isTrue);
    expect(updated.paidOn(today), BigInt.zero);
  });
}
