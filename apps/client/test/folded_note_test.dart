import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:nex_ui/nex_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nex_client/widgets/folded_note.dart';
import 'package:nex_client/platform/hold_menu.dart';
import 'package:nex_client/widgets/note_context_menu.dart';
import 'package:nex_client/l10n/app_localizations.dart';

void main() {
  testWidgets('formatting keeps mixed note direction and spacing', (
    tester,
  ) async {
    for (final (visible, firstWordBold, direction) in [
      ('رنگ undo redo', '**رنگ** undo redo', TextDirection.rtl),
      ('Nex را دوباره باز کن', '**Nex** را دوباره باز کن', TextDirection.ltr),
    ]) {
      for (final source in [visible, '**$visible**', firstWordBold]) {
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(body: FoldedNote(text: source)),
          ),
        );
        final paragraph = find.byWidgetPredicate(
          (widget) =>
              widget is Text &&
              (widget.data ?? widget.textSpan?.toPlainText()) == visible,
        );
        expect(paragraph, findsOneWidget, reason: source);
        expect(
          tester.widget<Text>(paragraph).textDirection,
          direction,
          reason: source,
        );
      }
    }
  });

  testWidgets('long notes reveal the rest without changing the source', (
    tester,
  ) async {
    final text = '${'Intro paragraph. ' * 70}\nEND OF NOTE';
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(child: FoldedNote(text: text)),
        ),
      ),
    );
    expect(find.textContaining('END OF NOTE'), findsNothing);
    await tester.ensureVisible(find.text('More'));
    await tester.tap(find.text('More'));
    await tester.pump();
    expect(find.textContaining('END OF NOTE'), findsWidgets);
    await tester.ensureVisible(find.text('Less'));
    await tester.tap(find.text('Less'));
    await tester.pump();
    expect(find.textContaining('END OF NOTE'), findsNothing);
  });
  for (final id in ['یادداشت', '1']) {
    testWidgets('More renders a long note with footnote ID $id', (
      tester,
    ) async {
      final source =
          '${'متن پیش‌نمایش.\n\n' * 15}'
          'نمونهٔ پانوشت[^$id].\n\n[^$id]: متن فارسی پانوشت.';
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(child: FoldedNote(text: source)),
          ),
        ),
      );
      expect(find.textContaining('متن فارسی پانوشت.'), findsNothing);
      await tester.ensureVisible(find.text('More'));
      await tester.tap(find.text('More'));
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      expect(find.byType(NexMarkdown), findsOneWidget);
      expect(find.textContaining('[^$id]:'), findsNothing);
      expect(find.textContaining('نمونهٔ پانوشت'), findsWidgets);
      expect(find.textContaining('متن فارسی پانوشت.'), findsWidgets);
    });
  }

  for (final direction in TextDirection.values) {
    testWidgets('expanded long Markdown file keeps $direction across slices', (
      tester,
    ) async {
      final rtl = direction == TextDirection.rtl;
      final body = [
        rtl ? '# Nex راهنمای فارسی' : '# راهنما for readers',
        for (var i = 0; i < 100; i++)
          rtl
              ? 'پاراگراف فارسی شماره $i برای رسیدن به اندازهٔ برش صفحه در فایل بلند.'
              : 'English paragraph $i gives this document enough text to reach a second slice.',
        '~~~text\n1404/09/25\n~~~',
      ].join('\n\n');
      await tester.pumpWidget(
        MaterialApp(
          home: Directionality(
            textDirection: rtl ? TextDirection.ltr : TextDirection.rtl,
            child: Scaffold(
              body: SingleChildScrollView(
                child: FoldedNote(text: body, markdown: true),
              ),
            ),
          ),
        ),
      );
      await tester.ensureVisible(find.text('More'));
      await tester.tap(find.text('More'));
      await tester.pumpAndSettle();

      expect(find.byType(NexMarkdown), findsAtLeastNWidgets(2));
      final neutralBlock = find.text('1404/09/25');
      expect(neutralBlock, findsOneWidget);
      expect(tester.widget<Text>(neutralBlock).textDirection, direction);
    });
  }

  testWidgets('long pasted HTML copies exactly across paragraphs', (
    tester,
  ) async {
    final source =
        '\uFEFF<!-- first -->\r\n<!-- second -->\r\n<!DOCTYPE html>\r\n'
        '<html>\r\n<body>\r\n'
        '${'<p>A paragraph with Persian and Latin: نکس and Nex.</p>\r\n' * 200}'
        '<p>Last paragraph.</p>\r\n</body>\r\n</html>';
    String? copied;
    final messenger = tester.binding.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
      if (call.method == 'Clipboard.setData') {
        copied = (call.arguments as Map)['text'] as String;
      }
      return null;
    });
    addTearDown(
      () => messenger.setMockMethodCallHandler(SystemChannels.platform, null),
    );

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(child: FoldedNote(text: source)),
        ),
      ),
    );
    final code = find.byType(NexCodeText);
    expect(tester.widget<NexCodeText>(code).code.length, lessThan(901));
    expect(find.textContaining('Last paragraph.'), findsNothing);
    await tester.ensureVisible(find.text('More'));
    await tester.tap(find.text('More'));
    await tester.pumpAndSettle();

    expect(code, findsOneWidget);
    expect(tester.widget<NexCodeText>(code).code, source);
    final region = tester.state<SelectableRegionState>(
      find.byType(SelectableRegion),
    );
    tester
        .widget<SelectionArea>(find.byType(SelectionArea))
        .focusNode!
        .requestFocus();
    region.selectAll();
    await tester.pump();
    await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
    await tester.sendKeyEvent(LogicalKeyboardKey.keyC);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
    await tester.pump();
    expect(copied, source);
  });

  testWidgets('touch hold opens the useful note actions', (tester) async {
    var pinned = false;
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(
          body: NoteContextMenu(
            entries: [
              NoteMenuEntry(NexHoldAction.pin, () => pinned = true),
              NoteMenuEntry(NexHoldAction.copy, () {}),
              NoteMenuEntry(NexHoldAction.edit, () {}),
              NoteMenuEntry(NexHoldAction.remind, () {}),
              NoteMenuEntry(NexHoldAction.delete, () {}),
            ],
            child: const SizedBox(
              width: 300,
              height: 100,
              child: Text('Hold this note'),
            ),
          ),
        ),
      ),
    );
    await tester.longPress(find.text('Hold this note'));
    await tester.pumpAndSettle();
    expect(find.text('Copy'), findsOneWidget);
    expect(find.text('Edit'), findsOneWidget);
    await tester.tap(find.text('Pin'));
    await tester.pumpAndSettle();
    expect(pinned, isTrue);
  });
}
