import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nex_client/widgets/nex_paragraph_editor.dart';
import 'package:super_editor/super_editor.dart';
import 'package:super_editor/src/test/ime.dart';

/// Line breaks that are not `\n` become paragraphs, in every path.
///
/// The document model has one paragraph per line and joins them with `\n`.
/// CRLF and CR were already normalized; the remaining Unicode mandatory
/// breaks — vertical tabulation, form feed, next line (U+0085), line
/// separator (U+2028) and paragraph separator (U+2029) — used to pass
/// straight through a paste, an IME insertion and an opening note, and sat
/// inside a paragraph as invisible characters that no surface can display,
/// that counted against `maxLength`, and that search, sync and export then
/// carried as garbage. These tests pin the whole set as one contract:
/// whatever way the break arrives, it is a paragraph boundary.
void main() {
  Future<TextEditingController> pump(
    WidgetTester tester, {
    required String text,
    TextSelection? selection,
    int? maxLength,
    bool asField = false,
  }) async {
    final controller = TextEditingController(text: text);
    if (selection != null) controller.selection = selection;
    addTearDown(controller.dispose);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SizedBox(
            height: 400,
            child: NexParagraphEditor(
              controller: controller,
              autofocus: true,
              maxLength: maxLength,
              asField: asField,
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    return controller;
  }

  TextEditingValue imeValue(WidgetTester tester) {
    final state = tester.testTextInput.editingState!;
    expect(
      state,
      isNotNull,
      reason: 'the engine publishes its text to the IME',
    );
    return TextEditingValue(
      text: state['text']! as String,
      selection: TextSelection(
        baseOffset: (state['selectionBase'] as int?) ?? -1,
        extentOffset: (state['selectionExtent'] as int?) ?? -1,
      ),
    );
  }

  void insertThroughIme(
    WidgetTester tester,
    DeltaTextInputClient client,
    String inserted,
  ) {
    final value = imeValue(tester);
    final at = value.selection.isValid
        ? value.selection.end
        : value.text.length;
    client.updateEditingValueWithDeltas([
      TextEditingDeltaInsertion(
        oldText: value.text,
        textInserted: inserted,
        insertionOffset: at,
        selection: TextSelection.collapsed(offset: at + inserted.length),
        composing: TextRange.empty,
      ),
    ]);
  }

  List<String> paragraphs(WidgetTester tester) => [
    for (final element in find.bySubtype<TextComponent>().evaluate())
      (element.widget as TextComponent).text.toPlainText(),
  ];

  List<TextDirection?> directions(WidgetTester tester) => [
    for (final element in find.bySubtype<TextComponent>().evaluate())
      (element.widget as TextComponent).textDirection,
  ];

  Future<void> paste(
    WidgetTester tester,
    String clipboardText, {
    bool cut = false,
  }) async {
    final messenger = tester.binding.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
      if (call.method == 'Clipboard.getData') {
        return <String, Object?>{'text': clipboardText};
      }
      return null;
    });
    addTearDown(
      () => messenger.setMockMethodCallHandler(SystemChannels.platform, null),
    );
    await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
    await tester.sendKeyEvent(
      cut ? LogicalKeyboardKey.keyX : LogicalKeyboardKey.keyV,
    );
    await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
    await tester.pumpAndSettle();
  }

  testWidgets('a pasted line separator becomes a paragraph break', (
    tester,
  ) async {
    final controller = await pump(
      tester,
      text: 'سلام دنیا',
      selection: const TextSelection.collapsed(offset: 5),
    );

    await paste(tester, 'one\u2028two\u000Bthree\u0085four\u2029five\fsix');

    expect(controller.text, 'سلام one\ntwo\nthree\nfour\nfive\nsixدنیا');
    expect(paragraphs(tester), [
      'سلام one',
      'two',
      'three',
      'four',
      'five',
      'sixدنیا',
    ]);
  });

  testWidgets('paste with separators is one undo step back to before', (
    tester,
  ) async {
    final controller = await pump(
      tester,
      text: 'سلام',
      selection: const TextSelection.collapsed(offset: 4),
    );

    await paste(tester, 'a\u2028b\rc');
    expect(controller.text, 'سلامa\nb\nc');

    tester.widget<SuperEditor>(find.byType(SuperEditor)).editor.undo();
    await tester.pumpAndSettle();
    expect(controller.text, 'سلام');
  });

  testWidgets('a note that opens with separators is built as paragraphs', (
    tester,
  ) async {
    final controller = await pump(
      tester,
      text: 'سلام\u2028Hello\u000Bworld',
      selection: const TextSelection.collapsed(offset: 4),
    );

    // The normalization is published to the controller too, so its offsets
    // agree with the document's from the first frame.
    expect(controller.text, 'سلام\nHello\nworld');
    expect(paragraphs(tester), ['سلام', 'Hello', 'world']);
    expect(controller.selection, const TextSelection.collapsed(offset: 4));
  });

  testWidgets('the caret maps across an opening CRLF normalization', (
    tester,
  ) async {
    final controller = await pump(
      tester,
      text: 'سلام\r\nHello',
      selection: const TextSelection.collapsed(offset: 6),
    );

    expect(controller.text, 'سلام\nHello');
    expect(paragraphs(tester), ['سلام', 'Hello']);
    // Old offset 6 sat between the `\r` and the `\n`; either side of the
    // break is a caret the editor can occupy, and it stays on the first
    // paragraph's side of it.
    expect(controller.selection.extentOffset, anyOf(4, 5));
    expect(
      find.descendant(
        of: find.byType(SuperEditor),
        matching: find.bySubtype<TextComponent>(),
      ),
      findsNWidgets(2),
    );
  });

  testWidgets('a paragraph separator typed through the IME splits the line', (
    tester,
  ) async {
    final controller = await pump(
      tester,
      text: 'سلام',
      selection: const TextSelection.collapsed(offset: 4),
    );

    insertThroughIme(tester, imeClientGetter(), '\u2028Hello');
    await tester.pumpAndSettle();

    expect(controller.text, 'سلام\nHello');
    expect(paragraphs(tester), ['سلام', 'Hello']);
    // Each paragraph keeps its own side, exactly as a typed `\n` would.
    expect(directions(tester), [TextDirection.rtl, TextDirection.ltr]);
  });

  testWidgets('a separated paragraph takes its own direction on open', (
    tester,
  ) async {
    await pump(tester, text: 'سلام\u2028Hello');

    expect(directions(tester), [TextDirection.rtl, TextDirection.ltr]);
  });

  testWidgets('each separator counts as one character against maxLength', (
    tester,
  ) async {
    final controller = await pump(
      tester,
      text: 'ab\u2028cd',
      selection: const TextSelection.collapsed(offset: 5),
      maxLength: 5,
    );

    // 'ab\ncd' is five characters once normalized: within the limit, the
    // whole note stays. The next character past it does not.
    expect(controller.text, 'ab\ncd');

    insertThroughIme(tester, imeClientGetter(), 'X');
    await tester.pumpAndSettle();
    expect(controller.text, 'ab\ncd');
  });

  testWidgets('forward delete at a separator joins the paragraphs', (
    tester,
  ) async {
    final controller = await pump(
      tester,
      text: 'a\u2028b',
      selection: const TextSelection.collapsed(offset: 1),
    );
    expect(controller.text, 'a\nb');

    await tester.sendKeyEvent(LogicalKeyboardKey.delete);
    await tester.pumpAndSettle();

    expect(controller.text, 'ab');
  });

  testWidgets('backspace at a separator-joined paragraph start merges it', (
    tester,
  ) async {
    final controller = await pump(
      tester,
      text: 'a\u2028b',
      selection: const TextSelection.collapsed(offset: 2),
    );
    expect(controller.text, 'a\nb');

    await tester.sendKeyEvent(LogicalKeyboardKey.backspace);
    await tester.pumpAndSettle();

    expect(controller.text, 'ab');
  });

  testWidgets('a separator inside a replacement is split like a typed one', (
    tester,
  ) async {
    final controller = await pump(
      tester,
      text: 'سلام\nHello',
      selection: const TextSelection(baseOffset: 0, extentOffset: 10),
      asField: true,
    );
    expect(controller.text, 'سلام\nHello');

    final semantics = tester.widget<Semantics>(
      find.byWidgetPredicate(
        (widget) =>
            widget is Semantics &&
            widget.properties.textField == true &&
            widget.properties.onSetText != null,
      ),
    );
    semantics.properties.onSetText!('یک\u2028دو');
    await tester.pumpAndSettle();

    expect(controller.text, 'یک\nدو');
    expect(paragraphs(tester), ['یک', 'دو']);
  });
}
