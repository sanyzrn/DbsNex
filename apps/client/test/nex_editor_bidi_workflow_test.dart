import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nex_client/l10n/app_localizations.dart';
import 'package:nex_client/platform/nex_preferences.dart';
import 'package:nex_client/widgets/nex_paragraph_editor.dart';
import 'package:nex_client/widgets/note_editor_sheet.dart';
import 'package:nex_ui/nex_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:super_editor/src/test/ime.dart';
import 'package:super_editor/super_editor.dart';
import 'package:super_editor/super_editor_test.dart' show SuperEditorRobot;

import 'support/text_input.dart';

/// Double-taps the word that holds [absoluteOffset] in the joined text,
/// whichever paragraph it sits in.
Future<void> _selectWordAt(WidgetTester tester, int absoluteOffset) async {
  final editor = tester.widget<SuperEditor>(find.byType(SuperEditor));
  var remaining = absoluteOffset;
  for (final node in editor.editor.document) {
    final length = node is TextNode ? node.text.length : 0;
    if (remaining <= length) {
      await tester.doubleTapAtDocumentPosition(
        DocumentPosition(
          nodeId: node.id,
          nodePosition: TextNodePosition(offset: remaining),
        ),
        find.byType(SuperEditor),
      );
      await tester.pumpAndSettle();
      return;
    }
    remaining -= length + 1;
  }
  fail('No paragraph contains offset $absoluteOffset');
}

/// Editing a note the way it is actually written: Persian and English in the
/// same document, sometimes in the same line, with the keyboard's own
/// composing sessions, the selection menu's formatting, and the arrows
/// between the two scripts.
///
/// Each test here walks one whole workflow — the keystrokes, the gestures and
/// the menu commands in their real order — and asserts what the person sees
/// at every step: the note's plain string, the caret's place in it, the
/// direction each paragraph was laid out in, and the cluster a harakah
/// belongs to.
void main() {
  testWidgets('writing a mixed note, line by line, through the keyboard', (
    tester,
  ) async {
    final controller = TextEditingController();
    addTearDown(controller.dispose);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SizedBox(
            height: 300,
            child: NexParagraphEditor(controller: controller, autofocus: true),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final client = imeClientGetter();
    // A keyboard composes against its own text — the editor does not
    // republish mid-composition — so the deltas are built on this side's
    // own running copy of the IME text.
    var imeText = tester.testTextInput.editingState!['text']! as String;

    Future<void> type(String word) async {
      // The composing region covers the word being typed, as a keyboard
      // composes one word at a time.
      final wordStart = imeText.length;
      for (var i = 0; i < word.length; i++) {
        final at = imeText.length;
        client.updateEditingValueWithDeltas([
          TextEditingDeltaInsertion(
            oldText: imeText,
            textInserted: word[i],
            insertionOffset: at,
            selection: TextSelection.collapsed(offset: at + 1),
            composing: TextRange(start: wordStart, end: at + 1),
          ),
        ]);
        imeText += word[i];
        await tester.pump();
      }
      // The word is committed by the next tap of the space bar.
      final spaceAt = imeText.length;
      client.updateEditingValueWithDeltas([
        TextEditingDeltaInsertion(
          oldText: imeText,
          textInserted: ' ',
          insertionOffset: spaceAt,
          selection: TextSelection.collapsed(offset: spaceAt + 1),
          composing: TextRange(start: spaceAt, end: spaceAt),
        ),
      ]);
      imeText += ' ';
      await tester.pumpAndSettle();
    }

    await type('سلام');
    expect(controller.text, 'سلام ');
    // The space committed the word: the composing region is collapsed at
    // the caret, which is the state every reader of the value treats as
    // "no composition in progress".
    expect(controller.value.composing.isCollapsed, isTrue);

    await type('دنیا');
    expect(controller.text, 'سلام دنیا ');

    // A newline opens the second paragraph, and it takes its own direction
    // from its own text — not from the Persian line above it.
    final newlineAt = imeText.length;
    client.updateEditingValueWithDeltas([
      TextEditingDeltaInsertion(
        oldText: imeText,
        textInserted: '\n',
        insertionOffset: newlineAt,
        selection: TextSelection.collapsed(offset: newlineAt + 1),
        composing: TextRange.empty,
      ),
    ]);
    // The split republishes the serializer's text — one paragraph at a
    // time — so the keyboard's copy is whatever came back.
    imeText = tester.testTextInput.editingState!['text']! as String;
    await tester.pumpAndSettle();
    await type('Hello');
    expect(controller.text, 'سلام دنیا \nHello ');

    final lines = [
      for (final element in find.bySubtype<TextComponent>().evaluate())
        (
          element.widget as TextComponent,
          text: (element.widget as TextComponent).text.toPlainText(),
        ),
    ];
    expect(lines.map((line) => line.text), ['سلام دنیا ', 'Hello ']);
    expect(lines.map((line) => line.$1.textDirection), [
      TextDirection.rtl,
      TextDirection.ltr,
    ]);
    expect(lines.map((line) => line.$1.textAlign), [
      TextAlign.right,
      TextAlign.left,
    ]);
  });

  testWidgets('a Persian word with harakat stays whole while composing', (
    tester,
  ) async {
    final controller = TextEditingController();
    addTearDown(controller.dispose);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SizedBox(
            height: 300,
            child: NexParagraphEditor(controller: controller, autofocus: true),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final client = imeClientGetter();
    var imeText = tester.testTextInput.editingState!['text']! as String;
    final wordStart = imeText.length;

    // «کتاب» with a kasra on the ک: the keyboard sends the base letter, then
    // its harakah, then the rest, all inside one composing region, each
    // against its own running text.
    const word = 'کِتاب';
    for (var i = 0; i < word.length; i++) {
      final at = imeText.length;
      client.updateEditingValueWithDeltas([
        TextEditingDeltaInsertion(
          oldText: imeText,
          textInserted: word[i],
          insertionOffset: at,
          selection: TextSelection.collapsed(offset: at + 1),
          composing: TextRange(start: wordStart, end: at + 1),
        ),
      ]);
      imeText += word[i];
      await tester.pump();
    }
    await tester.pumpAndSettle();

    expect(controller.text, word);
    expect(controller.value.composing, TextRange(start: 0, end: word.length));
    expect(controller.selection, TextSelection.collapsed(offset: word.length));
    expect(controller.text.characters.length, 4);

    // Commit the composition with the caret just after the letter and kasra.
    client.updateEditingValueWithDeltas([
      TextEditingDeltaNonTextUpdate(
        oldText: imeText,
        selection: TextSelection.collapsed(offset: wordStart + 'کِ'.length),
        composing: TextRange.empty,
      ),
    ]);
    await tester.pumpAndSettle();
    expect(controller.selection, const TextSelection.collapsed(offset: 2));
    await simulateKeyDownEvent(LogicalKeyboardKey.backspace);
    await simulateKeyUpEvent(LogicalKeyboardKey.backspace);
    await tester.pumpAndSettle();
    expect(controller.text, 'تاب');
  });

  testWidgets('the arrows walk a mixed line the way it is drawn', (
    tester,
  ) async {
    const note = 'نکس Nex را باز کن';
    final controller = TextEditingController(text: note);
    controller.selection = const TextSelection.collapsed(offset: 2);
    addTearDown(controller.dispose);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SizedBox(
            height: 300,
            child: NexParagraphEditor(controller: controller, autofocus: true),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    Future<void> press(LogicalKeyboardKey key) async {
      await simulateKeyDownEvent(key);
      await simulateKeyUpEvent(key);
      await tester.pump();
    }

    int caret() => controller.selection.extentOffset;

    // «نکس» is drawn right to left: from its middle, the right arrow goes
    // back toward the line's start (offset 0), the left arrow forward.
    await press(LogicalKeyboardKey.arrowRight);
    expect(caret(), 1);
    await press(LogicalKeyboardKey.arrowRight);
    expect(caret(), 0);

    // Set down inside «Nex» and walk it left to right, as it is drawn.
    controller.selection = const TextSelection.collapsed(offset: 6);
    await tester.pump();
    await press(LogicalKeyboardKey.arrowRight);
    expect(caret(), 7, reason: 'inside the English word, right moves right');
    await press(LogicalKeyboardKey.arrowLeft);
    expect(caret(), 6);

    // At the document's own edges, an arrow toward the edge does nothing:
    // the reading start of «نکس» is drawn on the right, its end on the left.
    controller.selection = const TextSelection.collapsed(offset: 0);
    await tester.pump();
    await press(LogicalKeyboardKey.arrowRight);
    expect(caret(), 0, reason: 'right at the reading start goes nowhere');
    controller.selection = TextSelection.collapsed(offset: note.length);
    await tester.pump();
    await press(LogicalKeyboardKey.arrowLeft);
    expect(
      caret(),
      note.length,
      reason: 'left at the reading end goes nowhere',
    );

    // Every interior step is reversible: right then left returns to the
    // same place, including across the joins of the two scripts.
    for (final start in [1, 2, 4, 6, 8, 10, 12, 14, 15]) {
      controller.selection = TextSelection.collapsed(offset: start);
      await tester.pump();
      await press(LogicalKeyboardKey.arrowRight);
      final afterRight = caret();
      await press(LogicalKeyboardKey.arrowLeft);
      expect(
        caret(),
        start,
        reason:
            'right then left did not return to $start (went to $afterRight)',
      );
    }
  });

  testWidgets('formatting, cutting and undoing a mixed selection', (
    tester,
  ) async {
    const note = 'سلام دنیا\nHello world\nنکس Nex را باز کن';
    final controller = TextEditingController(text: note);
    addTearDown(controller.dispose);
    SharedPreferences.setMockInitialValues({});
    final preferences = await NexPreferences.load();
    addTearDown(preferences.dispose);
    String? clipboardText;
    final messenger = tester.binding.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
      if (call.method == 'Clipboard.setData') {
        clipboardText =
            (call.arguments as Map<Object?, Object?>)['text'] as String;
      }
      if (call.method == 'Clipboard.hasStrings') return {'value': true};
      if (call.method == 'Clipboard.getData') {
        return {'text': clipboardText};
      }
      return null;
    });
    addTearDown(
      () => messenger.setMockMethodCallHandler(SystemChannels.platform, null),
    );

    await tester.pumpWidget(
      MaterialApp(
        theme: nexLightTheme(),
        locale: const Locale('en'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(
          body: SizedBox(
            height: 400,
            child: NexParagraphEditor(
              controller: controller,
              autofocus: true,
              formatting: true,
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    // The English word inside the Persian paragraph, chosen by a double tap
    // as the reader would choose it.
    final nexOffset = note.indexOf('Nex');
    await _selectWordAt(tester, nexOffset + 1);
    expect(controller.selection.textInside(controller.text), 'Nex');

    await chooseNexFormat(tester, 'Bold');
    expect(controller.text, 'سلام دنیا\nHello world\nنکس **Nex** را باز کن');
    // The selection becomes the formatted word: the next command acts on it.
    expect(controller.selection.textInside(controller.text), 'Nex');

    // Undo takes the markdown back and leaves the word chosen.
    tester.widget<SuperEditor>(find.byType(SuperEditor)).editor.undo();
    await tester.pumpAndSettle();
    expect(controller.text, note);
    expect(controller.selection.textInside(controller.text), 'Nex');

    // Cut a selection that crosses the paragraphs and both scripts, with
    // the keyboard a hardware keyboard gives: the clipboard holds whole
    // graphemes and the note closes the gap.
    final formatted = controller.text;
    controller.selection = TextSelection(
      baseOffset: formatted.indexOf('دنیا'),
      extentOffset: formatted.indexOf('را'),
    );
    await tester.pumpAndSettle();
    await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
    await tester.sendKeyEvent(LogicalKeyboardKey.keyX);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
    await tester.pumpAndSettle();

    expect(clipboardText, 'دنیا\nHello world\nنکس Nex ');
    expect(controller.text, 'سلام را باز کن');
    expect(
      controller.selection,
      const TextSelection.collapsed(offset: 'سلام '.length),
    );

    // Paste it back, the same way: the paragraphs come back, each with its
    // own direction.
    await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
    await tester.sendKeyEvent(LogicalKeyboardKey.keyV);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
    await tester.pumpAndSettle();
    expect(controller.text, note);
    final directions = [
      for (final element in find.bySubtype<TextComponent>().evaluate())
        (element.widget as TextComponent).textDirection,
    ];
    expect(directions, [
      TextDirection.rtl,
      TextDirection.ltr,
      TextDirection.rtl,
    ]);
    expect(tester.takeException(), isNull);
  });

  testWidgets('the note editor sheet writes a mixed note end to end', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    final preferences = await NexPreferences.load();
    addTearDown(preferences.dispose);
    String? saved;
    await tester.pumpWidget(
      MaterialApp(
        theme: nexLightTheme(),
        locale: const Locale('en'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Builder(
          builder: (context) => Scaffold(
            body: TextButton(
              onPressed: () async {
                saved = await NoteEditorSheet.show(
                  context,
                  initial: 'Hello',
                  preferences: preferences,
                );
              },
              child: const Text('open'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();

    // A paragraph in the other script continues the note.
    final field = find.byType(NexParagraphEditor);
    await enterNexText(tester, field, 'Hello\nسلام دنیا');
    await tester.pumpAndSettle();

    // Bold the Persian half through the same menu the note sheet offers.
    await _selectWordAt(tester, 'Hello\n'.length + 2);
    expect(
      (tester.widget<NexParagraphEditor>(field).controller).selection
          .textInside('Hello\nسلام دنیا'),
      'سلام',
    );
    await chooseNexFormat(tester, 'Bold');
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('Save'));
    await tester.pumpAndSettle();

    expect(saved, 'Hello\n**سلام** دنیا');
    expect(tester.testTextInput.isVisible, isFalse);
    expect(tester.takeException(), isNull);
  });
}
