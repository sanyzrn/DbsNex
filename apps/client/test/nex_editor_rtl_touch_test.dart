import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nex_client/widgets/nex_text_field.dart';
import 'package:super_editor/super_editor.dart';
import 'package:super_editor/super_editor_test.dart' show SuperEditorInspector;

import 'support/text_input.dart';

Future<TextEditingController> _pumpField(
  WidgetTester tester,
  String text,
) async {
  final controller = TextEditingController(text: text);
  addTearDown(controller.dispose);
  await tester.pumpWidget(
    MaterialApp(
      theme: ThemeData(fontFamily: 'NexTestPersian'),
      home: Scaffold(
        body: Center(
          child: SizedBox(
            width: 360,
            child: NexTextField(
              controller: controller,
              autofocus: true,
              minLines: 3,
              keyboardType: TextInputType.multiline,
            ),
          ),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
  return controller;
}

DocumentPosition _at(DocumentNode node, int offset) => DocumentPosition(
  nodeId: node.id,
  nodePosition: TextNodePosition(offset: offset),
);

void main() {
  setUpAll(() async {
    await (FontLoader(
      'NexTestPersian',
    )..addFont(rootBundle.load('assets/fonts/VazirmatnVariable.ttf'))).load();
  });

  for (final suffix in ['❤️😢😐', '❤️', '👩🏽‍💻', '🇮🇷']) {
    testWidgets('a tap at the end of a Persian line lands after $suffix', (
      tester,
    ) async {
      final line = 'تست متن $suffix';
      const firstLine = 'سلام\n';
      final text = '$firstLine$line\nمتن فارسی';
      final controller = await _pumpField(tester, text);
      final finder = find.byType(SuperEditor);
      final layout = SuperEditorInspector.findDocumentLayout(finder);
      final node = tester
          .widget<SuperEditor>(finder)
          .editor
          .document
          .elementAt(1);
      final end = layout.getRectForPosition(_at(node, line.length))!;

      await tester.tapAt(
        layout.getGlobalOffsetFromDocumentOffset(end.center.translate(-4, 0)),
      );
      await tester.pumpAndSettle();
      expect(controller.selection.isCollapsed, isTrue);
      expect(controller.selection.extentOffset, firstLine.length + line.length);
      expect(controller.text, text);
      expect(tester.testTextInput.isVisible, isTrue);
    });
  }

  for (final (text, word, start, end, rtl) in [
    ('اول سلام دنیا\nمتن فارسی', 'سلام', 4, 8, true),
    ('one two three\nother text', 'two', 4, 7, false),
  ]) {
    testWidgets('one tap just outside either edge deselects $word', (
      tester,
    ) async {
      final controller = await _pumpField(tester, text);
      final finder = find.byType(SuperEditor);
      final layout = SuperEditorInspector.findDocumentLayout(finder);
      final node = tester.widget<SuperEditor>(finder).editor.document.first;
      final selected = layout.getRectForSelection(
        _at(node, start),
        _at(node, end),
      )!;
      for (final (point, expectedOffset) in [
        (selected.centerLeft.translate(-1, 0), rtl ? end : start),
        (selected.centerRight.translate(1, 0), rtl ? start : end),
      ]) {
        await selectNexWord(tester, start + 1);
        expect(controller.selection.textInside(text), word);
        // Treat the next tap as a separate gesture from the double tap above.
        await tester.pump(const Duration(milliseconds: 350));
        await tester.tapAt(layout.getGlobalOffsetFromDocumentOffset(point));
        await tester.pumpAndSettle();
        expect(controller.selection.isCollapsed, isTrue);
        expect(controller.selection.extentOffset, expectedOffset);
        expect(tester.testTextInput.isVisible, isTrue);
        await tester.pump(const Duration(milliseconds: 350));
      }
      expect(controller.text, text);
    });
  }
}
