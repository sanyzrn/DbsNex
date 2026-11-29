import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nex_client/widgets/nex_paragraph_editor.dart';
import 'package:nex_client/widgets/nex_text_field.dart';

/// The keyboard follows the field, not the other way round.
///
/// `NexTextField` used to default every field to `TextInputType.multiline`
/// and `TextInputAction.newline`, including one-line titles and category
/// names. Prompt Studio's title therefore offered Enter and could not submit;
/// its body, correctly, keeps Enter for a line break.
void main() {
  Future<void> pump(WidgetTester tester, Widget field) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(body: Center(child: field)),
      ),
    );
    await tester.pump();
  }

  testWidgets('a one-line field asks for text and Done', (tester) async {
    final controller = TextEditingController();
    addTearDown(controller.dispose);
    await pump(
      tester,
      NexTextField(controller: controller, minLines: 1, maxLines: 1),
    );
    final field = tester.widget<TextField>(find.byType(TextField));
    expect(field.keyboardType, TextInputType.text);
    expect(field.textInputAction, TextInputAction.done);
    expect(find.byType(NexParagraphEditor), findsNothing);
  });

  testWidgets('a paragraph field asks for multiline and Newline', (
    tester,
  ) async {
    final controller = TextEditingController();
    addTearDown(controller.dispose);
    await pump(
      tester,
      NexTextField(controller: controller, minLines: 2, maxLines: 6),
    );
    final editor = tester.widget<NexParagraphEditor>(
      find.byType(NexParagraphEditor),
    );
    expect(editor.keyboardType, TextInputType.multiline);
    expect(editor.textInputAction, TextInputAction.newline);
  });

  testWidgets('a specialised key keeps its keyboard and still submits', (
    tester,
  ) async {
    final controller = TextEditingController();
    addTearDown(controller.dispose);
    await pump(
      tester,
      NexTextField(
        controller: controller,
        maxLines: 1,
        keyboardType: const TextInputType.numberWithOptions(decimal: true),
      ),
    );
    final field = tester.widget<TextField>(find.byType(TextField));
    expect(
      field.keyboardType,
      const TextInputType.numberWithOptions(decimal: true),
    );
    expect(field.textInputAction, TextInputAction.done);
  });

  testWidgets('an explicit action is never overridden', (tester) async {
    final line = TextEditingController();
    final paragraph = TextEditingController();
    addTearDown(line.dispose);
    addTearDown(paragraph.dispose);
    await pump(
      tester,
      Column(
        children: [
          NexTextField(
            controller: line,
            maxLines: 1,
            textInputAction: TextInputAction.next,
          ),
          NexTextField(
            controller: paragraph,
            minLines: 2,
            maxLines: 5,
            textInputAction: TextInputAction.send,
          ),
        ],
      ),
    );
    expect(
      tester.widget<TextField>(find.byType(TextField)).textInputAction,
      TextInputAction.next,
    );
    expect(
      tester
          .widget<NexParagraphEditor>(find.byType(NexParagraphEditor))
          .textInputAction,
      TextInputAction.send,
    );
  });
}
