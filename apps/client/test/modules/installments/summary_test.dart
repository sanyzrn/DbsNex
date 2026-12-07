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
