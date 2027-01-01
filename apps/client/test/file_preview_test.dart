import 'dart:convert';
import 'dart:io';

import 'package:archive/archive.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nex_ui/nex_ui.dart';
import 'package:path/path.dart' as p;

import 'package:nex_client/l10n/app_localizations.dart';
import 'package:nex_client/platform/nex_preferences.dart';
import 'package:nex_client/platform/nex_services.dart';
import 'package:nex_core/nex_core.dart';
import 'package:nex_client/documents/docx_markdown.dart';
import 'package:nex_client/screens/note_detail_sheet.dart';
import 'package:nex_client/widgets/nex_dialog.dart';

import 'support/nex_harness.dart';

/// A file note used to be a filename and a byte count, with one exception:
/// Markdown, which was read off disk and rendered. Everything else that could
/// have been shown the same way was invisible for want of a predicate.
void main() {
  late NexTestHarness harness;
  late Directory tmp;
  late NexServices services;
  late NexPreferences preferences;

  setUp(() async {
    harness = await NexTestHarness.create(
      name: 'nex_file_preview_',
      onboarded: false,
    );
    services = harness.services;
    preferences = harness.preferences;
    tmp = harness.root;
    preferences = await NexPreferences.load();
  });

  final realDocxReader = nexDocxReader;

  tearDown(() async {
    nexDocxReader = realDocxReader;
    await harness.dispose();
  });

  var locale = const Locale("en");
  Future<void> openNote(WidgetTester tester, Note note) async {
    await tester.pumpWidget(
      MaterialApp(
        locale: locale,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: MediaQuery(
          // A loading skeleton shimmers on a repeating controller, which
          // requests a frame forever — `pumpAndSettle` never returns while one
          // is on screen. Reduce-motion stops it, which is what this is.
          data: const MediaQueryData(
            size: Size(800, 600),
            disableAnimations: true,
          ),
          child: Scaffold(
            body: NoteDetailSheet(
              services: services,
              noteId: note.id,
              preferences: preferences,
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  /// Writes [name] into the media directory and opens it as a file note.
  Future<void> openFile(
    WidgetTester tester,
    String name, {
    String? text,
    List<int>? bytes,
    String? mimeType,
  }) async {
    final file = File(p.join(tmp.path, name));
    if (bytes != null) {
      file.writeAsBytesSync(bytes);
    } else {
      file.writeAsStringSync(text ?? '');
    }
    await openNote(
      tester,
      await services.captureFile(
        mediaUri: file.path,
        mediaHash: sha256OfBytes(file.readAsBytesSync()),
        originalFilename: name,
        mimeType: mimeType,
      ),
    );
  }

  group('text the app can render', () {
    testWidgets('Markdown arrives rendered, not as its own source', (
      tester,
    ) async {
      await openFile(
        tester,
        'plan.md',
        text: '# سرتیتر\n\n- مورد اول\n- مورد دوم\n',
        mimeType: 'text/markdown',
      );

      // The filename is still there — this adds to the row, it does not
      // replace it.
      expect(find.text('plan.md'), findsOneWidget);
      expect(find.byType(NexMarkdown), findsOneWidget);
      expect(find.textContaining('سرتیتر'), findsWidgets);
      expect(find.textContaining('# سرتیتر'), findsNothing);
    });

    testWidgets('copies an entire Markdown block after expanding a preview', (
      tester,
    ) async {
      final messenger = tester.binding.defaultBinaryMessenger;
      String? clipboard;
      messenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
        if (call.method == 'Clipboard.setData') {
          clipboard = (call.arguments as Map)['text'] as String;
        }
        return null;
      });
      addTearDown(
        () => messenger.setMockMethodCallHandler(SystemChannels.platform, null),
      );
      final payload = [
        'یک متن خام فارسی',
        for (var i = 0; i < 13; i++) '    بند $i',
        '',
        '| این جدول نیست |',
      ].join('\n');
      await openFile(
        tester,
        'blocks.md',
        text: '~~~text\n$payload\n~~~\n',
        mimeType: 'text/markdown',
      );
      final buttons = find.descendant(
        of: find.byType(NexMarkdown),
        matching: find.byTooltip('Copy'),
      );
      expect(buttons, findsNothing);
      final more = find.text('More');
      await tester.ensureVisible(more);
      await tester.tap(more);
      await tester.pumpAndSettle();
      expect(buttons, findsOneWidget);
      await tester.ensureVisible(buttons);
      await tester.tap(buttons);
      await tester.pumpAndSettle();
      expect(clipboard, payload);
      expect(find.text('Copied'), findsOneWidget);
    });

    testWidgets(
      'HTML shows its opening before and after conversion to Markdown',
      (tester) async {
        final html =
            '''<!DOCTYPE html>
<html lang="fa">
<head>
<title>Nex Source</title>
<style>
/* Keep this source visible. */
${List.generate(3500, (i) => '.row-$i { color: #112233; }').join('\n')}

body { margin: 0; }
</style>
</head>
<body>
<p>Keep the HTML tags.</p>
<script>
const template = `sample`;
</script>
</body>
</html>''';
        final note = (await services.captureText(html))!;

        for (final convert in [false, true]) {
          if (convert) {
            await tester.runAsync(() => services.convertMarkdown(note));
            await tester.pumpWidget(const SizedBox());
          }
          final current = (await services.getById(note.id))!;
          await openNote(tester, current);
          final preview = find.byType(NexCodeText);
          expect(
            tester.widget<NexCodeText>(preview).code,
            startsWith('<!DOCTYPE html>'),
          );
          expect(find.textContaining('const template'), findsNothing);

          await tester.ensureVisible(find.text('More'));
          await tester.tap(find.text('More'));
          await tester.pumpAndSettle();
          expect(tester.widget<NexCodeText>(preview).code, html);

          if (convert) {
            expect(current.type, NoteType.file);
            expect(File(current.mediaUri!).readAsStringSync(), html);
          } else {
            expect(current.copyText, html);
          }
        }
      },
    );

    testWidgets('a .txt is shown as written, not read as Markdown', (
      tester,
    ) async {
      // The distinction the old predicate could not make. A shopping list
      // whose first line begins with `#` has no heading in it.
      await openFile(tester, 'list.txt', text: '# milk\n# bread\n');

      expect(find.byType(NexMarkdown), findsNothing);
      expect(find.textContaining('# milk'), findsOneWidget);
    });

    for (final extension in ['md', 'txt', 'dart']) {
      testWidgets('long .$extension preview expands and folds', (tester) async {
        final source = '${'متن فارسی English. ' * 65}\nEND OF FILE';
        await openFile(tester, 'long.$extension', text: source);
        expect(find.textContaining('END OF FILE'), findsNothing);
        await Scrollable.ensureVisible(
          tester.element(find.text('More').first),
          alignment: 0.5,
        );
        await tester.pumpAndSettle();
        await tester.tap(find.text('More').first);
        await tester.pumpAndSettle();
        expect(find.textContaining('END OF FILE'), findsWidgets);
        await Scrollable.ensureVisible(
          tester.element(find.text('Less').first),
          alignment: 0.5,
        );
        await tester.pumpAndSettle();
        await tester.tap(find.text('Less').first);
        await tester.pumpAndSettle();
        expect(find.textContaining('END OF FILE'), findsNothing);
      });
    }

    testWidgets('patch wraps and scrolls from the left in Persian', (
      tester,
    ) async {
      locale = const Locale('fa');
      addTearDown(() => locale = const Locale('en'));
      final source = '@@ -1 +1 @@\n-old\n+${'abc ' * 60}\n';
      await openFile(tester, 'a.patch', text: source, mimeType: 'text/plain');
      final block = find.byType(NexCodeText);
      expect(tester.widget<NexCodeText>(block).language, NexCodeLanguage.diff);
      expect(tester.widget<NexCodeText>(block).softWrap, isTrue);
      final height = tester.getSize(block).height;
      await tester.tap(find.byKey(const ValueKey('source-wrap')));
      await tester.pumpAndSettle();
      expect(tester.getSize(block).height, lessThan(height));
      final scroll = find.ancestor(
        of: block,
        matching: find.byWidgetPredicate(
          (w) => w is Scrollable && w.axisDirection == AxisDirection.right,
        ),
      );
      expect(scroll, findsOneWidget);
      expect(
        tester
            .widget<SelectableText>(find.byType(SelectableText))
            .textSpan!
            .toPlainText(),
        source,
      );
      expect(File(p.join(tmp.path, 'a.patch')).readAsStringSync(), source);
    });

    testWidgets('source is shown in a monospace block', (tester) async {
      await openFile(tester, 'main.dart', text: 'void main() {\n  run();\n}\n');

      expect(find.byType(NexMarkdown), findsNothing);
      expect(find.byType(SelectableText), findsOneWidget);
      final code = tester.widget<SelectableText>(find.byType(SelectableText));
      expect(code.textSpan!.toPlainText(), contains('void main()'));
      expect(code.style?.fontFamily, 'monospace');
      // Source is left to right whatever the interface is doing, or the
      // indentation of every line ends up on the wrong side.
      expect(code.textDirection, TextDirection.ltr);
    });

    testWidgets('a CSV is drawn as a table', (tester) async {
      await openFile(
        tester,
        'costs.csv',
        text: 'city,total\n"Tehran, Iran",2\nShiraz,3\n',
      );

      expect(find.byType(Table), findsOneWidget);
      expect(find.text('city'), findsOneWidget);
      // The quoted field is one cell, not two — the reason the parser is a
      // scanner rather than a `split`.
      expect(find.text('Tehran, Iran'), findsOneWidget);
      expect(find.text('Shiraz'), findsOneWidget);
    });

    testWidgets('a long table is drawn short and says so', (tester) async {
      final rows = [for (var i = 0; i < 260; i++) 'row$i,$i'].join('\n');
      await openFile(tester, 'big.csv', text: 'name,n\n$rows\n');

      expect(find.byType(Table), findsOneWidget);
      // Not a table that simply stops: one that stops and explains itself.
      expect(find.textContaining('Showing the first 200'), findsOneWidget);
      expect(find.text('row0'), findsOneWidget);
      expect(find.text('row259'), findsNothing);
    });

    testWidgets('a file too large to render says so', (tester) async {
      await openFile(tester, 'huge.md', text: 'x' * (512 * 1024 + 1));

      // Not silence. A preview that shows nothing is indistinguishable from a
      // file that has nothing in it.
      expect(find.textContaining('Too large'), findsOneWidget);
      expect(find.byType(NexMarkdown), findsNothing);
    });
  });

  group('files that are not text', () {
    // A 1×1 PNG, so the decode is a real one rather than a call on the
    // error path.
    final pngBytes = base64Decode(
      'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mP8'
      'z8BQDwAEhQGAhKmMIQAAAABJRU5ErkJggg==',
    );

    Future<void> openPdf(
      WidgetTester tester,
      String name, {
      required String text,
    }) async {
      await openFile(tester, name, text: text, mimeType: 'application/pdf');
      // The reader now decodes before displaying a page. Give the native
      // decoder real event-loop time, then pump its fake-zone continuations.
      // Wait for the page itself, with a bound, rather than a fixed delay.
      final page = find.text('1 / 1');
      for (var i = 0; i < 1000 && page.evaluate().isEmpty; i++) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 10)),
        );
        await tester.pump();
      }
      await tester.pumpAndSettle();
      expect(page, findsOneWidget);
    }

    testWidgets('an image shared as a file is shown, not just named', (
      tester,
    ) async {
      // The same picture looked entirely different depending on which door it
      // came in by: captured, it was shown; shared, it was a byte count.
      await openFile(tester, 'photo.png', bytes: pngBytes);

      expect(find.text('photo.png'), findsOneWidget);
      expect(find.byType(Image), findsOneWidget);
    });

    testWidgets('audio is not decoded as text', (tester) async {
      // The player itself needs a platform plugin no widget test registers,
      // so what is asserted here is the routing: an .mp3 must never reach the
      // text reader and render its own bytes as mojibake.
      await openFile(tester, 'song.mp3', bytes: [0xFF, 0xFB, 0x90, 0x00]);

      expect(find.text('song.mp3'), findsOneWidget);
      expect(find.byType(NexMarkdown), findsNothing);
      expect(find.byType(Table), findsNothing);
    });

    /// A `.docx` holding one styled paragraph.
    List<int> docxBytes(String text, String style) {
      final archive = Archive();
      final xml = utf8.encode(
        '<?xml version="1.0" encoding="UTF-8"?>'
        '<w:document xmlns:w="http://schemas.openxmlformats.org/'
        'wordprocessingml/2006/main"><w:body>'
        '<w:p><w:pPr><w:pStyle w:val="$style"/></w:pPr>'
        '<w:r><w:t>$text</w:t></w:r></w:p>'
        '</w:body></w:document>',
      );
      archive.addFile(ArchiveFile('word/document.xml', xml.length, xml));
      return ZipEncoder().encodeBytes(archive);
    }

    testWidgets('a .docx is read off disk and shown as a document', (
      tester,
    ) async {
      // In the app the parse happens on another isolate, and a widget test's
      // fake-async zone never hears back from one — so the reader is swapped
      // for a same-isolate one. What is under test is the wiring either way:
      // that a `.docx` reaches the document reader and its Markdown reaches
      // the screen.
      nexDocxReader = (path) async =>
          NexDocx.read(File(path).readAsBytesSync());
      await openFile(
        tester,
        'plan.docx',
        bytes: docxBytes('Chapter one', 'Heading1'),
      );
      await tester.pumpAndSettle();

      expect(find.text('plan.docx'), findsOneWidget);
      expect(find.byType(NexMarkdown), findsOneWidget);
      // Rendered as the heading it was styled as, without its hash.
      expect(find.textContaining('Chapter one'), findsWidgets);
      expect(find.textContaining('# Chapter one'), findsNothing);
    });

    testWidgets('long DOCX uses the same expandable preview', (tester) async {
      nexDocxReader = (path) async =>
          NexDocx.read(File(path).readAsBytesSync());
      await openFile(
        tester,
        'long.docx',
        bytes: docxBytes(
          '${'Document paragraph. ' * 65}END OF DOCUMENT',
          'Normal',
        ),
      );
      await tester.pumpAndSettle();
      expect(find.textContaining('END OF DOCUMENT'), findsNothing);
      await Scrollable.ensureVisible(
        tester.element(find.text('More').first),
        alignment: 0.5,
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('More').first);
      await tester.pumpAndSettle();
      expect(find.textContaining('END OF DOCUMENT'), findsWidgets);
    });

    testWidgets('a PDF with no extension is recognized by its MIME type', (
      tester,
    ) async {
      var read = false;
      const channel = MethodChannel('nex/os_capture');
      final messenger =
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
      messenger.setMockMethodCallHandler(channel, (call) async {
        if (call.method != 'pdfPage') return null;
        read = true;
        return {'bytes': pngBytes, 'pageCount': 1};
      });
      addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
      await openPdf(tester, 'shared-document', text: '%PDF-1.4');
      expect(read, isTrue);
      expect(find.byKey(const ValueKey('inline-pdf')), findsOneWidget);
      expect(find.text('1 / 1'), findsOneWidget);
    });

    testWidgets('a PDF shows its first page, drawn by the platform', (
      tester,
    ) async {
      // The rendering is Android's own, over the channel the share intent
      // uses; here it is mocked, because a widget test runs on the host.
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(
            const MethodChannel('nex/os_capture'),
            (call) async => call.method == 'pdfPage'
                ? {'bytes': pngBytes, 'pageCount': 1}
                : null,
          );
      addTearDown(
        () => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(
              const MethodChannel('nex/os_capture'),
              null,
            ),
      );
      await openPdf(tester, 'report.pdf', text: '%PDF-1.4 not really');

      expect(find.text('report.pdf'), findsOneWidget);
      expect(find.byType(Image), findsOneWidget);
      expect(find.text('1 / 1'), findsOneWidget);
      // A picture of the page, not a reader: nothing is parsed out of it.
      expect(find.byType(NexMarkdown), findsNothing);
    });

    testWidgets(
      'zoomed PDF pans inside its viewport without moving or closing the details sheet',
      (tester) async {
        final file = File(p.join(tmp.path, 'zoom.pdf'))
          ..writeAsStringSync('%PDF-1.4');
        final note = await services.captureFile(
          mediaUri: file.path,
          mediaHash: sha256OfBytes(file.readAsBytesSync()),
          originalFilename: 'zoom.pdf',
          mimeType: 'application/pdf',
        );
        final messenger =
            TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
        const channel = MethodChannel('nex/os_capture');
        messenger.setMockMethodCallHandler(
          channel,
          (call) async => call.method == 'pdfPage'
              ? {'bytes': pngBytes, 'pageCount': 1}
              : null,
        );
        addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
        tester.view.physicalSize = const Size(400, 680);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);
        await tester.pumpWidget(
          MaterialApp(
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            builder: (context, child) => MediaQuery(
              data: MediaQuery.of(context).copyWith(disableAnimations: true),
              child: child!,
            ),
            home: Scaffold(
              body: Builder(
                builder: (context) => TextButton(
                  onPressed: () => nexShowSheet<void>(
                    context: context,
                    builder: (_) => NoteDetailSheet(
                      services: services,
                      noteId: note.id,
                      preferences: preferences,
                    ),
                  ),
                  child: const Text('Open details'),
                ),
              ),
            ),
          ),
        );
        await tester.tap(find.text('Open details'));
        final viewer = find.byType(InteractiveViewer);
        for (
          var attempt = 0;
          attempt < 100 && viewer.evaluate().isEmpty;
          attempt++
        ) {
          await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 10)),
          );
          await tester.pump();
        }
        expect(viewer, findsOneWidget);
        final viewport = find.byKey(const ValueKey('pdf-viewport'));
        final sheetScroll = Scrollable.of(tester.element(viewport)).position;
        final transform = tester
            .widget<InteractiveViewer>(viewer)
            .transformationController!;
        final zoom = find.byIcon(Icons.zoom_in);
        await tester.ensureVisible(zoom);
        await tester.tap(zoom);
        await tester.pumpAndSettle();
        expect(transform.value.getMaxScaleOnAxis(), 2);

        Future<void> dragPage(Offset step, int count) async {
          final gesture = await tester.startGesture(tester.getCenter(viewport));
          for (var i = 0; i < count; i++) {
            await gesture.moveBy(step);
            await tester.pump(const Duration(milliseconds: 16));
          }
          await gesture.up();
          await tester.pumpAndSettle();
        }

        final original = tester.getRect(viewport);
        final offset = sheetScroll.pixels;
        final before = transform.value.getTranslation();
        await dragPage(const Offset(4, -5), 12);
        final after = transform.value.getTranslation();
        expect(after.x, greaterThan(before.x));
        expect(after.y, lessThan(before.y));
        expect(sheetScroll.pixels, offset);
        expect(tester.getRect(viewport), original);

        // A long pull down (past the zoomed page's edge) still belongs to the PDF.
        await dragPage(const Offset(0, 12), 34);
        expect(find.byType(NoteDetailSheet), findsOneWidget);
        expect(sheetScroll.pixels, offset);

        final point = tester.getCenter(viewport);
        await tester.tapAt(point);
        await tester.pump(const Duration(milliseconds: 100));
        await tester.tapAt(point);
        await tester.pumpAndSettle();
        expect(transform.value.getMaxScaleOnAxis(), 1);

        // Aligning the zoom control can leave the compact sheet at its lower
        // scroll limit. Give the sheet room to move before testing the handoff.
        const scrollRoom = 48.0;
        expect(
          sheetScroll.maxScrollExtent - sheetScroll.minScrollExtent,
          greaterThanOrEqualTo(scrollRoom),
        );
        if (sheetScroll.extentAfter < scrollRoom) {
          sheetScroll.jumpTo(sheetScroll.maxScrollExtent - scrollRoom);
          await tester.pumpAndSettle();
        }
        expect(viewport.hitTestable(), findsOneWidget);
        final beforeUnzoomedDrag = sheetScroll.pixels;
        await dragPage(const Offset(0, -8), 14);
        expect(sheetScroll.pixels, greaterThan(beforeUnzoomedDrag));
      },
    );

    testWidgets('a video shows a frame of itself, drawn by the platform', (
      tester,
    ) async {
      // The cover loads immediately; the decoder is allocated only on Play.
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(
            const MethodChannel('nex/os_capture'),
            (call) async => call.method == 'videoPreview' ? pngBytes : null,
          );
      addTearDown(
        () => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(
              const MethodChannel('nex/os_capture'),
              null,
            ),
      );
      await openFile(
        tester,
        'clip.mp4',
        bytes: [0, 0, 0, 0x18, 0x66, 0x74, 0x79, 0x70],
        mimeType: 'video/mp4',
      );
      await tester.pumpAndSettle();

      expect(find.text('clip.mp4'), findsOneWidget);
      expect(find.byType(Image), findsOneWidget);
      // What tells the still from the video, and the reason the frame is
      // worth showing at all rather than being mistaken for a photo.
      expect(find.byKey(const ValueKey('video-cover-play')), findsOneWidget);
      // Nothing is parsed out of it, and the bytes never reach the text
      // reader.
      expect(find.byType(NexMarkdown), findsNothing);
    });

    testWidgets('a video with no poster still offers inline playback', (
      tester,
    ) async {
      // No mock handler, so the channel throws MissingPluginException — an
      // absence, not an error, exactly as with the PDF.
      await openFile(
        tester,
        'clip.mp4',
        bytes: [0, 0, 0, 0x18, 0x66, 0x74, 0x79, 0x70],
        mimeType: 'video/mp4',
      );

      expect(find.text('clip.mp4'), findsOneWidget);
      expect(find.byType(Image), findsNothing);
      expect(find.byKey(const ValueKey('video-cover-play')), findsOneWidget);
      expect(find.byType(NexMarkdown), findsNothing);
    });

    testWidgets('a PDF with no renderer offers an explicit fallback', (
      tester,
    ) async {
      // No mock handler, so the channel throws MissingPluginException — which
      // is what Windows does, and what an Android build without the native
      // half would do. It is an absence, not an error.
      await openFile(
        tester,
        'report.pdf',
        text: '%PDF-1.4 not really',
        mimeType: 'application/pdf',
      );

      expect(find.text('report.pdf'), findsOneWidget);
      expect(find.byType(Image), findsNothing);
      expect(find.byType(NexMarkdown), findsNothing);
      expect(find.byType(Table), findsNothing);
    });
  });
}
