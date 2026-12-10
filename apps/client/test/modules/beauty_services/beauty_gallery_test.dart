import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nex_client/modules/beauty_services/module.dart';
import 'package:nex_client/modules/module_api.dart';
import 'package:nex_client/widgets/photo_viewer.dart';
import 'package:nex_core/nex_core.dart'
    show CapturedMedia, MediaPicker, MediaSource;

import '../../support/nex_harness.dart';
import '../../support/notebook_test_flows.dart';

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
    final file = File(
      '${directory.path}${Platform.pathSeparator}shot-${taken++}.png',
    );
    await file.writeAsBytes(png, flush: true);
    return CapturedMedia(path: file.path, name: 'shot.png');
  }

  @override
  Future<List<CapturedMedia>> pickMedia() async => const [];
}

/// The before-and-after gallery of a salon notebook (2.9.18): every photo
/// the records keep, as the pair a comparison reads, in the reading
/// direction — with the person and the day beside it, and the honest
/// nothing for a reference that names no picture the library has.
void main() {
  late Directory pickerDir;
  late NexTestHarness harness;
  late NexModuleStore store;
  late FakePicker picker;

  setUp(() async {
    pickerDir = Directory.systemTemp.createTempSync('beauty_gallery_');
    picker = FakePicker(pickerDir);
    harness = await NexTestHarness.create(
      name: 'beauty_gallery_',
      mediaPicker: picker,
    );
    await harness.preferences.setModuleOn('beauty_services', true);
    store = NexModuleStore(harness.services, 'beauty_services');
  });
  tearDown(() async {
    await harness.dispose();
    pickerDir.deleteSync(recursive: true);
  });

  Future<void> openGallery(WidgetTester tester) async {
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: const BeautyServicesModule().screen(store),
      ),
    );
    await settleNotebook(tester);
    await tester.tap(find.byKey(const ValueKey('notebook-client-history')));
    await settleNotebook(tester);
    await tester.tap(find.byKey(const ValueKey('notebook-clients-gallery')));
    await settleNotebook(tester);
  }

  testWidgets('a pair reads as a pair, with its person and its day', (
    tester,
  ) async {
    final before = await tester.runAsync(
      () => store.pickModulePhoto(camera: false),
    );
    final after = await tester.runAsync(
      () => store.pickModulePhoto(camera: false),
    );
    expect(before, isNotNull);
    expect(after, isNotNull);
    await tester.runAsync(() async {
      // The nails planner keeps its result photo under its own `photo`
      // field — the after key of the pair — beside the `beforePhoto`.
      await store.put('page', 'v1', {
        'template': 'nails',
        'person': {'id': 'sara', 'name': 'Sara'},
        'visitDate': '2026-12-06',
        'beforePhoto': before,
        'photo': after,
      });
    });
    await openGallery(tester);
    expect(find.byKey(const ValueKey('notebook-gallery-v1')), findsOneWidget);
    // The pair: «before» on the reading side first, «after» beside it.
    final labels = find.descendant(
      of: find.byKey(const ValueKey('notebook-gallery-v1')),
      matching: find.byType(Text),
    );
    expect(labels, findsWidgets);
    final texts = tester
        .widgetList<Text>(labels)
        .map((text) => text.data)
        .toList();
    expect(texts, containsAll(['Before', 'After']));
    // The day as the app itself says it: the module's own label, the
    // reading of every other date on these screens.
    expect(texts, contains('Sara · 2026/12/06'));
    final beforeFinder = find.byKey(ValueKey('notebook-gallery-photo-$before'));
    await tester.ensureVisible(beforeFinder);
    await tester.tap(beforeFinder);
    await settleNotebook(tester);
    expect(find.byType(NexPhotoViewer), findsOneWidget);
  });

  testWidgets('a reference with no picture behind it is not dropped', (
    tester,
  ) async {
    await tester.runAsync(() async {
      await store.put('page', 'v1', {
        'template': 'nails',
        'person': {'id': 'sara', 'name': 'Sara'},
        'visitDate': '2026-12-06',
        'photo': 'typed-by-hand.png',
      });
    });
    await openGallery(tester);
    expect(find.byKey(const ValueKey('notebook-gallery-v1')), findsOneWidget);
    expect(
      find.byKey(const ValueKey('notebook-gallery-photo-typed-by-hand.png')),
      findsOneWidget,
    );
  });

  testWidgets('an empty gallery says so in words', (tester) async {
    await openGallery(tester);
    expect(find.byKey(const ValueKey('notebook-photo-gallery')), findsNothing);
    expect(find.text('No photo is kept in this notebook yet.'), findsOneWidget);
  });
}
