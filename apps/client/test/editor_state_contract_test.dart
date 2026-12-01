import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nex_client/widgets/nex_paragraph_editor.dart';
import 'package:super_editor/super_editor.dart';

void main() {
  Future<Editor> mount(
    WidgetTester tester,
    TextEditingController controller,
  ) async {
    addTearDown(controller.dispose);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SizedBox(
            height: 200,
            child: NexParagraphEditor(controller: controller, autofocus: true),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    return tester.widget<SuperEditor>(find.byType(SuperEditor)).editor;
  }

  void expectComposing(Editor editor, int start, int end) {
    final actual = editor.composer.composingRegion.value;
    expect(actual, isNotNull);
    expect(actual!.start.nodeId, editor.document.first.id);
    expect(actual.end.nodeId, editor.document.first.id);
    expect((actual.start.nodePosition as TextNodePosition).offset, start);
    expect((actual.end.nodePosition as TextNodePosition).offset, end);
  }

  testWidgets('adopts the initial controller composing region', (tester) async {
    final controller = TextEditingController.fromValue(
      const TextEditingValue(
        text: 'hello',
        selection: TextSelection.collapsed(offset: 3),
        composing: TextRange(start: 1, end: 4),
      ),
    );
    final editor = await mount(tester, controller);
    expectComposing(editor, 1, 4);
  });

  testWidgets(
    'normalizing CRLF preserves a directional selection and IME range',
    (tester) async {
      final controller = TextEditingController.fromValue(
        const TextEditingValue(
          text: 'a\r\nسلام',
          selection: TextSelection(
            baseOffset: 7,
            extentOffset: 3,
            isDirectional: true,
          ),
          composing: TextRange(start: 3, end: 7),
        ),
      );
      final editor = await mount(tester, controller);

      expect(controller.text, 'a\nسلام');
      expect(controller.selection.baseOffset, 6);
      expect(controller.selection.extentOffset, 2);
      expect(controller.selection.isDirectional, isTrue);
      expect(controller.value.composing, const TextRange(start: 2, end: 6));
      final composing = editor.composer.composingRegion.value!;
      expect(composing.start.nodeId, editor.document.last.id);
      expect(composing.end.nodeId, editor.document.last.id);
      expect((composing.start.nodePosition as TextNodePosition).offset, 0);
      expect((composing.end.nodePosition as TextNodePosition).offset, 4);
    },
  );

  testWidgets('adopts external composition without replacing the editor', (
    tester,
  ) async {
    final controller = TextEditingController(text: 'hello');
    final editor = await mount(tester, controller);
    controller.value = controller.value.copyWith(
      composing: const TextRange(start: 1, end: 4),
    );
    await tester.pump();
    expect(tester.widget<SuperEditor>(find.byType(SuperEditor)).editor, editor);
    expectComposing(editor, 1, 4);
  });

  testWidgets('clearComposing reaches the document and the IME', (
    tester,
  ) async {
    final controller = TextEditingController(text: 'hello');
    final editor = await mount(tester, controller);
    editor.execute([
      ChangeComposingRegionRequest(
        DocumentRange(
          start: DocumentPosition(
            nodeId: editor.document.first.id,
            nodePosition: const TextNodePosition(
              offset: 1,
              affinity: TextAffinity.upstream,
            ),
          ),
          end: DocumentPosition(
            nodeId: editor.document.first.id,
            nodePosition: const TextNodePosition(offset: 4),
          ),
        ),
      ),
    ]);
    expect(controller.value.composing, const TextRange(start: 1, end: 4));
    controller.clearComposing();
    await tester.pump();
    expect(editor.composer.composingRegion.value, isNull);
    expect(controller.value.composing, TextRange.empty);
  });

  testWidgets('reconciles a synchronous controller listener rewrite', (
    tester,
  ) async {
    final controller = TextEditingController(text: 'hello');
    await mount(tester, controller);
    controller.addListener(() {
      if (controller.text.endsWith('!')) {
        controller.value = controller.value.copyWith(
          text: controller.text.replaceAll('!', '?'),
        );
      }
    });
    Editor current() =>
        tester.widget<SuperEditor>(find.byType(SuperEditor)).editor;
    void insert(String text) => current().execute([
      InsertTextRequest(
        documentPosition: current().composer.selection!.extent,
        textToInsert: text,
        attributions: const {},
      ),
    ]);
    final editor = current();
    editor.startTransaction();
    try {
      insert('!');
      editor.execute([
        ChangeComposingRegionRequest(
          DocumentRange(
            start: DocumentPosition(
              nodeId: editor.document.first.id,
              nodePosition: const TextNodePosition(offset: 0),
            ),
            end: DocumentPosition(
              nodeId: editor.document.first.id,
              nodePosition: const TextNodePosition(offset: 5),
            ),
          ),
        ),
      ]);
    } finally {
      editor.endTransaction();
    }
    await tester.pumpAndSettle();
    expect(controller.text, 'hello?');
    expect((current().document.first as TextNode).text.toPlainText(), 'hello?');
    insert('x');
    await tester.pumpAndSettle();
    expect(controller.text, 'hello?x');
  });
}
