import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nex_client/modules/module_api.dart';
import 'package:nex_client/modules/orders_projects/module.dart';

import '../support/nex_harness.dart';
import '../support/notebook_test_flows.dart'
    show scrollNotebook, settleNotebook;

/// A notebook's fields, made its person's own: hidden fields stop asking,
/// made fields start, and a duplicate becomes a notebook of its own — with
/// the records already saved matching exactly as they did.
ModuleRecord settings(
  String module,
  String id,
  Map<String, Object?> body,
) => ModuleRecord(
  module: module,
  kind: 'template',
  id: id,
  body: body,
  updatedAt: DateTime(2026, 12, 10),
);

void main() {
  const module = OrdersProjectsModule();
  final intake = module.templates.firstWhere(
    (template) => template.key == 'order_intake',
  );

  test('a tweak hides a field and adds a made one, keeping its own key', () {
    final effective = notebookEffectiveTemplate(
      intake,
      NotebookTemplateSettings.of('order_intake', {
        'v': 1,
        'base': 'order_intake',
        'hidden': ['method'],
        'extra': [
          {
            'key': 'my-priority',
            'en': 'Priority',
            'fa': 'اولویت',
            'input': 'choice',
            'options': <String>[],
          },
        ],
      }),
    );
    expect(effective.key, 'order_intake');
    expect(
      effective.fields.where((field) => field.key == 'method'),
      isEmpty,
    );
    final made = effective.fields.singleWhere((field) => field.key == 'my-priority');
    expect(made.en, 'Priority');
    expect(made.fa, 'اولویت');
    // A made field keeps to the plain kinds, whatever it was stored as.
    expect(made.input, NotebookInput.text);
    // A hidden field's stored value is never asked about but never erased.
    expect(effective.titleKey, intake.titleKey);
    expect(effective.dateKey, intake.dateKey);
    expect(effective.statusKey, intake.statusKey);
  });

  test('a duplicate is a notebook of its own, with its own records', () {
    final effective = notebookEffectiveTemplate(
      intake,
      NotebookTemplateSettings.of('custom-1', {
        'v': 1,
        'base': 'order_intake',
        'key': 'custom-1',
        'en': 'Cakes only',
        'fa': 'فقط کیک',
        'hidden': ['method'],
        'extra': [],
      }),
    );
    expect(effective.key, 'custom-1');
    expect(effective.en, 'Cakes only');
    expect(effective.fa, 'فقط کیک');
    expect(effective.fields, isNotEmpty);
    expect(effective.statusKey, intake.statusKey);
  });

  test('the shelf reads tweaks onto their built-ins and duplicates as their own',
      () {
    final effective = notebookEffectiveTemplates(module.templates, [
      settings(module.id, 'order_intake', {
        'v': 1,
        'base': 'order_intake',
        'hidden': ['method'],
        'extra': <Map<String, Object?>>[],
      }),
      settings(module.id, 'custom-1', {
        'v': 1,
        'base': 'order_intake',
        'key': 'custom-1',
        'en': 'Cakes only',
        'fa': 'فقط کیک',
        'hidden': [],
        'extra': [],
      }),
      // A base that no longer exists (a module that changed) is left out.
      settings(module.id, 'custom-2', {
        'v': 1,
        'base': 'gone',
        'key': 'custom-2',
        'hidden': [],
        'extra': [],
      }),
    ]);
    // Every built-in is on the shelf, the tweaked one carrying its changes.
    expect(
      effective.map((template) => template.key),
      containsAll(module.templates.map((template) => template.key)),
    );
    final tweaked = effective.singleWhere((template) => template.key == 'order_intake');
    expect(tweaked.fields.where((field) => field.key == 'method'), isEmpty);
    // The duplicate stands after the built-ins, under its own name.
    final duplicate = effective.singleWhere((template) => template.key == 'custom-1');
    expect(duplicate.en, 'Cakes only');
    // And with no settings at all, the built-ins are exactly what they were.
    expect(notebookEffectiveTemplates(module.templates, const []), module.templates);
  });

  test('the key of a made field is a slug of its own name, never a collision',
      () {
    expect(
      notebookTemplateFieldKey('Delivery window', taken: const {}),
      'my-delivery-window',
    );
    expect(
      notebookTemplateFieldKey('Delivery window', taken: const {
        'my-delivery-window',
      }),
      'my-delivery-window-2',
    );
    expect(
      notebookTemplateFieldKey('شکارچی!', taken: const {}),
      'my-field',
    );
  });

  group('the customize sheet', () {
    late NexTestHarness harness;
    setUp(() async {
      harness = await NexTestHarness.create(name: 'nb_template_flow_');
      await harness.preferences.setModuleOn('orders_projects', true);
    });
    tearDown(() => harness.dispose());

    /// The sheet's list is lazy below the fold. A button is scrolled into
    /// being before it can be tapped.
    Future<void> revealSheet(WidgetTester tester, Finder finder) async {
      await tester.scrollUntilVisible(
        finder,
        220,
        scrollable: find
            .descendant(
              of: find.byKey(const ValueKey('notebook-template-sheet-scroll')),
              matching: find.byType(Scrollable),
            )
            .first,
      );
      await tester.pumpAndSettle();
    }

    testWidgets('hiding a field stops the editor asking for it', (tester) async {
      final store = NexModuleStore(harness.services, module.id);
      await tester.pumpWidget(
        MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: module.screen(store),
        ),
      );
      await settleNotebook(tester);
      await tester.tap(find.byKey(const ValueKey('notebook-template-order_intake')));
      await settleNotebook(tester);

      await tester.tap(find.byKey(const ValueKey('notebook-pages-menu')));
      await settleNotebook(tester);
      await tester.tap(find.text('Customize'));
      await settleNotebook(tester);
      expect(find.byKey(const ValueKey('notebook-template-settings')), findsNothing);

      final method =
          find.byKey(const ValueKey('notebook-template-toggle-method'));
      await revealSheet(tester, method);
      await tester.tap(method);
      await settleNotebook(tester);

      final save = find.byKey(const ValueKey('notebook-template-save'));
      await revealSheet(tester, save);
      await tester.tap(save);
      await settleNotebook(tester);

      final stored = await store.get('template', 'order_intake');
      expect(stored!['hidden'], ['method']);

      // The editor that opens now carries the person's own fields.
      await tester.tap(find.byKey(const ValueKey('notebook-new')));
      await settleNotebook(tester);
      expect(find.byKey(const ValueKey('notebook-field-method')), findsNothing);
      expect(find.byKey(const ValueKey('notebook-field-number')), findsOneWidget);
    });

    testWidgets('a made field is asked for, right after the built-ins',
        (tester) async {
      final store = NexModuleStore(harness.services, module.id);
      await tester.pumpWidget(
        MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: module.screen(store),
        ),
      );
      await settleNotebook(tester);
      await tester.tap(find.byKey(const ValueKey('notebook-template-order_intake')));
      await settleNotebook(tester);
      await tester.tap(find.byKey(const ValueKey('notebook-pages-menu')));
      await settleNotebook(tester);
      await tester.tap(find.text('Customize'));
      await settleNotebook(tester);

      await revealSheet(
        tester,
        find.byKey(const ValueKey('notebook-template-field-en')),
      );
      await tester.enterText(
        find.byKey(const ValueKey('notebook-template-field-en')),
        'Delivery window',
      );
      await tester.pump();
      await revealSheet(
        tester,
        find.byKey(const ValueKey('notebook-template-add-field')),
      );
      await tester.tap(find.byKey(const ValueKey('notebook-template-add-field')));
      await settleNotebook(tester);
      await revealSheet(
        tester,
        find.byKey(const ValueKey('notebook-template-save')),
      );
      await tester.tap(find.byKey(const ValueKey('notebook-template-save')));
      await settleNotebook(tester);

      final stored = await store.get('template', 'order_intake');
      expect(stored!['extra'], [
        {
          'key': 'my-delivery-window',
          'en': 'Delivery window',
          'fa': '',
          'input': 'text',
        },
      ]);

      await tester.tap(find.byKey(const ValueKey('notebook-new')));
      await settleNotebook(tester);
      final details = find.byKey(const ValueKey('notebook-details'));
      await scrollNotebook(tester, details);
      await tester.tap(details);
      await settleNotebook(tester);
      expect(
        find.byKey(const ValueKey('notebook-field-my-delivery-window')),
        findsOneWidget,
      );
    });

    testWidgets('resetting returns the notebook to its built-in fields',
        (tester) async {
      final store = NexModuleStore(harness.services, module.id);
      await store.put('template', 'order_intake', {
        'v': 1,
        'base': 'order_intake',
        'hidden': ['method'],
        'extra': [],
      });
      await tester.pumpWidget(
        MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: module.screen(store),
        ),
      );
      await settleNotebook(tester);
      await tester.tap(find.byKey(const ValueKey('notebook-template-order_intake')));
      await settleNotebook(tester);
      expect(find.byKey(const ValueKey('notebook-field-method')), findsNothing);

      await tester.tap(find.byKey(const ValueKey('notebook-pages-menu')));
      await settleNotebook(tester);
      await tester.tap(find.text('Customize'));
      await settleNotebook(tester);
      await revealSheet(
        tester,
        find.byKey(const ValueKey('notebook-template-reset')),
      );
      await tester.tap(find.byKey(const ValueKey('notebook-template-reset')));
      await settleNotebook(tester);
      expect(await store.get('template', 'order_intake'), isNull);

      await tester.tap(find.byKey(const ValueKey('notebook-new')));
      await settleNotebook(tester);
      // The method field lives with the optional details; open them first.
      final details = find.byKey(const ValueKey('notebook-details'));
      await scrollNotebook(tester, details);
      await tester.tap(details);
      await settleNotebook(tester);
      expect(find.byKey(const ValueKey('notebook-field-method')), findsOneWidget);
    });

    testWidgets('a duplicate lands on the shelf under its own name',
        (tester) async {
      final store = NexModuleStore(harness.services, module.id);
      await tester.pumpWidget(
        MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: module.screen(store),
        ),
      );
      await settleNotebook(tester);
      await tester.tap(find.byKey(const ValueKey('notebook-template-order_intake')));
      await settleNotebook(tester);
      await tester.tap(find.byKey(const ValueKey('notebook-pages-menu')));
      await settleNotebook(tester);
      await tester.tap(find.text('Customize'));
      await settleNotebook(tester);

      await revealSheet(
        tester,
        find.byKey(const ValueKey('notebook-template-duplicate')),
      );
      await tester.tap(find.byKey(const ValueKey('notebook-template-duplicate')));
      await settleNotebook(tester);
      await tester.enterText(
        find.byKey(const ValueKey('notebook-template-name')),
        'Cakes only',
      );
      await tester.tap(
        find.byKey(const ValueKey('notebook-template-name-confirm')),
      );
      await settleNotebook(tester);

      // Back on the shelf, where the new tile lives.
      await tester.pageBack();
      await settleNotebook(tester);
      await tester.scrollUntilVisible(
        find.text('Cakes only'),
        240,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.text('Cakes only'), findsOneWidget);
      final stored = await store.list('template');
      final made = stored.singleWhere((record) => record.id != 'order_intake');
      expect(made.body['base'], 'order_intake');
      expect(made.body['en'], 'Cakes only');
    });
  });
}
