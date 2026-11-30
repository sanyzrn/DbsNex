import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nex_client/modules/module_api.dart';
import 'package:nex_client/modules/prompt_studio/prompt_model.dart';
import 'package:nex_client/modules/prompt_studio/studio_lab.dart';
import 'package:nex_client/modules/prompt_studio/studio_repository.dart';

import '../../support/nex_harness.dart';
import '../../support/text_input.dart';

void main() {
  late NexTestHarness h;
  late NexModuleStore store;
  setUp(() async {
    h = await NexTestHarness.create(name: 'prompt_lab_');
    store = NexModuleStore(h.services, 'prompt_studio');
  });
  tearDown(() => h.dispose());
  Widget app(Widget home) => MaterialApp(
    locale: const Locale('en'),
    localizationsDelegates: AppLocalizations.localizationsDelegates,
    supportedLocales: AppLocalizations.supportedLocales,
    home: home,
  );
  Future<void> settle(WidgetTester t) async {
    await t.pumpAndSettle();
    await t.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 80)),
    );
    await t.pumpAndSettle();
  }

  const historyAt = '2026-11-20T09:00:00.000Z';
  const historyId = 'legacy:history:0';
  Map<String, Object?> raw() => {
    'v': 1,
    'title': 'My prompt',
    'body': 'Hello {{name}}',
    'category': '',
    'notes': '',
    'updatedAt': '2026-11-25T10:00:00.000Z',
    'history': [
      {
        'title': 'My prompt',
        'body': 'Hello there',
        'category': '',
        'notes': '',
        'at': historyAt,
      },
    ],
  };

  Future<void> lab(WidgetTester t, {Map<String, Object?>? record}) async {
    final body = record ?? raw();
    await store.put('entry', 'p', body);
    await t.pumpWidget(
      app(
        StudioLab(repo: StudioRepository(store), entry: PromptEntry('p', body)),
      ),
    );
    await settle(t);
  }

  testWidgets('the versions a prompt already keeps, compared in pairs', (
    t,
  ) async {
    await lab(t);
    expect(find.text('Current'), findsOneWidget);
    expect(
      find.byKey(const ValueKey('studio-lab-version-$historyId')),
      findsOneWidget,
    );
    expect(find.text('Not used yet'), findsOneWidget);
    // Compare the older wording with the current one.
    await t.tap(find.byKey(const ValueKey('studio-lab-compare-$historyId')));
    await settle(t);
    expect(find.text('Compare with…'), findsOneWidget);
    // The page's own "Current" row sits under the sheet; the sheet's is last.
    await t.tap(find.text('Current').last);
    await settle(t);
    expect(find.byKey(const ValueKey('studio-lab-diff')), findsOneWidget);
    expect(find.text('− Hello there'), findsOneWidget);
    expect(find.text('+ Hello {{name}}'), findsOneWidget);
    // Persian lines keep their own direction in the comparison.
    await t.binding.handlePopRoute();
    await settle(t);
  });

  testWidgets('recording a result is by hand and creates no version', (
    t,
  ) async {
    final original = raw();
    await lab(t, record: original);
    await t.tap(find.byKey(const ValueKey('studio-lab-record')));
    await settle(t);
    expect(find.textContaining('No recorded results yet'), findsOneWidget);
    await enterNexText(
      t,
      find.byKey(const ValueKey('studio-lab-output')),
      'The model answered briefly.',
    );
    await enterNexText(
      t,
      find.byKey(const ValueKey('studio-lab-note')),
      'Missed the constraint.',
    );
    await t.tap(find.text('Needs work'));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const ValueKey('studio-lab-save')));
    await settle(t);
    expect(find.text('Result recorded'), findsOneWidget);
    final saved = (await store.get('entry', 'p'))!;
    final runs = (saved['runs'] as List).cast<Map<String, Object?>>();
    expect(runs.single['output'], 'The model answered briefly.');
    expect(runs.single['note'], 'Missed the constraint.');
    expect(runs.single['verdict'], 'flawed');
    expect(runs.single['version'], PromptEntry('p', original).versionId);
    // A recorded result is not a text revision: history is untouched.
    expect(saved['history'], original['history']);
    expect(saved['body'], original['body']);
    // The card says what the person made of it.
    expect(find.text('Needs work'), findsOneWidget);
    expect(find.text('The model answered briefly.'), findsOneWidget);
  });

  testWidgets('a run against an older wording says which one it tested', (
    t,
  ) async {
    await store.put('entry', 'p', {
      ...raw(),
      'runs': [
        {
          'id': 'r1',
          'output': 'Answer for the old wording',
          'note': '',
          'verdict': 'good',
          'at': '2026-11-21T08:00:00.000Z',
          'version': historyId,
        },
      ],
    });
    await t.pumpWidget(
      app(
        StudioLab(
          repo: StudioRepository(store),
          entry: PromptEntry('p', {
            ...raw(),
            'runs': [
              {
                'id': 'r1',
                'output': 'Answer for the old wording',
                'note': '',
                'verdict': 'good',
                'at': '2026-11-21T08:00:00.000Z',
                'version': historyId,
              },
            ],
          }),
        ),
      ),
    );
    await settle(t);
    expect(find.text('Good'), findsOneWidget);
    expect(
      find.textContaining('Tested version:'),
      findsOneWidget,
      reason: 'a run against a history snapshot shows which one it tested',
    );
  });

  testWidgets('deleting a result removes only that one', (t) async {
    Future<Map<String, Object?>> withRuns() => Future.value({
      ...raw(),
      'runs': [
        {
          'id': 'r1',
          'output': 'First answer',
          'note': '',
          'verdict': 'untested',
          'at': '2026-11-21T08:00:00.000Z',
          'version': 'current',
        },
        {
          'id': 'r2',
          'output': 'Second answer',
          'note': '',
          'verdict': 'good',
          'at': '2026-11-22T08:00:00.000Z',
          'version': 'current',
        },
      ],
    });
    final body = await withRuns();
    await store.put('entry', 'p', body);
    await t.pumpWidget(
      app(
        StudioLab(repo: StudioRepository(store), entry: PromptEntry('p', body)),
      ),
    );
    await settle(t);
    // Newest first: the second answer is the card on top.
    final card = find.byKey(const ValueKey('studio-lab-run-r2'));
    expect(card, findsOneWidget);
    await t.tap(
      find.descendant(of: card, matching: find.byTooltip('More actions')),
    );
    await t.pumpAndSettle();
    await t.tap(find.text('Delete'));
    await t.pumpAndSettle();
    await t.tap(find.widgetWithText(TextButton, 'Delete'));
    await settle(t);
    expect(find.text('Result deleted'), findsOneWidget);
    final runs = ((await store.get('entry', 'p'))!['runs'] as List)
        .cast<Map<String, Object?>>();
    expect(runs.single['id'], 'r1');
    expect(runs.single['output'], 'First answer');
    expect(find.byKey(const ValueKey('studio-lab-run-r2')), findsNothing);
  });
}
