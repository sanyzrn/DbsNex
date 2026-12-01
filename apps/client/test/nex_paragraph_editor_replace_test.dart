import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nex_client/widgets/nex_paragraph_editor.dart';
import 'package:super_editor/super_editor.dart';
import 'package:super_editor/src/test/ime.dart';

/// Replacements that cross paragraph boundaries.
///
/// `_replaceText` used to compute the insertion position before the deletion
/// ran. When the deleted range began at a paragraph's start, Super Editor
/// removed that whole node; the insertion then pointed at a node that no
/// longer existed, and the replacement silently vanished — leaving only the
/// part of the last paragraph that was after the selection. These tests pin
/// the selection-based replacement that moves the caret to the surviving
/// position first.
void main() {
  Future<TextEditingController> pump(
    WidgetTester tester, {
    required String text,
    required TextSelection selection,
    int? maxLength,
    bool asField = false,
    ValueChanged<String>? onChanged,
  }) async {
    final controller = TextEditingController(text: text);
    controller.selection = selection;
    addTearDown(controller.dispose);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SizedBox(
            height: 400,
            child: NexParagraphEditor(
              controller: controller,
              autofocus: true,
              formatting: true,
              maxLength: maxLength,
              asField: asField,
              onChanged: onChanged,
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    return controller;
  }

  Future<void> bold(WidgetTester tester) async {
    await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
    await tester.sendKeyEvent(LogicalKeyboardKey.keyB);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
    await tester.pumpAndSettle();
  }

  testWidgets('bold ending inside the second paragraph keeps the suffix', (
    tester,
  ) async {
    final controller = await pump(
      tester,
      text: 'سلام\nHello',
      selection: const TextSelection(baseOffset: 0, extentOffset: 9),
    );

    await bold(tester);

    // The selection excludes the final «o», so the marker pair closes before
    // it and the untouched suffix remains after the replacement.
    expect(controller.text, '**سلام\nHell**o');
  });

  testWidgets('bold spanning both whole paragraphs keeps every character', (
    tester,
  ) async {
    final controller = await pump(
      tester,
      text: 'سلام\nHello',
      selection: const TextSelection(baseOffset: 0, extentOffset: 10),
    );

    await bold(tester);

    expect(controller.text, '**سلام\nHello**');
  });

  testWidgets('bold ending at the second paragraph\'s start keeps the break', (
    tester,
  ) async {
    final controller = await pump(
      tester,
      text: 'سلام\nHello',
      selection: const TextSelection(baseOffset: 0, extentOffset: 5),
    );

    await bold(tester);

    expect(controller.text, '**سلام**\nHello');
  });

  testWidgets('bold starting at the first paragraph\'s end keeps both sides', (
    tester,
  ) async {
    final controller = await pump(
      tester,
      text: 'سلام\nHello',
      selection: const TextSelection(baseOffset: 4, extentOffset: 7),
    );

    await bold(tester);

    expect(controller.text, 'سلام\n**He**llo');
  });

  testWidgets('undo restores the text after a cross-paragraph replacement', (
    tester,
  ) async {
    final controller = await pump(
      tester,
      text: 'سلام\nHello',
      selection: const TextSelection(baseOffset: 0, extentOffset: 9),
    );

    await bold(tester);
    expect(controller.text, '**سلام\nHell**o');

    final editor = tester.widget<SuperEditor>(find.byType(SuperEditor)).editor;
    editor.undo();
    await tester.pumpAndSettle();

    expect(controller.text, 'سلام\nHello');
  });

  testWidgets('a cross-paragraph replacement publishes only the final text', (
    tester,
  ) async {
    final changes = <String>[];
    await pump(
      tester,
      text: 'سلام\nHello',
      selection: const TextSelection(baseOffset: 0, extentOffset: 9),
      onChanged: changes.add,
    );

    await bold(tester);

    expect(changes, ['**سلام\nHell**o']);
  });

  testWidgets('a semantics replacement with newlines lands in the right node', (
    tester,
  ) async {
    final controller = await pump(
      tester,
      text: 'سلام\nHello',
      selection: const TextSelection.collapsed(offset: 10),
      asField: true,
    );

    final semantics = tester.widget<Semantics>(
      find.byWidgetPredicate(
        (widget) =>
            widget is Semantics &&
            widget.properties.textField == true &&
            widget.properties.onSetText != null,
      ),
    );
    semantics.properties.onSetText!('**سلام\nHello**');
    await tester.pumpAndSettle();

    expect(controller.text, '**سلام\nHello**');
    expect(
      [
        for (final element in find.bySubtype<TextComponent>().evaluate())
          (element.widget as TextComponent).text.toPlainText(),
      ],
      ['**سلام', 'Hello**'],
    );
  });

  testWidgets('length enforcement can truncate across paragraphs', (
    tester,
  ) async {
    final controller = await pump(
      tester,
      text: 'aaaa\nbbbb',
      selection: const TextSelection.collapsed(offset: 9),
      maxLength: 1,
    );

    final client = imeClientGetter();
    final value = tester.testTextInput.editingState!;
    final text = value['text']! as String;
    final at = (value['selectionExtent'] as int?) ?? 0;
    client.updateEditingValueWithDeltas([
      TextEditingDeltaInsertion(
        oldText: text,
        textInserted: 'X',
        insertionOffset: at,
        selection: TextSelection.collapsed(offset: at + 1),
        composing: TextRange.empty,
      ),
    ]);
    await tester.pumpAndSettle();

    expect(controller.text, 'a');
  });
}
