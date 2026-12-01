import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nex_client/l10n/app_localizations.dart';
import 'package:nex_client/widgets/nex_paragraph_editor.dart';
import 'package:nex_client/widgets/nex_text_field.dart';
import 'package:nex_ui/nex_ui.dart';
import 'package:super_editor/super_editor.dart';
import 'package:super_editor/super_editor_test.dart' show SuperEditorInspector;

import 'support/text_input.dart';

/// The parts of the text field a person notices without being told about
/// them: where the placeholder sits before the first word, where the handles
/// sit over Persian and English, and which commands a selection is offered.
void main() {
  Future<TextEditingController> pumpEditor(
    WidgetTester tester, {
    String text = '',
    Locale locale = const Locale('fa'),
    TextDirection? ambient,
  }) async {
    final controller = TextEditingController(text: text);
    addTearDown(controller.dispose);
    await tester.pumpWidget(
      MaterialApp(
        theme: nexLightTheme(),
        locale: locale,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Directionality(
          textDirection:
              ambient ??
              (locale.languageCode == 'fa'
                  ? TextDirection.rtl
                  : TextDirection.ltr),
          child: Scaffold(
            body: Padding(
              padding: const EdgeInsets.all(16),
              child: SizedBox(
                width: 320,
                child: NexParagraphEditor(
                  controller: controller,
                  autofocus: true,
                  formatting: true,
                  minLines: 3,
                  decoration: const InputDecoration(
                    hintText: 'یادداشت',
                    border: InputBorder.none,
                    contentPadding: EdgeInsets.symmetric(
                      vertical: NexSpacing.sm,
                    ),
                  ),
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

  group('placeholder geometry', () {
    testWidgets('the hint shares the first paragraph line box and its side', (
      tester,
    ) async {
      await pumpEditor(tester);
      final hint = tester.getRect(find.text('یادداشت'));
      final paragraph = tester.getRect(find.bySubtype<TextComponent>().first);
      // The same top, the same height: the placeholder is the line the caret
      // will be on, not a line below it.
      expect(hint.top, closeTo(paragraph.top, 0.5));
      expect(hint.height, closeTo(paragraph.height, 0.5));

      final editor = find.byType(SuperEditor);
      final layout = SuperEditorInspector.findDocumentLayout(editor);
      final document = tester.widget<SuperEditor>(editor).editor.document;
      final caret = layout.getRectForPosition(
        DocumentPosition(
          nodeId: document.first.id,
          nodePosition: const TextNodePosition(offset: 0),
        ),
      )!;
      // In Persian the empty caret waits at the right of the box, where the
      // hint's first word is.
      expect(hint.right, closeTo(paragraph.right, 0.5));
      expect(caret.right + paragraph.left, closeTo(paragraph.right, 0.5));
    });

    testWidgets('a forced left-to-right field keeps its hint on the left in '
        'a Persian interface', (tester) async {
      final controller = TextEditingController();
      addTearDown(controller.dispose);
      await tester.pumpWidget(
        MaterialApp(
          theme: nexLightTheme(),
          locale: const Locale('fa'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Directionality(
            textDirection: TextDirection.rtl,
            child: Scaffold(
              body: SizedBox(
                width: 320,
                child: NexTextField(
                  controller: controller,
                  textDirection: TextDirection.ltr,
                  minLines: 1,
                  decoration: const InputDecoration(
                    hintText: 'code',
                    border: InputBorder.none,
                    contentPadding: EdgeInsets.symmetric(
                      horizontal: NexSpacing.sm,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      final hint = tester.widget<Text>(find.text('code'));
      expect(hint.textDirection, TextDirection.ltr);
    });
  });

  group('selection handles', () {
    testWidgets('a Persian selection puts its start handle on the right', (
      tester,
    ) async {
      final controller = await pumpEditor(tester, text: 'سلام دنیا');
      await selectNexWord(tester, 2);
      expect(controller.selection.textInside(controller.text), 'سلام');

      final start = tester.getRect(find.byKey(DocumentKeys.upstreamHandle));
      final end = tester.getRect(find.byKey(DocumentKeys.downstreamHandle));
      expect(start.center.dx, greaterThan(end.center.dx));
      final editor = find.byType(SuperEditor);
      final layout = SuperEditorInspector.findDocumentLayout(editor);
      final node = tester.widget<SuperEditor>(editor).editor.document.first;
      final lineBottom = layout
          .getRectForPosition(
            DocumentPosition(
              nodeId: node.id,
              nodePosition: const TextNodePosition(offset: 0),
            ),
          )!
          .bottomLeft;
      final globalBottom = layout
          .getGlobalOffsetFromDocumentOffset(lineBottom)
          .dy;
      expect(start.top, closeTo(globalBottom, 1));
      expect(end.top, closeTo(globalBottom, 1));
    });

    testWidgets('an English selection puts its start handle on the left', (
      tester,
    ) async {
      final controller = await pumpEditor(
        tester,
        text: 'Hello world',
        locale: const Locale('en'),
      );
      await selectNexWord(tester, 2);
      expect(controller.selection.textInside(controller.text), 'Hello');

      final start = tester.getRect(find.byKey(DocumentKeys.upstreamHandle));
      final end = tester.getRect(find.byKey(DocumentKeys.downstreamHandle));
      expect(start.center.dx, lessThan(end.center.dx));
    });

    testWidgets(
      'each handle is centered under its endpoint across directions',
      (tester) async {
        final controller = await pumpEditor(
          tester,
          text: 'سلام دنیا\nHello world',
        );
        await selectNexWord(tester, 2);

        controller.selection = TextSelection(
          baseOffset: 0,
          extentOffset: controller.text.indexOf(' world'),
        );
        await tester.pumpAndSettle();
        final editor = find.byType(SuperEditor);
        final layout = SuperEditorInspector.findDocumentLayout(editor);
        final document = tester.widget<SuperEditor>(editor).editor.document;
        for (final (key, node, offset) in [
          (DocumentKeys.upstreamHandle, document.first, 0),
          (DocumentKeys.downstreamHandle, document.last, 5),
        ]) {
          final rect = layout.getRectForPosition(
            DocumentPosition(
              nodeId: node.id,
              nodePosition: TextNodePosition(offset: offset),
            ),
          )!;
          final expected = layout.getGlobalOffsetFromDocumentOffset(
            rect.bottomCenter,
          );
          final handle = tester.getRect(find.byKey(key));
          expect(handle.center.dx, closeTo(expected.dx, 1));
          expect(handle.top, closeTo(expected.dy, 1));
        }
      },
    );

    testWidgets('a tap on text collapses the selection and moves the caret', (
      tester,
    ) async {
      final controller = await pumpEditor(
        tester,
        text: 'سلام دنیا\nHello world',
      );
      await selectNexWord(tester, 2);
      await tester.pump(const Duration(milliseconds: 400));
      final editor = find.byType(SuperEditor);
      final layout = SuperEditorInspector.findDocumentLayout(editor);
      final target = tester.widget<SuperEditor>(editor).editor.document.last;
      final rect = layout.getRectForPosition(
        DocumentPosition(
          nodeId: target.id,
          nodePosition: const TextNodePosition(offset: 3),
        ),
      )!;
      await tester.tapAt(layout.getGlobalOffsetFromDocumentOffset(rect.center));
      await tester.pumpAndSettle();
      expect(controller.selection.isCollapsed, isTrue);
      expect(controller.selection.extentOffset, 13);
      expect(find.byKey(DocumentKeys.mobileToolbar), findsNothing);
      expect(tester.widget<SuperEditor>(editor).focusNode!.hasFocus, isTrue);
    });

    testWidgets('the touch area below a grip lets a tap place the caret', (
      tester,
    ) async {
      final controller = await pumpEditor(
        tester,
        text: 'Word one\nWords two',
        locale: const Locale('en'),
      );
      await selectNexWord(tester, 2);
      await tester.pump(const Duration(milliseconds: 400));
      final editor = find.byType(SuperEditor);
      final layout = SuperEditorInspector.findDocumentLayout(editor);
      final target = tester.widget<SuperEditor>(editor).editor.document.last;
      final rect = layout.getRectForPosition(
        DocumentPosition(
          nodeId: target.id,
          nodePosition: const TextNodePosition(offset: 4),
        ),
      )!;
      final point = layout.getGlobalOffsetFromDocumentOffset(rect.center);
      final handle = tester.getRect(find.byKey(DocumentKeys.downstreamHandle));
      expect(handle.contains(point), isTrue);
      await tester.tapAt(point);
      await tester.pumpAndSettle();
      expect(controller.selection.isCollapsed, isTrue);
      expect(controller.selection.extentOffset, 13);
    });

    testWidgets('the start grip can be dragged on a one-character selection', (
      tester,
    ) async {
      final controller = await pumpEditor(
        tester,
        text: 'one two three',
        locale: const Locale('en'),
      );
      await selectNexWord(tester, 5);
      controller.selection = const TextSelection(
        baseOffset: 4,
        extentOffset: 5,
      );
      await tester.pumpAndSettle();

      final start = tester.getCenter(find.byKey(DocumentKeys.upstreamHandle));
      final end = tester.getCenter(find.byKey(DocumentKeys.downstreamHandle));
      expect((start - end).distance, lessThan(22));
      final gesture = await tester.startGesture(start);
      await gesture.moveBy(const Offset(-40, 0));
      await tester.pump();
      await gesture.up();
      await tester.pumpAndSettle();

      expect(controller.selection.start, 0);
      expect(controller.selection.end, 5);
    });
  });

  for (final locale in const [Locale('en'), Locale('fa')]) {
    testWidgets(
      'the ${locale.languageCode} formatting menu fits its labels and stays above the keyboard',
      (tester) async {
        tester.view.physicalSize = const Size(390, 580);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);
        final word = locale.languageCode == 'fa' ? 'سلام' : 'Hello';
        final controller = await pumpEditor(
          tester,
          text: '$word world',
          locale: locale,
        );
        await selectNexWord(tester, 2);
        final l10n = AppLocalizations.of(
          tester.element(find.byType(SuperEditor)),
        );
        final inputLogStart = tester.testTextInput.log.length;
        await tester.tap(find.byTooltip(l10n.formatMenu));
        await tester.pumpAndSettle();
        final menu = find.byKey(const ValueKey('nex-format-menu'));
        expect(menu, findsOneWidget);
        final width = tester.getSize(menu).width;
        expect(width, greaterThanOrEqualTo(nexMenuConstraints.minWidth));
        expect(width, lessThan(nexMenuConstraints.maxWidth));

        // The keyboard can change height while the formatting menu is open.
        tester.view.viewInsets = const FakeViewPadding(bottom: 330);
        await tester.pumpAndSettle();
        final bounds = tester.getRect(menu);
        expect(bounds.width, width);
        expect(bounds.left, greaterThanOrEqualTo(NexSpacing.sm));
        expect(bounds.right, lessThanOrEqualTo(390 - NexSpacing.sm));
        expect(bounds.bottom, lessThan(250));
        expect(tester.getTopLeft(menu).dy, greaterThanOrEqualTo(0));
        final regular = find.descendant(
          of: menu,
          matching: find.text(l10n.formatClear),
        );
        await tester.ensureVisible(regular);
        await tester.pumpAndSettle();
        expect(regular.hitTestable(), findsOneWidget);
        expect(tester.getBottomLeft(regular).dy, lessThan(250));
        await tester.tap(regular);
        await tester.pumpAndSettle();
        expect(menu, findsNothing);
        expect(controller.selection.textInside(controller.text), word);
        expect(
          tester
              .widget<SuperEditor>(find.byType(SuperEditor))
              .focusNode!
              .hasFocus,
          isTrue,
        );
        expect(
          tester.testTextInput.log
              .skip(inputLogStart)
              .where((call) => call.method == 'TextInput.hide'),
          isEmpty,
        );
      },
    );
  }

  group('contextual commands', () {
    void mockClipboard({required bool hasText}) {
      final messenger =
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
      messenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
        if (call.method == 'Clipboard.hasStrings') return {'value': hasText};
        return null;
      });
      addTearDown(
        () => messenger.setMockMethodCallHandler(SystemChannels.platform, null),
      );
    }

    testWidgets('Paste is left off a selection when the clipboard is empty', (
      tester,
    ) async {
      mockClipboard(hasText: false);
      await pumpEditor(
        tester,
        text: 'سلام دنیا',
        locale: const Locale('en'),
        ambient: TextDirection.ltr,
      );
      await selectNexWord(tester, 2);
      final toolbar = find.byKey(DocumentKeys.mobileToolbar);
      expect(
        find.descendant(of: toolbar, matching: find.byTooltip('Paste')),
        findsNothing,
      );
      expect(
        find.descendant(of: toolbar, matching: find.byTooltip('Cut')),
        findsOneWidget,
      );
    });

    testWidgets('Paste is offered when the clipboard holds words', (
      tester,
    ) async {
      mockClipboard(hasText: true);
      await pumpEditor(
        tester,
        text: 'سلام دنیا',
        locale: const Locale('en'),
        ambient: TextDirection.ltr,
      );
      await selectNexWord(tester, 2);
      final toolbar = find.byKey(DocumentKeys.mobileToolbar);
      expect(
        find.descendant(of: toolbar, matching: find.byTooltip('Paste')),
        findsOneWidget,
      );
    });

    testWidgets('Select all is not offered when everything is selected', (
      tester,
    ) async {
      mockClipboard(hasText: false);
      final controller = await pumpEditor(
        tester,
        text: 'سلام دنیا',
        locale: const Locale('en'),
        ambient: TextDirection.ltr,
      );
      await selectNexWord(tester, 2);
      controller.selection = TextSelection(
        baseOffset: 0,
        extentOffset: controller.text.length,
      );
      await tester.pumpAndSettle();
      final toolbar = find.byKey(DocumentKeys.mobileToolbar);
      expect(
        find.descendant(of: toolbar, matching: find.byTooltip('Select all')),
        findsNothing,
      );
      expect(
        find.descendant(of: toolbar, matching: find.byTooltip('Copy')),
        findsOneWidget,
      );
    });
  });
}
