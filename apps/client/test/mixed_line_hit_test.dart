import 'package:super_editor/src/test/ime.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nex_client/widgets/nex_text_field.dart';
import 'package:super_editor/super_editor.dart';
import 'package:super_editor/super_editor_test.dart' show SuperEditorInspector;

void main() {
  setUpAll(() async {
    await (FontLoader(
      'MixedTest',
    )..addFont(rootBundle.load('assets/fonts/VazirmatnVariable.ttf'))).load();
  });
  for (final native in [false, true]) {
    final engine = native ? 'Flutter' : 'Super';
    Future<TextEditingController> pump(
      WidgetTester tester,
      String text,
      TextDirection dir, {
      double width = 360,
    }) async {
      final c = TextEditingController(text: text);
      addTearDown(c.dispose);
      await tester.pumpWidget(
        MaterialApp(
          theme: ThemeData(fontFamily: 'MixedTest'),
          home: Scaffold(
            body: Center(
              child: SizedBox(
                width: width,
                child: NexTextField(
                  key: UniqueKey(),
                  controller: c,
                  textDirection: native ? dir : null,
                  autofocus: true,
                  minLines: 4,
                  maxLines: 8,
                  keyboardType: TextInputType.multiline,
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      return c;
    }

    Rect range(
      WidgetTester tester,
      int a,
      int b, {
      int paragraph = 0,
      int prefix = 0,
    }) {
      if (native) {
        final render = tester
            .state<EditableTextState>(find.byType(EditableText))
            .renderEditable;
        final boxes = render.getBoxesForSelection(
          TextSelection(baseOffset: a + prefix, extentOffset: b + prefix),
        );
        return boxes
            .map((box) => box.toRect())
            .reduce((a, b) => a.expandToInclude(b))
            .shift(render.localToGlobal(Offset.zero));
      }
      final finder = find.byType(SuperEditor);
      final layout = SuperEditorInspector.findDocumentLayout(finder);
      final node = tester
          .widget<SuperEditor>(finder)
          .editor
          .document
          .elementAt(paragraph);
      DocumentPosition at(int i) => DocumentPosition(
        nodeId: node.id,
        nodePosition: TextNodePosition(offset: i),
      );
      final rect = layout.getRectForSelection(at(a), at(b))!;
      return rect.shift(layout.getGlobalOffsetFromDocumentOffset(Offset.zero));
    }

    Future<void> tap(WidgetTester tester, Offset point) async {
      await tester.pump(const Duration(milliseconds: 400));
      await tester.tapAt(point);
      await tester.pumpAndSettle();
    }

    testWidgets('$engine visual end of انیمیشن iOS deletes S', (tester) async {
      const text = 'انیمیشن iOS';
      final c = await pump(tester, text, TextDirection.rtl);
      final bounds = range(tester, 0, text.length);
      await tap(tester, bounds.centerLeft.translate(-4, 0));
      expect(c.selection.extentOffset, text.length);
      await tester.sendKeyEvent(LogicalKeyboardKey.backspace);
      await tester.pumpAndSettle();
      expect(c.text, 'انیمیشن iO');
      expect(c.selection.extentOffset, text.length - 1);
    });
    testWidgets('$engine drag a selection handle across a mixed run', (
      tester,
    ) async {
      const text = 'سلام جهان امروز iOS';
      final c = await pump(tester, text, TextDirection.rtl);
      final word = range(tester, 0, 4);
      await tester.longPressAt(word.center);
      await tester.pumpAndSettle();
      expect(c.selection.textInside(text), 'سلام');
      final start = native
          ? word.bottomLeft.translate(-5, 9)
          : tester.getCenter(find.byKey(DocumentKeys.downstreamHandle));
      final edge = range(tester, 0, text.length);
      final drag = await tester.startGesture(start);
      await tester.pump();
      await drag.moveBy(const Offset(-24, 0));
      await tester.pump();
      await drag.moveTo(Offset(edge.left - 8, start.dy));
      await tester.pump();
      await drag.up();
      await tester.pumpAndSettle();
      expect(c.selection.textInside(text), text);
      expect(c.text, text);
    });

    testWidgets('$engine arrows and composing after a mixed tap', (
      tester,
    ) async {
      const text = 'سلام iOS';
      final c = await pump(tester, text, TextDirection.rtl);
      final o = range(tester, 6, 7);
      await tap(tester, o.centerLeft.translate(1, 0));
      expect(c.selection.extentOffset, 6);
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
      await tester.pump();
      expect(c.selection.extentOffset, 7);
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
      await tester.pump();
      expect(c.selection.extentOffset, 6);
      if (!native) {
        final ime = tester.testTextInput.editingState!;
        final raw = ime['text'] as String;
        final at = ime['selectionExtent'] as int;
        expect(raw.substring(at), 'OS');
        imeClientGetter().updateEditingValueWithDeltas([
          TextEditingDeltaInsertion(
            oldText: raw,
            textInserted: 'X',
            insertionOffset: at,
            selection: TextSelection.collapsed(offset: at + 1),
            composing: TextRange(start: at, end: at + 1),
          ),
        ]);
      } else {
        tester.testTextInput.updateEditingValue(
          const TextEditingValue(
            text: 'سلام iXOS',
            selection: TextSelection.collapsed(offset: 7),
            composing: TextRange(start: 6, end: 7),
          ),
        );
      }
      await tester.pump();
      expect(c.text, 'سلام iXOS');
      expect(c.selection.extentOffset, 7);
      expect(c.value.composing, const TextRange(start: 6, end: 7));
    });

    testWidgets('$engine cut, paste and undo at a mixed boundary', (
      tester,
    ) async {
      var clipboard = '';
      final messenger = tester.binding.defaultBinaryMessenger;
      messenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
        if (call.method == 'Clipboard.setData') {
          clipboard = (call.arguments as Map)['text'] as String;
        }
        if (call.method == 'Clipboard.getData') return {'text': clipboard};
        if (call.method == 'Clipboard.hasStrings') {
          return {'value': clipboard.isNotEmpty};
        }
        return null;
      });
      addTearDown(
        () => messenger.setMockMethodCallHandler(SystemChannels.platform, null),
      );
      const text = 'سلام iOS';
      final c = await pump(tester, text, TextDirection.rtl);
      final rect = range(tester, 0, text.length);
      await tap(tester, rect.centerLeft.translate(-3, 0));
      expect(c.selection.extentOffset, text.length);
      c.selection = const TextSelection(baseOffset: 5, extentOffset: 8);
      await tester.pump(const Duration(milliseconds: 700));
      Future<void> combo(LogicalKeyboardKey key, {bool shift = false}) async {
        await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
        if (shift) await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
        await tester.sendKeyEvent(key);
        if (shift) await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
        await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
        await tester.pumpAndSettle();
        await tester.pump(const Duration(milliseconds: 700));
      }

      await combo(LogicalKeyboardKey.keyX);
      expect(clipboard, 'iOS');
      expect(c.text, 'سلام ');
      expect(c.selection.extentOffset, 5);
      await combo(LogicalKeyboardKey.keyV);
      expect(c.text, text);
      expect(c.selection.extentOffset, 8);
      await combo(LogicalKeyboardKey.keyZ);
      expect(c.text, 'سلام ');
      expect(c.selection.extentOffset, 5);
      await combo(LogicalKeyboardKey.keyZ, shift: true);
      expect(c.text, text);
      expect(c.selection.extentOffset, 8);
    });

    for (final (dir, text) in [
      (TextDirection.rtl, 'اولی 123'),
      (TextDirection.rtl, 'سلام ۱۲۳'),
      (TextDirection.rtl, 'بَعد از نیم‌فاصله https://nex.test/x?i=2'),
      (TextDirection.rtl, 'اینجا 👩🏽‍💻 Next!'),
      (TextDirection.rtl, 'کِتاب 🇮🇷'),
      (TextDirection.rtl, 'سلام 👩🏽‍💻'),
      (TextDirection.ltr, 'Hello فارسی'),
      (TextDirection.ltr, 'Hello ۲۳ سلام'),
      (TextDirection.ltr, 'Hello 👍🏾 سلام'),
    ]) {
      testWidgets('$engine both edges and Backspace $text', (tester) async {
        final c = await pump(tester, text, dir);
        final rect = range(tester, 0, text.length);
        final rtl = dir == TextDirection.rtl;
        await tap(
          tester,
          rtl
              ? rect.centerRight.translate(-0.3, 0)
              : rect.centerLeft.translate(.3, 0),
        );
        expect(c.selection.extentOffset, 0);
        await tap(
          tester,
          rtl
              ? rect.centerLeft.translate(-4, 0)
              : rect.centerRight.translate(4, 0),
        );
        expect(c.selection.extentOffset, text.length);
        await tester.sendKeyEvent(LogicalKeyboardKey.backspace);
        await tester.pumpAndSettle();
        final remain = text.characters.skipLast(1).toString();
        expect(c.text, remain);
        expect(c.selection.extentOffset, remain.length);
      });
    }
    testWidgets('$engine wrapped paragraph and interior LTR run', (
      tester,
    ) async {
      const first = 'شروع\n';
      const text = 'این جمله طولانی است و به اینجا می‌رسد iOS';
      const other = '\nآخر';
      final c = await pump(
        tester,
        '$first$text$other',
        TextDirection.rtl,
        width: 190,
      );
      final end = range(
        tester,
        text.length - 3,
        text.length,
        paragraph: 1,
        prefix: first.length,
      );
      final start = range(tester, 0, 1, paragraph: 1, prefix: first.length);
      expect(end.top, greaterThan(start.top));
      await tap(tester, end.centerLeft.translate(-4, 0));
      expect(c.selection.extentOffset, first.length + text.length);
      final letter = range(
        tester,
        text.length - 2,
        text.length - 1,
        paragraph: 1,
        prefix: first.length,
      );
      await tap(tester, letter.centerLeft.translate(1, 0));
      expect(c.selection.extentOffset, first.length + text.length - 2);
      await tester.sendKeyEvent(LogicalKeyboardKey.delete);
      await tester.pumpAndSettle();
      expect(c.text, '$first${text.replaceFirst('iOS', 'iS')}$other');
      expect(c.selection.extentOffset, first.length + text.length - 2);
    });
  }
}
