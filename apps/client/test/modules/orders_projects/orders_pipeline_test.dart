import 'package:flutter_test/flutter_test.dart';
import 'package:nex_client/modules/orders_projects/pipeline.dart';
import 'package:nex_client/modules/orders_projects/templates.dart';

/// The status pipeline of an orders notebook (2.9.18): the stages as bands
/// in the order the work moves through, and the next stage a record can be
/// moved to — the one number a board and a quick move both read.
void main() {
  final intake = ordersProjectsTemplates.firstWhere(
    (template) => template.key == 'order_intake',
  );

  test('every staged notebook offers the pipeline reading', () {
    for (final key in ['order_intake', 'repairs', 'printing', 'content']) {
      final template = ordersProjectsTemplates.firstWhere(
        (template) => template.key == key,
      );
      expect(
        template.views.map((view) => view.key),
        contains('pipeline'),
        reason: key,
      );
    }
  });

  test('a record sits in the band of its own stage', () {
    final working = ordersPipelineGroup(intake, {'status': 'working'});
    expect(working!.key, 'working');
  });

  test('the stages read in the order the work moves through', () {
    final bands = [
      for (final key in ['delivered', 'ready', 'working', 'received'])
        ordersPipelineGroup(intake, {'status': key})!,
    ]..sort((a, b) => b.order.compareTo(a.order));
    // Bands sort largest-first, so the unfinished work reads at the top of
    // the board and «delivered» rests at the bottom.
    expect(bands.map((band) => band.key), [
      'received',
      'working',
      'ready',
      'delivered',
    ]);
  });

  test('a record with no stage keeps the view’s own corner', () {
    expect(ordersPipelineGroup(intake, {}), isNull);
    expect(ordersPipelineGroup(intake, {'status': ''}), isNull);
  });

  test('a notebook with no stages offers no pipeline', () {
    final tailoring = ordersProjectsTemplates.firstWhere(
      (template) => template.key == 'tailoring',
    );
    expect(ordersPipelineGroup(tailoring, {}), isNull);
  });

  group('the next stage of a record', () {
    test('is the one stage ahead of its own', () {
      expect(ordersNextStage(intake, {'status': 'received'})!.key, 'working');
      expect(ordersNextStage(intake, {'status': 'working'})!.key, 'ready');
    });

    test('a finished record has none to move to', () {
      expect(ordersNextStage(intake, {'status': 'delivered'}), isNull);
    });

    test('a record with no stage has none either', () {
      expect(ordersNextStage(intake, {}), isNull);
    });

    test('a stage the template does not name has none after it', () {
      expect(ordersNextStage(intake, {'status': 'unknown_stage'}), isNull);
    });
  });
}
