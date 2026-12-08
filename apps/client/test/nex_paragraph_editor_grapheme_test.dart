import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nex_client/widgets/nex_paragraph_editor.dart';
import 'package:nex_client/widgets/nex_text_field.dart';
import 'package:nex_core/nex_core.dart';
import 'package:super_editor/super_editor.dart';
import 'package:super_editor/src/test/ime.dart';

/// Grapheme-cluster integrity in the paragraph editor.
///
/// A UTF-16 offset is not automatically a place a caret can sit. In
/// «كِتاب» offset 1 is between a letter and its harakah; in a family emoji it
/// is inside a ZWJ sequence; in a flag it is between two regional indicators.
/// The engine used to delete from the cluster's start to that offset, leaving
/// a lone combining mark or a lone surrogate — the unreadable character a
/// Persian line can turn into. These tests pin the whole-cluster rule on the
/// controller, IME and keyboard paths, plus undo and CRLF normalization.
void main() {
  Future<TextEditingController> pump(
    WidgetTester tester, {
    required String text,
    TextSelection? selection,
    bool autofocus = true,
    ValueChanged<String>? onChanged,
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
              autofocus: autofocus,
              onChanged: onChanged,
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    return controller;
  }

  Editor engine(WidgetTester tester) =>
      tester.widget<SuperEditor>(find.byType(SuperEditor)).editor;

  List<String> laidOut(WidgetTester tester) => [
    for (final element in find.bySubtype<TextComponent>().evaluate())
      (element.widget as TextComponent).text.toPlainText(),
  ];

  Future<void> key(WidgetTester tester, LogicalKeyboardKey key) async {
    await simulateKeyDownEvent(key);
    await simulateKeyUpEvent(key);
    await tester.pumpAndSettle();
  }

  TextEditingValue imeValue(WidgetTester tester) {
    final state = tester.testTextInput.editingState!;
    return TextEditingValue(
      text: state['text']! as String,
      selection: TextSelection(
        baseOffset: (state['selectionBase'] as int?) ?? -1,
        extentOffset: (state['selectionExtent'] as int?) ?? -1,
      ),
    );
  }

  Future<void> imeDelete(WidgetTester tester, {required int units}) async {
    final client = imeClientGetter();
    final value = imeValue(tester);
    final at = value.selection.extentOffset;
    client.updateEditingValueWithDeltas([
      TextEditingDeltaDeletion(
        oldText: value.text,
        deletedRange: TextRange(start: at - units, end: at),
        selection: TextSelection.collapsed(offset: at - units),
        composing: TextRange.empty,
      ),
    ]);
    await tester.pumpAndSettle();
  }

  Future<void> imeInsert(
    WidgetTester tester, {
    required String text,
    required int at,
  }) async {
    final client = imeClientGetter();
    final value = imeValue(tester);
    client.updateEditingValueWithDeltas([
      TextEditingDeltaInsertion(
        oldText: value.text,
        textInserted: text,
        insertionOffset: at,
        selection: TextSelection.collapsed(offset: at + text.length),
        composing: TextRange.empty,
      ),
    ]);
    await tester.pumpAndSettle();
  }

  bool hasLoneSurrogate(String text) {
    for (var i = 0; i < text.length; i++) {
      final unit = text.codeUnitAt(i);
      if (unit >= 0xD800 && unit <= 0xDBFF) {
        if (i + 1 >= text.length) return true;
        final low = text.codeUnitAt(i + 1);
        if (low < 0xDC00 || low > 0xDFFF) return true;
        i++;
      } else if (unit >= 0xDC00 && unit <= 0xDFFF) {
        return true;
      }
    }
    return false;
  }

  for (final (original, cut, inserted, expected) in [
    ('AکِB', 1, 'X', 'AXB'),
    ('بéپ', 1, 'ژ', 'بژپ'),
    ('A👍🏽B', 2, 'X', 'AXB'),
  ]) {
    testWidgets(
      'IME batch replaces a partially deleted grapheme in $original',
      (tester) async {
        final originalCaret = original.length - 1;
        final changes = <String>[];
        final controller = await pump(
          tester,
          text: original,
          selection: TextSelection.collapsed(offset: originalCaret),
          onChanged: changes.add,
        );
        final value = imeValue(tester);
        final end = value.selection.extentOffset;
        final start = end - cut;
        imeClientGetter().updateEditingValueWithDeltas([
          TextEditingDeltaDeletion(
            oldText: value.text,
            deletedRange: TextRange(start: start, end: end),
            selection: TextSelection.collapsed(offset: start),
            composing: TextRange.empty,
          ),
          TextEditingDeltaInsertion(
            oldText: value.text.replaceRange(start, end, ''),
            textInserted: inserted,
            insertionOffset: start,
            selection: TextSelection.collapsed(offset: start + inserted.length),
            composing: TextRange.empty,
          ),
        ]);
        await tester.pumpAndSettle();

        final editor = engine(tester);
        expect(
          (editor.document.first as ParagraphNode).text.toPlainText(),
          expected,
        );
        expect(controller.text, expected);
        expect(changes, [expected]);
        expect(controller.selection, const TextSelection.collapsed(offset: 2));
        expect(
          (editor.composer.selection!.extent.nodePosition as TextNodePosition)
              .offset,
          2,
        );
        final prefix = value.text.substring(
          0,
          value.text.length - original.length,
        );
        expect(imeValue(tester).text, '$prefix$expected');
        expect(imeValue(tester).selection.extentOffset, prefix.length + 2);

        editor.undo();
        await tester.pumpAndSettle();
        expect(controller.text, original);
        expect(controller.selection.extentOffset, originalCaret);
        editor.redo();
        await tester.pumpAndSettle();
        expect(controller.text, expected);
        expect(controller.selection.extentOffset, 2);
      },
    );
  }

  testWidgets('IME offsets follow two widened deletions and later edits', (
    tester,
  ) async {
    const original = 'AکِBنِC';
    final controller = await pump(
      tester,
      text: original,
      selection: const TextSelection.collapsed(offset: 3),
    );
    final value = imeValue(tester);
    final prefix = value.text.substring(0, value.text.length - original.length);
    TextSelection at(int offset) =>
        TextSelection.collapsed(offset: prefix.length + offset);
    TextRange range(int start, int end) =>
        TextRange(start: prefix.length + start, end: prefix.length + end);
    imeClientGetter().updateEditingValueWithDeltas([
      TextEditingDeltaDeletion(
        oldText: value.text,
        deletedRange: range(2, 3),
        selection: at(2),
        composing: TextRange.empty,
      ),
      TextEditingDeltaDeletion(
        oldText: '${prefix}AکBنِC',
        deletedRange: range(4, 5),
        selection: at(4),
        composing: TextRange.empty,
      ),
      TextEditingDeltaInsertion(
        oldText: '${prefix}AکBنC',
        insertionOffset: prefix.length + 2,
        textInserted: 'X',
        selection: at(3),
        composing: TextRange.empty,
      ),
      TextEditingDeltaReplacement(
        oldText: '${prefix}AکXBنC',
        replacedRange: range(5, 6),
        replacementText: 'Z',
        selection: at(6),
        composing: range(5, 6),
      ),
      TextEditingDeltaNonTextUpdate(
        oldText: '${prefix}AکXBنZ',
        selection: TextSelection(
          baseOffset: prefix.length + 6,
          extentOffset: prefix.length + 2,
        ),
        composing: range(5, 6),
      ),
    ]);
    await tester.pumpAndSettle();

    expect(controller.text, 'AXBZ');
    expect(controller.value.composing, const TextRange(start: 3, end: 4));
    expect(
      controller.selection,
      const TextSelection(baseOffset: 4, extentOffset: 1),
    );
    expect(imeValue(tester).text, '${prefix}AXBZ');
  });

  testWidgets('ordinary multi-delta Persian composition stays intact', (
    tester,
  ) async {
    final controller = await pump(
      tester,
      text: 'AکB',
      selection: const TextSelection.collapsed(offset: 2),
    );
    final value = imeValue(tester);
    final at = value.selection.extentOffset;
    final caret = TextSelection.collapsed(offset: at + 1);
    final composing = TextRange(start: at - 1, end: at + 1);
    imeClientGetter().updateEditingValueWithDeltas([
      TextEditingDeltaInsertion(
        oldText: value.text,
        insertionOffset: at,
        textInserted: 'ِ',
        selection: caret,
        composing: composing,
      ),
      TextEditingDeltaReplacement(
        oldText: value.text.replaceRange(at, at, 'ِ'),
        replacedRange: composing,
        replacementText: 'گِ',
        selection: caret,
        composing: composing,
      ),
    ]);
    await tester.pumpAndSettle();

    expect(controller.text, 'AگِB');
    expect(controller.selection, const TextSelection.collapsed(offset: 3));
    expect(controller.value.composing, const TextRange(start: 1, end: 3));
  });

  testWidgets('a restored draft repairs only the broken UTF-16 units', (
    tester,
  ) async {
    final broken = String.fromCharCodes([0xD83D, 0x41, 0xDC00]);
    final original = 'سلام 😀 $broken\r\nHello';
    final repaired = 'سلام 😀 �A�\nHello';
    final controller = await pump(
      tester,
      text: original,
      selection: TextSelection.collapsed(offset: original.length),
    );

    expect(tester.takeException(), isNull);
    expect(controller.text, repaired);
    expect(controller.selection.extentOffset, repaired.length);
    expect(laidOut(tester), ['سلام 😀 �A�', 'Hello']);
  });

  testWidgets('IME insertion and replacement repair malformed units', (
    tester,
  ) async {
    const original = 'سلام 😀 X';
    final broken = String.fromCharCode(0xD83D);
    final controller = await pump(
      tester,
      text: original,
      selection: const TextSelection.collapsed(offset: original.length),
    );
    await imeInsert(tester, text: broken, at: imeValue(tester).selection.end);
    expect(tester.takeException(), isNull);
    expect(controller.text, '$original�');

    final value = imeValue(tester);
    final end = value.selection.end;
    imeClientGetter().updateEditingValueWithDeltas([
      TextEditingDeltaReplacement(
        oldText: value.text,
        replacementText: '📷$broken',
        replacedRange: TextRange(start: end - 1, end: end),
        selection: TextSelection.collapsed(offset: end + 2),
        composing: TextRange.empty,
      ),
    ]);
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(controller.text, '$original📷�');
    expect(controller.selection.extentOffset, controller.text.length);
  });

  testWidgets('engine attributions cannot split an emoji in plain layout', (
    tester,
  ) async {
    const text = 'سلام 😀 Hello';
    final controller = await pump(tester, text: text);
    final editor = engine(tester);
    final node = editor.context.document.first as ParagraphNode;
    final start = text.indexOf('😀');
    editor.execute([
      AddTextAttributionsRequest(
        documentRange: DocumentRange(
          start: DocumentPosition(
            nodeId: node.id,
            nodePosition: TextNodePosition(offset: start),
          ),
          end: DocumentPosition(
            nodeId: node.id,
            nodePosition: TextNodePosition(offset: start + 1),
          ),
        ),
        attributions: {boldAttribution},
      ),
    ]);
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(controller.text, text);
    expect(laidOut(tester), [text]);
    final edited = editor.context.document.first as ParagraphNode;
    expect(edited.text.getAllAttributionsAt(start), contains(boldAttribution));
  });

  testWidgets('mounting an unfocused editor keeps an unset controller caret', (
    tester,
  ) async {
    const text = 'كِتاب';
    final controller = await pump(tester, text: text, autofocus: false);

    expect(controller.value, const TextEditingValue(text: text));
    final caret = engine(tester).context.composer.selection!.extent;
    expect((caret.nodePosition as TextNodePosition).offset, text.length);
  });

  testWidgets('a controller offset inside a Persian cluster snaps to its end', (
    tester,
  ) async {
    final controller = await pump(
      tester,
      text: 'كِتاب',
      selection: const TextSelection.collapsed(offset: 1),
    );

    // The engine cannot put a caret between a letter and its harakah. The
    // controller sees the corrected position, so app code and the engine agree.
    expect(controller.selection, const TextSelection.collapsed(offset: 2));
    final position = engine(tester).context.composer.selection!.extent;
    expect((position.nodePosition as TextNodePosition).offset, 2);
  });

  testWidgets('an external collapsed selection inside a cluster is snapped', (
    tester,
  ) async {
    final controller = await pump(tester, text: 'كِتاب');

    controller.selection = const TextSelection.collapsed(offset: 1);
    await tester.pumpAndSettle();

    expect(controller.selection, const TextSelection.collapsed(offset: 2));
    final position = engine(tester).context.composer.selection!.extent;
    expect((position.nodePosition as TextNodePosition).offset, 2);
  });

  testWidgets('an external expanded selection through a cluster includes it', (
    tester,
  ) async {
    final controller = await pump(tester, text: 'كِتاب');

    // Starts inside the first cluster and ends inside the second one.
    controller.selection = const TextSelection(baseOffset: 1, extentOffset: 3);
    await tester.pumpAndSettle();

    expect(controller.selection.baseOffset, 0);
    expect(controller.selection.extentOffset, 3);
  });

  testWidgets('Backspace inside a Persian cluster deletes the whole cluster', (
    tester,
  ) async {
    final controller = await pump(
      tester,
      text: 'كِتاب',
      selection: const TextSelection.collapsed(offset: 1),
    );

    await key(tester, LogicalKeyboardKey.backspace);

    // No lone harakah at the start: the base letter and its mark went together.
    expect(controller.text, 'تاب');
    expect(controller.text.runes.first, isNot(0x0650));
    expect(controller.selection, const TextSelection.collapsed(offset: 0));
  });

  testWidgets('Delete inside a Persian cluster leaves the cluster whole', (
    tester,
  ) async {
    final controller = await pump(
      tester,
      text: 'كِتاب',
      selection: const TextSelection.collapsed(offset: 1),
    );

    await key(tester, LogicalKeyboardKey.delete);

    // The collapsed caret is snapped to the cluster's end, so Delete removes
    // the following cluster. What matters for integrity is that the cluster
    // the caret came from is left whole: no lone harakah.
    expect(controller.text, 'كِاب');
    expect(controller.text.runes.first, isNot(0x0650));
    expect(controller.selection, const TextSelection.collapsed(offset: 2));
  });

  testWidgets('Backspace inside a family emoji deletes the whole emoji', (
    tester,
  ) async {
    final controller = await pump(
      tester,
      text: '👨‍👩‍👧‍👦سلام',
      selection: const TextSelection.collapsed(offset: 5),
    );

    await key(tester, LogicalKeyboardKey.backspace);

    expect(controller.text, 'سلام');
    expect(hasLoneSurrogate(controller.text), isFalse);
    expect(controller.selection, const TextSelection.collapsed(offset: 0));
  });

  testWidgets('Backspace inside a flag emoji deletes the whole flag', (
    tester,
  ) async {
    final controller = await pump(
      tester,
      text: '🇮🇷سلام',
      selection: const TextSelection.collapsed(offset: 1),
    );

    await key(tester, LogicalKeyboardKey.backspace);

    expect(controller.text, 'سلام');
    expect(hasLoneSurrogate(controller.text), isFalse);
    expect(controller.selection, const TextSelection.collapsed(offset: 0));
  });

  testWidgets('an IME deletion inside a Persian cluster deletes the cluster', (
    tester,
  ) async {
    final controller = await pump(
      tester,
      text: 'كِتاب',
      selection: const TextSelection.collapsed(offset: 1),
    );

    // GBoard reports the deletion of the code unit before the caret. The IME
    // text starts with Super Editor's two-character placeholder, so the
    // caret sits at 3 and the deleted range is 2..3.
    await imeDelete(tester, units: 1);

    expect(controller.text, 'تاب');
    expect(controller.text.runes.first, isNot(0x0650));
    expect(hasLoneSurrogate(controller.text), isFalse);
  });

  testWidgets('an IME insertion inside a Persian cluster lands after it', (
    tester,
  ) async {
    final controller = await pump(
      tester,
      text: 'كِتاب',
      selection: const TextSelection.collapsed(offset: 1),
    );

    // Insert at the IME offset that corresponds to the inside-cluster caret.
    await imeInsert(tester, text: 'X', at: 3);

    expect(controller.text, 'كِXتاب');
    expect(hasLoneSurrogate(controller.text), isFalse);
  });

  testWidgets('an IME deletion inside a flag emoji deletes the whole flag', (
    tester,
  ) async {
    final controller = await pump(
      tester,
      text: '🇮🇷سلام',
      selection: const TextSelection.collapsed(offset: 1),
    );

    await imeDelete(tester, units: 1);

    expect(controller.text, 'سلام');
    expect(hasLoneSurrogate(controller.text), isFalse);
  });

  test('formatting a selection that starts inside a cluster formats the whole '
      'cluster', () {
    final result = NexTextFormatting.toggleInline(
      'كِتاب',
      0,
      1,
      NexInlineFormat.bold,
    );

    // The marker wraps both the letter and its harakah, not the letter alone.
    expect(result.text, '**كِ**تاب');
    expect(result.start, 2);
    expect(result.end, 4);
  });

  testWidgets('Enter inside a Persian cluster splits after the cluster', (
    tester,
  ) async {
    final controller = await pump(
      tester,
      text: 'كِتاب',
      selection: const TextSelection.collapsed(offset: 1),
    );

    await key(tester, LogicalKeyboardKey.enter);

    expect(controller.text, 'كِ\nتاب');
    expect(laidOut(tester), ['كِ', 'تاب']);
    expect(hasLoneSurrogate(controller.text), isFalse);
  });

  testWidgets('an IME newline inside a Persian cluster splits after it', (
    tester,
  ) async {
    final controller = await pump(
      tester,
      text: 'كِتاب',
      selection: const TextSelection.collapsed(offset: 1),
    );

    final client = imeClientGetter();
    final value = imeValue(tester);
    final at = value.selection.extentOffset;
    client.updateEditingValueWithDeltas([
      TextEditingDeltaInsertion(
        oldText: value.text,
        textInserted: '\n',
        insertionOffset: at,
        selection: TextSelection.collapsed(offset: at + 1),
        composing: TextRange.empty,
      ),
    ]);
    await tester.pumpAndSettle();

    expect(controller.text, 'كِ\nتاب');
    expect(laidOut(tester), ['كِ', 'تاب']);
  });

  test('private copy and cut keep a Persian cluster whole', () async {
    final controller = TextEditingController(text: 'كِتاب');
    controller.selection = const TextSelection(baseOffset: 0, extentOffset: 1);
    addTearDown(controller.dispose);

    String? copied;
    await nexPrivateCopy(controller, (text) async => copied = text, cut: true);

    expect(copied, 'كِ');
    expect(controller.text, 'تاب');
    expect(controller.selection, const TextSelection.collapsed(offset: 0));
  });

  testWidgets('undo after a grapheme-safe deletion restores the cluster', (
    tester,
  ) async {
    final controller = await pump(
      tester,
      text: 'كِتاب',
      selection: const TextSelection.collapsed(offset: 1),
    );

    await key(tester, LogicalKeyboardKey.backspace);
    expect(controller.text, 'تاب');

    engine(tester).undo();
    await tester.pumpAndSettle();

    expect(controller.text, 'كِتاب');
    expect(hasLoneSurrogate(controller.text), isFalse);
  });

  testWidgets('a reversed selection through a cluster deletes whole clusters', (
    tester,
  ) async {
    final controller = await pump(
      tester,
      text: 'كِتاب',
      selection: const TextSelection(baseOffset: 3, extentOffset: 1),
    );

    await key(tester, LogicalKeyboardKey.backspace);

    // 1 is inside the first cluster, so the deletion starts at 0; 3 is a
    // boundary after «ت», so it ends there.
    expect(controller.text, 'اب');
    expect(hasLoneSurrogate(controller.text), isFalse);
  });

  testWidgets('normalization and snapping never setState during build', (
    tester,
  ) async {
    final controller = TextEditingController(text: 'كِتاب\r\nHello');
    controller.selection = const TextSelection.collapsed(offset: 1);
    addTearDown(controller.dispose);

    late StateSetter rebuild;
    controller.addListener(() => rebuild(() {}));
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: StatefulBuilder(
            builder: (context, setState) {
              rebuild = setState;
              return SizedBox(
                height: 400,
                child: NexParagraphEditor(
                  controller: controller,
                  autofocus: true,
                ),
              );
            },
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(controller.text, 'كِتاب\nHello');
    expect(controller.selection, const TextSelection.collapsed(offset: 2));
  });

  testWidgets('a reversed raw deletion includes both partial clusters', (
    tester,
  ) async {
    final controller = await pump(tester, text: 'aِبِc');
    final editor = engine(tester);
    final paragraph = editor.document.first as ParagraphNode;
    editor.execute([
      DeleteContentRequest(
        documentRange: DocumentRange(
          start: paragraph.selectionAt(3).extent,
          end: paragraph.selectionAt(1).extent,
        ),
      ),
    ]);
    await tester.pumpAndSettle();

    expect(controller.text, 'c');
    expect(laidOut(tester), ['c']);
  });

  testWidgets('an empty raw deletion inside a cluster leaves text intact', (
    tester,
  ) async {
    final controller = await pump(tester, text: 'كِتاب');
    final editor = engine(tester);
    final paragraph = editor.document.first as ParagraphNode;
    final position = paragraph.selectionAt(1).extent;
    editor.execute([
      DeleteContentRequest(
        documentRange: DocumentRange(start: position, end: position),
      ),
    ]);
    await tester.pumpAndSettle();

    expect(controller.text, 'كِتاب');
  });

  testWidgets('CRLF opens as clean paragraphs and normalizes the controller', (
    tester,
  ) async {
    final controller = await pump(
      tester,
      text: 'سلام\r\nدنیا',
      selection: const TextSelection.collapsed(offset: 10),
    );

    expect(controller.text, 'سلام\nدنیا');
    expect(laidOut(tester), ['سلام', 'دنیا']);
    expect(controller.selection, const TextSelection.collapsed(offset: 9));
  });

  testWidgets('a CR-only note also opens as separate paragraphs', (
    tester,
  ) async {
    final controller = await pump(
      tester,
      text: 'سلام\rدنیا',
      selection: const TextSelection.collapsed(offset: 9),
    );

    expect(controller.text, 'سلام\nدنیا');
    expect(laidOut(tester), ['سلام', 'دنیا']);
  });
}
