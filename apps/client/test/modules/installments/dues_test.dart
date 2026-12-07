import 'package:flutter_test/flutter_test.dart';
import 'package:nex_client/modules/installments/dues.dart';
import 'package:nex_client/modules/installments/model.dart';
import 'package:nex_client/modules/installments/totals.dart';
import 'package:nex_client/modules/module_api.dart';

import 'fixtures.dart';

ModuleRecord row(String kind, String id, Map<String, Object?> body) =>
    ModuleRecord(
      module: 'installments',
      kind: kind,
      id: id,
      body: body,
      updatedAt: DateTime(2026, 1, 1),
    );

void main() {
  final today = DateTime(2026, 1, 15);

  test('the dashboard sums every provider once', () {
    final records = [
      purchase(
        id: 'p1',
        provider: 'digipay',
        rows: [rowBody('r1', 600000, due: '2026-01-17')],
      ),
      purchase(
        id: 'p2',
        provider: 'torobpay',
        rows: [rowBody('r2', 500000, due: '2026-01-14')],
        events: [
          eventBody('e1', 'r2', 'payment', '2026-01-10', amount: 200000),
        ],
      ),
      purchase(
        id: 'p3',
        provider: 'snappay',
        rows: [rowBody('r3', 700000, due: '2026-01-18')],
      ),
    ];
    final dues = InstallmentDues(records, today: today);
    final lines = dues.lines();
    final totals = InstallmentTotals.of(lines, today: today, solar: true);
    // TorobPay: 500,000 - 200,000 = 300,000 overdue.
    expect(totals.overdue, BigInt.from(300000));
    // DigiPay 600,000 + TorobPay 300,000 + SnappPay 700,000 = 1,600,000.
    expect(totals.total, BigInt.from(1600000));
    expect(totals.thisMonth, BigInt.from(1600000));
    expect(totals.providers, 3);
    expect(totals.next!.record.id, 'p2');
  });

  test('the spec example: overdue 300k, this month 900k, total 1.6M', () {
    final today = nexGregorianDate(1404, 10, 26);
    final records = [
      purchase(
        id: 'digipay',
        provider: 'digipay',
        rows: [
          rowBody(
            'r1',
            600000,
            due: instalmentDayKey(nexGregorianDate(1404, 10, 28)),
          ),
        ],
      ),
      purchase(
        id: 'torob',
        provider: 'torobpay',
        rows: [
          rowBody(
            'r2',
            500000,
            due: instalmentDayKey(nexGregorianDate(1404, 10, 25)),
            deadline: instalmentDayKey(nexGregorianDate(1404, 10, 25)),
          ),
        ],
        events: [
          eventBody('e1', 'r2', 'payment', '2026-01-01', amount: 200000),
        ],
      ),
      purchase(
        id: 'snapp',
        provider: 'snappay',
        rows: [
          rowBody(
            'r3',
            700000,
            due: instalmentDayKey(nexGregorianDate(1404, 11, 10)),
          ),
        ],
      ),
    ];
    final lines = InstallmentDues(records, today: today).lines();
    final totals = InstallmentTotals.of(lines, today: today, solar: true);
    expect(totals.overdue, BigInt.from(300000));
    expect(totals.thisMonth, BigInt.from(900000));
    expect(totals.total, BigInt.from(1600000));
  });

  test('a counted statement is the debt; its detail purchases are not', () {
    final records = [
      purchase(
        id: 'p1',
        rows: [rowBody('r1', 100000, due: '2026-01-20')],
      ),
      statement(
        id: 's1',
        mode: 'debt',
        linkedPurchaseIds: const ['p1'],
        rows: [rowBody('sr1', 300000, due: '2026-01-20')],
      ),
    ];
    final dues = InstallmentDues(records, today: today);
    final lines = dues.lines();
    expect(lines, hasLength(1));
    expect(lines.single.record.id, 's1');
    expect(lines.single.remaining, BigInt.from(300000));
    final totals = InstallmentTotals.of(lines, today: today, solar: true);
    expect(totals.total, BigInt.from(300000));
  });

  test(
    'a reconciliation statement adds nothing and keeps purchases counted',
    () {
      final records = [
        purchase(
          id: 'p1',
          rows: [rowBody('r1', 100000, due: '2026-01-20')],
        ),
        statement(
          id: 's1',
          mode: 'reconcile',
          linkedPurchaseIds: const ['p1'],
          rows: [rowBody('sr1', 100000, due: '2026-01-20')],
        ),
      ];
      final lines = InstallmentDues(records, today: today).lines();
      expect(lines, hasLength(1));
      expect(lines.single.record.id, 'p1');
      expect(lines.single.remaining, BigInt.from(100000));
    },
  );

  test('archiving an active purchase does not remove its debt', () {
    final records = [
      purchase(
        id: 'p1',
        archived: true,
        rows: [rowBody('r1', 400000, due: '2026-01-20')],
      ),
    ];
    final lines = InstallmentDues(records, today: today).lines();
    expect(lines, hasLength(1));
    expect(lines.single.remaining, BigInt.from(400000));
  });

  test(
    'the shared calendar gets one due per real debt, never per provider',
    () {
      final records = [
        purchase(
          id: 'p1',
          rows: [
            rowBody('r1', 100000, due: '2026-01-20'),
            rowBody('r2', 100000, due: '2026-02-20'),
          ],
        ),
        statement(
          id: 's1',
          mode: 'debt',
          linkedPurchaseIds: const ['p1'],
          rows: [rowBody('sr1', 200000, due: '2026-01-20')],
        ),
        statement(
          id: 's2',
          mode: 'reconcile',
          rows: [rowBody('sr2', 999999, due: '2026-01-20')],
        ),
      ];
      final dues = InstallmentDues(records, today: today);
      final result = dues.duesBetween(
        DateTime(2026, 1, 1),
        DateTime(2026, 1, 31),
      );
      expect(result, hasLength(1));
      expect(result.single.recordId, 's1');
      expect(result.single.amountRial, -200000);
      expect(result.single.private, isTrue);
      expect(result.single.kind, 'instalment');
      // A statement detail's own rows are not a second debt.
      expect(result.where((d) => d.recordId == 'p1'), isEmpty);
    },
  );

  test('a deadline is not a second due date', () {
    final records = [
      purchase(
        id: 'p1',
        rows: [
          rowBody('r1', 100000, due: '2026-01-20', deadline: '2026-01-25'),
        ],
      ),
    ];
    final dues = InstallmentDues(records, today: today);
    final result = dues.duesBetween(
      DateTime(2026, 1, 1),
      DateTime(2026, 1, 31),
    );
    expect(result, hasLength(1));
    expect(result.single.at, DateTime(2026, 1, 20));
  });

  test('paid and cancelled rows leave the calendar', () {
    final records = [
      purchase(
        id: 'p1',
        rows: [rowBody('r1', 100000, due: '2026-01-20')],
        events: [
          eventBody('e1', 'r1', 'payment', '2026-01-10', amount: 100000),
        ],
      ),
      purchase(
        id: 'p2',
        rows: [rowBody('r2', 100000, due: '2026-01-20')],
        events: [eventBody('e2', 'r2', 'cancel', '2026-01-10')],
      ),
    ];
    final dues = InstallmentDues(records, today: today);
    final result = dues.duesBetween(
      DateTime(2026, 1, 1),
      DateTime(2026, 1, 31),
    );
    expect(result, isEmpty);
  });

  test('groups follow due date and deadline, not just the calendar day', () {
    final records = [
      purchase(
        id: 'over',
        rows: [rowBody('r1', 100, due: '2026-01-10', deadline: '2026-01-12')],
      ),
      purchase(
        id: 'grace',
        rows: [rowBody('r2', 100, due: '2026-01-10', deadline: '2026-01-20')],
      ),
      purchase(
        id: 'today',
        rows: [rowBody('r3', 100, due: '2026-01-15')],
      ),
      purchase(
        id: 'week',
        rows: [rowBody('r4', 100, due: '2026-01-20')],
      ),
      purchase(
        id: 'later',
        rows: [rowBody('r5', 100, due: '2026-02-20')],
      ),
    ];
    final lines = InstallmentDues(records, today: today).lines();
    InstallmentGroup group(String id) => instalmentGroup(
      lines.firstWhere((l) => l.record.id == id).standing,
      today,
    );
    expect(group('over'), InstallmentGroup.overdue);
    expect(group('grace'), InstallmentGroup.grace);
    expect(group('today'), InstallmentGroup.today);
    expect(group('week'), InstallmentGroup.next7);
    expect(group('later'), InstallmentGroup.later);
  });
}
