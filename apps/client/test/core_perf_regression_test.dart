import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:nex_client/l10n/app_localizations.dart';
import 'package:nex_client/platform/nex_services.dart';
import 'package:nex_client/platform/note_search.dart';
import 'package:nex_client/platform/photo_encoding.dart';
import 'package:nex_client/platform/theme_presets.dart';
import 'package:nex_client/screens/photo_annotate_screen.dart';
import 'package:nex_client/screens/settings_sheet.dart';
import 'package:nex_client/widgets/checklist_capture_sheet.dart';
import 'package:nex_client/widgets/nex_paragraph_editor.dart';
import 'package:nex_client/widgets/note_editor_sheet.dart';
import 'package:nex_core/nex_core.dart';
import 'package:nex_ui/nex_ui.dart';

import 'support/nex_harness.dart';
import 'support/text_input.dart';

Uint8List _asymmetricPhoto(int width, int height) {
  final image = img.Image(width: width, height: height);
  for (var y = 0; y < height; y++) {
    for (var x = 0; x < width; x++) {
      image.setPixelRgb(
        x,
        y,
        (x * 255) ~/ (width - 1),
        (y * 255) ~/ (height - 1),
        ((x + y) * 127) ~/ (width + height),
      );
    }
  }
  return Uint8List.fromList(img.encodePng(image));
}

img.Image _referenceCrop(
  Uint8List bytes, {
  required int turns,
  required bool flip,
  required int x,
  required int y,
  required int width,
  required int height,
}) {
  var decoded = img.decodeImage(bytes)!;
  if (flip) decoded = img.flipHorizontal(decoded);
  final angle = ((turns % 4) + 4) % 4 * 90;
  if (angle != 0) decoded = img.copyRotate(decoded, angle: angle);
  return img.copyCrop(decoded, x: x, y: y, width: width, height: height);
}

void main() {
  Future<void> boundedSettle(WidgetTester tester, {int ticks = 15}) async {
    for (var i = 0; i < ticks; i++) {
      await tester.pump(const Duration(milliseconds: 40));
    }
  }

  testWidgets('keyboard viewInsets do not rebuild app background or shell', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(412, 880);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    final harness = await NexTestHarness.create(name: 'nex_reg_kbd_');
    addTearDown(harness.dispose);
    await tester.pumpWidget(harness.app());
    await boundedSettle(tester);

    var bgRebuilds = 0;
    var shellRebuilds = 0;
    debugOnRebuildDirtyWidget = (element, _) {
      final type = element.widget.runtimeType.toString();
      if (type == 'NexAppBackground') bgRebuilds++;
      if (type == 'NexDesktopShell') shellRebuilds++;
    };
    addTearDown(() => debugOnRebuildDirtyWidget = null);

    for (var i = 1; i <= 10; i++) {
      tester.view.viewInsets = FakeViewPadding(bottom: i * 24.0);
      await tester.pump(const Duration(milliseconds: 16));
    }
    tester.view.resetViewInsets();
    await tester.pump(const Duration(milliseconds: 16));

    expect(bgRebuilds, 0);
    expect(shellRebuilds, 0);
  });

  test('nexDigits matches expected output and avoids alloc without digits', () {
    expect(
      nexDigits('1405/10/02 14:35:29', persian: true),
      '۱۴۰۵/۱۰/۰۲ ۱۴:۳۵:۲۹',
    );
    expect(
      nexDigits('ABC 0123456789 xyz', persian: true),
      'ABC ۰۱۲۳۴۵۶۷۸۹ xyz',
    );
    expect(nexDigits('1405/10/02', persian: false), '1405/10/02');
    const plain = 'No ASCII digits here — سلام';
    expect(identical(nexDigits(plain, persian: true), plain), isTrue);
    expect(identical(nexDigits(plain, persian: false), plain), isTrue);
  });

  test('texture raster cache retains all presets and clears cleanly', () {
    nexClearRasterCache();
    final textured = [
      for (final preset in nexThemePresets)
        if (nexThemeTexture(preset.id) != NexThemeTexture.none) preset,
    ];
    expect(textured.length, greaterThan(10));

    for (var pass = 0; pass < 2; pass++) {
      for (final preset in textured) {
        final recorder = ui.PictureRecorder();
        NexTexturePainter(
          texture: nexThemeTexture(preset.id),
          ink: preset.seed.withValues(alpha: 0.2),
        ).paint(Canvas(recorder), const Size(160, 220));
        recorder.endRecording().dispose();
      }
    }
    // Clearing must be idempotent and leave painting functional.
    nexClearRasterCache();
    nexClearRasterCache();
    final recorder = ui.PictureRecorder();
    NexTexturePainter(
      texture: nexThemeTexture(textured.first.id),
      ink: textured.first.seed.withValues(alpha: 0.2),
    ).paint(Canvas(recorder), const Size(160, 220));
    recorder.endRecording().dispose();
  });

  testWidgets('note and checklist editors skip outer rebuilds on typing', (
    tester,
  ) async {
    final harness = await NexTestHarness.create(name: 'nex_reg_edit_');
    addTearDown(harness.dispose);
    final longBody = List.generate(
      12,
      (i) => 'Paragraph $i with mixed متن فارسی and English words.',
    ).join('\n\n');

    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(
          body: NoteEditorSheet(
            initial: longBody,
            preferences: harness.preferences,
            draftKey: 'reg-note',
          ),
        ),
      ),
    );
    await boundedSettle(tester);

    var noteRebuilds = 0;
    debugOnRebuildDirtyWidget = (element, _) {
      if (element.widget is NoteEditorSheet) noteRebuilds++;
    };
    var current = longBody;
    // First edit flips dirty once; subsequent ordinary keystrokes must not
    // rebuild the outer sheet.
    current = '${current}a';
    await enterNexText(tester, find.byType(NexParagraphEditor), current);
    await tester.pump();
    noteRebuilds = 0;
    for (var i = 0; i < 6; i++) {
      current = '${current}b';
      await enterNexText(tester, find.byType(NexParagraphEditor), current);
      await tester.pump();
    }
    debugOnRebuildDirtyWidget = null;
    expect(noteRebuilds, 0);

    final items = List.generate(
      8,
      (i) => ChecklistItem(text: 'Item $i', done: false),
    );
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(
          body: ChecklistCaptureSheet(
            initial: items,
            preferences: harness.preferences,
            draftKey: 'reg-list',
          ),
        ),
      ),
    );
    await boundedSettle(tester);

    var listRebuilds = 0;
    debugOnRebuildDirtyWidget = (element, _) {
      if (element.widget is ChecklistCaptureSheet) listRebuilds++;
    };
    var listText = items.map((e) => e.text).join('\n');
    listText = '${listText}x';
    await enterNexText(tester, find.byType(NexParagraphEditor), listText);
    await tester.pump();
    listRebuilds = 0;
    for (var i = 0; i < 6; i++) {
      listText = '${listText}y';
      await enterNexText(tester, find.byType(NexParagraphEditor), listText);
      await tester.pump();
    }
    debugOnRebuildDirtyWidget = null;
    expect(listRebuilds, 0);
  });

  test(
    'search settles immediately with nearest miss when semantic is off',
    () async {
      final harness = await NexTestHarness.create(name: 'nex_reg_search_');
      addTearDown(harness.dispose);
      await harness.db.setAiCapabilities(
        const AiCapabilities(semanticSearch: false),
      );
      await harness.services.captureText('groceries milk and apples');
      final search = NoteSearchController(services: harness.services);
      addTearDown(search.dispose);

      expect(harness.services.semanticSearchEnabled, isFalse);
      search.query.text = 'groceryy';
      final sw = Stopwatch()..start();
      await search.run(semanticDelay: const Duration(milliseconds: 300));
      sw.stop();

      expect(search.hasRun, isTrue);
      expect(search.results, isEmpty);
      expect(search.nearest, isNotNull);
      expect(
        sw.elapsed,
        lessThan(const Duration(milliseconds: 250)),
        reason:
            'semantic-off search must not wait for the 300ms semantic timer',
      );
    },
  );

  test('cropPhoto matches reference for all 8 (turns, flip) combinations', () {
    final bytes = _asymmetricPhoto(48, 32);
    for (var turns = 0; turns < 4; turns++) {
      for (final flip in [false, true]) {
        final w = turns.isOdd ? 32 : 48;
        final h = turns.isOdd ? 48 : 32;
        final cropW = w ~/ 2;
        final cropH = h ~/ 2;
        final x = w ~/ 5;
        final y = h ~/ 6;
        final actual = img.decodeImage(
          cropPhoto(
            bytes,
            turns: turns,
            flip: flip,
            x: x,
            y: y,
            width: cropW,
            height: cropH,
          ),
        )!;
        final expected = _referenceCrop(
          bytes,
          turns: turns,
          flip: flip,
          x: x,
          y: y,
          width: cropW,
          height: cropH,
        );
        expect(actual.width, expected.width, reason: 'turns=$turns flip=$flip');
        expect(
          actual.height,
          expected.height,
          reason: 'turns=$turns flip=$flip',
        );
        for (var py = 0; py < expected.height; py++) {
          for (var px = 0; px < expected.width; px++) {
            final a = actual.getPixel(px, py);
            final e = expected.getPixel(px, py);
            expect(
              [a.r, a.g, a.b],
              [e.r, e.g, e.b],
              reason: 'turns=$turns flip=$flip at ($px,$py)',
            );
          }
        }
      }
    }
  });

  testWidgets('PhotoAnnotateScreen isolates slider and text drag rebuilds', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(412, 880);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    final bytes = _asymmetricPhoto(120, 120);
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: PhotoAnnotateScreen(image: bytes),
      ),
    );
    await boundedSettle(tester);

    var screenRebuilds = 0;
    debugOnRebuildDirtyWidget = (element, _) {
      if (element.widget is PhotoAnnotateScreen) screenRebuilds++;
    };
    addTearDown(() => debugOnRebuildDirtyWidget = null);

    // Dragging the stroke slider must not rebuild the screen widget.
    final slider = find.byType(Slider).first;
    tester.widget<Slider>(slider).onChanged?.call(14);
    await tester.pump();
    tester.widget<Slider>(slider).onChanged?.call(18);
    await tester.pump();
    expect(screenRebuilds, 0);

    // Switch to text mode, place a label, then drag it without rebuilding
    // PhotoAnnotateScreen.
    final l10n = AppLocalizations.of(
      tester.element(find.byType(PhotoAnnotateScreen)),
    );
    await tester.tap(find.text(l10n.annotateText));
    await boundedSettle(tester, ticks: 5);
    await tester.tapAt(
      tester.getCenter(find.byKey(const ValueKey('annotate-canvas'))),
    );
    await boundedSettle(tester, ticks: 10);
    await tester.enterText(find.byType(TextField), 'Hello');
    await tester.tap(find.text(l10n.save));
    await boundedSettle(tester, ticks: 10);

    screenRebuilds = 0;
    final label = find.text('Hello');
    expect(label, findsOneWidget);
    final drag = await tester.startGesture(tester.getCenter(label));
    for (var i = 0; i < 5; i++) {
      await drag.moveBy(const Offset(4, 3));
      await tester.pump();
    }
    await drag.up();
    await tester.pump();
    expect(screenRebuilds, 0);
  });

  testWidgets('SettingsSheet search ignores cursor-only selection moves', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(412, 880);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    final harness = await NexTestHarness.create(name: 'nex_reg_settings_');
    addTearDown(harness.dispose);
    await harness.preferences.setLocale('fa');

    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('fa'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(
          body: SettingsSheet(
            services: harness.services,
            preferences: harness.preferences,
          ),
        ),
      ),
    );
    await boundedSettle(tester);

    final search = find.byType(TextField).first;
    await tester.enterText(search, 'بلور');
    await tester.pump();

    var landingRebuilds = 0;
    debugOnRebuildDirtyWidget = (element, _) {
      if (element.widget is SettingsSheet ||
          element.widget.runtimeType.toString() == '_SettingsLanding') {
        landingRebuilds++;
      }
    };
    addTearDown(() => debugOnRebuildDirtyWidget = null);

    final ctrl = tester.widget<TextField>(search).controller!;
    ctrl.selection = const TextSelection.collapsed(offset: 1);
    await tester.pump();
    ctrl.selection = const TextSelection.collapsed(offset: 3);
    await tester.pump();
    expect(landingRebuilds, 0);
  });

  test('NexPreferences cached getters stay coherent on updates', () async {
    final harness = await NexTestHarness.create(name: 'nex_reg_prefs_');
    addTearDown(harness.dispose);
    final prefs = harness.preferences;

    await prefs.setWidgetTags({'t1': 'Work'});
    expect(prefs.widgetTags, {'t1': 'Work'});
    expect(prefs.widgetTagIds, {'t1'});
    await prefs.setWidgetTags({'t2': 'Home'});
    expect(prefs.widgetTags, {'t2': 'Home'});
    expect(prefs.widgetTagIds, {'t2'});

    await prefs.saveFilterView(
      id: 'v1',
      name: 'Links',
      query: 'nex',
      tagIds: const {},
      types: const {NoteType.link},
      datePreset: NoteDatePreset.any,
    );
    expect(prefs.savedFilterViews.map((v) => v.id), ['v1']);
    await prefs.deleteFilterView('v1');
    expect(prefs.savedFilterViews, isEmpty);

    await prefs.setProfilePortrait(
      NexPortrait(
        headline: 'Hello',
        portrait: 'You write calmly.',
        traits: const [
          NexPortraitTrait(name: 'Calm', score: 80, line: 'Clear phrasing.'),
          NexPortraitTrait(name: 'Direct', score: 74, line: 'Short notes.'),
          NexPortraitTrait(name: 'Curious', score: 88, line: 'Asks questions.'),
        ],
        strengths: const ['Clarity'],
        invitation: 'Keep writing',
        writtenAt: DateTime.utc(2026, 1, 1),
        basedOn: 3,
      ),
    );
    expect(prefs.profilePortrait?.headline, 'Hello');
    await prefs.setProfilePortrait(null);
    expect(prefs.profilePortrait, isNull);

    final now = DateTime.utc(2026, 1, 2);
    await prefs.dismissSponsor('s1', at: now, keepFor: const Duration(days: 7));
    expect(
      prefs.sponsorDismissals['s1']?.millisecondsSinceEpoch,
      now.millisecondsSinceEpoch,
    );
  });
}
