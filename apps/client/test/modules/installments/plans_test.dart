import 'package:flutter_test/flutter_test.dart';
import 'package:nex_client/modules/installments/dues.dart';
import 'package:nex_client/modules/installments/model.dart';
import 'package:nex_client/modules/installments/plans.dart';
import 'package:nex_client/modules/module_api.dart';

import 'fixtures.dart';

/// The purchase view reads a whole record as one plan. These tests keep its
/// progress, its next row and its last day in step with the schedule the
/// record page shows.
void main() {
  final today = DateTime(2026, 1, 15);

  InstallmentPlan planOf(InstalmentRecord record) =>
      instalmentPlans(InstallmentDues([record], today: today)).single;

  test('a plan reads paid, open and the last day from its rows', () {
    final plan = planOf(
      purchase(
        total: 300000,
        rows: [
          rowBody('r1', 100000, due: '2026-01-10'),
          rowBody('r2', 100000, due: '2026-02-20'),
          rowBody('r3', 100000, due: '2026-03-20'),
        ],
        events: [
          eventBody('e1', 'r2', 'payment', '2026-01-10', amount: 100000),
        ],
      ),
    );
    expect(plan.agreedTotal, BigInt.from(300000));
    expect(plan.paidTotal, BigInt.from(100000));
    expect(plan.remaining, BigInt.from(200000));
    expect(plan.doneCount, 1);
    expect(plan.openCount, 2);
    expect(plan.next!.row.id, 'r1');
    expect(plan.lastDue, DateTime(2026, 3, 20));
    expect(plan.progress, closeTo(1 / 3, 0.000001));
    expect(plan.matchesStatus('open'), isTrue);
    expect(plan.matchesStatus('overdueFilter'), isTrue);
    expect(plan.matchesStatus('paidFilter'), isFalse);
  });

  test('a down payment is already part of what is paid', () {
    final plan = planOf(
      purchase(
        total: 150000,
        downPayment: 50000,
        rows: [rowBody('r1', 100000, due: '2026-02-01')],
      ),
    );
    expect(plan.agreedTotal, BigInt.from(150000));
    expect(plan.paidTotal, BigInt.from(50000));
    expect(plan.remaining, BigInt.from(100000));
    expect(plan.progress, closeTo(1 / 3, 0.000001));
  });

  test(
    'a counted statement is the plan and its detail is not a second one',
    () {
      final statementRecord = statement(
        linkedPurchaseIds: ['p1'],
        rows: [rowBody('sr1', 250000, due: '2026-01-25')],
      );
      final detail = purchase(
        id: 'p1',
        total: 100000,
        rows: [rowBody('r1', 100000, due: '2026-02-01')],
      );
      final plans = instalmentPlans(
        InstallmentDues([statementRecord, detail], today: today),
      );
      expect(plans, hasLength(1));
      expect(plans.single.record.id, 's1');
      expect(plans.single.record.kind, 'statement');
    },
  );

  test('plans come in next-due order, with settled plans last', () {
    final later = purchase(
      id: 'later',
      title: 'Later',
      total: 100000,
      rows: [rowBody('a', 100000, due: '2026-03-01')],
    );
    final sooner = purchase(
      id: 'sooner',
      title: 'Sooner',
      total: 100000,
      rows: [rowBody('b', 100000, due: '2026-01-20')],
    );
    final settled = purchase(
      id: 'settled',
      title: 'Settled',
      total: 100000,
      rows: [rowBody('c', 100000, due: '2026-01-10')],
      events: [eventBody('paid', 'c', 'payment', '2026-01-05', amount: 100000)],
    );
    final plans = instalmentPlans(
      InstallmentDues([later, settled, sooner], today: today),
    );
    expect(plans.map((plan) => plan.record.id), ['sooner', 'later', 'settled']);
  });

  test('a cancelled row asks for nothing, so it does not set the last day', () {
    final plan = planOf(
      purchase(
        total: 200000,
        rows: [
          rowBody('r1', 100000, due: '2026-01-20'),
          rowBody('r2', 100000, due: '2026-06-20'),
        ],
        events: [eventBody('cancel', 'r2', 'cancel', '2026-01-10')],
      ),
    );
    expect(plan.lastDue, DateTime(2026, 1, 20));
    expect(plan.openCount, 1);
    // A cancelled row is closed but was never paid, so it is not counted as
    // done and leaves the progress bar where the payments put it.
    expect(plan.doneCount, 0);
  });

  test('a month choice looks at the rows a plan still owes', () {
    final plan = planOf(
      purchase(
        total: 200000,
        rows: [
          rowBody('r1', 100000, due: '2026-01-20'),
          rowBody('r2', 100000, due: '2026-02-20'),
        ],
        events: [
          eventBody('e1', 'r2', 'payment', '2026-01-10', amount: 100000),
        ],
      ),
    );
    final february = NexModuleMonth.of(DateTime(2026, 2, 10), solar: false);
    final january = NexModuleMonth.of(DateTime(2026, 1, 10), solar: false);
    expect(plan.hasDueIn(february, solar: false), isTrue);
    expect(plan.hasDueIn(january, solar: false), isTrue);
    expect(plan.next!.row.id, 'r1');
  });
}
