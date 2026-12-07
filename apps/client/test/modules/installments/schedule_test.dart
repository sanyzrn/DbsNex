import 'package:flutter_test/flutter_test.dart';
import 'package:nex_client/modules/installments/schedule.dart';
import 'package:nex_client/modules/module_api.dart';

void main() {
  test('an equal split leaves the remainder on the last row', () {
    final rows = buildSchedule(
      ScheduleInput(
        totalRial: BigInt.from(1000000),
        count: 3,
        firstDue: DateTime(2026, 1, 20),
        mode: 'monthly',
      ),
      (i) => 'r$i',
    );
    expect(rows, hasLength(3));
    expect(rows.map((r) => r.amountRial.toString()), [
      '333333',
      '333333',
      '333334',
    ]);
    expect(rowsTotal(rows), BigInt.from(1000000));
  });

  test('a down payment outside the table is subtracted once', () {
    final rows = buildSchedule(
      ScheduleInput(
        totalRial: BigInt.from(600000),
        count: 2,
        firstDue: DateTime(2026, 1, 20),
        mode: 'monthly',
        downPaymentRial: BigInt.from(100000),
      ),
      (i) => 'r$i',
    );
    expect(rowsTotal(rows), BigInt.from(500000));
    expect(rows.map((r) => r.amountRial.toString()), ['250000', '250000']);
    // The record still holds the full price; the rows are the unpaid part.
    expect(rowsTotal(rows) + BigInt.from(100000), BigInt.from(600000));
  });

  test('a first instalment paid at purchase stays in the split', () {
    final rows = buildSchedule(
      ScheduleInput(
        totalRial: BigInt.from(600000),
        count: 3,
        firstDue: DateTime(2026, 1, 20),
        mode: 'monthly',
        firstPaid: true,
      ),
      (i) => 'r$i',
    );
    expect(rowsTotal(rows), BigInt.from(600000));
    expect(rows.first.amountRial, BigInt.from(200000));
  });

  test('a 30th anchored in a leap Esfand recovers after a short year', () {
    final start = nexGregorianDate(1403, 12, 30);
    final rows = buildSchedule(
      ScheduleInput(
        totalRial: BigInt.from(140000),
        count: 14,
        firstDue: start,
        mode: 'monthly',
      ),
      (i) => 'r$i',
    );
    final p = [for (final row in rows) nexPersianDate(row.due!)];
    expect(p[0].year, 1403);
    expect(p[0].month, 12);
    expect(p[0].day, 30);
    // Thirteen months on is 1404/12, which has 29 days: the 30th clamps.
    expect(p[12].year, 1404);
    expect(p[12].month, 12);
    expect(p[12].day, 29);
    // The next month returns to the original 30th.
    expect(p[13].year, 1405);
    expect(p[13].month, 1);
    expect(p[13].day, 30);
  });

  test('month-end rows land on the last day of each Jalali month', () {
    final anchor = nexGregorianDate(1405, 3, 14);
    final rows = buildSchedule(
      ScheduleInput(
        totalRial: BigInt.from(300000),
        count: 3,
        firstDue: anchor,
        mode: 'monthEnd',
      ),
      (i) => 'r$i',
    );
    expect(rows.first.due, nexGregorianDate(1405, 3, 31));
    for (final row in rows) {
      final p = nexPersianDate(row.due!);
      expect(p.day, nexPersianMonthDays(p.year, p.month));
    }
  });

  test('an impossible split produces no rows', () {
    expect(
      buildSchedule(
        ScheduleInput(
          totalRial: BigInt.from(2),
          count: 3,
          firstDue: DateTime(2026, 1, 1),
          mode: 'monthly',
        ),
        (i) => 'r$i',
      ),
      isEmpty,
    );
    expect(
      buildSchedule(
        ScheduleInput(
          totalRial: BigInt.from(100),
          count: 121,
          firstDue: DateTime(2026, 1, 1),
          mode: 'monthly',
        ),
        (i) => 'r$i',
      ),
      isEmpty,
    );
  });

  test('respreading an edited row keeps the agreed total', () {
    final result = respread(
      [BigInt.from(300000), BigInt.from(300000)],
      0,
      BigInt.from(200000),
      BigInt.from(600000),
    );
    expect(result, isNotNull);
    expect(result![0], BigInt.from(200000));
    expect(result[1], BigInt.from(400000));
    expect(result.fold(BigInt.zero, (a, b) => a + b), BigInt.from(600000));
  });
}
