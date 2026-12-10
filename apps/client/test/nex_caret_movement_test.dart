import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nex_client/widgets/nex_caret_movement.dart';
import 'package:nex_client/widgets/nex_text_field.dart';
import 'package:super_editor/super_editor.dart';
import 'package:super_editor/super_editor_test.dart' show SuperEditorInspector;

/// Horizontal arrows move where the eye moves, not where the string goes.
///
/// Flutter's own movement is logical: in a Persian paragraph the right arrow
/// moved the caret to the left of the letter it was on, and at a boundary
/// between two directions it ignored the run it was standing in. These tests
/// hold the field to the movement every platform's own text view gives: the
/// next caret to the right or left **on screen**, found from the laid-out
/// text (see `nex_caret_movement.dart`), and the same rule for Shift.
void main() {
  Future<TextEditingController> pump(
    WidgetTester tester,
    String text, {
    TextDirection ambient = TextDirection.ltr,
    double width = 360,
  }) async {
    final controller = TextEditingController(text: text);
    addTearDown(controller.dispose);
    await tester.pumpWidget(
      MaterialApp(
        home: Directionality(
          textDirection: ambient,
          child: Scaffold(
            body: Center(
              child: SizedBox(
                width: width,
                child: NexTextField(
                  controller: controller,
                  maxLines: 5,
                  autofocus: true,
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    return controller;
  }

  Future<void> place(
    WidgetTester tester,
    TextEditingController controller,
    int offset,
  ) async {
    controller.selection = TextSelection.collapsed(offset: offset);
    await tester.pump();
  }

  Future<void> press(
    WidgetTester tester,
    LogicalKeyboardKey key, {
    bool shift = false,
  }) async {
    if (shift) await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
    await tester.sendKeyEvent(key);
    if (shift) await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
    await tester.pump();
  }

  for (final forward in [true, false]) {
    test(
      'a wide glyph followed by a narrow one steps once, forward=$forward',
      () {
        final direction = forward ? 1 : -1;
        var probes = 0;
        final target = nexVisualCaretInLayout(
          const TextPosition(offset: 0),
          forward: forward,
          rectForCaret: (position) => Rect.fromLTWH(
            direction * [0.0, 71.0, 73.0][position.offset],
            0,
            2,
            20,
          ),
          positionAt: (point) {
            probes++;
            final distance = direction * point.dx;
            return TextPosition(
              offset: distance < 70 ? 0 : (distance < 72 ? 1 : 2),
            );
          },
        );

        expect(target, const TextPosition(offset: 1));
        expect(probes, lessThan(35));
      },
    );
  }

  testWidgets('a Persian paragraph moves the way it is drawn', (tester) async {
    // «سلام hello» in a right-to-left field. The Persian letters run from the
    // right edge toward the left, so the right arrow goes *back* in the
    // string: from the second letter it reaches the first. Flutter's own
    // movement did the opposite.
    final controller = await pump(tester, 'سلام hello');
    expect(
      tester
          .widget<TextComponent>(find.bySubtype<TextComponent>())
          .textDirection,
      TextDirection.rtl,
    );

    await place(tester, controller, 2);
    await press(tester, LogicalKeyboardKey.arrowRight);
    expect(controller.selection.baseOffset, 1);
    expect(controller.selection.isCollapsed, isTrue);

    await place(tester, controller, 2);
    await press(tester, LogicalKeyboardKey.arrowLeft);
    expect(controller.selection.baseOffset, 3);
  });

  testWidgets('an English word inside a Persian paragraph keeps its own way', (
    tester,
  ) async {
    // The whole field is laid out right to left, but these letters are drawn
    // left to right. A rule that flipped the whole paragraph would reverse
    // the arrows inside the English word; the caret's own geometry does not.
    final controller = await pump(tester, 'سلام hello');

    await place(tester, controller, 6);
    await press(tester, LogicalKeyboardKey.arrowRight);
    expect(
      controller.selection.baseOffset,
      7,
      reason: 'the eye moves right through "hello"',
    );

    await place(tester, controller, 6);
    await press(tester, LogicalKeyboardKey.arrowLeft);
    expect(controller.selection.baseOffset, 5);
  });

  testWidgets('a Persian word inside an English paragraph runs backward', (
    tester,
  ) async {
    // The mirror image: a left-to-right field whose Persian word is drawn
    // from right to left. Inside it, the right arrow moves to the *earlier*
    // character, as it does in any right-to-left text.
    final controller = await pump(tester, 'hello سلام');
    expect(
      tester
          .widget<TextComponent>(find.bySubtype<TextComponent>())
          .textDirection,
      TextDirection.ltr,
    );

    await place(tester, controller, 8);
    await press(tester, LogicalKeyboardKey.arrowRight);
    expect(controller.selection.baseOffset, 7);

    await place(tester, controller, 8);
    await press(tester, LogicalKeyboardKey.arrowLeft);
    expect(controller.selection.baseOffset, 9);
  });

  testWidgets('Shift selects in the same direction the arrows move', (
    tester,
  ) async {
    final controller = await pump(tester, 'سلام hello');
    await place(tester, controller, 6);

    await press(tester, LogicalKeyboardKey.arrowRight, shift: true);
    expect(controller.selection.baseOffset, 6);
    expect(controller.selection.extentOffset, 7);

    await place(tester, controller, 6);
    await press(tester, LogicalKeyboardKey.arrowLeft, shift: true);
    expect(controller.selection.baseOffset, 6);
    expect(controller.selection.extentOffset, 5);
  });

  testWidgets('a plain arrow collapses a selection to the side it points at', (
    tester,
  ) async {
    // The selection from the second Persian letter to the end of "hello"
    // covers the whole right-hand part of the line; its *right* end is the
    // Persian one. Pressing right must collapse there, not to the logical
    // end of the selection, which is drawn on the left.
    final controller = await pump(tester, 'سلام hello');
    controller.selection = const TextSelection(baseOffset: 2, extentOffset: 6);
    await tester.pump();

    await press(tester, LogicalKeyboardKey.arrowRight);
    expect(controller.selection.isCollapsed, isTrue);
    expect(controller.selection.baseOffset, 2);
  });

  testWidgets('the left arrow keeps its ordinary meaning in English', (
    tester,
  ) async {
    // The change must be invisible in a single-language left-to-right note.
    final controller = await pump(tester, 'hello world');
    await place(tester, controller, 5);
    await press(tester, LogicalKeyboardKey.arrowLeft);
    expect(controller.selection.baseOffset, 4);
    await press(tester, LogicalKeyboardKey.arrowRight);
    expect(controller.selection.baseOffset, 5);
  });

  DocumentComponent editor(WidgetTester tester) {
    final editor = tester.widget<SuperEditor>(find.byType(SuperEditor));
    final layout = SuperEditorInspector.findDocumentLayout();
    final node = editor.editor.document.first;
    return layout.getComponentByNodeId(node.id)!;
  }

  double caretY(DocumentComponent component, int offset) =>
      component.getRectForPosition(TextNodePosition(offset: offset)).center.dy;

  /// The last caret offset drawn on the same visual line as [from].
  int endOfLine(DocumentComponent editable, int length, [int from = 0]) {
    final y = caretY(editable, from);
    var end = from;
    while (end < length && (caretY(editable, end + 1) - y).abs() <= 1) {
      end++;
    }
    return end;
  }

  testWidgets('a horizontal arrow crosses a wrapped line only at its edge', (
    tester,
  ) async {
    // A horizontal move is a move on the line the caret is on. At the edge of
    // that line there is no caret further sideways, so the framework crosses
    // to the next line — one logical step, not a jump found by X alone.
    const text = 'abcdefghijklmnopqrstuvwxyzabcdefghijklmnopqrstuvwxyz';
    final controller = await pump(tester, text, width: 100);
    final editable = editor(tester);
    final edge = endOfLine(editable, text.length);
    expect(edge, lessThan(text.length), reason: 'the sample has to wrap');
    expect(
      caretY(editable, edge ~/ 2),
      caretY(editable, edge),
      reason: 'the sample has an interior caret on the first line',
    );

    await place(tester, controller, edge);
    await press(tester, LogicalKeyboardKey.arrowRight);
    expect(controller.selection.baseOffset, greaterThan(edge));
    expect(
      caretY(editable, controller.selection.baseOffset),
      greaterThan(caretY(editable, edge)),
      reason: 'it landed on the next line',
    );

    await press(tester, LogicalKeyboardKey.arrowLeft);
    expect(controller.selection.baseOffset, edge);
    expect(
      caretY(editable, controller.selection.baseOffset),
      caretY(editable, edge),
      reason: 'left returned to the same line',
    );
  });

  testWidgets('a Persian wrapped line crosses in reading order', (
    tester,
  ) async {
    // The end of a right-to-left line is its left edge. There, the left arrow
    // is the one that continues reading, so it crosses to the next line; the
    // right arrow returns to the line before it.
    const text = 'یکدوسهچهارپنجششهفتهشتهنهده';
    final controller = await pump(
      tester,
      text,
      ambient: TextDirection.rtl,
      width: 110,
    );
    final editable = editor(tester);
    final edge = endOfLine(editable, text.length);
    expect(edge, lessThan(text.length), reason: 'the sample has to wrap');

    await place(tester, controller, edge);
    await press(tester, LogicalKeyboardKey.arrowLeft);
    expect(controller.selection.baseOffset, greaterThan(edge));
    expect(
      caretY(editable, controller.selection.baseOffset),
      greaterThan(caretY(editable, edge)),
      reason: 'left reading crosses to the next line',
    );

    await press(tester, LogicalKeyboardKey.arrowRight);
    expect(controller.selection.baseOffset, edge);
    expect(
      caretY(editable, controller.selection.baseOffset),
      caretY(editable, edge),
    );
  });

  testWidgets('Shift selects across a wrap one character at a time', (
    tester,
  ) async {
    const text = 'abcdefghijklmnopqrstuvwxyzabcdefghijklmnopqrstuvwxyz';
    final controller = await pump(tester, text, width: 100);
    final editable = editor(tester);
    final edge = endOfLine(editable, text.length);

    await place(tester, controller, edge);
    await press(tester, LogicalKeyboardKey.arrowRight, shift: true);
    expect(controller.selection.baseOffset, edge);
    expect(controller.selection.extentOffset, edge + 1);
    expect(
      caretY(editable, controller.selection.extentOffset),
      greaterThan(caretY(editable, edge)),
      reason: 'the selected character is the first on the next line',
    );
  });

  testWidgets('every step in a wrapped line can be undone by the other arrow', (
    tester,
  ) async {
    // A jump over a line, or a caret picked from another line, breaks this at
    // the step it happens: right then left no longer returns to the start.
    const text = 'abcdefghijklmnopqrstuvwxyzabcdefghijklmnopqrstuvwxyz';
    final controller = await pump(tester, text, width: 100);
    for (var offset = 0; offset < text.length; offset++) {
      await place(tester, controller, offset);
      await press(tester, LogicalKeyboardKey.arrowRight);
      final afterRight = controller.selection.baseOffset;
      await press(tester, LogicalKeyboardKey.arrowLeft);
      expect(
        controller.selection.baseOffset,
        offset,
        reason:
            'right then left from $offset did not return (went to $afterRight)',
      );
    }
  });

  testWidgets(
    'a selection across lines collapses to the right end on the right',
    (tester) async {
      // The selection starts near the right edge of line one and ends near the
      // left edge of line two. X alone would say the start is the right side;
      // a selection that spans lines collapses by reading order instead.
      const text = 'abcdefghijklmnopqrstuvwxyzabcdefghijklmnopqrstuvwxyz';
      final controller = await pump(tester, text, width: 100);
      final editable = editor(tester);
      final edge = endOfLine(editable, text.length);

      controller.selection = TextSelection(
        baseOffset: edge,
        extentOffset: edge + 2,
      );
      await tester.pump();
      expect(
        caretY(editable, edge),
        lessThan(caretY(editable, edge + 2)),
        reason: 'the selection has to span two lines',
      );

      await press(tester, LogicalKeyboardKey.arrowRight);
      expect(controller.selection.isCollapsed, isTrue);
      expect(controller.selection.baseOffset, edge + 2);

      controller.selection = TextSelection(
        baseOffset: edge,
        extentOffset: edge + 2,
      );
      await tester.pump();
      await press(tester, LogicalKeyboardKey.arrowLeft);
      expect(controller.selection.isCollapsed, isTrue);
      expect(controller.selection.baseOffset, edge);
    },
  );

  testWidgets('a Persian selection across lines collapses by reading order', (
    tester,
  ) async {
    const text = 'یکدوسهچهارپنجششهفتهشتهنهده';
    final controller = await pump(
      tester,
      text,
      ambient: TextDirection.rtl,
      width: 110,
    );
    final editable = editor(tester);
    final edge = endOfLine(editable, text.length);
    controller.selection = TextSelection(
      baseOffset: edge,
      extentOffset: edge + 2,
    );
    await tester.pump();
    expect(
      caretY(editable, edge),
      lessThan(caretY(editable, edge + 2)),
      reason: 'the selection has to span two lines',
    );

    await press(tester, LogicalKeyboardKey.arrowRight);
    expect(controller.selection.isCollapsed, isTrue);
    expect(
      controller.selection.baseOffset,
      edge,
      reason: 'in a right-to-left line the right side is the start',
    );

    controller.selection = TextSelection(
      baseOffset: edge,
      extentOffset: edge + 2,
    );
    await tester.pump();
    await press(tester, LogicalKeyboardKey.arrowLeft);
    expect(controller.selection.isCollapsed, isTrue);
    expect(controller.selection.baseOffset, edge + 2);
  });

  testWidgets('an arrow at the end of the line does not get stuck', (
    tester,
  ) async {
    final controller = await pump(tester, 'hello');
    await place(tester, controller, 0);
    await press(tester, LogicalKeyboardKey.arrowLeft);
    expect(controller.selection.baseOffset, 0);
    await place(tester, controller, 5);
    await press(tester, LogicalKeyboardKey.arrowRight);
    expect(controller.selection.baseOffset, 5);
  });

  testWidgets('moving across paragraphs keeps the editor, focus and keyboard', (
    tester,
  ) async {
    final controller = await pump(tester, 'سلام\nhello');
    final editor = find.byType(SuperEditor);
    final before = tester.state(editor);
    final log = tester.testTextInput.log;
    log.clear();

    await place(tester, controller, 4);
    await press(tester, LogicalKeyboardKey.arrowDown);

    expect(tester.state(editor), same(before));
    expect(tester.widget<SuperEditor>(editor).focusNode!.hasFocus, isTrue);
    expect(controller.selection.baseOffset, greaterThanOrEqualTo(5));
    expect(
      tester
          .widgetList<TextComponent>(find.bySubtype<TextComponent>())
          .map((paragraph) => paragraph.textDirection),
      [TextDirection.rtl, TextDirection.ltr],
    );
    expect(
      log.map((call) => call.method),
      isNot(contains('TextInput.hide')),
      reason: 'a caret move is not an editor handoff',
    );
  });

  testWidgets('the caret can be moved back and forth without drifting', (
    tester,
  ) async {
    // Every step is the neighbouring caret on screen, so a right then a left
    // from the same place returns to it — including across a direction
    // boundary, where a logical rule would have left the caret elsewhere.
    final controller = await pump(tester, 'سلام hello');
    for (final start in [1, 3, 4, 5, 6, 8, 9]) {
      await place(tester, controller, start);
      await press(tester, LogicalKeyboardKey.arrowRight);
      final afterRight = controller.selection.baseOffset;
      await press(tester, LogicalKeyboardKey.arrowLeft);
      expect(
        controller.selection.baseOffset,
        start,
        reason:
            'right then left did not return to $start (went to $afterRight)',
      );
    }
  });

  // --- Word movement -------------------------------------------------------

  /// Ctrl+Arrow on this platform's keyboard: one word, where the eye goes.
  Future<void> pressWord(
    WidgetTester tester,
    LogicalKeyboardKey key, {
    bool shift = false,
  }) async {
    const control = LogicalKeyboardKey.controlLeft;
    await tester.sendKeyDownEvent(control);
    try {
      if (shift) await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
      try {
        await tester.sendKeyEvent(key);
      } finally {
        if (shift) {
          await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
        }
      }
    } finally {
      await tester.sendKeyUpEvent(control);
    }
    await tester.pump();
  }

  testWidgets('Ctrl+Arrow walks a Persian line word by word, rightwards', (
    tester,
  ) async {
    // «سلام دنیا» from the end. The end of the string is the left edge of
    // the screen, so Ctrl+Right must go back through the words to the right:
    // the start of دنیا, then the start of سلام — the string's beginning.
    final controller = await pump(tester, 'سلام دنیا');
    await place(tester, controller, 9);
    await pressWord(tester, LogicalKeyboardKey.arrowRight);
    expect(controller.selection.baseOffset, 5);
    await pressWord(tester, LogicalKeyboardKey.arrowRight);
    expect(controller.selection.baseOffset, 0);

    // And back: the end of سلام, then the end of the line.
    await pressWord(tester, LogicalKeyboardKey.arrowLeft);
    expect(controller.selection.baseOffset, 4);
    await pressWord(tester, LogicalKeyboardKey.arrowLeft);
    expect(controller.selection.baseOffset, 9);
  });

  testWidgets('Ctrl+Arrow keeps its ordinary word stops in English', (
    tester,
  ) async {
    final controller = await pump(tester, 'Hello world');
    await place(tester, controller, 0);
    await pressWord(tester, LogicalKeyboardKey.arrowRight);
    expect(controller.selection.baseOffset, 5);
    await pressWord(tester, LogicalKeyboardKey.arrowRight);
    expect(controller.selection.baseOffset, 11);

    await pressWord(tester, LogicalKeyboardKey.arrowLeft);
    expect(controller.selection.baseOffset, 6);
    await pressWord(tester, LogicalKeyboardKey.arrowLeft);
    expect(controller.selection.baseOffset, 0);
  });

  testWidgets(
    'an English word inside a Persian line moves the way it is drawn',
    (tester) async {
      // «سلام hello» reads right to left, but hello inside it reads left to
      // right. From the middle of hello, Ctrl+Right is toward hello's end —
      // its right edge — not toward the string's beginning on the left.
      final controller = await pump(tester, 'سلام hello');
      await place(tester, controller, 7);
      await pressWord(tester, LogicalKeyboardKey.arrowRight);
      expect(controller.selection.baseOffset, 10);
      // Past hello the line is Persian again: right is toward its beginning.
      await pressWord(tester, LogicalKeyboardKey.arrowRight);
      expect(controller.selection.baseOffset, 5);
      await pressWord(tester, LogicalKeyboardKey.arrowRight);
      expect(controller.selection.baseOffset, 0);
    },
  );

  testWidgets('Ctrl+Shift+Arrow extends the selection word by word', (
    tester,
  ) async {
    final controller = await pump(tester, 'سلام دنیا');
    await place(tester, controller, 9);
    await pressWord(tester, LogicalKeyboardKey.arrowRight, shift: true);
    expect(controller.selection.baseOffset, 9);
    expect(controller.selection.extentOffset, 5);
    await pressWord(tester, LogicalKeyboardKey.arrowRight, shift: true);
    expect(controller.selection.baseOffset, 9);
    expect(controller.selection.extentOffset, 0);
  });

  testWidgets(
    'Ctrl+Arrow over a selection collapses to the side it points at',
    (tester) async {
      final controller = await pump(tester, 'سلام دنیا');
      controller.selection = const TextSelection(
        baseOffset: 9,
        extentOffset: 0,
      );
      await tester.pump();
      // Right in a Persian line is the string's beginning.
      await pressWord(tester, LogicalKeyboardKey.arrowRight);
      expect(controller.selection, const TextSelection.collapsed(offset: 0));
    },
  );

  test('nexVisualWordInLayout picks the nearest boundary on screen', () {
    // 'ab cd' with every caret ten pixels apart, left to right.
    TextRange words(int offset) => switch (offset) {
      0 || 1 => const TextRange(start: 0, end: 2),
      2 => const TextRange(start: 2, end: 3),
      _ => const TextRange(start: 3, end: 5),
    };
    Rect caret(TextPosition position) =>
        Rect.fromLTWH(position.offset * 10.0, 0, 1, 20);

    TextPosition? move(int from, {required bool forward}) =>
        nexVisualWordInLayout(
          TextPosition(offset: from),
          forward: forward,
          textLength: 5,
          wordRangeAt: words,
          rectForCaret: caret,
        );

    expect(move(0, forward: true), const TextPosition(offset: 2));
    expect(move(3, forward: true), const TextPosition(offset: 5));
    expect(move(2, forward: false), const TextPosition(offset: 0));
    expect(move(4, forward: false), const TextPosition(offset: 3));
    // The line's edge: nothing that way.
    expect(move(5, forward: true), isNull);
    expect(move(0, forward: false), isNull);
  });

  testWidgets(
    'Persian arrow movement stays visual while IME composing is active',
    (tester) async {
      // Multiline NexParagraphEditor (Installments / Notebook notes)
      final multiline = await pump(tester, 'سلام');
      multiline.value = const TextEditingValue(
        text: 'سلام',
        selection: TextSelection.collapsed(offset: 2),
        composing: TextRange(start: 0, end: 4),
      );
      await tester.pump();
      await press(tester, LogicalKeyboardKey.arrowRight);
      expect(multiline.selection.baseOffset, 1);
      expect(multiline.value.composing.isCollapsed, isTrue);

      await press(tester, LogicalKeyboardKey.arrowLeft);
      expect(multiline.selection.baseOffset, 2);

      // Single-line NexTextField (Notebook text fields)
      final single = TextEditingController(text: 'سلام');
      addTearDown(single.dispose);
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Center(
              child: SizedBox(
                width: 360,
                child: NexTextField(
                  controller: single,
                  maxLines: 1,
                  autofocus: true,
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      single.value = const TextEditingValue(
        text: 'سلام',
        selection: TextSelection.collapsed(offset: 2),
        composing: TextRange(start: 0, end: 4),
      );
      await tester.pump();
      await press(tester, LogicalKeyboardKey.arrowRight);
      expect(single.selection.baseOffset, 1);
      expect(single.value.composing.isCollapsed, isTrue);
      await press(tester, LogicalKeyboardKey.arrowLeft);
      expect(single.selection.baseOffset, 2);
    },
  );
}
