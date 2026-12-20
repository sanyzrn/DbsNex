import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image_picker/image_picker.dart' show XFile;
import 'package:nex_client/modules/module_api.dart';
import 'package:nex_client/modules/beauty_services/module.dart';
import 'package:nex_client/widgets/notebooks/notebook_screen.dart'
    show notebookCameraOverride;
import 'package:nex_client/widgets/photo_viewer.dart';
import 'package:nex_core/nex_core.dart'
    show CapturedMedia, MediaPicker, MediaSource;
import 'package:path/path.dart' as p;

import '../../support/nex_harness.dart';
import '../../support/notebook_test_flows.dart' show settleNotebook;
import '../../support/text_input.dart';

// A 1×1 red PNG — a real decodable image, small enough to need no test
// fixtures of its own.
final png = Uint8List.fromList([
  0x89,
  0x50,
  0x4E,
  0x47,
  0x0D,
  0x0A,
  0x1A,
  0x0A,
  0x00,
  0x00,
  0x00,
  0x0D,
  0x49,
  0x48,
  0x44,
  0x52,
  0x00,
  0x00,
  0x00,
  0x01,
  0x00,
  0x00,
  0x00,
  0x01,
  0x08,
  0x02,
  0x00,
  0x00,
  0x00,
  0x90,
  0x77,
  0x53,
  0xDE,
  0x00,
  0x00,
  0x00,
  0x0C,
  0x49,
  0x44,
  0x41,
  0x54,
  0x08,
  0xD7,
  0x63,
  0xF8,
  0xCF,
  0xC0,
  0x00,
  0x00,
  0x03,
  0x01,
  0x01,
  0x00,
  0x18,
  0xDD,
  0x8D,
  0xB0,
  0x00,
  0x00,
  0x00,
  0x00,
  0x49,
  0x45,
  0x4E,
  0x44,
  0xAE,
  0x42,
  0x60,
  0x82,
]);

/// A picker that answers with a real image on disk, like the platform's.
class FakePicker implements MediaPicker {
  FakePicker(this.directory);

  final Directory directory;
  int taken = 0;

  @override
  bool get supportsCamera => true;

  @override
  bool get supportsGallery => true;

  @override
  Future<CapturedMedia?> pickImage(MediaSource source) async {
    sources.add(source);
    final file = File(
      '${directory.path}${Platform.pathSeparator}shot-${taken++}.png',
    );
    await file.writeAsBytes(png, flush: true);
    return CapturedMedia(path: file.path, name: 'shot.png');
  }

  final sources = <MediaSource>[];

  @override
  Future<List<CapturedMedia>> pickMedia() async => const [];
}

/// The photos of a notebook page: picked with the app's own camera and
/// gallery, kept as real files under the media root (so they ride in every
/// backup and open offline through the file itself, not a surviving
/// string), and swept like any other capture once nothing points at them.
void main() {
  late Directory pickerDir;
  late NexTestHarness harness;
  late NexModuleStore store;
  late FakePicker picker;

  setUp(() async {
    pickerDir = Directory.systemTemp.createTempSync('beauty_photo_');
    picker = FakePicker(pickerDir);
    harness = await NexTestHarness.create(
      name: 'beauty_photos_',
      mediaPicker: picker,
    );
    await harness.preferences.setModuleOn('beauty_services', true);
    store = NexModuleStore(harness.services, 'beauty_services');
  });
  tearDown(() async {
    await harness.dispose();
    pickerDir.deleteSync(recursive: true);
  });

  // The pick, the file copies and the thumbnail's decode all run on the
  // platform's own loop, outside the test's fake clock. A tick of real
  // time at a time — and enough of them that nothing real is left pending
  // for a later pumpAndSettle to wait on.
  Future<void> realTime(WidgetTester tester, {int rounds = 6}) async {
    for (var i = 0; i < rounds; i++) {
      await tester.pump(const Duration(milliseconds: 20));
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 20)),
      );
    }
    await tester.pump(const Duration(milliseconds: 20));
  }

  // The camera and gallery both copy a real file before publishing its
  // reference. Wait for the field to rebuild instead of assuming a fixed
  // number of frames is enough for disk I/O on the runner.
  Future<void> pickAndWaitForThumbnail(
    WidgetTester tester,
    Finder source,
  ) async {
    final thumbnail = find.byKey(const ValueKey('notebook-photo-thumb-photo'));
    expect(thumbnail, findsNothing);
    await tester.tap(source);
    final elapsed = Stopwatch()..start();
    while (thumbnail.evaluate().isEmpty &&
        elapsed.elapsed < const Duration(seconds: 5)) {
      await realTime(tester, rounds: 1);
    }
    expect(thumbnail, findsOneWidget);
  }

  Future<void> openScreen(WidgetTester tester) async {
    // A fresh tree: a re-pumped home does not undo a pushed route, and the
    // pages route would sit on top of the landing this opens.
    await tester.pumpWidget(const SizedBox());
    await tester.pump();
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: const BeautyServicesModule().screen(store),
      ),
    );
    await settleNotebook(tester);
  }

  Future<void> openNailsEditor(WidgetTester tester, [String? pageId]) async {
    await openScreen(tester);
    await tester.tap(find.byKey(const ValueKey('notebook-template-nails')));
    await settleNotebook(tester);
    if (pageId == null) {
      await tester.tap(find.byKey(const ValueKey('notebook-new')));
    } else {
      final page = find.byKey(ValueKey('notebook-page-$pageId'));
      await tester.ensureVisible(page);
      await tester.tap(page);
    }
    await settleNotebook(tester);
  }

  /// Scrolls a finder into view inside the editor's own list.
  Future<void> reveal(WidgetTester tester, Finder finder) async {
    final scrollable = find
        .descendant(
          of: find.byKey(const ValueKey('notebook-editor-scroll')),
          matching: find.byType(Scrollable),
        )
        .first;
    await tester.scrollUntilVisible(finder, 220, scrollable: scrollable);
    await tester.pumpAndSettle();
  }

  /// Opens the optional details, where the photo field lives.
  Future<void> openDetails(WidgetTester tester) async {
    await reveal(tester, find.byKey(const ValueKey('notebook-details')));
    await tester.tap(find.byKey(const ValueKey('notebook-details')));
    await settleNotebook(tester);
  }

  /// Starts a page in the nail planner and picks a photo from the gallery.
  /// The editor stays open; the reference is what the field keeps.
  Future<String> pickPhotoIntoEditor(WidgetTester tester) async {
    await openNailsEditor(tester);
    await tester.enterText(
      find.byKey(const ValueKey('notebook-field-person')),
      'Sara',
    );
    // The photo lives with the optional details.
    await openDetails(tester);
    final gallery = find.byKey(const ValueKey('notebook-photo-gallery-photo'));
    await reveal(tester, gallery);
    await pickAndWaitForThumbnail(tester, gallery);
    final field = find.byKey(const ValueKey('notebook-field-photo'));
    await tester.ensureVisible(field);
    final controller = (tester.widget(
      find.descendant(of: field, matching: nexInputs()).first,
    ) as TextField).controller!;
    expect(controller.text, isNotEmpty);
    return controller.text;
  }

  testWidgets('a picked photo is a real file under the media root', (
    tester,
  ) async {
    final reference = await pickPhotoIntoEditor(tester);
    expect(
      reference,
      matches(RegExp(r'^module-beauty_services-[0-9a-f-]{36}\.png$')),
    );
    final path = store.modulePhotoPath(reference)!;
    expect(p.isWithin(p.canonicalize(harness.services.mediaDir), path), isTrue);
    final bytes = await tester.runAsync(() => File(path).readAsBytes());
    expect(bytes, png);
    expect(store.modulePhotoExists(reference), isTrue);
    final other = NexModuleStore(harness.services, 'personal_journals');
    expect(other.modulePhotoPath(reference), isNull);
  });

  testWidgets('the thumbnail opens, and the saved page keeps the file', (
    tester,
  ) async {
    final reference = await pickPhotoIntoEditor(tester);
    expect(
      find.byKey(const ValueKey('notebook-photo-thumb-photo')),
      findsOneWidget,
    );

    // Open: the photo itself, full screen.
    await tester.tap(find.byKey(const ValueKey('notebook-photo-open-photo')));
    await realTime(tester, rounds: 10);
    expect(find.byType(NexPhotoViewer), findsOneWidget);
    Navigator.of(tester.element(find.byType(NexPhotoViewer))).pop();
    await realTime(tester, rounds: 6);

    await tester.ensureVisible(
      find.byKey(const ValueKey('notebook-save')).hitTestable(),
    );
    await tester.tap(find.byKey(const ValueKey('notebook-save')).hitTestable());
    await realTime(tester, rounds: 10);
    final records = await tester.runAsync(() => store.list('page'));
    expect(records!.single.body['photo'], reference);
    // The file itself is still there: what survived the save is the photo.
    expect(store.modulePhotoPath(reference), isNotNull);
  });

  testWidgets(
    'removing a saved photo unlinks the page and defers file cleanup',
    (tester) async {
      final reference = await pickPhotoIntoEditor(tester);
      await tester.ensureVisible(
        find.byKey(const ValueKey('notebook-save')).hitTestable(),
      );
      await tester.tap(
        find.byKey(const ValueKey('notebook-save')).hitTestable(),
      );
      await realTime(tester, rounds: 10);

      final records = await tester.runAsync(() => store.list('page'));
      final id = records!.single.id;
      await openNailsEditor(tester, id);
      await openDetails(tester);
      await reveal(
        tester,
        find.byKey(const ValueKey('notebook-photo-thumb-photo')),
      );
      await tester.tap(
        find.byKey(const ValueKey('notebook-photo-remove-photo')),
      );
      await settleNotebook(tester);
      expect(
        find.byKey(const ValueKey('notebook-photo-thumb-photo')),
        findsNothing,
      );
      await tester.ensureVisible(
        find.byKey(const ValueKey('notebook-save')).hitTestable(),
      );
      await tester.tap(
        find.byKey(const ValueKey('notebook-save')).hitTestable(),
      );
      await realTime(tester, rounds: 10);
      final after = await store.get('page', id);
      expect(after!.containsKey('photo'), isFalse);
      expect(
        store.modulePhotoPath(reference),
        isNotNull,
        reason: 'an editor cannot prove that no other owner still refers to the file',
      );
    },
  );

  testWidgets('a file another page still keeps is not deleted', (tester) async {
    // A saved page with its photo, and a second page sharing that file.
    final reference = await pickPhotoIntoEditor(tester);
    await tester.ensureVisible(
      find.byKey(const ValueKey('notebook-save')).hitTestable(),
    );
    await tester.tap(find.byKey(const ValueKey('notebook-save')).hitTestable());
    await realTime(tester, rounds: 10);
    await store.put('page', 'sharer', {
      'template': 'tattoo',
      'person': {'id': 'mina', 'name': 'Mina'},
      'visitDate': '2026-11-28',
      'reference': reference,
    });
    final other = NexModuleStore(harness.services, 'personal_journals');
    await other.put('draft', 'page:new', {
      'fields': {'photo': reference},
    });

    // Take the photo off the first page: the file stays, the other page
    // still points at it.
    final records = await tester.runAsync(() => store.list('page'));
    final withPhoto = records!.singleWhere((r) => r.id != 'sharer');
    await openNailsEditor(tester, withPhoto.id);
    await openDetails(tester);
    await reveal(
      tester,
      find.byKey(const ValueKey('notebook-photo-thumb-photo')),
    );
    await tester.tap(find.byKey(const ValueKey('notebook-photo-remove-photo')));
    await settleNotebook(tester);
    await tester.ensureVisible(
      find.byKey(const ValueKey('notebook-save')).hitTestable(),
    );
    await tester.tap(find.byKey(const ValueKey('notebook-save')).hitTestable());
    await realTime(tester, rounds: 10);
    expect(
      store.modulePhotoPath(reference),
      isNotNull,
      reason: 'the other page still points at it',
    );
  });

  testWidgets('an older filename reference stays a readable reference', (
    tester,
  ) async {
    final shared = File(p.join(harness.services.mediaDir, 'old photo.jpg'))
      ..writeAsBytesSync(png);
    await store.put('page', 'legacy', {
      'template': 'nails',
      'person': {'id': 'sara', 'name': 'Sara'},
      'visitDate': '2026-11-20',
      'photo': 'old photo.jpg',
    });
    await openNailsEditor(tester, 'legacy');
    await openDetails(tester);
    expect(
      find.byKey(const ValueKey('notebook-photo-thumb-photo')),
      findsNothing,
    );
    expect(find.text('old photo.jpg'), findsOneWidget);
    await tester.ensureVisible(
      find.byKey(const ValueKey('notebook-save')).hitTestable(),
    );
    await tester.tap(find.byKey(const ValueKey('notebook-save')).hitTestable());
    await realTime(tester, rounds: 8);
    final body = await store.get('page', 'legacy');
    expect(body!['photo'], 'old photo.jpg');
    expect(store.modulePhotoPath('old photo.jpg'), isNull);
    expect(shared.readAsBytesSync(), png);
  });

  test('a legacy picker reference still resolves inside the media root', () {
    const name = 'module-1796660000000000.png';
    final legacy = File(p.join(harness.services.mediaDir, name))
      ..writeAsBytesSync(png);
    expect(store.modulePhotoPath(name), p.canonicalize(legacy.path));
  });

  test("references that are not this library's files open nothing", () {
    expect(store.modulePhotoPath(''), isNull);
    expect(store.modulePhotoPath('https://example.org/x.jpg'), isNull);
    expect(store.modulePhotoPath('/etc/passwd'), isNull);
    expect(store.modulePhotoPath(r'C:\Users\a\b.jpg'), isNull);
    expect(store.modulePhotoPath('module-nothing.jpg'), isNull);
    expect(store.modulePhotoPath('missing/module-1.jpg'), isNull);
  });

  testWidgets(
    'Take photo uses Nex custom camera hook while gallery uses MediaPicker',
    (tester) async {
      await openNailsEditor(tester);
      await enterNexText(
        tester,
        find.byKey(const ValueKey('notebook-field-person')),
        'Mina',
      );
      await openDetails(tester);

      final cameraChip = find.byKey(
        const ValueKey('notebook-photo-camera-photo'),
      );
      await reveal(tester, cameraChip);

      var customCalls = 0;
      notebookCameraOverride = (context) async {
        customCalls++;
        final file = File(p.join(pickerDir.path, 'custom-camera-shot.png'));
        await file.writeAsBytes(png, flush: true);
        return XFile(file.path);
      };
      addTearDown(() => notebookCameraOverride = null);

      await pickAndWaitForThumbnail(tester, cameraChip);

      expect(customCalls, 1);
      expect(
        picker.sources,
        isEmpty,
        reason: 'Take photo must not route through MediaPicker camera',
      );
      final afterCamera = nexInputController(
        tester,
        find.byKey(const ValueKey('notebook-field-photo')),
      ).text;
      expect(afterCamera, startsWith('module-beauty_services-'));
      expect(store.modulePhotoPath(afterCamera), isNotNull);

      // Removing and choosing from gallery still uses MediaPicker(gallery).
      await tester.tap(
        find.byKey(const ValueKey('notebook-photo-remove-photo')),
      );
      await settleNotebook(tester);
      await pickAndWaitForThumbnail(
        tester,
        find.byKey(const ValueKey('notebook-photo-gallery-photo')),
      );
      expect(picker.sources, [MediaSource.gallery]);
    },
  );
}
