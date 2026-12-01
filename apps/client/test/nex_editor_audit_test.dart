import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nex_client/l10n/app_localizations.dart';
import 'package:nex_client/platform/nex_preferences.dart';
import 'package:nex_client/widgets/nex_paragraph_editor.dart';
import 'package:nex_client/widgets/note_editor_sheet.dart';
import 'package:nex_ui/nex_ui.dart';
import 'package:nex_ui/widgets/nex_selection_highlight.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:super_editor/super_editor.dart';
import 'package:super_editor/super_editor_test.dart' show SuperEditorInspector;
import 'package:super_editor/src/test/ime.dart';

import 'support/text_input.dart';

void main() {
  group('nexLevelSelectionRects', () {
    test('merges horizontally overlapping runs while preserving bidi gaps', () {
      final levelled = nexLevelSelectionRects(const [
        Rect.fromLTRB(10, 2, 60, 22),
        Rect.fromLTRB(55, 0, 110, 24),
        Rect.fromLTRB(140, 3, 200, 21),
      ]);

      expect(levelled, hasLength(2));
      expect(levelled[0], const Rect.fromLTRB(10, 0, 110, 24));
      expect(levelled[1], const Rect.fromLTRB(140, 0, 200, 24));
    });

    test('clamps vertical overlap between consecutive visual rows', () {
      final levelled = nexLevelSelectionRects(const [
        Rect.fromLTRB(0, 0, 120, 26),
        Rect.fromLTRB(0, 22, 120, 48),
      ]);

      expect(levelled, hasLength(2));
      expect(levelled[0].bottom, lessThanOrEqualTo(levelled[1].top));
      expect(levelled[0].bottom, closeTo(24.0, 0.001));
      expect(levelled[1].top, closeTo(24.0, 0.001));
    });
  });

  group('nexDirectionOf UAX #9 neutrals', () {
    test(
      'treats Arabic-Indic per mille/ten thousand and sajdah as neutral',
      () {
        expect(nexDirectionOf('\u0609 100'), isNull);
        expect(nexDirectionOf('\u060A 100'), isNull);
        expect(nexDirectionOf('\u06E9'), isNull);
        expect(nexDirectionOf('\u0609 Hello'), TextDirection.ltr);
      },
    );
  });

  group('NexParagraphEditor audit refinements', () {
    Future<TextEditingController> pumpEditor(
      WidgetTester tester, {
      required String text,
      TextSelection? selection,
      bool formatting = true,
      ThemeData? theme,
    }) async {
      final controller = TextEditingController(text: text);
      if (selection != null) controller.selection = selection;
      addTearDown(controller.dispose);
      await tester.pumpWidget(
        MaterialApp(
          theme: theme ?? nexDarkTheme(),
          locale: const Locale('en'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(
            body: SizedBox(
              width: 360,
              height: 400,
              child: NexParagraphEditor(
                controller: controller,
                autofocus: true,
                formatting: formatting,
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      return controller;
    }

    testWidgets('uses themed caret, transparent SuperText selection, and '
        'minimal single-rule stylesheet', (tester) async {
      final theme = nexDarkTheme();
      await pumpEditor(tester, text: 'Hello\nWorld', theme: theme);

      final superEditor = tester.widget<SuperEditor>(find.byType(SuperEditor));
      expect(superEditor.selectionStyles.selectionColor, Colors.transparent);
      expect(superEditor.selectionStyles.highlightEmptyTextBlocks, isFalse);
      final context = tester.element(find.byType(SuperEditor));
      expect(
        SuperEditorAndroidControlsScope.rootOf(context).controlsColor,
        theme.colorScheme.primary,
      );
      expect(
        SuperEditorIosControlsScope.rootOf(context).handleColor,
        theme.colorScheme.primary,
      );
      expect(superEditor.stylesheet.rules, hasLength(1));

      // The caret layer is the app's own now: it paints only for the focused
      // field, but the style it paints is still the theme's accent.
      final caretOverlay = tester.widget<CaretDocumentOverlay>(
        find.byType(CaretDocumentOverlay),
      );
      expect(caretOverlay.caretStyle.color, theme.colorScheme.primary);
      expect(caretOverlay.displayCaretWithExpandedSelection, isTrue);
    });

    testWidgets('contextual selection menu integrates formatting and supports '
        'undo/redo', (tester) async {
      final controller = await pumpEditor(tester, text: 'one two three');
      await selectNexWord(tester, 5);
      final toolbar = find.byKey(DocumentKeys.mobileToolbar);
      expect(toolbar, findsOneWidget);
      // Icons carry the four editing commands; their labels are the tooltips
      // and the words a screen reader speaks. Paste stays off because the
      // clipboard is empty, which is the point of asking before offering it.
      for (final label in ['Cut', 'Copy', 'Select all']) {
        expect(
          find.descendant(of: toolbar, matching: find.byTooltip(label)),
          findsOneWidget,
        );
      }
      expect(
        find.descendant(of: toolbar, matching: find.byTooltip('Paste')),
        findsNothing,
      );
      await tester.tap(find.byTooltip('Formatting'));
      await tester.pumpAndSettle();
      for (final label in [
        'Bold',
        'Italic',
        'Mono',
        'Strikethrough',
        'Quote',
        'Link',
        'Regular',
      ]) {
        expect(find.text(label), findsOneWidget);
      }
      await tester.tap(find.text('Bold'));
      await tester.pumpAndSettle();
      expect(controller.text, 'one **two** three');

      final engine = tester
          .widget<SuperEditor>(find.byType(SuperEditor))
          .editor;
      engine.undo();
      await tester.pumpAndSettle();
      expect(controller.text, 'one two three');
      expect(controller.selection.textInside(controller.text), 'two');
      expect(tester.testTextInput.isVisible, isTrue);

      engine.redo();
      await tester.pumpAndSettle();
      expect(controller.text, 'one **two** three');
    });

    testWidgets('expanding selection preserves the paragraph render parents', (
      tester,
    ) async {
      final controller = await pumpEditor(tester, text: 'سلام\nEnglish');
      List<RenderObject?> parents() => find
          .bySubtype<TextComponent>()
          .evaluate()
          .map((element) => element.renderObject!.parent)
          .toList();
      final before = parents();
      expect(before, hasLength(2));
      controller.selection = const TextSelection(
        baseOffset: 1,
        extentOffset: 9,
      );
      await tester.pumpAndSettle();
      expect(parents(), orderedEquals(before));
    });

    testWidgets(
      'multiline cut remains undoable when the IME ends composition',
      (tester) async {
        final controller = await pumpEditor(
          tester,
          text: 'سلام دنیا\nHello world',
          selection: const TextSelection(baseOffset: 5, extentOffset: 15),
        );
        final editor = tester
            .widget<SuperEditor>(find.byType(SuperEditor))
            .editor;
        final node = editor.document.first.id;
        editor.execute([
          ChangeComposingRegionRequest(
            DocumentRange(
              start: DocumentPosition(
                nodeId: node,
                nodePosition: const TextNodePosition(offset: 5),
              ),
              end: DocumentPosition(
                nodeId: node,
                nodePosition: const TextNodePosition(offset: 9),
              ),
            ),
          ),
        ]);
        expect(controller.value.composing, const TextRange(start: 5, end: 9));
        String? copied;
        final pending = Completer<void>();
        final messenger = tester.binding.defaultBinaryMessenger;
        messenger.setMockMethodCallHandler(SystemChannels.platform, (
          call,
        ) async {
          if (call.method == 'Clipboard.setData') {
            copied =
                (call.arguments as Map<Object?, Object?>)['text'] as String;
            await pending.future;
          }
          return null;
        });
        addTearDown(
          () =>
              messenger.setMockMethodCallHandler(SystemChannels.platform, null),
        );
        await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
        await tester.sendKeyEvent(LogicalKeyboardKey.keyX);
        await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
        await tester.pump();
        expect(copied, 'دنیا\nHello');
        editor.execute([const ClearComposingRegionRequest()]);
        expect(controller.value.composing, TextRange.empty);
        pending.complete();
        await tester.pumpAndSettle();
        expect(controller.text, 'سلام  world');
        expect(controller.selection, const TextSelection.collapsed(offset: 5));
        editor.undo();
        await tester.pumpAndSettle();
        expect(controller.text, 'سلام دنیا\nHello world');
      },
    );

    testWidgets(
      'paste normalizes CRLF and CR in a mixed selection, with undo',
      (tester) async {
        const initial = 'سلام دنیا\nHello world';
        final controller = await pumpEditor(
          tester,
          text: initial,
          selection: const TextSelection(baseOffset: 15, extentOffset: 5),
        );
        final messenger = tester.binding.defaultBinaryMessenger;
        messenger.setMockMethodCallHandler(SystemChannels.platform, (
          call,
        ) async {
          if (call.method == 'Clipboard.getData') {
            return {'text': 'Nex\r\nآزمایش\rپایان'};
          }
          return null;
        });
        addTearDown(
          () =>
              messenger.setMockMethodCallHandler(SystemChannels.platform, null),
        );
        await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
        await tester.sendKeyEvent(LogicalKeyboardKey.keyV);
        await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
        await tester.pumpAndSettle();
        expect(controller.text, 'سلام Nex\nآزمایش\nپایان world');
        final editor = tester
            .widget<SuperEditor>(find.byType(SuperEditor))
            .editor;
        editor.undo();
        await tester.pumpAndSettle();
        expect(controller.text, initial);
        expect(editor.composer.selection, isNotNull);
        expect(tester.testTextInput.isVisible, isTrue);
      },
    );

    testWidgets('cut leaves text intact when the selection moves mid-copy', (
      tester,
    ) async {
      final controller = await pumpEditor(tester, text: 'one two three');
      final copying = Completer<void>();
      String? copied;
      final messenger = tester.binding.defaultBinaryMessenger;
      messenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
        if (call.method == 'Clipboard.setData') {
          copied = (call.arguments as Map<Object?, Object?>)['text'] as String;
          await copying.future;
        }
        return null;
      });
      addTearDown(
        () => messenger.setMockMethodCallHandler(SystemChannels.platform, null),
      );
      await selectNexWord(tester, 5);
      await tester.tap(find.byTooltip('Cut'));
      await tester.pump();
      controller.selection = const TextSelection(
        baseOffset: 8,
        extentOffset: 13,
      );
      copying.complete();
      await tester.pumpAndSettle();
      expect(copied, 'two');
      expect(controller.text, 'one two three');
    });

    testWidgets(
      'Android selection handles extend a Persian word into Latin text',
      (tester) async {
        final controller = await pumpEditor(
          tester,
          text: 'سلام دنیا\nHello world',
        );
        await selectNexWord(tester, 2);
        expect(controller.selection.textInside(controller.text), 'سلام');
        final editor = find.byType(SuperEditor);
        final layout = SuperEditorInspector.findDocumentLayout(editor);
        final document = tester.widget<SuperEditor>(editor).editor.document;
        final initial = layout.getRectForPosition(
          DocumentPosition(
            nodeId: document.first.id,
            nodePosition: const TextNodePosition(offset: 4),
          ),
        )!;
        final endpoint = layout.getRectForPosition(
          DocumentPosition(
            nodeId: document.last.id,
            nodePosition: const TextNodePosition(offset: 5),
          ),
        )!;
        final handle = SuperEditorInspector.findMobileExtentDragHandle(editor);
        final gesture = await tester.startGesture(tester.getCenter(handle));
        await gesture.moveBy(endpoint.center - initial.center);
        await tester.pump();
        await gesture.up();
        await tester.pumpAndSettle();
        expect(controller.selection.start, 0);
        expect(controller.selection.end, greaterThan('سلام دنیا\n'.length));
        expect(controller.text, 'سلام دنیا\nHello world');
        expect(tester.testTextInput.isVisible, isTrue);
      },
    );

    testWidgets('Ctrl+B and Ctrl+I toggle markdown formatting when enabled', (
      tester,
    ) async {
      final controller = await pumpEditor(
        tester,
        text: 'hello world',
        selection: const TextSelection(baseOffset: 0, extentOffset: 5),
        formatting: true,
      );

      await simulateKeyDownEvent(LogicalKeyboardKey.controlLeft);
      await simulateKeyDownEvent(LogicalKeyboardKey.keyB);
      await simulateKeyUpEvent(LogicalKeyboardKey.keyB);
      await simulateKeyUpEvent(LogicalKeyboardKey.controlLeft);
      await tester.pumpAndSettle();
      expect(controller.text, '**hello** world');

      await simulateKeyDownEvent(LogicalKeyboardKey.controlLeft);
      await simulateKeyDownEvent(LogicalKeyboardKey.keyI);
      await simulateKeyUpEvent(LogicalKeyboardKey.keyI);
      await simulateKeyUpEvent(LogicalKeyboardKey.controlLeft);
      await tester.pumpAndSettle();
      expect(controller.text, '**_hello_** world');
    });
    Future<void> controlKey(
      LogicalKeyboardKey key,
      PhysicalKeyboardKey physical,
    ) async {
      // The web event format accepts Unicode logical keys independently
      // of the physical scan code. The Android test key map is US-only.
      const control = LogicalKeyboardKey.controlLeft;
      await simulateKeyDownEvent(control, platform: 'web');
      try {
        await simulateKeyDownEvent(key, platform: 'web', physicalKey: physical);
        await simulateKeyUpEvent(key, platform: 'web', physicalKey: physical);
      } finally {
        await simulateKeyUpEvent(control, platform: 'web');
      }
    }

    testWidgets(
      'Persian shortcuts use physical keys, Latin shortcuts use letters',
      (tester) async {
        final controller = await pumpEditor(
          tester,
          text: 'سلام دنیا',
          selection: const TextSelection(baseOffset: 0, extentOffset: 4),
        );

        // A remapped Latin B must still format. A Latin letter on the
        // physical B key must keep its own meaning.
        await controlKey(LogicalKeyboardKey.keyF, PhysicalKeyboardKey.keyB);
        await tester.pumpAndSettle();
        expect(controller.text, 'سلام دنیا');
        await controlKey(LogicalKeyboardKey.keyB, PhysicalKeyboardKey.keyF);
        await tester.pumpAndSettle();
        expect(controller.text, '**سلام** دنیا');

        await controlKey(
          const LogicalKeyboardKey(0x0630),
          PhysicalKeyboardKey.keyB,
        );
        await tester.pumpAndSettle();
        expect(controller.text, 'سلام دنیا');

        await controlKey(
          const LogicalKeyboardKey(0x0647),
          PhysicalKeyboardKey.keyI,
        );
        await tester.pumpAndSettle();
        expect(controller.text, '_سلام_ دنیا');
      },
    );

    testWidgets(
      'Persian hardware undo, redo and select all follow the physical '
      'keys',
      (tester) async {
        final controller = await pumpEditor(tester, text: 'سلام دنیا');
        // A history entry, through the IME as a person makes one.
        final client = imeClientGetter();
        final value = tester.testTextInput.editingState!;
        final text = value['text']! as String;
        final at = value['selectionExtent'] as int;
        client.updateEditingValueWithDeltas([
          TextEditingDeltaInsertion(
            oldText: text,
            textInserted: 'x',
            insertionOffset: at,
            selection: TextSelection.collapsed(offset: at + 1),
            composing: TextRange.empty,
          ),
        ]);
        await tester.pumpAndSettle();
        expect(controller.text, contains('x'));

        // Undo with the Persian letter the Z key sends on a Persian layout.
        await controlKey(
          const LogicalKeyboardKey(0x0638),
          PhysicalKeyboardKey.keyZ,
        );
        await tester.pumpAndSettle();
        expect(controller.text, 'سلام دنیا');

        // Redo with Shift+Z on the same physical key.
        await simulateKeyDownEvent(
          LogicalKeyboardKey.controlLeft,
          platform: 'web',
        );
        await simulateKeyDownEvent(
          LogicalKeyboardKey.shiftLeft,
          platform: 'web',
        );
        await simulateKeyDownEvent(
          const LogicalKeyboardKey(0x0638),
          platform: 'web',
          physicalKey: PhysicalKeyboardKey.keyZ,
        );
        await simulateKeyUpEvent(
          const LogicalKeyboardKey(0x0638),
          platform: 'web',
          physicalKey: PhysicalKeyboardKey.keyZ,
        );
        await simulateKeyUpEvent(LogicalKeyboardKey.shiftLeft, platform: 'web');
        await simulateKeyUpEvent(
          LogicalKeyboardKey.controlLeft,
          platform: 'web',
        );
        await tester.pumpAndSettle();
        expect(controller.text, contains('x'));

        // Undo, then redo with Ctrl+Y on the physical Y key.
        await controlKey(
          const LogicalKeyboardKey(0x0638),
          PhysicalKeyboardKey.keyZ,
        );
        await tester.pumpAndSettle();
        expect(controller.text, 'سلام دنیا');
        await controlKey(
          const LogicalKeyboardKey(0x063A),
          PhysicalKeyboardKey.keyY,
        );
        await tester.pumpAndSettle();
        expect(controller.text, contains('x'));

        // Select all with the Persian letter the A key sends.
        await controlKey(
          const LogicalKeyboardKey(0x0634),
          PhysicalKeyboardKey.keyA,
        );
        await tester.pumpAndSettle();
        expect(controller.selection.baseOffset, 0);
        expect(controller.selection.extentOffset, controller.text.length);
      },
    );

    testWidgets('Persian hardware shortcuts copy, cut and paste a selection', (
      tester,
    ) async {
      final controller = await pumpEditor(
        tester,
        text: 'سلام دنیا',
        selection: const TextSelection(baseOffset: 0, extentOffset: 4),
      );
      String? copied;
      final messenger = tester.binding.defaultBinaryMessenger;
      messenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
        if (call.method == 'Clipboard.setData') {
          copied = (call.arguments as Map<Object?, Object?>)['text'] as String;
        }
        if (call.method == 'Clipboard.getData') return {'text': copied};
        return null;
      });
      addTearDown(
        () => messenger.setMockMethodCallHandler(SystemChannels.platform, null),
      );

      await controlKey(
        const LogicalKeyboardKey(0x0632),
        PhysicalKeyboardKey.keyC,
      );
      await tester.pumpAndSettle();
      expect(copied, 'سلام');
      expect(controller.text, 'سلام دنیا');

      await controlKey(
        const LogicalKeyboardKey(0x0637),
        PhysicalKeyboardKey.keyX,
      );
      await tester.pumpAndSettle();
      expect(controller.text, ' دنیا');

      await controlKey(
        const LogicalKeyboardKey(0x0631),
        PhysicalKeyboardKey.keyV,
      );
      await tester.pumpAndSettle();
      expect(controller.text, 'سلام دنیا');
    });
  });

  group('NoteEditorSheet UI/UX refinements', () {
    testWidgets('removes header A format icon, enables contextual formatting, '
        'and renders a distinct editor surface', (tester) async {
      SharedPreferences.setMockInitialValues({});
      final preferences = await NexPreferences.load();
      addTearDown(preferences.dispose);

      await tester.pumpWidget(
        MaterialApp(
          theme: nexLightTheme(),
          locale: const Locale('en'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(
            body: NoteEditorSheet(
              initial: 'Sample note text',
              preferences: preferences,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byTooltip('Formatting'), findsNothing);

      final editor = tester.widget<NexParagraphEditor>(
        find.byType(NexParagraphEditor),
      );
      expect(editor.formatting, isTrue);

      final surface = tester.widget<AnimatedContainer>(
        find.byKey(const ValueKey('note-editor-surface')),
      );
      final decoration = surface.decoration! as BoxDecoration;
      expect(decoration.color, isNotNull);
      expect(decoration.border, isNotNull);
    });
  });
}
