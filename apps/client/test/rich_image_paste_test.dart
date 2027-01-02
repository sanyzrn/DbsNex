import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:nex_client/l10n/app_localizations.dart';
import 'package:nex_client/platform/nex_services.dart';
import 'package:nex_client/platform/image_clipboard.dart';
import 'package:nex_client/platform/paragraph_input.dart';
import 'package:nex_client/widgets/capture_sheet.dart';
import 'package:nex_client/widgets/note_editor_sheet.dart';
import 'package:nex_client/widgets/nex_text_field.dart';
import 'package:nex_client/widgets/nex_paragraph_editor.dart';
import 'package:nex_client/widgets/pasted_photos.dart';

import 'support/nex_harness.dart';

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

void main() {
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
