import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nex_client/modules/module_api.dart';
import 'package:nex_client/modules/prompt_studio/prompt_model.dart';
import 'package:nex_client/modules/prompt_studio/studio_editor.dart';
import 'package:nex_client/modules/prompt_studio/studio_home.dart';
import 'package:nex_client/modules/prompt_studio/studio_repository.dart';
import 'package:nex_client/widgets/focus_reveal.dart';
import 'package:super_editor/super_editor.dart';

import '../../support/nex_harness.dart';
import '../../support/text_input.dart';

class FaultStore extends NexModuleStore {
  FaultStore(NexTestHarness h) : super(h.services, 'prompt_studio');
  bool badDraft = false, badWrite = false;
  @override
  Future<Map<String, Object?>?> get(String kind, String id) {
    if (kind == 'draft' && badDraft) throw StateError('unread draft');
    return super.get(kind, id);
  }

  @override
  Future<void> put(String kind, String id, Map<String, Object?> body) {
    if (kind == 'entry' && badWrite) throw StateError('failed save');
    return super.put(kind, id, body);
  }
}

Future<void> settleStudio(WidgetTester t) async {
  await t.pumpAndSettle();
  await t.runAsync(
    () => Future<void>.delayed(const Duration(milliseconds: 80)),
  );
  await t.pumpAndSettle();
}

Future<void> revealStudio(WidgetTester t, Finder target) async {
  for (final delta in [-350.0, 350.0]) {
    for (var i = 0; i < 12 && target.evaluate().isEmpty; i++) {
      await t.drag(find.byType(Scrollable).first, Offset(0, delta));
      await t.pumpAndSettle();
    }
  }
  await t.ensureVisible(target);
  await t.pumpAndSettle();
  await t.ensureVisible(target);
  await t.pumpAndSettle();
}

void main() {
  late NexTestHarness h;
  late FaultStore store;
  setUp(() async {
    h = await NexTestHarness.create(name: 'prompt_ui_');
    store = FaultStore(h);
  });
  tearDown(() => h.dispose());
  Widget app(Widget home) => MaterialApp(
    locale: const Locale('en'),
    localizationsDelegates: AppLocalizations.localizationsDelegates,
    supportedLocales: AppLocalizations.supportedLocales,
    home: home,
  );
  Future<void> home(WidgetTester t) async {
    await t.pumpWidget(app(StudioHome(store: store)));
    await settleStudio(t);
  }

  Future<void> enter(WidgetTester t, String key, String text) async {
    final f = find.byKey(ValueKey('studio-$key'));
    await revealStudio(t, f);
    await enterNexText(t, f, text);
    await t.pumpAndSettle();
  }

  Future<void> save(WidgetTester t) async {
    final f = find.byKey(const ValueKey('studio-save'));
    await revealStudio(t, f);
    await t.tap(f);
    await settleStudio(t);
  }

  TextEditingController fieldController(WidgetTester t, String key) =>
      t.widget<NexTextField>(find.byKey(ValueKey(key))).controller;

  Map<String, Object?> body() => {
    'v': 1,
    'title': 'My prompt',
    'body': 'Hello {{name}} / {{name}}',
    'category': 'Work',
    'notes': '',
    'future': true,
  };

  testWidgets('a partial preset cannot silently clear an edited field', (
    t,
  ) async {
    await store.put('entry', 'p', {
      ...body(),
      'body': 'Hello {{name}} in {{city}}',
    });
    await StudioRepository(store).putPreset('p', 'one', {
      'name': 'Example set',
      'values': {'name': 'Nex'},
    });
    await home(t);
    await t.tap(find.text('My prompt'));
    await settleStudio(t);
    await enterNexText(t, find.byKey(const ValueKey('fill-city')), 'Tehran');
    await settleStudio(t);
    await t.tap(find.byTooltip('Saved value sets'));
    await settleStudio(t);
    await t.tap(find.text('Example set'));
    await t.pumpAndSettle();
    await t.tap(find.text('Cancel'));
    await t.pumpAndSettle();
    expect(fieldController(t, 'fill-city').text, 'Tehran');
    await t.tap(find.text('Example set'));
    await t.pumpAndSettle();
    await t.tap(find.text('Replace'));
    await settleStudio(t);
    expect(fieldController(t, 'fill-city').text, isEmpty);
    expect(fieldController(t, 'fill-name').text, 'Nex');
  });

  testWidgets('Next blank focuses text, choices and invalid numbers', (
    t,
  ) async {
    await store.put('entry', 'p', {
      ...body(),
      'body': '{{name}} {{tone=[Formal|Warm]}} {{count#}}',
    });
    await home(t);
    await t.tap(find.text('My prompt'));
    await settleStudio(t);

    final next = find.byKey(const ValueKey('studio-next'));
    final name = find.byKey(const ValueKey('fill-name'));
    final count = find.byKey(const ValueKey('fill-count'));
    final formal = find.widgetWithText(ChoiceChip, 'Formal');
    await revealStudio(t, next);
    await t.tap(next);
    await t.pumpAndSettle();
    expect(t.widget<NexTextField>(name).focusNode!.hasFocus, isTrue);

    await enterNexText(t, name, 'Nex');
    await revealStudio(t, next);
    await t.tap(next);
    await t.pumpAndSettle();
    expect(t.widget<ChoiceChip>(formal).focusNode!.hasFocus, isTrue);

    await t.tap(formal);
    await revealStudio(t, count);
    await enterNexText(t, count, 'NaN');
    await t.pumpAndSettle();
    expect(find.text('count needs a number'), findsOneWidget);
    await revealStudio(t, next);
    await t.tap(next);
    await t.pumpAndSettle();
    expect(t.widget<NexTextField>(count).focusNode!.hasFocus, isTrue);

    await enterNexText(t, count, '۱۲٫۵');
    await t.pumpAndSettle();
    expect(find.text('count needs a number'), findsNothing);
    expect(
      t
          .widget<SelectableText>(find.byKey(const ValueKey('studio-preview')))
          .data,
      'Nex Formal ۱۲٫۵',
    );
  });

  testWidgets('starters are explicit drafts, never automatically saved data', (
    t,
  ) async {
    await home(t);
    expect(await store.list('entry'), isEmpty);
    final starter = find.text('A clear brief');
    await revealStudio(t, starter);
    await t.tap(starter);
    await settleStudio(t);
    expect(await store.list('entry'), isEmpty);
    await save(t);
    expect((await store.list('entry')).length, 1);
    expect(find.text('A clear brief'), findsWidgets);
  });
  testWidgets('back checkpoints and reopens unfinished editor input', (
    t,
  ) async {
    await home(t);
    await t.tap(find.byKey(const ValueKey('studio-add')));
    await settleStudio(t);
    await enter(t, 'title', 'Unfinished');
    await enter(t, 'body', 'Keep my words');
    await t.binding.handlePopRoute();
    await settleStudio(t);
    expect(await store.list('entry'), isEmpty);
    await t.tap(find.byKey(const ValueKey('studio-add')));
    await settleStudio(t);
    expect(
      t
          .widget<NexTextField>(find.byKey(const ValueKey('studio-title')))
          .controller
          .text,
      'Unfinished',
    );
    await save(t);
    expect((await store.list('entry')).single.body['body'], 'Keep my words');
  });
  testWidgets('failed save keeps input and retry creates exactly one record', (
    t,
  ) async {
    await home(t);
    await t.tap(find.byKey(const ValueKey('studio-add')));
    await settleStudio(t);
    await enter(t, 'title', 'Retry');
    await enter(t, 'body', '  Original text\n');
    store.badWrite = true;
    await save(t);
    expect(await store.list('entry'), isEmpty);
    expect(
      find.text('Could not save. Your input is still here; try again.'),
      findsOneWidget,
    );
    store.badWrite = false;
    await save(t);
    expect((await store.list('entry')).single.body['title'], 'Retry');
    expect(
      (await store.list('entry')).single.body['body'],
      '  Original text\n',
    );
  });
  testWidgets(
    'unread draft is not overwritten and Retry recovers its contents',
    (t) async {
      await store.put('draft', 'entry:prompt:new', {
        'v': 1,
        'base': '{}',
        'fields': {'title': 'Recovered', 'body': 'Saved draft'},
      });
      store.badDraft = true;
      await home(t);
      await t.tap(find.byKey(const ValueKey('studio-add')));
      await settleStudio(t);
      expect(find.byKey(const ValueKey('studio-body')), findsNothing);
      store.badDraft = false;
      await t.tap(find.text('Try again'));
      await settleStudio(t);
      expect(
        t
            .widget<NexTextField>(find.byKey(const ValueKey('studio-title')))
            .controller
            .text,
        'Recovered',
      );
    },
  );
  testWidgets(
    'successful copy uses literal values and clears the draft for the next visit',
    (t) async {
      final original = body();
      await store.put('entry', 'p', original);
      String? copied;
      var failCopy = true;
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(SystemChannels.platform, (call) async {
            if (call.method == 'Clipboard.setData') {
              if (failCopy) throw PlatformException(code: 'clipboard');
              copied = (call.arguments as Map)['text'] as String;
            }
            return null;
          });
      addTearDown(
        () => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(SystemChannels.platform, null),
      );
      await home(t);
      await t.tap(find.text('My prompt'));
      await settleStudio(t);
      expect(
        t
            .widget<FilledButton>(find.byKey(const ValueKey('studio-copy')))
            .onPressed,
        isNull,
      );
      await enterNexText(
        t,
        find.byKey(const ValueKey('fill-name')),
        r'$1 {{another}}',
      );
      await t.pumpAndSettle();
      final preview = t.widget<SelectableText>(
        find.byKey(const ValueKey('studio-preview')),
      );
      expect(preview.data, r'Hello $1 {{another}} / $1 {{another}}');
      await t.tap(find.byKey(const ValueKey('studio-copy')));
      await settleStudio(t);
      expect(copied, isNull);
      expect((await store.get('draft', 'fill:p'))?['fields'], {
        'name': r'$1 {{another}}',
      });
      failCopy = false;
      await t.tap(find.byKey(const ValueKey('studio-copy')));
      await settleStudio(t);
      expect(copied, preview.data);
      // Copying counts a use; the prompt's own words never change.
      final used = (await store.get('entry', 'p'))!;
      expect(used['title'], original['title']);
      expect(used['body'], original['body']);
      expect(used['uses'], 1);
      expect(used['lastUsedAt'], isA<String>());
      expect(await store.get('draft', 'fill:p'), isNull);
      final field = find.byKey(const ValueKey('fill-name'));
      final controller = t.widget<NexTextField>(field).controller;
      expect(controller.text, r'$1 {{another}}');
      controller.selection = const TextSelection.collapsed(offset: 1);
      await t.pump(const Duration(milliseconds: 300));
      await t.binding.handlePopRoute();
      await settleStudio(t);
      await t.tap(find.text('My prompt'));
      await settleStudio(t);
      expect(t.widget<NexTextField>(field).controller.text, isEmpty);
      expect(await store.get('draft', 'fill:p'), isNull);

      t.widget<NexTextField>(field).controller.selection =
          const TextSelection.collapsed(offset: 0);
      await t.pump(const Duration(milliseconds: 300));
      expect(await store.get('draft', 'fill:p'), isNull);

      await enterNexText(t, field, 'Unfinished');
      await t.binding.handlePopRoute();
      await settleStudio(t);
      await t.tap(find.text('My prompt'));
      await settleStudio(t);
      expect(t.widget<NexTextField>(field).controller.text, 'Unfinished');
    },
  );
  testWidgets('block insertion replaces the editor selection as a snapshot', (
    t,
  ) async {
    await store.put('entry', 'block', {
      'v': 1,
      'title': 'Be precise',
      'body': 'EXACT',
      'block': true,
    });
    await t.pumpWidget(app(StudioEditor(repo: StudioRepository(store))));
    await settleStudio(t);
    await enter(t, 'body', 'a XX b');
    final field = t.widget<NexTextField>(
      find.byKey(const ValueKey('studio-body')),
    );
    field.controller.selection = const TextSelection(
      baseOffset: 2,
      extentOffset: 4,
    );
    await revealStudio(t, find.byKey(const ValueKey('studio-insert')));
    await t.tap(find.byKey(const ValueKey('studio-insert')));
    await settleStudio(t);
    await t.tap(find.text('Be precise'));
    await settleStudio(t);
    expect(field.controller.text, 'a EXACT b');
    await store.put('entry', 'block', {
      'v': 1,
      'title': 'Be precise',
      'body': 'CHANGED',
      'block': true,
    });
    expect(field.controller.text, 'a EXACT b');
  });
  testWidgets(
    'old versions load into editor only after explicit confirmation',
    (t) async {
      final raw = {
        ...body(),
        'history': [
          {
            'title': 'Version 1',
            'body': 'Earlier text',
            'category': '',
            'notes': '',
          },
        ],
      };
      await store.put('entry', 'p', raw);
      await t.pumpWidget(
        app(
          StudioEditor(
            repo: StudioRepository(store),
            entry: PromptEntry('p', raw),
          ),
        ),
      );
      await settleStudio(t);
      await revealStudio(t, find.text('Earlier versions'));
      await t.tap(find.text('Earlier versions'));
      await settleStudio(t);
      await t.tap(find.text('Version 1'));
      await settleStudio(t);
      expect(find.text('What changed'), findsOneWidget);
      expect(find.text('− Earlier text'), findsOneWidget);
      expect((await store.get('entry', 'p'))!['body'], raw['body']);
      await t.tap(find.widgetWithText(FilledButton, 'Load into editor'));
      await settleStudio(t);
      await revealStudio(t, find.byKey(const ValueKey('studio-body')));
      expect(
        t
            .widget<NexTextField>(find.byKey(const ValueKey('studio-body')))
            .controller
            .text,
        'Earlier text',
      );
      expect((await store.get('entry', 'p'))!['body'], raw['body']);
      await save(t);
      final saved = (await store.get('entry', 'p'))!;
      expect(saved['body'], 'Earlier text');
      expect(saved['future'], true);
      expect((saved['history'] as List).first['body'], raw['body']);
    },
  );
  testWidgets(
    'conflicting edits can be saved as a copy without overwriting newer text',
    (t) async {
      final original = body();
      await store.put('entry', 'p', original);
      await home(t);
      await t.tap(find.text('My prompt'));
      await settleStudio(t);
      await t.tap(find.byTooltip('Edit'));
      await settleStudio(t);
      await enter(t, 'body', 'My unsaved work');
      await store.put('entry', 'p', {...original, 'body': 'Other writer'});
      await save(t);
      expect(
        find.textContaining('This item changed elsewhere.'),
        findsOneWidget,
      );
      final duplicate = find.widgetWithText(TextButton, 'Duplicate');
      await revealStudio(t, duplicate);
      await t.tap(duplicate);
      await settleStudio(t);
      final entries = await store.list('entry');
      expect(entries.length, 2);
      expect((await store.get('entry', 'p'))!['body'], 'Other writer');
      expect(entries.any((e) => e.body['body'] == 'My unsaved work'), isTrue);
    },
  );

  testWidgets('confirmed deletion offers Undo for the complete raw record', (
    t,
  ) async {
    final original = body();
    await store.put('entry', 'p', original);
    await home(t);
    await t.tap(find.byTooltip('More actions'));
    await t.pumpAndSettle();
    await t.tap(find.text('Delete'));
    await t.pumpAndSettle();
    await t.tap(find.widgetWithText(TextButton, 'Delete'));
    await settleStudio(t);
    expect(await store.get('entry', 'p'), isNull);
    await t.tap(find.text('Undo'));
    await settleStudio(t);
    expect(await store.get('entry', 'p'), original);
  });
  testWidgets(
    'favorites include reusable blocks and the Blocks filter stays independent',
    (t) async {
      await store.put('entry', 'p', {...body(), 'favorite': true});
      await store.put('entry', 'b', {
        ...body(),
        'title': 'My block',
        'block': true,
        'favorite': true,
      });
      await home(t);
      expect(find.text('My block'), findsNothing);
      await t.tap(find.text('Favorites'));
      await settleStudio(t);
      expect(find.text('My block'), findsOneWidget);
      expect(find.text('My prompt'), findsOneWidget);
      await t.tap(find.text('Blocks'));
      await settleStudio(t);
      expect(find.text('My block'), findsOneWidget);
      expect(find.text('My prompt'), findsNothing);
    },
  );

  // 2.9.0, step 4: the reported screen. Opening the keyboard over the body
  // field left its lower half covered — the scaffold made room, but only the
  // caret was scrolled into view. The app installs NexFocusReveal above the
  // Navigator; this is that path, on the real editor.
  testWidgets('the keyboard does not cover the body being edited', (t) async {
    await t.pumpWidget(
      MaterialApp(
        locale: const Locale('en'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        builder: (context, child) => NexFocusReveal(child: child!),
        home: StudioEditor(repo: StudioRepository(store)),
      ),
    );
    await settleStudio(t);
    final body = find.byKey(const ValueKey('studio-body'));
    await revealStudio(t, body);
    await t.tap(body);
    await t.pump();
    t.view.viewInsets = FakeViewPadding(bottom: 320 * t.view.devicePixelRatio);
    addTearDown(t.view.resetViewInsets);
    await t.pumpAndSettle();
    final screen = t.view.physicalSize / t.view.devicePixelRatio;
    expect(
      t.getRect(body).bottom,
      lessThanOrEqualTo(screen.height - 320 + 0.5),
      reason: 'the field box, not only the caret, has to stay in view',
    );
    await t.pumpWidget(const SizedBox());
  });

  // The keyboard follows the field: a title is one line and submits, while
  // the body keeps Enter for a line break. Both used to ask for the multiline
  // keyboard, because that was `NexTextField`'s default for every shape.
  testWidgets('the title asks for Done and the body keeps Enter', (t) async {
    await t.pumpWidget(
      MaterialApp(
        locale: const Locale('en'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: StudioEditor(repo: StudioRepository(store)),
      ),
    );
    await settleStudio(t);

    final title = find.byKey(const ValueKey('studio-title'));
    await revealStudio(t, title);
    final titleField = t.widget<TextField>(
      find.descendant(of: title, matching: find.byType(TextField)),
    );
    expect(titleField.keyboardType, TextInputType.text);
    expect(titleField.textInputAction, TextInputAction.done);

    final body = find.byKey(const ValueKey('studio-body'));
    await revealStudio(t, body);
    final bodyEditor = t.widget<SuperEditor>(
      find.descendant(of: body, matching: find.byType(SuperEditor)),
    );
    expect(
      bodyEditor.imeConfiguration?.keyboardActionButton,
      TextInputAction.newline,
    );
  });

  testWidgets('find and replace counts literally and replaces one', (t) async {
    await t.pumpWidget(app(StudioEditor(repo: StudioRepository(store))));
    await settleStudio(t);
    await enter(t, 'body', 'a X b X c X');
    final field = t.widget<NexTextField>(
      find.byKey(const ValueKey('studio-body')),
    );
    field.controller.selection = const TextSelection.collapsed(offset: 2);
    await revealStudio(t, find.byKey(const ValueKey('studio-find')));
    await t.tap(find.byKey(const ValueKey('studio-find')));
    await settleStudio(t);
    await enterNexText(t, find.byKey(const ValueKey('studio-find-field')), 'X');
    await t.pump();
    expect(find.text('3 matches'), findsOneWidget);
    // Mixed-direction text is matched as typed, never folded or re-read.
    await enterNexText(
      t,
      find.byKey(const ValueKey('studio-replace-field')),
      'سلام Y',
    );
    await t.tap(find.byKey(const ValueKey('studio-replace-one')));
    await settleStudio(t);
    expect(field.controller.text, 'a سلام Y b X c X');
    // The keyboard goes back to the text, not the sheet that just closed.
    expect(field.focusNode!.hasFocus, isTrue);
  });

  testWidgets('replace all is exactly one undo step', (t) async {
    await t.pumpWidget(app(StudioEditor(repo: StudioRepository(store))));
    await settleStudio(t);
    await enter(t, 'title', 'T');
    await enter(t, 'body', 'a X b X c X');
    final field = t.widget<NexTextField>(
      find.byKey(const ValueKey('studio-body')),
    );
    field.controller.selection = const TextSelection.collapsed(offset: 4);
    await revealStudio(t, find.byKey(const ValueKey('studio-find')));
    await t.tap(find.byKey(const ValueKey('studio-find')));
    await settleStudio(t);
    await enterNexText(t, find.byKey(const ValueKey('studio-find-field')), 'X');
    await enterNexText(
      t,
      find.byKey(const ValueKey('studio-replace-field')),
      'Y',
    );
    await t.tap(find.byKey(const ValueKey('studio-replace-all')));
    await settleStudio(t);
    expect(field.controller.text, 'a Y b Y c Y');
    expect(find.text('Replaced 3 times'), findsOneWidget);
    await enter(t, 'title', 'Edited after replacing');
    await t.tap(find.byKey(const ValueKey('studio-undo')));
    await settleStudio(t);
    // One step: the whole text and the caret as they were before it.
    expect(field.controller.text, 'a X b X c X');
    expect(field.controller.selection.baseOffset, 4);
    expect(field.focusNode!.hasFocus, isTrue);
    expect(fieldController(t, 'studio-title').text, 'Edited after replacing');
    // Nothing left to undo: the button is off, not a second step.
    expect(
      t.widget<IconButton>(find.byKey(const ValueKey('studio-undo'))).onPressed,
      isNull,
    );
    // A later edit to the body makes the previous snapshot unsafe to restore.
    await t.tap(find.byKey(const ValueKey('studio-find')));
    await settleStudio(t);
    await t.tap(find.byKey(const ValueKey('studio-replace-all')));
    await settleStudio(t);
    await enter(t, 'body', 'a Y b Y c Y extra text');
    expect(
      t.widget<IconButton>(find.byKey(const ValueKey('studio-undo'))).onPressed,
      isNull,
    );
    expect(field.controller.text, 'a Y b Y c Y extra text');
  });

  testWidgets(
    'focus mode keeps only the text, and the rest returns untouched',
    (t) async {
      await t.pumpWidget(app(StudioEditor(repo: StudioRepository(store))));
      await settleStudio(t);
      await enter(t, 'title', 'Deep work');
      await enter(t, 'body', 'Only the words');
      await revealStudio(t, find.byKey(const ValueKey('studio-focus')));
      await t.tap(find.byKey(const ValueKey('studio-focus')));
      await settleStudio(t);
      expect(find.byKey(const ValueKey('studio-title')), findsNothing);
      expect(find.byKey(const ValueKey('studio-body')), findsOneWidget);
      expect(find.byKey(const ValueKey('studio-insert')), findsNothing);
      expect(find.byKey(const ValueKey('studio-save')), findsNothing);
      expect(fieldController(t, 'studio-body').text, 'Only the words');
      expect(
        t
            .widget<NexTextField>(find.byKey(const ValueKey('studio-body')))
            .focusNode!
            .hasFocus,
        isTrue,
        reason: 'entering focus mode puts the caret in the text',
      );
      await enterNexText(
        t,
        find.byKey(const ValueKey('studio-body')),
        'Only the words, longer',
      );
      await t.tap(find.byKey(const ValueKey('studio-focus-exit')));
      await settleStudio(t);
      expect(find.byKey(const ValueKey('studio-title')), findsOneWidget);
      expect(fieldController(t, 'studio-title').text, 'Deep work');
      expect(fieldController(t, 'studio-body').text, 'Only the words, longer');
      await save(t);
      expect(
        (await store.list('entry')).single.body['body'],
        'Only the words, longer',
      );
    },
  );

  testWidgets('the library keeps four stable orders', (t) async {
    Future<void> put(
      String id,
      String title,
      String updated,
      int uses,
      String? lastUsed,
    ) async {
      await store.put('entry', id, {
        ...body(),
        // Distinct bodies keep the duplicate shelf out of the order check.
        'body': 'Hello $title',
        'title': title,
        'updatedAt': updated,
        'uses': uses,
        'lastUsedAt': ?lastUsed,
      });
    }

    await put(
      'z',
      'Zebra',
      '2026-11-01T10:00:00.000Z',
      1,
      '2026-11-02T10:00:00.000Z',
    );
    await put('a', 'Alpha', '2026-11-03T10:00:00.000Z', 5, null);
    await put(
      'm',
      'Middle',
      '2026-11-02T10:00:00.000Z',
      3,
      '2026-11-05T10:00:00.000Z',
    );
    await home(t);
    bool above(String top, String bottom) =>
        t.getTopLeft(find.text(top)).dy < t.getTopLeft(find.text(bottom)).dy;
    // The default is "last changed", the store's own order.
    expect(above('Alpha', 'Middle'), isTrue);
    expect(above('Middle', 'Zebra'), isTrue);
    Future<void> sortBy(String label) async {
      await t.tap(find.byKey(const ValueKey('studio-sort')));
      await t.pumpAndSettle();
      await t.tap(find.text(label));
      await settleStudio(t);
    }

    await sortBy('Title');
    expect(above('Alpha', 'Middle'), isTrue);
    expect(above('Middle', 'Zebra'), isTrue);
    await sortBy('Most used');
    expect(above('Alpha', 'Middle'), isTrue);
    expect(above('Middle', 'Zebra'), isTrue);
    await sortBy('Recently used');
    expect(above('Middle', 'Zebra'), isTrue);
    expect(above('Zebra', 'Alpha'), isTrue);
    await sortBy('Last changed');
    expect(above('Alpha', 'Middle'), isTrue);
    expect(above('Middle', 'Zebra'), isTrue);
  });

  testWidgets('tags filter the library and are edited from the row', (t) async {
    await store.put('entry', 'w', {
      ...body(),
      'body': 'Write the report',
      'title': 'Work prompt',
      'tags': ['work'],
    });
    await store.put('entry', 'h', {
      ...body(),
      'body': 'Water the plants',
      'title': 'Home prompt',
      'tags': ['home'],
    });
    await home(t);
    expect(find.byKey(const ValueKey('studio-tag-work')), findsOneWidget);
    expect(find.byKey(const ValueKey('studio-tag-home')), findsOneWidget);
    await t.tap(find.byKey(const ValueKey('studio-tag-work')));
    await settleStudio(t);
    expect(find.text('Work prompt'), findsOneWidget);
    expect(find.text('Home prompt'), findsNothing);
    // The one visible row's menu edits its tags.
    await t.tap(find.byTooltip('More actions'));
    await t.pumpAndSettle();
    await t.tap(find.text('Tags'));
    await settleStudio(t);
    // The sheet offers the library's tags and a place to write a new one.
    expect(find.byKey(const ValueKey('studio-tag-add')), findsOneWidget);
    expect(find.widgetWithText(FilterChip, 'work'), findsWidgets);
    await enterNexText(
      t,
      find.byKey(const ValueKey('studio-tag-add')),
      'urgent',
    );
    await t.tap(find.widgetWithText(TextButton, 'Add tag'));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const ValueKey('studio-tag-save')));
    await settleStudio(t);
    final saved = (await store.get('entry', 'w'))!;
    expect(saved['tags'], ['urgent', 'work']);
    expect(saved['body'], 'Write the report');
    expect(
      saved.containsKey('history'),
      isFalse,
      reason: 'tagging is not a text revision',
    );
    expect(find.text('Tags saved'), findsOneWidget);
    // The new tag is offered by the row, and clearing shows everything again.
    expect(find.byKey(const ValueKey('studio-tag-urgent')), findsOneWidget);
    await t.tap(find.byKey(const ValueKey('studio-tag-clear')));
    await settleStudio(t);
    expect(find.text('Home prompt'), findsOneWidget);
    // A tag is searchable like any other text.
    final search = find.byKey(const ValueKey('studio-search'));
    await enterNexText(t, search, 'URGENT');
    await settleStudio(t);
    expect(find.text('Work prompt'), findsOneWidget);
    expect(find.text('Home prompt'), findsNothing);
  });

  testWidgets('the lab opens from the row menu and the workbench', (t) async {
    await store.put('entry', 'p', body());
    await home(t);
    await t.tap(find.byTooltip('More actions'));
    await t.pumpAndSettle();
    await t.tap(find.text('Prompt lab'));
    await settleStudio(t);
    expect(find.text('Record a result'), findsWidgets);
    expect(
      find.text('Editing and saving adds earlier versions here.'),
      findsOneWidget,
    );
    await t.binding.handlePopRoute();
    await settleStudio(t);
    await t.tap(find.text('My prompt'));
    await settleStudio(t);
    await t.tap(find.byKey(const ValueKey('studio-lab-open')));
    await settleStudio(t);
    expect(find.text('Not used yet'), findsOneWidget);
  });
}
