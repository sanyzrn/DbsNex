import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:follow_the_leader/follow_the_leader.dart';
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
      final paragraph = tester.getRect(find.byType(TextComponent).first);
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
      // Both sit on the line, not under a toolbar placed below it.
      final paragraph = tester.getRect(find.byType(TextComponent).first);
      expect(start.center.dy, closeTo(paragraph.center.dy, 4));
      expect(end.center.dy, closeTo(paragraph.center.dy, 4));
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

    testWidgets('a handle follows the direction of the paragraph it enters', (
      tester,
    ) async {
      final controller = await pumpEditor(
        tester,
        text: 'سلام دنیا\nHello world',
      );
      await selectNexWord(tester, 2);

      Alignment anchorFor(Key key) => tester
          .widget<Follower>(
            find.ancestor(of: find.byKey(key), matching: find.byType(Follower)),
          )
          .aligner
          .align(Rect.zero, Size.zero)
          .leaderAnchor;

      expect(anchorFor(DocumentKeys.upstreamHandle), Alignment.centerRight);
      expect(anchorFor(DocumentKeys.downstreamHandle), Alignment.centerLeft);
      controller.selection = TextSelection(
        baseOffset: 0,
        extentOffset: controller.text.indexOf(' world'),
      );
      await tester.pumpAndSettle();
      expect(anchorFor(DocumentKeys.upstreamHandle), Alignment.centerRight);
      expect(anchorFor(DocumentKeys.downstreamHandle), Alignment.centerRight);
    });
  });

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
