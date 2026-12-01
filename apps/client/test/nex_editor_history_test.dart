import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nex_client/widgets/nex_paragraph_editor.dart';
import 'package:super_editor/src/test/ime.dart';

/// Undo and redo as a person reaches them: the keyboard, on every layout,
/// and the editor's own history for chrome that shows buttons.
///
/// Super Editor's undo handlers match the *logical* `Z`, which the Persian
/// layout never sends — the key in that position types «ظ» — so Ctrl+Z did
/// nothing on the keyboard this app is written for first. Ctrl+Y, Windows's
/// own redo, was in no list at all. A phone has neither key, which is why
/// the history is also published for the note sheet's buttons.
void main() {
  /// The keyboard's own copy of the IME text, grown as it types.
  String imeText = '';

  Future<TextEditingController> pump(
    WidgetTester tester, {
    String text = '',
    TextSelection? selection,
  }) async {
    final controller = TextEditingController(text: text);
    if (selection != null) controller.selection = selection;
    addTearDown(controller.dispose);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SizedBox(
            height: 400,
            child: NexParagraphEditor(controller: controller, autofocus: true),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    imeText = tester.testTextInput.editingState!['text']! as String;
    return controller;
  }

  NexParagraphEditorState state(WidgetTester tester) =>
      tester.state<NexParagraphEditorState>(find.byType(NexParagraphEditor));

  /// Types through the IME, the way a keyboard does: against its own
  /// running copy of the text, because the editor does not republish after
  /// every delta — the platform already knows what it sent.
  Future<void> type(WidgetTester tester, String inserted) async {
    final client = imeClientGetter();
    for (var i = 0; i < inserted.length; i++) {
      final at = imeText.length;
      client.updateEditingValueWithDeltas([
        TextEditingDeltaInsertion(
          oldText: imeText,
          textInserted: inserted[i],
          insertionOffset: at,
          selection: TextSelection.collapsed(offset: at + 1),
          composing: TextRange.empty,
        ),
      ]);
      imeText += inserted[i];
    }
    await tester.pumpAndSettle();
  }

  Future<void> combo(
    WidgetTester tester,
    LogicalKeyboardKey key,
    PhysicalKeyboardKey physical, {
    bool shift = false,
  }) async {
    const control = LogicalKeyboardKey.controlLeft;
    // The web event format accepts Unicode logical keys independently of
    // the physical scan code, as the Persian layout sends them.
    await simulateKeyDownEvent(control, platform: 'web');
    try {
      if (shift) {
        await simulateKeyDownEvent(
          LogicalKeyboardKey.shiftLeft,
          platform: 'web',
        );
      }
      try {
        await simulateKeyDownEvent(key, platform: 'web', physicalKey: physical);
        await simulateKeyUpEvent(key, platform: 'web', physicalKey: physical);
      } finally {
        if (shift) {
          await simulateKeyUpEvent(
            LogicalKeyboardKey.shiftLeft,
            platform: 'web',
          );
        }
      }
    } finally {
      await simulateKeyUpEvent(control, platform: 'web');
    }
    await tester.pumpAndSettle();
  }

  testWidgets('Ctrl+Z undoes a typed character and Ctrl+Shift+Z redoes it', (
    tester,
  ) async {
    final controller = await pump(tester, text: 'سلام');
    await type(tester, 'د');
    expect(controller.text, 'سلامد');

    await combo(tester, LogicalKeyboardKey.keyZ, PhysicalKeyboardKey.keyZ);
    expect(controller.text, 'سلام');
    expect(controller.selection, const TextSelection.collapsed(offset: 4));

    await combo(
      tester,
      LogicalKeyboardKey.keyZ,
      PhysicalKeyboardKey.keyZ,
      shift: true,
    );
    expect(controller.text, 'سلامد');
  });

  testWidgets('Ctrl+Y redoes on Windows and Android', (tester) async {
    final controller = await pump(tester, text: 'a');
    await type(tester, 'b');
    await combo(tester, LogicalKeyboardKey.keyZ, PhysicalKeyboardKey.keyZ);
    expect(controller.text, 'a');

    await combo(tester, LogicalKeyboardKey.keyY, PhysicalKeyboardKey.keyY);
    expect(controller.text, 'ab');
  });

  testWidgets('a Persian layout undoes and redoes from the physical keys', (
    tester,
  ) async {
    final controller = await pump(tester, text: 'سلام');
    await type(tester, 'د');
    await type(tester, 'ا');
    expect(controller.text, 'سلامدا');

    // The Z position on the standard Persian layout types «ظ».
    await combo(
      tester,
      const LogicalKeyboardKey(0x0638),
      PhysicalKeyboardKey.keyZ,
    );
    expect(controller.text, 'سلامد');

    await combo(
      tester,
      const LogicalKeyboardKey(0x0638),
      PhysicalKeyboardKey.keyZ,
      shift: true,
    );
    expect(controller.text, 'سلامدا');

    await combo(
      tester,
      const LogicalKeyboardKey(0x0638),
      PhysicalKeyboardKey.keyZ,
    );
    expect(controller.text, 'سلامد');

    // The Y position types «غ».
    await combo(
      tester,
      const LogicalKeyboardKey(0x063A),
      PhysicalKeyboardKey.keyY,
    );
    expect(controller.text, 'سلامدا');
  });

  testWidgets('a plain Ctrl+Z with nothing to undo leaves the text alone', (
    tester,
  ) async {
    final controller = await pump(tester, text: 'سلام');
    await combo(tester, LogicalKeyboardKey.keyZ, PhysicalKeyboardKey.keyZ);
    expect(controller.text, 'سلام');
    expect(state(tester).history.canUndo, isFalse);
  });

  testWidgets('the published history follows every edit, undo and redo', (
    tester,
  ) async {
    final controller = await pump(tester, text: 'a');
    final history = state(tester).history;
    final changes = <bool>[];
    void onChange() => changes.add(history.canUndo);
    history.addListener(onChange);
    addTearDown(() => history.removeListener(onChange));

    expect(history.canUndo, isFalse);
    expect(history.canRedo, isFalse);

    await type(tester, 'b');
    expect(history.canUndo, isTrue);
    expect(history.canRedo, isFalse);

    state(tester).undo();
    await tester.pumpAndSettle();
    expect(controller.text, 'a');
    expect(history.canUndo, isFalse);
    expect(history.canRedo, isTrue);

    state(tester).redo();
    await tester.pumpAndSettle();
    expect(controller.text, 'ab');
    expect(history.canUndo, isTrue);
    expect(history.canRedo, isFalse);
    expect(changes, [true, false, true]);
  });

  testWidgets('an external write resets the history the buttons show', (
    tester,
  ) async {
    final controller = await pump(tester, text: 'a');
    await type(tester, 'b');
    expect(state(tester).history.canUndo, isTrue);

    controller.text = 'a different note';
    await tester.pumpAndSettle();

    // The editor was rebuilt for the new text; there is nothing to take back.
    expect(state(tester).history.canUndo, isFalse);
    expect(state(tester).history.canRedo, isFalse);
  });

  testWidgets('undo and redo do nothing while the editor is read-only', (
    tester,
  ) async {
    final controller = await pump(tester, text: 'a');
    await type(tester, 'b');

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SizedBox(
            height: 400,
            child: NexParagraphEditor(
              controller: controller,
              autofocus: true,
              readOnly: true,
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    state(tester).undo();
    await tester.pumpAndSettle();
    expect(controller.text, 'ab');
  });
}
