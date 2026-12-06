@Tags(['budget'])
@Skip('Run with --tags budget --run-skipped.')
library;

// Compare the full keystroke path with the plain-text document join alone.
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nex_client/widgets/nex_paragraph_editor.dart';
import 'package:super_editor/src/test/ime.dart';
import 'package:super_editor/super_editor.dart';

void main() {
  String noteOf(int lines) => [
    for (var i = 0; i < lines; i++)
      i.isEven
          ? 'خط فارسی شماره $i با چند واژه و یک Nex در میان'
          : 'English line number $i with a few words and سلام in it',
  ].join('\n');

  for (final lines in [500, 2000, 5000]) {
    testWidgets('mirror cost at $lines lines', (tester) async {
      final note = noteOf(lines);
      final controller = TextEditingController(text: note);
      controller.selection = TextSelection.collapsed(offset: note.length);
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SizedBox(
              height: 600,
              child: NexParagraphEditor(
                controller: controller,
                autofocus: true,
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // 1. Whole pipeline: a keystroke as the app receives it.
      const keystrokes = 40;
      final state = tester.testTextInput.editingState!;
      var imeText = state['text']! as String;
      var caret = state['selectionExtent'] as int;
      final all = Stopwatch()..start();
      for (var i = 0; i < keystrokes; i++) {
        imeClientGetter().updateEditingValueWithDeltas([
          TextEditingDeltaInsertion(
            oldText: imeText,
            textInserted: 'x',
            insertionOffset: caret,
            selection: TextSelection.collapsed(offset: caret + 1),
            composing: TextRange.empty,
          ),
        ]);
        // Android retains the IME value after each delta.
        imeText = imeText.replaceRange(caret, caret, 'x');
        caret++;
      }
      await tester.pump();
      all.stop();
      expect(controller.text, '$note${'x' * keystrokes}');

      final paragraphs = note.split('\n');
      final document = MutableDocument(
        nodes: [
          for (final (i, paragraph) in paragraphs.indexed)
            ParagraphNode(id: 'p$i', text: AttributedText(paragraph)),
        ],
      );
      final joinWatch = Stopwatch()..start();
      var joined = '';
      for (var i = 0; i < 20; i++) {
        joined = document
            .map((node) => node is TextNode ? node.text.toPlainText() : '')
            .join('\n');
      }
      joinWatch.stop();
      expect(joined, note);

      debugPrint(
        'MIRROR lines=$lines whole=${(all.elapsedMicroseconds / keystrokes / 1000).toStringAsFixed(2)}ms/keystroke '
        'joinOnly=${(joinWatch.elapsedMicroseconds / 20 / 1000).toStringAsFixed(3)}ms',
      );
    });
  }
}
