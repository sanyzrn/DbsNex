import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nex_client/modules/module_api.dart';
import 'package:nex_client/screens/modules_screen.dart';

import 'nex_harness.dart';
import 'text_input.dart';

void testNotebookModule(NotebookShelfModule module, List<int> numbers) {
  for (final template in module.templates) {
    test(
      '#${template.number} ${template.key}: all fields validate and round trip',
      () {
        expect(module.templates.map((template) => template.number), numbers);
        final keys = template.fields.map((field) => field.key).toSet();
        expect(keys, hasLength(template.fields.length));
        expect(keys, contains(template.titleKey));
        for (final field in template.fields.where((field) => field.required)) {
          expect(template.validate({}), contains(field.key));
        }
        final raw = {
          for (final field in template.fields)
            field.key: notebookFixture(field),
        };
        expect(template.validate(raw), isEmpty);
        final saved = template.encode({'future': 7}, raw);
        expect(saved['future'], 7);
        expect(saved['template'], template.key);
        expect(template.validate(saved), isEmpty);
        for (final field in template.fields.where(
          (field) => template.shows(field, raw),
        )) {
          final value = saved[field.key];
          expect(value, isNotNull, reason: field.key);
          if (field.input == NotebookInput.date) {
            expect(notebookDay(value), isNotNull);
          }
          if (field.input == NotebookInput.money) expect(value, isA<int>());
          if (field.input == NotebookInput.person) {
            expect(notebookMap(value)['name'], 'Sample');
          }
        }
        expect(template.encode(saved, raw), saved);
        for (final field in template.fields) {
          final invalid = switch (field.input) {
            NotebookInput.date => '2026-02-30',
            NotebookInput.time => '27:75',
            NotebookInput.money || NotebookInput.count => '1.5',
            NotebookInput.reference ||
            NotebookInput.photo => 'javascript://unsafe',
            _ => null,
          };
          if (invalid != null) {
            expect(
              template.validate({...raw, field.key: invalid}),
              contains(field.key),
            );
          }
        }
      },
    );
  }

  group('Tools flow', () {
    late NexTestHarness harness;
    setUp(() async {
      harness = await NexTestHarness.create(name: 'notebook_');
      await harness.preferences.setModuleOn(module.id, true);
    });
    tearDown(() => harness.dispose());

    testWidgets('new page saves, reopens and archives', (tester) async {
      final template = module.templates.first;
      await tester.pumpWidget(
        MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: ModulesScreen(
            services: harness.services,
            preferences: harness.preferences,
          ),
        ),
      );
      await settleNotebook(tester);
      await tester.tap(find.byKey(ValueKey('module-${module.id}-go')));
      await settleNotebook(tester);
      if (module.templates.length > 1) {
        await tester.tap(
          find.byKey(ValueKey('notebook-template-${template.key}')),
        );
        await settleNotebook(tester);
      }
      await tester.tap(find.byKey(const ValueKey('notebook-new')));
      await settleNotebook(tester);
      for (final field in template.fields.where((field) => field.required)) {
        if (field.input == NotebookInput.date) continue;
        await enterNotebook(
          tester,
          field.key,
          notebookFixture(field) as String,
        );
      }
      final save = find.byKey(const ValueKey('notebook-save'));
      await scrollNotebook(tester, save);
      await tester.tap(save);
      await settleNotebook(tester);
      final store = NexModuleStore(harness.services, module.id);
      final records = await tester.runAsync(() => store.list('page'));
      expect(records, hasLength(1));
      final row = find.byKey(ValueKey('notebook-page-${records!.single.id}'));
      await tester.tap(row);
      await settleNotebook(tester);
      expect(
        find.byKey(ValueKey('notebook-field-${template.titleKey}')),
        findsOneWidget,
      );
      await tester.tap(find.byKey(const ValueKey('notebook-archive')));
      await settleNotebook(tester);
      expect(row, findsNothing);
      await tester.tap(find.byKey(const ValueKey('notebook-archive-filter')));
      await settleNotebook(tester);
      expect(row, findsOneWidget);
    });
  });
}

Object notebookFixture(NotebookField field) => switch (field.input) {
  NotebookInput.date => '2026-12-06',
  NotebookInput.time => '08:30',
  NotebookInput.money => '۱٬۰۰۰',
  NotebookInput.count => '10',
  NotebookInput.choice => field.options.first.key,
  NotebookInput.checks => [field.options.first.key],
  NotebookInput.rows => [
    {
      for (final column in field.columns) column.key: notebookFixture(column),
      'future': true,
    },
  ],
  NotebookInput.reference ||
  NotebookInput.photo => 'https://example.org/photo.jpg',
  _ => 'Sample',
};

Future<void> enterNotebook(
  WidgetTester tester,
  String field,
  String value,
) async {
  final finder = find.byKey(ValueKey('notebook-field-$field'));
  await scrollNotebook(tester, finder);
  await enterNexText(
    tester,
    find.descendant(of: finder, matching: nexInputs()).first,
    value,
  );
}

Future<void> settleNotebook(WidgetTester tester) async {
  await tester.pump();
  await tester.runAsync(
    () => Future<void>.delayed(const Duration(milliseconds: 50)),
  );
  await tester.pumpAndSettle();
}

Future<void> scrollNotebook(WidgetTester tester, Finder target) async {
  if (target.evaluate().isNotEmpty) {
    await tester.ensureVisible(target);
    return;
  }
  await tester.scrollUntilVisible(
    target,
    150,
    scrollable: find
        .descendant(
          of: find.byKey(const ValueKey('notebook-editor-scroll')),
          matching: find.byType(Scrollable),
        )
        .first,
  );
}
