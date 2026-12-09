import 'package:flutter_test/flutter_test.dart';
import 'package:nex_client/modules/orders_projects/module.dart';
import 'package:nex_client/modules/orders_projects/templates.dart';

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
