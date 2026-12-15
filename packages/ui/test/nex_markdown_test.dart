import 'package:flutter/material.dart';
import 'package:flutter_markdown_plus/flutter_markdown_plus.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nex_ui/nex_ui.dart';

const _persian = '''
# سرتیتر فارسی

یک پاراگراف فارسی با یک کلمهٔ English داخلش.

- مورد اول
- مورد دوم
''';

const _english = '''
# An English heading

A paragraph, and a list:

- first
- second
''';

const _width = 400.0;

Future<void> pumpMarkdown(
  WidgetTester tester,
  String text, {
  required TextDirection ambient,
}) async {
  await tester.pumpWidget(
    MaterialApp(
      home: Directionality(
        textDirection: ambient,
        child: Scaffold(
          body: SizedBox(
            width: _width,
            child: SingleChildScrollView(child: NexMarkdown(text)),
          ),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

/// The direction the rendered document actually got, read from inside the
/// renderer rather than from what we passed in.
TextDirection renderedDirection(WidgetTester tester) =>
    Directionality.of(tester.element(find.byType(MarkdownBody)));

void main() {
  group('direction comes from the document, not the interface', () {
    testWidgets('a Persian document is right-to-left in an English app', (
      tester,
    ) async {
      // The whole reason this widget exists. `flutter_markdown_plus` follows
      // the ambient Directionality, and the ambient direction here is the
      // interface language — which is not what decides in this app.
      await pumpMarkdown(tester, _persian, ambient: TextDirection.ltr);
      expect(renderedDirection(tester), TextDirection.rtl);
    });

    testWidgets('an English document is left-to-right in a Persian app', (
      tester,
    ) async {
      await pumpMarkdown(tester, _english, ambient: TextDirection.rtl);
      expect(renderedDirection(tester), TextDirection.ltr);
    });

    testWidgets('text with no direction of its own keeps the ambient one', (
      tester,
    ) async {
      await pumpMarkdown(
        tester,
        '# 12:30\n\n- 1\n- 2',
        ambient: TextDirection.rtl,
      );
      expect(renderedDirection(tester), TextDirection.rtl);
    });

    testWidgets('a Persian list puts its bullets on the right', (tester) async {
      // Direction that only reaches the text and not the layout is the exact
      // half-fix this is guarding against, so the bullet's own position is
      // asserted rather than the Directionality alone.
      await pumpMarkdown(tester, _persian, ambient: TextDirection.ltr);
      final bullet = find.text('•').first;
      expect(bullet, findsOneWidget);
      final centre = tester.getCenter(bullet).dx;
      expect(
        centre,
        greaterThan(_width / 2),
        reason: 'the bullet is on the left, so the list is laid out LTR',
      );
    });
  });

  group('code blocks inside right-to-left documents', () {
    testWidgets('fenced code remains LTR and keeps whitespace and punctuation', (
      tester,
    ) async {
      const snippet = '  void main() {\n    print("hello (world)");\n  }';
      await pumpMarkdown(
        tester,
        'یک توضیح فارسی برای کد زیر.\n\n```dart\n$snippet\n```\n\nپایان توضیح.',
        ambient: TextDirection.rtl,
      );

      // The surrounding document and its Persian paragraphs remain RTL.
      expect(renderedDirection(tester), TextDirection.rtl);

      final code = find.text(snippet);
      expect(code, findsOneWidget);
      final widget = tester.widget<Text>(code);
      expect(widget.textDirection, TextDirection.ltr);
      expect(widget.textAlign, TextAlign.left);
      expect(widget.softWrap, false);
      expect(widget.data, snippet);
      expect(Directionality.of(tester.element(code)), TextDirection.ltr);
      expect(tester.getTopLeft(code).dx, lessThan(_width / 2));
    });

    testWidgets('an overflowing RTL-document code block scrolls horizontally', (
      tester,
    ) async {
      const longLine =
          'final numbers = [1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15, 16, 17, 18];';
      await pumpMarkdown(
        tester,
        'این کد باید چپ به راست خوانده شود.\n\n```dart\n$longLine\n```',
        ambient: TextDirection.rtl,
      );

      final code = find.text(longLine);
      expect(code, findsOneWidget);
      final horizontal = tester
          .widgetList<SingleChildScrollView>(
            find.ancestor(
              of: code,
              matching: find.byType(SingleChildScrollView),
            ),
          )
          .firstWhere((scroll) => scroll.scrollDirection == Axis.horizontal);
      expect(horizontal.controller, isNotNull);
      expect(horizontal.controller!.position.maxScrollExtent, greaterThan(0));
      expect(Directionality.of(tester.element(code)), TextDirection.ltr);
    });
  });

  group('a tappable code span', () {
    Future<void> pump(
      WidgetTester tester,
      String source, {
      void Function(String)? onCopyCode,
      void Function(String)? onTapLink,
    }) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: nexLightTheme(),
          home: Scaffold(
            body: SelectionArea(
              child: NexMarkdown(
                source,
                selectable: false,
                onCopyCode: onCopyCode,
                onTapLink: onTapLink,
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
    }

    testWidgets('reports its own text when tapped', (tester) async {
      final copied = <String>[];
      await pump(tester, '`flutter test`', onCopyCode: copied.add);

      await tester.tap(find.text('flutter test', findRichText: true));
      await tester.pumpAndSettle();

      expect(copied, ['flutter test']);
    });

    testWidgets('a fenced block is not turned into one tap target', (
      tester,
    ) async {
      // A block already scrolls sideways; collapsing it into a single span
      // would take that away. The newline is what tells the two apart.
      final copied = <String>[];
      await pump(tester, '```\nfinal x = 1;\n```', onCopyCode: copied.add);

      await tester.tap(
        find.textContaining('final x = 1;', findRichText: true).first,
      );
      await tester.pumpAndSettle();

      expect(copied, isEmpty);
    });

    testWidgets('explicit plain text follows its language; code remains LTR', (
      tester,
    ) async {
      const persian = 'Nex متن فارسی با نشانه‌ها\n    **خام** | ۱۲۳';
      const english = 'A plain English line';
      const code = '# توضیح فارسی در کد\n    print("سلام")';
      const anonymous = 'این حصار زبان مشخصی ندارد';
      const indent = 'این هم یک بلوک تورفته است';
      final copied = <String>[];
      await pump(
        tester,
        '~~~text\n$persian\n~~~\n\n'
        '```plaintext\n$english\n```\n\n'
        '```python\n$code\n```\n\n'
        '~~~\n$anonymous\n~~~\n\n'
        '    $indent\n',
        onCopyCode: copied.add,
      );

      final buttons = find.byTooltip('Copy');
      expect(buttons, findsNWidgets(5));
      for (final (i, body) in [
        persian,
        english,
        code,
        anonymous,
        indent,
      ].indexed) {
        final finder = find.text(body);
        expect(finder, findsOneWidget);
        final widget = tester.widget<Text>(finder);
        final rtl = i == 0;
        expect(
          widget.textDirection,
          rtl ? TextDirection.rtl : TextDirection.ltr,
        );
        expect(widget.textAlign, rtl ? TextAlign.right : TextAlign.left);
        final button = buttons.at(i);
        await tester.ensureVisible(button);
        await tester.tap(button);
        await tester.pumpAndSettle();
        expect(copied.last, body);
      }
      expect(copied, [persian, english, code, anonymous, indent]);
      expect(tester.takeException(), isNull);
    });

    for (final language in ['txt', 'plain-text']) {
      testWidgets(
        '$language fence keeps RTL direction and copies exact whitespace and blank lines',
        (tester) async {
          const payload = '  خط اول فارسی  \n\tخط دوم با تب\n\nخط چهارم\n';
          final copied = <String>[];
          await pump(
            tester,
            '~~~$language\n$payload\n~~~\n',
            onCopyCode: copied.add,
          );

          final finder = find.text(payload);
          expect(finder, findsOneWidget);
          final widget = tester.widget<Text>(finder);
          expect(widget.textDirection, TextDirection.rtl);
          expect(widget.textAlign, TextAlign.right);
          expect(widget.softWrap, isTrue);

          final button = find.byTooltip('Copy');
          expect(button, findsOneWidget);
          await tester.tap(button);
          await tester.pumpAndSettle();
          expect(copied, [payload]);
        },
      );
    }

    testWidgets(
      'footnote ending in a code block copies exact code without backref',
      (tester) async {
        const snippet = '  final x = 1;\n\n  print(x);';
        final copied = <String>[];
        await pump(
          tester,
          'توضیح اول[^1] و دوم[^1].\n\n'
          '[^1]:\n'
          '    ```dart\n'
          '      final x = 1;\n'
          '\n'
          '      print(x);\n'
          '    ```\n',
          onCopyCode: copied.add,
        );

        expect(tester.takeException(), isNull);
        final finder = find.text(snippet);
        expect(finder, findsOneWidget);
        final widget = tester.widget<Text>(finder);
        expect(widget.textDirection, TextDirection.ltr);
        expect(widget.textAlign, TextAlign.left);

        final button = find.byTooltip('Copy');
        expect(button, findsOneWidget);
        await tester.ensureVisible(button);
        await tester.tap(button);
        await tester.pumpAndSettle();
        expect(copied, [snippet]);
      },
    );

    testWidgets('a link in the same arrangement is tappable too', (
      tester,
    ) async {
      // The reason selection moved out to a SelectionArea: SelectableText
      // handles every gesture itself and dispatches none of them to the spans
      // underneath, so neither a link nor a code span inside one can be hit.
      final followed = <String>[];
      await pump(tester, '[the docs](https://x.dev)', onTapLink: followed.add);

      await tester.tap(find.text('the docs', findRichText: true));
      await tester.pumpAndSettle();

      expect(followed, ['https://x.dev']);
    });
  });
}
