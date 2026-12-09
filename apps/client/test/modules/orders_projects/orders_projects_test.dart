import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nex_client/modules/module_api.dart';
import 'package:nex_client/modules/orders_projects/module.dart';
import 'package:nex_client/modules/orders_projects/templates.dart';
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

  group('Tailoring planner dates', () {
    final template = ordersProjectsTemplates.firstWhere(
      (template) => template.key == 'tailoring',
    );
    Map<String, Object?> page({
      String measured = '2026-03-10',
      String fitting = '',
      String delivery = '',
    }) => {
      'person': 'Sara',
      'measured': measured,
      'fitting': fitting,
      'delivery': delivery,
    };

    test(
      'a delivery before the measuring day is refused without a fitting',
      () {
        final issues = template.validate(page(delivery: '2026-03-05'));
        expect(issues.keys, ['delivery']);
      },
    );

    test('a delivery on or after the measuring day is accepted', () {
      expect(template.validate(page(delivery: '2026-03-10')), isEmpty);
      expect(template.validate(page(delivery: '2026-03-20')), isEmpty);
    });

    test('the fitting still sits between the two', () {
      expect(
        template.validate(page(fitting: '2026-03-12', delivery: '2026-03-20')),
        isEmpty,
      );
      expect(
        template
            .validate(page(fitting: '2026-03-08', delivery: '2026-03-20'))
            .keys,
        ['fitting'],
      );
      expect(
        template
            .validate(page(fitting: '2026-03-12', delivery: '2026-03-11'))
            .keys,
        ['delivery'],
      );
    });

    test('with no measuring day, any delivery day is accepted', () {
      expect(
        template.validate(page(measured: '', delivery: '2026-03-05')),
        isEmpty,
      );
    });
  });
}
