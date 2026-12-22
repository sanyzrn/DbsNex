import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nex_client/platform/nex_services.dart';
import 'package:nex_client/platform/theme_presets.dart';
import 'package:nex_client/screens/note_detail_sheet.dart';
import 'package:nex_client/widgets/nex_dialog.dart';
import 'package:nex_client/widgets/note_grid_card.dart';
import 'package:nex_ui/nex_ui.dart';

import 'support/nex_harness.dart';

void main() {
  final blur = find.byKey(const ValueKey('note-depth-blur'));
  for (final preset in ['classic', 'paper']) {
    testWidgets('one even backdrop behind the header and page ($preset)', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(400, 800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      const frame = ValueKey('depth-frame');
      final height = ValueNotifier<double>(270);
      addTearDown(height.dispose);
      final theme = nexApplyThemePreset(
        nexLightTheme(transparentScaffold: preset == 'paper'),
        preset,
        null,
      );
      await tester.pumpWidget(
        RepaintBoundary(
          key: frame,
          child: MaterialApp(
            theme: theme,
            builder: (_, child) => NexAppBackground(
              pattern: NexBackgroundPattern.plain,
              texture: nexThemeTexture(preset),
              child: child!,
            ),
            home: NexNoteDepthSurface(
              child: Scaffold(
                appBar: const NexAppBar(),
                body: Stack(
                  children: [
                    // A hard edge in the background to sample through the blur.
                    const Positioned(
                      left: 200,
                      top: 80,
                      child: ColoredBox(
                        color: Colors.black,
                        child: SizedBox(width: 70, height: 100),
                      ),
                    ),
                    Center(
                      child: Builder(
                        builder: (context) => TextButton(
                          onPressed: () => nexShowNoteDepthSheet<void>(
                            context: context,
                            customAccent: preset == 'paper',
                            builder: (_) => ValueListenableBuilder<double>(
                              valueListenable: height,
                              builder: (_, value, _) => SizedBox(
                                width: double.infinity,
                                height: value,
                              ),
                            ),
                          ),
                          child: const Text('Open'),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
      expect(blur, findsNothing);
      await tester.tap(find.text('Open'));
      await tester.pumpAndSettle();
      expect(blur, findsOneWidget);
      double filteredHeight() {
        final clip = tester.renderObject<RenderClipRect>(
          find.ancestor(of: blur, matching: find.byType(ClipRect)).first,
        );
        return clip.clipper!.getClip(clip.size).height;
      }

      final before = filteredHeight();
      expect(before, lessThan(620));
      final boundary = tester.renderObject<RenderRepaintBoundary>(
        find.byKey(frame),
      );
      final samples = await tester.runAsync(() async {
        final image = await boundary.toImage();
        try {
          final data = (await image.toByteData(
            format: ui.ImageByteFormat.rawRgba,
          ))!;
          List<int> rgb(int x, int y) => List.generate(
            3,
            (i) => data.getUint8(4 * (image.width * y + x) + i),
          );
          return [
            rgb(2, 110),
            rgb(90, 34),
            rgb(90, 110),
            rgb(198, 180),
            rgb(220, 180),
          ];
        } finally {
          image.dispose();
        }
      });
      for (var i = 0; i < 3; i++) {
        expect(samples![0][i], closeTo(samples[2][i], 2));
        expect(samples[1][i], closeTo(samples[2][i], 2));
        expect(
          samples[3][i],
          inExclusiveRange(samples[4][i] + 2, samples[2][i] - 2),
        );
      }
      height.value = 500;
      await tester.pumpAndSettle();
      expect(filteredHeight(), lessThan(before - 190));
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(blur, findsNothing);
    });
  }

  testWidgets('high contrast keeps the depth transition sharp', (tester) async {
    tester.binding.platformDispatcher.accessibilityFeaturesTestValue =
        FakeAccessibilityFeatures(highContrast: true);
    addTearDown(
      tester.binding.platformDispatcher.clearAccessibilityFeaturesTestValue,
    );
    await tester.pumpWidget(
      MaterialApp(
        home: NexNoteDepthSurface(
          child: Scaffold(
            body: Builder(
              builder: (context) => TextButton(
                onPressed: () => nexShowNoteDepthSheet<void>(
                  context: context,
                  builder: (_) =>
                      const SizedBox(height: 200, child: Text('Detail')),
                ),
                child: const Text('Open'),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();
    expect(find.text('Detail'), findsOneWidget);
    expect(blur, findsNothing);
    expect(
      tester
          .widget<Transform>(
            find.byKey(const ValueKey('note-depth-source')).first,
          )
          .transform
          .entry(0, 0),
      lessThan(1),
    );
  });

  testWidgets('only the immediately preceding sheet recedes', (tester) async {
    tester.view.physicalSize = const Size(412, 880);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        home: NexNoteDepthSurface(
          transformKey: const ValueKey('test-home-depth'),
          child: Scaffold(
            body: Builder(
              builder: (context) => TextButton(
                onPressed: () => nexShowSheet<void>(
                  context: context,
                  builder: (context) => TextButton(
                    onPressed: () => nexShowNoteDepthSheet<void>(
                      context: context,
                      builder: (_) =>
                          const SizedBox(height: 220, child: Text('A detail')),
                    ),
                    child: const Text('Open detail'),
                  ),
                ),
                child: const Text('Open parent'),
              ),
            ),
          ),
        ),
      ),
    );
    final home = find.byKey(const ValueKey('test-home-depth'));
    final parent = find.ancestor(
      of: find.text('Open detail'),
      matching: find.byKey(const ValueKey('note-depth-source')),
    );
    double scale(Finder finder) =>
        tester.widget<Transform>(finder).transform.entry(0, 0);

    await tester.tap(find.text('Open parent'));
    await tester.pumpAndSettle();
    expect(scale(home), 1);
    expect(scale(parent), 1);
    await tester.tap(find.text('Open detail'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 125));
    expect(scale(home), 1);
    expect(scale(parent), inExclusiveRange(.965, 1));
    await tester.pumpAndSettle();
    expect(scale(parent), closeTo(.965, .0001));
    expect(find.descendant(of: parent, matching: blur), findsOneWidget);
    expect(find.descendant(of: home, matching: blur), findsNothing);
    final handle = find.byType(NexSheetHandle).last;
    final drag = await tester.startGesture(tester.getCenter(handle));
    await drag.moveBy(const Offset(0, 22));
    await drag.moveBy(const Offset(0, 10));
    await tester.pump();
    expect(scale(parent), inExclusiveRange(.965, 1));
    expect(scale(home), 1);
    await tester.pump(const Duration(milliseconds: 350));
    await drag.up();
    await tester.pumpAndSettle();
    expect(find.text('A detail'), findsOneWidget);
    expect(scale(parent), closeTo(.965, .0001));
    expect(scale(home), 1);
    Navigator.of(tester.element(find.text('A detail'))).pop();
    await tester.pumpAndSettle();
    expect(scale(parent), 1);
    expect(scale(home), 1);
  });

  for (final (reduce, grid) in [
    (false, false),
    (true, false),
    (false, true),
    (true, true),
  ]) {
    testWidgets('Home depth grid=$grid reduced=$reduce', (tester) async {
      tester.binding.platformDispatcher.accessibilityFeaturesTestValue =
          FakeAccessibilityFeatures(disableAnimations: reduce);
      addTearDown(
        tester.binding.platformDispatcher.clearAccessibilityFeaturesTestValue,
      );
      tester.view.physicalSize = const Size(412, 880);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final harness = await NexTestHarness.create(
        preferences: {'appearance.timeline_grid': grid},
      );
      addTearDown(harness.dispose);
      final note = (await harness.services.captureText('A quiet afternoon'))!;
      await harness.services.refreshTimeline();
      await tester.pumpWidget(harness.app());
      await tester.pumpAndSettle();

      final depth = find.byKey(const ValueKey('home-note-depth'));
      final card = find.byWidgetPredicate(
        (widget) => grid
            ? widget is NexNoteGridCard && widget.note.id == note.id
            : widget is NoteCard && widget.note.id == note.id,
      );
      final sheet = find.byType(NoteDetailSheet);
      double scale() => tester.widget<Transform>(depth).transform.entry(0, 0);
      double offset() => tester.widget<Transform>(depth).transform.entry(1, 3);
      final before = tester.getRect(card);
      expect(scale(), 1);
      await tester.tap(card);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 125));
      expect(
        find.ancestor(of: card, matching: find.byType(ImageFiltered)),
        findsNothing,
        reason: 'the moving Home surface must not filter the entire timeline',
      );
      if (!reduce) {
        expect(scale(), lessThan(1));
        expect(scale(), greaterThan(.965));
        // A change in the route's offset can reuse the detail display list.
        final boundary = tester.renderObject<RenderRepaintBoundary>(
          find.byKey(const ValueKey('note-detail-paint')),
        );
        final recorded = boundary.debugLayer!.firstChild;
        expect(recorded, isNotNull);
        final mid = scale();
        await tester.pump(const Duration(milliseconds: 24));
        expect(scale(), lessThan(mid));
        expect(boundary.debugLayer!.firstChild, same(recorded));
      } else {
        expect(scale(), 1);
      }
      await tester.pumpAndSettle();
      expect(sheet, findsOneWidget);
      expect(blur, reduce ? findsNothing : findsOneWidget);
      expect(scale(), closeTo(reduce ? 1 : .965, .0001));
      expect(offset(), closeTo(reduce ? 0 : 6, .0001));
      expect(
        tester.getRect(sheet).width,
        closeTo(tester.getSize(depth).width, 40),
        reason: 'the detail sheet is not part of the transformed Home layer',
      );

      if (!reduce) {
        // The drag briefly starts returning Home to its normal size. On a
        // short slow drag the sheet settles back and Home recedes in sync.
        final handle = find.byType(NexSheetHandle);
        final gesture = await tester.startGesture(tester.getCenter(handle));
        await gesture.moveBy(const Offset(0, 36));
        await gesture.moveBy(const Offset(0, 35));
        await tester.pump();
        expect(scale(), greaterThan(.965));
        await tester.pump(const Duration(milliseconds: 350));
        await gesture.up();
        await tester.pumpAndSettle();
        expect(scale(), closeTo(.965, .0001));
        expect(sheet, findsOneWidget);
      }

      Navigator.of(tester.element(sheet)).pop();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      if (!reduce) {
        expect(scale(), greaterThan(.965));
        expect(scale(), lessThan(1));
      } else {
        expect(scale(), 1);
      }
      await tester.pumpAndSettle();
      expect(sheet, findsNothing);
      expect(blur, findsNothing);
      expect(scale(), 1);
      expect(offset(), 0);
      expect(tester.getRect(card), before);
    });
  }

  testWidgets('entry blur clip follows the sheet ease-out rise', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(400, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        home: NexNoteDepthSurface(
          child: Scaffold(
            body: Center(
              child: Builder(
                builder: (context) => TextButton(
                  onPressed: () => nexShowNoteDepthSheet<void>(
                    context: context,
                    builder: (_) =>
                        const SizedBox(width: double.infinity, height: 500),
                  ),
                  child: const Text('Open'),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Open'));
    // Start the route, then advance into the ease-out portion of the 300ms
    // sheet rise (t ≈ 0.25 -> easeOutCubic(0.25) ≈ 0.58).
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 75));
    expect(blur, findsOneWidget);
    final clip = tester.renderObject<RenderClipRect>(
      find.ancestor(of: blur, matching: find.byType(ClipRect)).first,
    );
    final midHeight = clip.clipper!.getClip(clip.size).height;
    // Linear progress (0.25) would keep the clip around ~700px; tracking
    // ease-out lift trims the hidden area behind the rising sheet well below
    // 600px while preserving the corner overlap.
    expect(midHeight, lessThan(600));
    await tester.pumpAndSettle();
  });
}
