import 'dart:io';
import 'dart:typed_data' show Endian;

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:nex_client/l10n/app_localizations.dart';
import 'package:nex_client/platform/image_clipboard.dart';
import 'package:nex_client/platform/nex_services.dart';
import 'package:nex_client/platform/paragraph_input.dart';
import 'package:nex_client/screens/note_detail_sheet.dart';
import 'package:nex_client/widgets/capture_sheet.dart';
import 'package:nex_client/widgets/nex_dialog.dart';
import 'package:nex_client/widgets/nex_paragraph_editor.dart';
import 'package:nex_client/widgets/nex_text_field.dart';
import 'package:nex_client/widgets/note_editor_sheet.dart';
import 'package:nex_client/widgets/pasted_photos.dart';
import 'package:nex_client/widgets/snippet_editor_sheet.dart';
import 'package:nex_core/nex_core.dart';

import 'support/nex_harness.dart';
import 'support/text_input.dart';

final png = img.encodePng(img.Image(width: 2, height: 2));

Future<void> commit(WidgetTester tester, Uint8List bytes, {int? client}) async {
  final channel = SystemChannels.textInput;
  final id =
      client ??
      tester.testTextInput.log
          .lastWhere((c) => c.method == 'TextInput.setClient')
          .arguments[0];
  final message = channel.codec.encodeMethodCall(
    MethodCall('TextInputClient.performAction', [
      id,
      'TextInputAction.commitContent',
      {
        'mimeType': 'image/png',
        'uri': 'content://test/1',
        'data': bytes.buffer.asInt8List(bytes.offsetInBytes, bytes.length),
      },
    ]),
  );
  await ParagraphMessenger.forward(message, (data) async {
    await tester.binding.defaultBinaryMessenger.handlePlatformMessage(
      channel.name,
      data,
      (_) {},
    );
    return null;
  });
}

Future<void> waitUntil(WidgetTester tester, bool Function() check) async {
  for (var i = 0; i < 100 && !check(); i++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 20)),
    );
    await tester.pump(const Duration(milliseconds: 20));
  }
}

Future<void> openCapture(
  WidgetTester tester,
  NexTestHarness h,
  CaptureKind kind,
) async {
  await tester.pumpWidget(
    MaterialApp(
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      home: Scaffold(
        body: Builder(
          builder: (context) => TextButton(
            onPressed: () => nexShowSheet<void>(
              context: context,
              dismissible: false,
              swipeToClose: true,
              builder: (_) => CaptureSheet(
                services: h.services,
                preferences: h.preferences,
                initialKind: kind,
                onCamera: () {},
                onGallery: () {},
                onFile: () {},
                onLinkCaptured: (_) {},
              ),
            ),
            child: const Text('Open capture'),
          ),
        ),
      ),
    ),
  );
  await tester.tap(find.text('Open capture'));
  await tester.pumpAndSettle();
}

Future<void> sendCapture(WidgetTester tester) async {
  await tester.tap(find.byKey(const ValueKey('capture-send')));
  await waitUntil(tester, () => find.byType(CaptureSheet).evaluate().isEmpty);
  await tester.pumpAndSettle();
  expect(find.byType(CaptureSheet), findsNothing);
}

void main() {
  testWidgets('Link retries a failed media write on the same capture receipt', (
    tester,
  ) async {
    final h = await NexTestHarness.create();
    addTearDown(h.dispose);
    await openCapture(tester, h, CaptureKind.link);
    const url = 'https://example.org/retry';
    await enterNexText(tester, nexInputs(), url);
    await commit(tester, png);
    await waitUntil(tester, () => find.byType(Image).evaluate().isNotEmpty);
    expect(find.byType(Image), findsOneWidget);
    // Make the test library's empty media folder unavailable for one save.
    final media = Directory(h.mediaDir);
    final offline = media.renameSync('${h.mediaDir}-offline');
    await tester.tap(find.byKey(const ValueKey('capture-send')));
    await tester.pump();
    await waitUntil(
      tester,
      () => find.byKey(const ValueKey('sent')).evaluate().isEmpty,
    );
    await tester.pumpAndSettle();
    expect(nexInputController(tester, nexInputs()).text, url);
    expect(find.byType(Image), findsOneWidget);
    final original = (await h.services.timeline(limit: 5)).single;
    expect(await h.services.attachmentsFor(original.id), isEmpty);
    expect(offline.listSync(), isEmpty);
    offline.renameSync(h.mediaDir);
    await sendCapture(tester);
    expect((await h.services.timeline(limit: 5)).single.id, original.id);
    final attachment = (await h.services.attachmentsFor(original.id)).single;
    expect(File(attachment.mediaUri).readAsBytesSync(), png);
    expect(media.listSync(), hasLength(1));
  });

  testWidgets('Link Capture keeps a pasted image until a URL is supplied', (
    tester,
  ) async {
    final h = await NexTestHarness.create();
    addTearDown(h.dispose);
    desktopPasteReader = () =>
        KeyboardInsertedContent(mimeType: 'image/png', uri: '', data: png);
    addTearDown(() => desktopPasteReader = null);
    await openCapture(tester, h, CaptureKind.link);
    final primary = find.byKey(const ValueKey('capture-send'));
    await tester.tap(primary);
    await waitUntil(tester, () => find.byType(Image).evaluate().isNotEmpty);
    await tester.pumpAndSettle();
    expect(find.byType(Image), findsOneWidget);
    await tester.tap(primary);
    await tester.pumpAndSettle();
    expect(find.byType(CaptureSheet), findsOneWidget);
    expect(await h.services.timeline(limit: 5), isEmpty);
    expect(Directory(h.mediaDir).listSync(), isEmpty);
    await tester.tap(find.byTooltip('Checklist'));
    await tester.pumpAndSettle();
    const url = 'https://example.org/new';
    await enterNexText(tester, nexInputs(), url);
    await sendCapture(tester);
    final note = (await h.services.timeline(limit: 5)).single;
    expect(note.type, NoteType.link);
    expect(note.linkUrl, url);
    expect(
      (await h.services.attachmentsFor(note.id)).single.mediaHash,
      sha256OfBytes(png),
    );
    expect(Directory(h.mediaDir).listSync(), hasLength(1));
  }, variant: TargetPlatformVariant.only(TargetPlatform.windows));

  for (final copy in [false, true]) {
    testWidgets(
      'Duplicate link keeps the original untouched with photos (copy=$copy)',
      (tester) async {
        final h = await NexTestHarness.create();
        addTearDown(h.dispose);
        const url = 'https://example.org/again';
        final original = (await h.services.captureLink(url))!;
        await openCapture(tester, h, CaptureKind.note);
        await enterNexText(tester, nexInputs(), url);
        await tester.pumpAndSettle();
        await commit(tester, png);
        await waitUntil(tester, () => find.byType(Image).evaluate().isNotEmpty);
        expect(find.byType(Image), findsOneWidget);
        await tester.tap(find.byKey(const ValueKey('capture-send')));
        await tester.pumpAndSettle();
        expect(find.textContaining('photos or reminder'), findsOneWidget);
        await tester.tap(
          find.text(copy ? 'Save another copy' : 'Open existing'),
        );
        await waitUntil(
          tester,
          () => find.byType(CaptureSheet).evaluate().isEmpty,
        );
        await tester.pumpAndSettle();
        expect(find.byType(CaptureSheet), findsNothing);
        final notes = await h.services.timeline(limit: 5);
        expect(await h.services.attachmentsFor(original.id), isEmpty);
        expect(notes.map((n) => n.id), contains(original.id));
        expect(notes, hasLength(copy ? 2 : 1));
        if (copy) {
          final made = notes.singleWhere((n) => n.id != original.id);
          expect(made.type, NoteType.link);
          expect(
            (await h.services.attachmentsFor(made.id)).single.mediaHash,
            sha256OfBytes(png),
          );
        }
        expect(Directory(h.mediaDir).listSync(), hasLength(copy ? 1 : 0));
      },
    );
  }

  testWidgets('Checklist switches off image input and saves a real checklist', (
    tester,
  ) async {
    final h = await NexTestHarness.create();
    addTearDown(h.dispose);
    await openCapture(tester, h, CaptureKind.note);
    expect(
      tester.testTextInput.setClientArgs?['contentCommitMimeTypes'],
      contains('image/png'),
    );
    await tester.tap(find.byTooltip('Checklist'));
    await tester.pumpAndSettle();
    expect(
      tester.testTextInput.setClientArgs?['contentCommitMimeTypes'],
      isEmpty,
    );
    await enterNexText(tester, nexInputs(), 'one\ntwo');
    await sendCapture(tester);
    final note = (await h.services.timeline(limit: 5)).single;
    expect(note.type, NoteType.checklist);
    expect(Directory(h.mediaDir).listSync(), isEmpty);
  });

  testWidgets('CF_DIBV5 bitfields decode and profile references are rejected', (
    tester,
  ) async {
    final dib = Uint8List(124 + 8);
    final header = ByteData.sublistView(dib)
      ..setUint32(0, 124, Endian.little)
      ..setInt32(4, 2, Endian.little)
      ..setInt32(8, -1, Endian.little)
      ..setUint16(12, 1, Endian.little)
      ..setUint16(14, 32, Endian.little)
      ..setUint32(16, 3, Endian.little)
      ..setUint32(20, 8, Endian.little)
      ..setUint32(40, 0xff0000, Endian.little)
      ..setUint32(44, 0xff00, Endian.little)
      ..setUint32(48, 0xff, Endian.little)
      ..setUint32(52, 0xff000000, Endian.little)
      ..setUint32(56, 0x73524742, Endian.little)
      ..setUint32(124, 0xffff0000, Endian.little)
      ..setUint32(128, 0xff0000ff, Endian.little);
    final bmp = bitmapFromDib(dib, requireV5: true)!;
    final decoded = await tester.runAsync(
      () => validatePastedPhoto(
        KeyboardInsertedContent(mimeType: 'image/bmp', uri: '', data: bmp),
      ),
    );
    expect(decoded?.bytes, bmp);
    expect(bitmapFromDib(dib.sublist(0, 127), requireV5: true), isNull);
    header.setUint32(56, 0x4c494e4b, Endian.little);
    expect(bitmapFromDib(dib, requireV5: true), isNull);
    header.setUint32(56, 0x73524742, Endian.little);
    header.setUint32(112, 124, Endian.little);
    expect(bitmapFromDib(dib, requireV5: true), isNull);
  });

  for (final formatting in [true, false]) {
    testWidgets(
      'Native Windows right-click Paste handles images and text (formatting=$formatting)',
      (tester) async {
        final controller = TextEditingController();
        addTearDown(controller.dispose);
        var reads = 0;
        final received = <KeyboardInsertedContent>[];
        desktopPasteReader = () {
          reads++;
          return KeyboardInsertedContent(
            mimeType: 'image/png',
            uri: '',
            data: png,
          );
        };
        addTearDown(() => desktopPasteReader = null);
        final messenger = tester.binding.defaultBinaryMessenger;
        messenger.setMockMethodCallHandler(SystemChannels.platform, (
          call,
        ) async {
          if (call.method == 'Clipboard.hasStrings') {
            return {'value': desktopPasteReader == null};
          }
          if (call.method == 'Clipboard.getData') {
            return desktopPasteReader == null ? {'text': 'plain'} : null;
          }
          return null;
        });
        addTearDown(
          () =>
              messenger.setMockMethodCallHandler(SystemChannels.platform, null),
        );
        await tester.pumpWidget(
          MaterialApp(
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            home: Scaffold(
              body: NexTextField(
                controller: controller,
                autofocus: true,
                maxLines: null,
                monospace: true,
                formatting: formatting,
                onImage: received.add,
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        Future<void> rightClick() async {
          await tester.tap(
            find.byType(TextField),
            buttons: kSecondaryMouseButton,
            kind: PointerDeviceKind.mouse,
          );
          await tester.pumpAndSettle();
          expect(find.text('Paste'), findsOneWidget);
        }

        await rightClick();
        expect(reads, 0);
        final before = controller.value;
        await tester.tap(find.text('Paste'));
        await tester.pumpAndSettle();
        expect(received.single.data, png);
        expect(controller.value, before);
        expect(reads, 1);
        desktopPasteReader = null;
        await rightClick();
        await tester.tap(find.text('Paste'));
        await tester.pumpAndSettle();
        expect(controller.text, 'plain');
        expect(received, hasLength(1));
      },
      variant: TargetPlatformVariant.only(TargetPlatform.windows),
    );
  }

  testWidgets(
    'Capture Code persists source and photo, then Edit saves a second photo on that snippet',
    (tester) async {
      final h = await NexTestHarness.create();
      addTearDown(h.dispose);
      await openCapture(tester, h, CaptureKind.code);
      const source = 'void main() {\n\tprint("سلام");  \n}\n';
      await enterNexText(tester, find.byType(TextField), source);
      await tester.pumpAndSettle();
      final code = tester.widget<TextField>(find.byType(TextField)).controller!;
      code.selection = const TextSelection.collapsed(offset: 6);
      final before = code.value;
      await commit(tester, png);
      await waitUntil(tester, () => find.byType(Image).evaluate().isNotEmpty);
      expect(code.value, before);
      expect(find.byType(Image), findsOneWidget);
      await sendCapture(tester);
      final note = (await h.services.timeline(limit: 5)).single;
      expect(NexCodeSnippet.parse(note.content!)!.code, source);
      final first = (await h.services.attachmentsFor(note.id)).single;
      expect(File(first.mediaUri).readAsBytesSync(), png);
      await tester.pumpWidget(
        MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          home: Scaffold(
            body: NoteDetailSheet(
              services: h.services,
              preferences: h.preferences,
              noteId: note.id,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Edit'));
      await tester.pumpAndSettle();
      final editor = find.byType(NexSnippetEditorSheet);
      expect(editor, findsOneWidget);
      final field = find.descendant(
        of: editor,
        matching: find.byType(TextField),
      );
      const revised = '\tprint("نکس");   \n\n';
      await enterNexText(tester, field, revised);
      final value = nexInputController(tester, field).value;
      final next = img.encodePng(img.Image(width: 4, height: 3));
      await commit(tester, png);
      await commit(tester, next);
      final previews = find.descendant(
        of: editor,
        matching: find.byType(Image),
      );
      await waitUntil(tester, () => previews.evaluate().length == 2);
      expect(previews, findsNWidgets(2));
      expect(nexInputController(tester, field).value, value);
      await tester.tap(find.text('Save'));
      await waitUntil(tester, () => editor.evaluate().isEmpty);
      await tester.pumpAndSettle();
      expect(editor, findsNothing);
      final updated = (await h.services.getById(note.id))!;
      expect(NexCodeSnippet.parse(updated.content!)!.code, revised);
      final photos = await h.services.attachmentsFor(note.id);
      expect(photos, hasLength(2));
      expect(
        photos.map((p) => p.mediaHash),
        unorderedEquals([sha256OfBytes(png), sha256OfBytes(next)]),
      );
      expect(Directory(h.mediaDir).listSync(), hasLength(2));
    },
  );

  testWidgets(
    'Capture discard cancels back to an intact draft then removes text and queued images',
    (tester) async {
      final h = await NexTestHarness.create();
      addTearDown(h.dispose);
      await openCapture(tester, h, CaptureKind.note);
      await enterNexText(tester, nexInputs(), 'draft');
      await commit(tester, png);
      await waitUntil(tester, () => find.byType(Image).evaluate().isNotEmpty);
      await tester.pumpAndSettle();
      final target = find.byKey(const ValueKey('capture-discard-draft'));
      await tester.tap(target);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
      expect(nexInputController(tester, nexInputs()).text, 'draft');
      expect(find.byType(Image), findsOneWidget);
      await tester.tap(target);
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(TextButton, 'Discard'));
      await waitUntil(
        tester,
        () => find.byType(CaptureSheet).evaluate().isEmpty,
      );
      await tester.pumpAndSettle();
      expect(find.byType(CaptureSheet), findsNothing);
      expect(await h.services.timeline(limit: 5), isEmpty);
      expect(Directory(h.mediaDir).listSync(), isEmpty);
    },
  );

  testWidgets(
    'Edit an existing note, remove a preview, add it back and Save without typing',
    (tester) async {
      final h = await NexTestHarness.create();
      addTearDown(h.dispose);
      final note = (await h.services.captureText('قدیمی 🍂'))!;
      await tester.pumpWidget(
        MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          home: Scaffold(
            body: NoteEditorSheet(
              initial: note.content!,
              preferences: h.preferences,
              services: h.services,
              noteId: note.id,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await commit(tester, png);
      await waitUntil(tester, () => find.byType(Image).evaluate().isNotEmpty);
      final thumbnail = tester.widget<Image>(find.byType(Image).first).image;
      await tester.tap(find.byIcon(Icons.close).first);
      await tester.pumpAndSettle();
      expect(find.byType(Image), findsNothing);
      final status = await thumbnail.obtainCacheStatus(
        configuration: ImageConfiguration.empty,
      );
      expect(status?.keepAlive, isFalse);
      expect(Directory(h.mediaDir).listSync(), isEmpty);
      await commit(tester, png);
      await waitUntil(tester, () => find.byType(Image).evaluate().isNotEmpty);
      await tester.tap(find.byTooltip('Save'));
      await waitUntil(tester, () => find.byType(Image).evaluate().isEmpty);
      expect(await h.services.attachmentsFor(note.id), hasLength(1));
      expect((await h.services.getById(note.id))?.content, note.content);
    },
  );

  test(
    'Windows packed DIB keeps padded scan lines and rejects short buffers',
    () {
      final data = img.encodeBmp(img.Image(width: 3, height: 2));
      final dib = data.sublist(14);
      expect(img.decodeBmp(bitmapFromDib(dib)!)!.width, 3);
      expect(bitmapFromDib(dib.sublist(0, dib.length - 1)), isNull);
    },
  );
  test(
    'MIME spoof, missing grant, truncated and oversized payloads are refused',
    () async {
      for (final data in [
        null,
        png,
        png.sublist(0, 8),
        Uint8List(maxPasteBytes + 1),
      ]) {
        await expectLater(
          validatePastedPhoto(
            KeyboardInsertedContent(
              mimeType: identical(data, png) ? 'image/jpeg' : 'image/png',
              uri: 'content://denied',
              data: data,
            ),
          ),
          throwsA(anything),
        );
      }
    },
  );
  for (final native in [true, false]) {
    testWidgets(
      'Desktop Ctrl+V keeps selection and accepts one image (native=$native)',
      (tester) async {
        final controller = TextEditingController(text: 'x y')
          ..selection = const TextSelection(baseOffset: 0, extentOffset: 2);
        addTearDown(controller.dispose);
        final images = <KeyboardInsertedContent>[];
        desktopPasteReader = () =>
            KeyboardInsertedContent(mimeType: 'image/png', uri: '', data: png);
        addTearDown(() => desktopPasteReader = null);
        await tester.pumpWidget(
          MaterialApp(
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            home: Scaffold(
              body: NexTextField(
                controller: controller,
                autofocus: true,
                maxLines: null,
                monospace: native,
                onImage: images.add,
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        final value = controller.value;
        await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
        await tester.sendKeyEvent(LogicalKeyboardKey.keyV);
        await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
        await tester.pump();
        expect(images.single.data, png);
        expect(controller.value, value);
      },
      variant: TargetPlatformVariant.only(TargetPlatform.windows),
    );
    testWidgets(
      'Android keyboard commitContent, stale client, private field (native=$native)',
      (tester) async {
        final controller = TextEditingController(text: 'متن A')
          ..selection = const TextSelection.collapsed(offset: 2);
        addTearDown(controller.dispose);
        final images = <KeyboardInsertedContent>[];
        Widget app(bool enabled) => MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          home: Scaffold(
            body: NexTextField(
              controller: controller,
              autofocus: true,
              maxLines: null,
              monospace: native,
              onImage: enabled ? images.add : null,
            ),
          ),
        );
        await tester.pumpWidget(app(true));
        await tester.pumpAndSettle();
        expect(
          tester.testTextInput.setClientArgs?['contentCommitMimeTypes'],
          contains('image/png'),
        );
        final value = controller.value;
        await commit(tester, png, client: 999998);
        expect(images, isEmpty);
        await commit(tester, png);
        expect(images.single.data, png);
        expect(controller.value, value);
        await tester.pumpWidget(const SizedBox());
        await tester.pumpWidget(app(false));
        await tester.pumpAndSettle();
        expect(
          tester.testTextInput.setClientArgs?['contentCommitMimeTypes'],
          isEmpty,
        );
      },
    );
  }
  testWidgets(
    'A vault-style private clipboard blocks rich content even with a receiver',
    (tester) async {
      final controller = TextEditingController();
      addTearDown(controller.dispose);
      final images = <KeyboardInsertedContent>[];
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: NexTextField(
              controller: controller,
              autofocus: true,
              maxLines: null,
              onImage: images.add,
              onCopy: (_) async {},
              enableIMEPersonalizedLearning: false,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(
        tester.testTextInput.setClientArgs?['contentCommitMimeTypes'],
        isEmpty,
      );
      expect(
        tester
            .widget<TextField>(find.byType(TextField))
            .contentInsertionConfiguration,
        isNull,
      );
      expect(images, isEmpty);
    },
  );
  for (final text in ['', 'شروع hello']) {
    testWidgets('Capture keeps unique pasted photos with "$text"', (
      tester,
    ) async {
      final h = await NexTestHarness.create();
      addTearDown(h.dispose);
      // Exercise an actual SQLite commit followed by a missing worker reply.
      if (text.isEmpty) h.db.failSharedReplies = 1;
      String? id;
      await tester.pumpWidget(
        MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          home: Scaffold(
            body: CaptureSheet(
              services: h.services,
              preferences: h.preferences,
              onCamera: () {},
              onGallery: () {},
              onFile: () {},
              onCommitted: (value) => id = value,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      final field = tester.widget<NexParagraphEditor>(
        find.byType(NexParagraphEditor),
      );
      if (text.isNotEmpty) {
        field.controller.text = text;
        field.onChanged!(text);
        await tester.pumpAndSettle();
      }
      await commit(tester, png);
      await commit(tester, png);
      await commit(tester, img.encodePng(img.Image(width: 3, height: 1)));
      await waitUntil(tester, () => find.byType(Image).evaluate().length == 2);
      expect(Directory(h.mediaDir).listSync(), isEmpty);
      expect(find.byType(Image), findsNWidgets(2));
      await tester.tap(find.byKey(const ValueKey('capture-send')));
      await waitUntil(tester, () => find.byType(Image).evaluate().isEmpty);
      expect(find.byType(Image), findsNothing);
      await tester.pumpAndSettle();
      expect(id, isNotNull);
      expect(h.db.failSharedReplies, 0);
      final note = await h.services.getById(id!);
      expect(note?.content ?? '', text);
      expect(
        (await h.services.attachmentsFor(id!)).length,
        text.isEmpty ? 1 : 2,
      );
      expect(Directory(h.mediaDir).listSync(), hasLength(2));
    });
  }
}
