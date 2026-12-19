import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nex_client/l10n/app_localizations.dart';
import 'package:nex_client/platform/nex_services.dart';
import 'package:nex_client/screens/note_detail_sheet.dart';
import 'package:nex_client/widgets/nex_banner.dart';
import 'package:nex_client/widgets/photo_viewer.dart';
import 'package:nex_core/nex_core.dart';
import 'package:path/path.dart' as p;

import 'support/nex_harness.dart';

/// A photo or an attached image that is missing or not a picture must say so.
/// Nothing that opens a photo viewer or gallery may remain reachable from it.
void main() {
  late NexTestHarness harness;

  setUp(() async => harness = await NexTestHarness.create(name: 'nex_photo_'));
  tearDown(() => harness.dispose());

  // Not an image: the decoder fails on it the way it fails on a corrupt file.
  final bad = Uint8List.fromList(List.filled(32, 7));

  Future<Note> makePhoto(WidgetTester tester, {required bool missing}) async {
    final path = p.join(
      harness.mediaDir,
      'broken-${missing ? 'gone' : 'bad'}.jpg',
    );
    if (!missing) File(path).writeAsBytesSync(bad);
    return tester
        .runAsync(
          () => harness.services.capturePhoto(
            mediaUri: path,
            mediaHash: sha256OfBytes(bad),
          ),
        )
        .then((note) => note!);
  }

  Future<Note> makeImageFile(
    WidgetTester tester, {
    required bool missing,
  }) async {
    final path = p.join(
      harness.mediaDir,
      'broken-${missing ? 'gone' : 'bad'}.png',
    );
    if (!missing) File(path).writeAsBytesSync(bad);
    return tester
        .runAsync(
          () => harness.services.captureFile(
            mediaUri: path,
            mediaHash: sha256OfBytes(bad),
            originalFilename: 'broken.png',
            mimeType: 'image/png',
          ),
        )
        .then((note) => note!);
  }

  Future<void> openNote(
    WidgetTester tester,
    String noteId, {
    Locale locale = const Locale('en'),
  }) async {
    tester.view.physicalSize = const Size(800, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    // Decoding a file happens off the test's fake clock, so let the real
    // decoder run before settling the frames.
    await tester.runAsync(() async {
      await tester.pumpWidget(
        MaterialApp(
          locale: locale,
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(
            body: NoteDetailSheet(
              services: harness.services,
              noteId: noteId,
              preferences: harness.preferences,
            ),
          ),
        ),
      );
      for (var i = 0; i < 10; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 30));
        await tester.pump();
      }
    });
    await tester.pumpAndSettle();
  }

  for (final (language, photo) in [('en', false), ('fa', true)]) {
    testWidgets(
      'a valid image opens without display instructions ($language)',
      (tester) async {
        final locale = Locale(language);
        final l10n = lookupAppLocalizations(locale);
        final bytes = File('assets/branding/text_logo_light.png')
            .readAsBytesSync();
        final path = p.join(harness.mediaDir, 'preview.png');
        File(path).writeAsBytesSync(bytes);
        final hash = sha256OfBytes(bytes);
        final note = (await tester.runAsync(
          () => photo
              ? harness.services.capturePhoto(mediaUri: path, mediaHash: hash)
              : harness.services.captureFile(
                  mediaUri: path,
                  mediaHash: hash,
                  originalFilename: 'preview.png',
                  mimeType: 'image/png',
                ),
        ))!;
        await openNote(tester, note.id, locale: locale);
        final preview = find.byKey(const ValueKey('image-file-preview'));
        expect(preview.hitTestable(), findsOneWidget);
        expect(find.text(l10n.tapToExpand), findsNothing);

        await tester.runAsync(() async {
          await tester.tap(preview);
          for (var i = 0; i < 10; i++) {
            await Future<void>.delayed(const Duration(milliseconds: 30));
            await tester.pump();
          }
        });
        await tester.pumpAndSettle();
        expect(
          find.byWidgetPredicate(
            (widget) => widget is NexPhotoViewer || widget is NexPhotoGallery,
          ),
          findsWidgets,
        );
        expect(tester.takeException(), isNull);
        await tester.pumpWidget(const SizedBox());
        await tester.pumpAndSettle();
      },
    );
  }

  for (final missing in [false, true]) {
    final state = missing ? 'missing' : 'corrupt';

    testWidgets('a $state photo note says so and offers no zoom or viewer', (
      tester,
    ) async {
      final l10n = lookupAppLocalizations(const Locale('en'));
      final note = await makePhoto(tester, missing: missing);
      await openNote(tester, note.id);

      expect(find.text(l10n.mediaUnavailable), findsOneWidget);
      expect(find.text(l10n.tapToExpand), findsNothing);
      expect(find.byKey(const ValueKey('image-file-preview')), findsNothing);
      expect(find.byType(NexPhotoViewer), findsNothing);
      expect(find.byType(NexPhotoGallery), findsNothing);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
      await tester.pumpAndSettle();
    });

    testWidgets('a $state image file body says so and offers no zoom', (
      tester,
    ) async {
      final l10n = lookupAppLocalizations(const Locale('en'));
      final note = await makeImageFile(tester, missing: missing);
      await openNote(tester, note.id);

      expect(find.text(l10n.mediaUnavailable), findsOneWidget);
      expect(find.text(l10n.tapToExpand), findsNothing);
      expect(find.byKey(const ValueKey('image-file-preview')), findsNothing);
      expect(find.byType(NexPhotoViewer), findsNothing);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
      await tester.pumpAndSettle();
    });
  }

  for (final missing in [false, true]) {
    final state = missing ? 'missing' : 'corrupt';

    testWidgets('a $state attached photo is not opened into a gallery', (
      tester,
    ) async {
      final l10n = lookupAppLocalizations(const Locale('en'));
      nexHideBanner();
      late Note note;
      late NoteAttachment attachment;
      await tester.runAsync(() async {
        note = (await harness.services.captureText('receipt'))!;
        attachment = (await harness.services.attachBytes(
          note.id,
          bad,
          kind: AttachmentKind.photo,
          extension: '.jpg',
        ))!;
        if (missing) File(attachment.mediaUri).deleteSync();
      });
      await openNote(tester, note.id);
      final tile = find.byKey(ValueKey('attachment-${attachment.id}'));
      expect(tile, findsOneWidget);

      await tester.runAsync(() async {
        await tester.tap(tile);
        await Future<void>.delayed(const Duration(milliseconds: 100));
      });
      await tester.pumpAndSettle();

      expect(find.text(l10n.mediaUnavailable), findsOneWidget);
      expect(find.byType(NexPhotoGallery), findsNothing);
      expect(find.byType(NexPhotoViewer), findsNothing);
      expect(tester.takeException(), isNull);
      await tester.pump(const Duration(seconds: 7));
      await tester.pumpAndSettle();
      await tester.pumpWidget(const SizedBox());
      await tester.pumpAndSettle();
    });
  }
}
