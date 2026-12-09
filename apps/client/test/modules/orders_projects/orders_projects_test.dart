import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nex_client/modules/module_api.dart';
import 'package:nex_client/modules/orders_projects/module.dart';
import 'package:nex_client/widgets/notebooks/notebook_screen.dart';

import '../../support/nex_harness.dart';
import '../../support/notebook_test_flows.dart';

void main() {
  testNotebookModule(const OrdersProjectsModule(), [
    11,
    13,
    14,
    20,
    26,
    37,
    38,
  ]);

  testWidgets('an order row puts the due date before its stage', (
    tester,
  ) async {
    final harness = await NexTestHarness.create(name: 'orders_meta_');
    addTearDown(harness.dispose);
    await harness.preferences.setModuleOn('orders_projects', true);
    final store = NexModuleStore(harness.services, 'orders_projects');
    final dueDay = DateTime.now().add(const Duration(days: 30));
    final body = <String, Object?>{
      'template': 'order_intake',
      'number': '42',
      'date': notebookDateText(DateTime.now()),
      'delivery': notebookDateText(dueDay),
      'status': 'working',
    };
    await store.put('page', 'o1', body);
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: const OrdersProjectsModule().screen(store),
      ),
    );
    await settleNotebook(tester);
    await tester.tap(
      find.byKey(const ValueKey('notebook-template-order_intake')),
    );
    await settleNotebook(tester);
    final note = tester.widget<Text>(
      find.byKey(const ValueKey('notebook-note-o1')),
    );
    final context = tester.element(
      find.byKey(const ValueKey('notebook-note-o1')),
    );
    final template = const OrdersProjectsModule().templates.firstWhere(
      (template) => template.key == 'order_intake',
    );
    final due = notebookRowDue(context, template, body, DateTime.now())!;
    final stage = template.status!.options
        .firstWhere((option) => option.key == 'working')
        .label
        .inContext(context);
    expect(note.data, contains('${due.text} · $stage'));
  });
}
