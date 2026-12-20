import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nex_client/l10n/app_localizations.dart';
import 'package:nex_client/platform/nex_services.dart';
import 'package:nex_client/screens/timeline_screen.dart';
import 'package:nex_ui/nex_ui.dart';

import 'support/nex_harness.dart';

void main() {
  testWidgets('list deletion paints transient dust and Undo clears it', (
    tester,
  ) async {
    final h = await NexTestHarness.create(
      preferences: {'appearance.timeline_grid': false},
    );
    addTearDown(h.dispose);
    final note = (await h.services.captureText('Delete me'))!;
    await h.services.captureText('Keep me');
    await tester.pumpWidget(h.app());
    await tester.pumpAndSettle();
    final timeline = tester.state<TimelineScreenState>(
      find.byType(TimelineScreen),
    );
    final removed = find.text('Delete me');
    final dust = find.byKey(const ValueKey('timeline-delete-dust'));
    expect(removed, findsOneWidget);
    expect(dust, findsNothing);
    await timeline.deleteWithUndo(note);
    await tester.pump();
    expect(dust, findsOneWidget);
    expect(
      find.ancestor(
        of: removed,
        matching: find.byWidgetPredicate(
          (widget) => widget is Opacity && widget.opacity == 0,
        ),
      ),
      findsOneWidget,
    );
    await tester.pump(const Duration(milliseconds: 220));
    expect(dust, findsOneWidget);
    final undo = AppLocalizations.of(timeline.context).undo;
    await tester.tap(find.text(undo));
    await tester.pump();
    expect(dust, findsNothing);
    await tester.pumpAndSettle();
    expect(removed, findsOneWidget);
    expect(find.text('Keep me'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  for (final grid in [false, true]) {
    testWidgets('hold-menu delete uses the actual card pixels, grid=$grid', (
      tester,
    ) async {
      final h = await NexTestHarness.create(
        preferences: {'appearance.timeline_grid': grid},
      );
      addTearDown(h.dispose);
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await h.preferences.setShowGreeting(false);
      await h.preferences.setShowDaySummary(false);
      await h.services.captureText('Keep this note');
      await h.services.captureText('Delete this note');
      await tester.pumpWidget(h.app());
      await tester.pumpAndSettle();

      final note = find.text('Delete this note');
      final dust = find.byKey(const ValueKey('timeline-delete-dust'));
      Future<int> dustColors() async {
        for (var i = 0; i < 80 && dust.evaluate().isEmpty; i++) {
          await tester.pump(const Duration(milliseconds: 5));
        }
        expect(dust, findsOneWidget);
        await tester.pump(const Duration(milliseconds: 125));
        final canvas = _ParticleCanvas();
        tester
            .widget<CustomPaint>(dust)
            .painter!
            .paint(canvas, tester.getSize(dust));
        final image = canvas.atlases.single;
        return (await tester.runAsync(() async {
          final data = (await image.toByteData(
            format: ui.ImageByteFormat.rawRgba,
          ))!;
          return {
            for (var i = 0; i < data.lengthInBytes; i += 4) data.getUint32(i),
          }.length;
        }))!;
      }

      // Reproduce the phone's select → delete → Undo → hold → delete flow.
      await tester.longPress(note);
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(MenuItemButton, 'Select'));
      await tester.pumpAndSettle();
      await tester.tap(
        find.descendant(
          of: find.byKey(const ValueKey('selection-bar')),
          matching: find.byTooltip('Delete'),
        ),
      );
      expect(await dustColors(), greaterThan(8));
      await tester.tap(find.text('Undo'));
      await tester.pumpAndSettle();
      expect(note, findsOneWidget);

      await tester.longPress(note);
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(MenuItemButton, 'Delete'));
      // A placeholder draws particles too, but its atlas has only one
      // color. Assert that the painter actually receives card pixels.
      expect(await dustColors(), greaterThan(8));
      await tester.pumpAndSettle();
      expect(note, findsNothing);
      expect(find.text('Keep this note'), findsOneWidget);
      expect(dust, findsNothing);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
    });
  }

  testWidgets('a second deletion preserves the first particle animation', (
    tester,
  ) async {
    final h = await NexTestHarness.create(
      preferences: {'appearance.timeline_grid': false},
    );
    addTearDown(h.dispose);
    tester.view.physicalSize = const Size(390, 1100);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await h.preferences.setShowGreeting(false);
    await h.preferences.setShowDaySummary(false);
    await h.preferences.setCardDensity(NexCardDensity.standard);
    await h.services.captureText('Keep me');
    final second = (await h.services.captureText('Delete second'))!;
    final first = (await h.services.captureText('Delete first'))!;
    await tester.pumpWidget(h.app());
    await tester.pumpAndSettle();
    final timeline = tester.state<TimelineScreenState>(
      find.byType(TimelineScreen),
    );
    final dust = find.byKey(const ValueKey('timeline-delete-dust'));

    await timeline.deleteWithUndo(first);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 220));
    final before = _drawnParticles(tester, dust);
    expect(before, hasLength(1));
    expect(before.single, isNotEmpty);
    expect(before.single.any((color) => color.a < 1), isTrue);

    await timeline.deleteWithUndo(second);
    await tester.pump();
    final restarted = _drawnParticles(tester, dust);
    expect(restarted, hasLength(2));
    expect(restarted.first, before.single);
    expect(restarted.last.every((color) => color.a == 1), isTrue);

    // The first card finishes on its original schedule. The newer card
    // stays visible as particles until its own effect finishes.
    await tester.pump(const Duration(milliseconds: 330));
    expect(_drawnParticles(tester, dust), hasLength(1));
    await tester.pumpAndSettle();
    expect(dust, findsNothing);
    await tester.tap(find.text(AppLocalizations.of(timeline.context).undo));
    await tester.pumpAndSettle();
    expect(find.text('Delete first'), findsOneWidget);
    expect(find.text('Delete second'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('committing a swipe dissolves the visible part of the card', (
    tester,
  ) async {
    final h = await NexTestHarness.create(
      preferences: {'appearance.timeline_grid': false},
    );
    addTearDown(h.dispose);
    tester.view.physicalSize = const Size(390, 1100);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await h.preferences.setShowGreeting(false);
    await h.preferences.setShowDaySummary(false);
    await h.preferences.setCardDensity(NexCardDensity.standard);
    await h.services.captureText('Keep me');
    await h.services.captureText('Swipe me');
    await tester.pumpWidget(h.app());
    await tester.pumpAndSettle();

    final card = find.ancestor(
      of: find.text('Swipe me'),
      matching: find.byType(SwipeableNoteCard),
    );
    final bounds = tester.getRect(card);
    await tester.timedDragFrom(
      bounds.centerRight - const Offset(24, 0),
      const Offset(-300, 0),
      const Duration(milliseconds: 250),
    );
    final dust = find.byKey(const ValueKey('timeline-delete-dust'));
    for (var i = 0; i < 40 && dust.evaluate().isEmpty; i++) {
      await tester.pump(const Duration(milliseconds: 5));
    }
    expect(dust, findsOneWidget);
    expect(_drawnParticles(tester, dust), hasLength(1));
    expect(card, findsNothing);
    await tester.pumpAndSettle();
    expect(dust, findsNothing);
    expect(find.text('Swipe me'), findsNothing);
    expect(find.text('Keep me'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
  });
}

/// Observe the actual particle draw calls, including their fading opacity.
List<List<Color>> _drawnParticles(WidgetTester tester, Finder dust) {
  final canvas = _ParticleCanvas();
  tester.widget<CustomPaint>(dust).painter!.paint(canvas, tester.getSize(dust));
  return canvas.colors;
}

class _ParticleCanvas extends Fake implements Canvas {
  final colors = <List<Color>>[];
  final atlases = <ui.Image>[];

  @override
  void save() {}

  @override
  void restore() {}

  @override
  void clipRect(
    Rect rect, {
    ui.ClipOp clipOp = ui.ClipOp.intersect,
    bool doAntiAlias = true,
  }) {}

  @override
  void drawAtlas(
    ui.Image atlas,
    List<RSTransform> transforms,
    List<Rect> rects,
    List<Color>? colors,
    BlendMode? blendMode,
    Rect? cullRect,
    Paint paint,
  ) {
    this.colors.add(colors!);
    atlases.add(atlas);
  }
}
