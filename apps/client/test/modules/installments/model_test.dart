import 'package:flutter_test/flutter_test.dart';
import 'package:nex_client/modules/installments/model.dart';

import 'fixtures.dart';

void main() {
  final today = DateTime(2026, 1, 15);

  test('a future row is future; today is due today', () {
    final record = purchase(rows: [rowBody('r1', 100000, due: '2026-01-20')]);
    expect(record.standing('r1', today).status, 'future');
    final dueToday = purchase(rows: [rowBody('r1', 100000, due: '2026-01-15')]);
    expect(dueToday.standing('r1', today).status, 'dueToday');
  });

  test('a separate deadline keeps a past due row in grace, then overdue', () {
    final grace = purchase(
      rows: [rowBody('r1', 100000, due: '2026-01-10', deadline: '2026-01-20')],
    );
    expect(grace.standing('r1', today).status, 'inGrace');
    expect(
      grace.standing('r1', DateTime(2026, 1, 20, 23, 59)).status,
      'inGrace',
    );
    expect(grace.standing('r1', DateTime(2026, 1, 21)).status, 'overdue');
    final overdue = purchase(
      rows: [rowBody('r1', 100000, due: '2026-01-10', deadline: '2026-01-12')],
    );
    expect(overdue.standing('r1', today).status, 'overdue');
    // Without a deadline, the day after the due date is Nex's internal
    // overdue marker, not an official penalty.
    final noDeadline = purchase(
      rows: [rowBody('r1', 100000, due: '2026-01-14')],
    );
    expect(noDeadline.standing('r1', today).status, 'overdue');
  });

  test('a partial payment leaves the row open and marked partial', () {
    final record = purchase(
      rows: [rowBody('r1', 100000, due: '2026-02-01')],
      events: [eventBody('e1', 'r1', 'payment', '2026-01-10', amount: 40000)],
    );
    final standing = record.standing('r1', today);
    expect(standing.remaining, BigInt.from(60000));
    expect(standing.isPartial, isTrue);
    expect(standing.status, 'future');
  });

  test('a pending payment does not close the row until confirmed', () {
    final record = purchase(
      rows: [rowBody('r1', 100000, due: '2026-01-10')],
      events: [
        eventBody(
          'e1',
          'r1',
          'payment',
          '2026-01-09',
          amount: 100000,
          pending: true,
        ),
      ],
    );
    final standing = record.standing('r1', today);
    expect(standing.remaining, BigInt.from(100000));
    expect(standing.isPending, isTrue);
    expect(standing.status, 'overdue');
    expect(standing.isPaid, isFalse);
  });

  test('only a zero confirmed balance is paid', () {
    final record = purchase(
      rows: [rowBody('r1', 100000, due: '2026-01-10')],
      events: [eventBody('e1', 'r1', 'payment', '2026-01-09', amount: 100000)],
    );
    final standing = record.standing('r1', today);
    expect(standing.remaining, BigInt.zero);
    expect(standing.status, 'paid');
    expect(standing.isPaid, isTrue);
  });

  test('a refund reduces the balance only when confirmed', () {
    final pending = purchase(
      rows: [rowBody('r1', 100000, due: '2026-02-01')],
      events: [
        eventBody(
          'e1',
          'r1',
          'refund',
          '2026-01-10',
          amount: 30000,
          pending: true,
        ),
      ],
    );
    expect(pending.standing('r1', today).remaining, BigInt.from(100000));
    final confirmed = purchase(
      rows: [rowBody('r1', 100000, due: '2026-02-01')],
      events: [eventBody('e1', 'r1', 'refund', '2026-01-10', amount: 30000)],
    );
    expect(confirmed.standing('r1', today).remaining, BigInt.from(70000));
  });

  test('a recorded late fee increases the balance only when confirmed', () {
    final pending = purchase(
      rows: [rowBody('r1', 100000, due: '2026-02-01')],
      events: [
        eventBody(
          'e1',
          'r1',
          'fee',
          '2026-01-10',
          amount: 20000,
          pending: true,
        ),
      ],
    );
    expect(pending.standing('r1', today).remaining, BigInt.from(100000));
    final confirmed = purchase(
      rows: [rowBody('r1', 100000, due: '2026-02-01')],
      events: [eventBody('e1', 'r1', 'fee', '2026-01-10', amount: 20000)],
    );
    final standing = confirmed.standing('r1', today);
    expect(standing.remaining, BigInt.from(120000));
    expect(standing.fees, BigInt.from(20000));
    final paid = purchase(
      rows: [rowBody('r1', 100000, due: '2026-02-01')],
      events: [
        eventBody('e1', 'r1', 'fee', '2026-01-10', amount: 20000),
        eventBody('e2', 'r1', 'payment', '2026-01-11', amount: 120000),
      ],
    );
    expect(paid.valid, isTrue);
    expect(paid.standing('r1', today).remaining, BigInt.zero);
  });

  test('a cancellation zeroes the row and a reversal restores it', () {
    final cancelled = purchase(
      rows: [rowBody('r1', 100000, due: '2026-02-01')],
      events: [eventBody('e1', 'r1', 'cancel', '2026-01-10')],
    );
    final standing = cancelled.standing('r1', today);
    expect(standing.status, 'cancelled');
    expect(standing.remaining, BigInt.zero);
    expect(standing.isPaid, isFalse);

    final reversed = purchase(
      rows: [rowBody('r1', 100000, due: '2026-02-01')],
      events: [
        eventBody('e1', 'r1', 'cancel', '2026-01-10', voided: true),
        eventBody('e2', 'r1', 'reversal', '2026-01-11', targetId: 'e1'),
      ],
    );
    expect(reversed.standing('r1', today).remaining, BigInt.from(100000));
    expect(reversed.standing('r1', today).status, 'future');
  });

  test('a reschedule changes the due date and keeps the original row', () {
    final record = purchase(
      rows: [rowBody('r1', 100000, due: '2026-01-20')],
      events: [
        eventBody(
          'e1',
          'r1',
          'reschedule',
          '2026-01-10',
          newDue: '2026-02-20',
          newDeadline: '2026-02-25',
        ),
      ],
    );
    final standing = record.standing('r1', today);
    expect(standing.due, DateTime(2026, 2, 20));
    expect(standing.deadline, DateTime(2026, 2, 25));
    expect(record.rows.single.due, DateTime(2026, 1, 20));
  });

  test('overpaying or double-counting a payment is rejected as invalid', () {
    final overpay = purchase(
      rows: [rowBody('r1', 100000, due: '2026-02-01')],
      events: [
        eventBody('e1', 'r1', 'payment', '2026-01-10', amount: 80000),
        eventBody('e2', 'r1', 'payment', '2026-01-11', amount: 40000),
      ],
    );
    expect(overpay.valid, isFalse);
    final pendingOverpay = purchase(
      rows: [rowBody('r1', 100000, due: '2026-02-01')],
      events: [
        eventBody('e1', 'r1', 'payment', '2026-01-10', amount: 80000),
        eventBody(
          'e2',
          'r1',
          'payment',
          '2026-01-11',
          amount: 40000,
          pending: true,
        ),
      ],
    );
    expect(pendingOverpay.valid, isFalse);
  });

  test('unknown fields survive a round trip', () {
    final record = InstalmentRecord('p1', 'purchase', {
      ...purchaseBody(),
      'futureField': {'kept': true},
    });
    expect(record.valid, isTrue);
    expect(record.raw['futureField'], {'kept': true});
    expect(record.toBody()['futureField'], {'kept': true});
  });

  test('a malformed record is invalid, never a zero balance', () {
    expect(InstalmentRecord('p1', 'purchase', {'v': 1}).valid, isFalse);
    expect(
      purchase(rows: [rowBody('r1', 0, due: '2026-01-01')]).valid,
      isFalse,
    );
    expect(
      purchase(
        rows: [rowBody('r1', 100, due: '2026-01-01', deadline: '2025-12-31')],
      ).valid,
      isFalse,
    );
  });
}
