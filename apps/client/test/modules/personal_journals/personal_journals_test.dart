import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nex_client/modules/module_api.dart';
import 'package:nex_client/modules/personal_journals/module.dart';
import 'package:nex_client/modules/personal_journals/templates.dart';

import 'package:nex_client/screens/tools_screen.dart';

import '../../support/nex_harness.dart';
import '../../support/notebook_test_flows.dart';
import '../../support/text_input.dart';

void main() {
  testNotebookModule(const PersonalJournalsModule(), [21, 29, 30, 31, 35]);

  testWidgets('first save keeps both reflection halves after switching', (
    tester,
  ) async {
    const module = PersonalJournalsModule();
    final harness = await NexTestHarness.create(name: 'journal_phases_');
    addTearDown(harness.dispose);
    await harness.preferences.setModuleOn(module.id, true);
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: ToolsScreen(
          services: harness.services,
          preferences: harness.preferences,
        ),
      ),
    );
    await settleNotebook(tester);
    await tester.tap(find.text(module.strings.en['title']!));
    await settleNotebook(tester);
    final template = find.byKey(
      const ValueKey('notebook-template-five_minutes'),
    );
    await tester.ensureVisible(template);
    await tester.tap(template);
    await settleNotebook(tester);
    await tester.tap(find.byKey(const ValueKey('notebook-new')));
    await settleNotebook(tester);

    Future<void> choosePhase(String label) async {
      final phase = find.byKey(const ValueKey('notebook-field-phase'));
      await scrollNotebook(tester, phase);
      await tester.tap(phase);
      await tester.pumpAndSettle();
      await tester.tap(find.text(label).last);
      await tester.pumpAndSettle();
    }

    await choosePhase('Morning');
    await enterNotebook(tester, 'intention', 'Call Maryam');
    await choosePhase('Evening');
    await enterNotebook(tester, 'important', 'A quiet lunch');
    final save = find.byKey(const ValueKey('notebook-save'));
    await scrollNotebook(tester, save);
    await tester.tap(save);
    await settleNotebook(tester);

    final store = NexModuleStore(harness.services, module.id);
    final records = await tester.runAsync(() => store.list('page'));
    expect(records, hasLength(1));
    final saved = records!.single;
    expect(saved.body['phase'], 'evening');
    expect(saved.body['important'], 'A quiet lunch');
    expect(saved.body['intention'], 'Call Maryam');

    await tester.tap(find.byKey(ValueKey('notebook-page-${saved.id}')));
    await settleNotebook(tester);
    await choosePhase('Morning');
    final morning = find.byKey(const ValueKey('notebook-field-intention'));
    await scrollNotebook(tester, morning);
    final input = find.descendant(of: morning, matching: nexInputs()).first;
    expect(nexInputController(tester, input).text, 'Call Maryam');
  });

  group('Five Minutes with Myself keeps the half that is out of sight', () {
    final template = personalJournalsTemplates.firstWhere(
      (template) => template.key == 'five_minutes',
    );
    final morning = <String, Object?>{
      'template': 'five_minutes',
      'date': '2026-03-01T00:00:00.000',
      'phase': 'morning',
      'intention': 'Walk before work',
      'smallAction': 'Call Maryam',
      'future': 7,
    };

    test(
      'switching a saved morning page to evening keeps the morning text',
      () {
        final raw = {
          'date': '2026-03-01',
          'phase': 'evening',
          'important': 'A quiet lunch',
          'feelings': 'Calm',
        };
        expect(template.validate(raw), isEmpty);
        final saved = template.encode(morning, raw);
        expect(saved['phase'], 'evening');
        expect(saved['important'], 'A quiet lunch');
        expect(saved['intention'], 'Walk before work');
        expect(saved['smallAction'], 'Call Maryam');
        expect(saved['future'], 7, reason: 'unknown fields are kept');
      },
    );

    test('switching back shows and edits the kept text', () {
      final evening = template.encode(morning, {
        'date': '2026-03-01',
        'phase': 'evening',
        'important': 'A quiet lunch',
      });
      final back = template.encode(evening, {
        'date': '2026-03-01',
        'phase': 'morning',
        'intention': 'Walk after work',
        'smallAction': 'Call Maryam',
      });
      expect(back['intention'], 'Walk after work');
      expect(back['important'], 'A quiet lunch');
    });

    test('clearing a visible field still removes it', () {
      final saved = template.encode(morning, {
        'date': '2026-03-01',
        'phase': 'morning',
        'intention': '',
        'smallAction': 'Call Maryam',
      });
      expect(saved.containsKey('intention'), isFalse);
      expect(saved['smallAction'], 'Call Maryam');
    });

    test('clearing a field before switching still removes the text', () {
      final saved = template.encode(morning, {
        'date': '2026-03-01',
        'phase': 'evening',
        'intention': '',
        'important': 'A quiet lunch',
      });
      expect(saved.containsKey('intention'), isFalse);
      expect(saved['smallAction'], 'Call Maryam');
    });

    test('a new page with no input does not invent the hidden half', () {
      final saved = template.encode(const {}, {
        'date': '2026-03-01',
        'phase': 'evening',
        'important': 'A quiet lunch',
      });
      expect(saved.containsKey('intention'), isFalse);
      expect(saved['important'], 'A quiet lunch');
    });
  });
}
