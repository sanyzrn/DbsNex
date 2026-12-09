import 'package:flutter_test/flutter_test.dart';
import 'package:nex_client/modules/installments/summary.dart';
import 'package:nex_client/modules/module_api.dart';

import 'fixtures.dart';

void main() {
  test('a record has one private line with its title and first due date', () {
    final record = purchase(
      title: 'Winter coat',
      rows: [rowBody('r1', 100000, due: '2026-02-01')],
    );
    final summary = summarize(
      ModuleRecord(
        module: 'installments',
        kind: 'purchase',
        id: record.id,
        body: record.toBody(),
        updatedAt: DateTime(2026, 1, 1),
      ),
    );
    expect(summary, isNotNull);
    expect(summary!.title, 'Winter coat');
    expect(summary.detail, '2026-02-01');
    expect(summary.private, isTrue);
  });

  test('the summary names the earliest due date, not the first row', () {
    final record = purchase(
      rows: [
        rowBody('r1', 100000, due: '2026-03-01'),
        rowBody('r2', 100000, due: '2026-02-01'),
      ],
    );
    final summary = summarize(
      ModuleRecord(
        module: 'installments',
        kind: 'purchase',
        id: record.id,
        body: record.toBody(),
        updatedAt: DateTime(2026, 1, 1),
      ),
    );
    expect(summary!.detail, '2026-02-01');
  });

  test('the summary follows a rescheduled due date', () {
    final record = purchase(
      rows: [
        rowBody('r1', 100000, due: '2026-02-01'),
        rowBody('r2', 100000, due: '2026-03-01'),
      ],
      events: [
        eventBody('e1', 'r1', 'reschedule', '2026-01-10', newDue: '2026-04-01'),
      ],
    );
    final summary = summarize(
      ModuleRecord(
        module: 'installments',
        kind: 'purchase',
        id: record.id,
        body: record.toBody(),
        updatedAt: DateTime(2026, 1, 1),
      ),
    );
    expect(summary!.detail, '2026-03-01');
  });

  test('a cancelled earliest row does not become the summary date', () {
    final record = purchase(
      rows: [
        rowBody('r1', 100000, due: '2026-02-01'),
        rowBody('r2', 100000, due: '2026-03-01'),
      ],
      events: [
        eventBody('e1', 'r1', 'cancel', '2026-01-15'),
        // The row that is still owed moves: the summary follows the day the
        // schedule now shows, not the one it was first saved with.
        eventBody('e2', 'r2', 'reschedule', '2026-02-01', newDue: '2026-04-01'),
      ],
    );
    final summary = summarize(
      ModuleRecord(
        module: 'installments',
        kind: 'purchase',
        id: record.id,
        body: record.toBody(),
        updatedAt: DateTime(2026, 1, 1),
      ),
    );
    expect(summary!.detail, '2026-04-01');
  });

  test('a record whose every row is cancelled has no due date', () {
    final record = purchase(
      rows: [
        rowBody('r1', 100000, due: '2026-02-01'),
        rowBody('r2', 100000, due: '2026-03-01'),
      ],
      events: [
        eventBody('e1', 'r1', 'cancel', '2026-01-15'),
        eventBody('e2', 'r2', 'cancel', '2026-01-16'),
      ],
    );
    final summary = summarize(
      ModuleRecord(
        module: 'installments',
        kind: 'purchase',
        id: record.id,
        body: record.toBody(),
        updatedAt: DateTime(2026, 1, 1),
      ),
    );
    expect(summary, isNotNull);
    expect(summary!.detail, isNull);
  });

  test('an invalid or foreign record has no summary', () {
    expect(
      summarize(
        ModuleRecord(
          module: 'cheques',
          kind: 'cheque',
          id: 'x',
          body: const {},
          updatedAt: DateTime(2026, 1, 1),
        ),
      ),
      isNull,
    );
    expect(
      summarize(
        ModuleRecord(
          module: 'installments',
          kind: 'purchase',
          id: 'x',
          body: const {'v': 1},
          updatedAt: DateTime(2026, 1, 1),
        ),
      ),
      isNull,
    );
  });
}
