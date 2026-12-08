import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nex_client/modules/module_api.dart';
import 'package:nex_client/modules/orders_projects/module.dart';

import '../support/nex_harness.dart';
import '../support/notebook_test_flows.dart' show settleNotebook;

/// Notebook list states and filters shared by all six modules.
void main() {
  late NexTestHarness harness;

  setUp(() async {
    harness = await NexTestHarness.create(name: 'notebook_experience_');
  });
  tearDown(() => harness.dispose());

  Future<void> open(WidgetTester tester, NotebookShelfModule module) async {
    await harness.preferences.setModuleOn(module.id, true);
    final store = NexModuleStore(harness.services, module.id);
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: module.screen(store),
      ),
    );
    await settleNotebook(tester);
  }

  testWidgets('every state of a notebook is one tap, and filters reset', (
    tester,
  ) async {
    const module = OrdersProjectsModule();
    final template = module.templates.firstWhere((t) => t.status != null);
    final options = template.status!.options;
    final store = NexModuleStore(harness.services, module.id);
    final titleField = template.fields.firstWhere(
      (field) => field.key == template.titleKey,
    );
    Object? title(String name) =>
        titleField.input == NotebookInput.person ? {'name': name} : name;
    await store.put('page', 'a', {
      'template': template.key,
      template.titleKey: title('Alpha'),
      template.statusKey!: options.first.key,
    });
    await store.put('page', 'b', {
      'template': template.key,
      template.titleKey: title('Beta'),
      template.statusKey!: options.last.key,
    });
    await open(tester, module);
    await tester.tap(find.byKey(ValueKey('notebook-template-${template.key}')));
    await settleNotebook(tester);
    expect(find.text('Alpha'), findsOneWidget);
    expect(find.text('Beta'), findsOneWidget);

    await tester.tap(
      find.byKey(ValueKey('notebook-status-${options.last.key}')),
    );
    await settleNotebook(tester);
    expect(find.text('Alpha'), findsNothing);
    expect(find.text('Beta'), findsOneWidget);

    await tester.enterText(find.byType(TextField).first, 'zzz-no-such-page');
    await settleNotebook(tester);
    expect(find.text('No page matches these filters.'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('notebook-reset-filters')));
    await settleNotebook(tester);
    expect(find.text('Alpha'), findsOneWidget);
    expect(find.text('Beta'), findsOneWidget);
  });

  testWidgets('a new notebook says how to begin', (tester) async {
    const module = OrdersProjectsModule();
    await open(tester, module);
    await tester.tap(
      find.byKey(ValueKey('notebook-template-${module.templates.first.key}')),
    );
    await settleNotebook(tester);
    final template = module.templates.first;
    expect(find.text(template.noun.none.en), findsOneWidget);
    expect(
      find.text('Tap “${template.noun.fresh.en}” to add the first one.'),
      findsOneWidget,
    );
  });

  testWidgets('an existing page says edit where a new one says add', (
    tester,
  ) async {
    const module = OrdersProjectsModule();
    final template = module.templates.first;
    final store = NexModuleStore(harness.services, module.id);
    final titleField = template.fields.firstWhere(
      (field) => field.key == template.titleKey,
    );
    Object? title(String name) =>
        titleField.input == NotebookInput.person ? {'name': name} : name;
    await store.put('page', 'a', {
      'template': template.key,
      template.titleKey: title('Alpha'),
    });
    await open(tester, module);
    await tester.tap(find.byKey(ValueKey('notebook-template-${template.key}')));
    await settleNotebook(tester);

    final fresh = template.noun.fresh.en;
    final create = template.noun.create.en;
    final editing = template.noun.editing.en;
    final update = template.noun.update.en;

    await tester.tap(find.byKey(const ValueKey('notebook-new')));
    await settleNotebook(tester);
    expect(find.text(fresh), findsOneWidget);
    expect(find.text(create), findsOneWidget);
    expect(find.text(editing), findsNothing);
    expect(find.text(update), findsNothing);

    Navigator.of(
      tester.element(find.byKey(const ValueKey('notebook-editor-scroll'))),
    ).pop();
    await settleNotebook(tester);

    await tester.tap(find.byKey(const ValueKey('notebook-page-a')));
    await settleNotebook(tester);
    expect(find.text(editing), findsOneWidget);
    expect(find.text(update), findsOneWidget);
    expect(find.text(fresh), findsNothing);
    expect(find.text(create), findsNothing);
    expect(find.byKey(const ValueKey('notebook-record-head')), findsOneWidget);
  });
}
