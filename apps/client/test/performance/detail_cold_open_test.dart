@Tags(['budget'])
library;

import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nex_client/platform/nex_services.dart';
import 'package:nex_client/screens/note_detail_sheet.dart';
import 'package:nex_ui/nex_ui.dart';

import '../support/nex_harness.dart';

/// Compare one case per test process (-n). Software readback forces raster work
/// but serializes the pipeline. Times are host diagnostics, never phone budgets.
void main() {
  for (final (depth, blur) in [
    (false, false),
    (true, false),
    (false, true),
    (true, true),
  ]) {
    testWidgets('first detail depth=$depth blur=$blur', (tester) async {
      const ratio = 2.75;
      tester.view.physicalSize = const Size(1080, 2340);
      tester.view.devicePixelRatio = ratio;
      addTearDown(tester.view.reset);
      final h = await NexTestHarness.create();
      addTearDown(h.dispose);
      await h.preferences.setShowDamavand(false);
      await h.preferences.setSmoothnessDepthEnabled(depth);
      await h.preferences.setSmoothnessDepthBlurEnabled(blur);
      for (var i = 0; i < 32; i++) {
        await h.services.captureText('Note $i for the first detail transition');
      }
      await h.services.refreshTimeline();
      final root = GlobalKey();
      await tester.pumpWidget(RepaintBoundary(key: root, child: h.app()));
      await tester.pumpAndSettle();
      final frame =
          root.currentContext!.findRenderObject()! as RenderRepaintBoundary;
      Future<void> raster() async {
        await tester.runAsync(() async {
          final image = await frame.toImage(pixelRatio: ratio);
          image.dispose();
        });
      }

      // Raster Home before tapping, without exercising a detail transition.
      await raster();
      // Experimental offscreen warmup, never invoked by the app. Include
      // its cost separately. Compare against a fresh process without it.
      if (const bool.fromEnvironment('WARM_DEPTH')) {
        await tester.runAsync(() async {
          final sw = Stopwatch()..start();
          final recorder = ui.PictureRecorder();
          final canvas = Canvas(recorder)
            ..translate(1, 2)
            ..scale(.965)
            ..clipRRect(
              RRect.fromRectAndRadius(
                const Rect.fromLTWH(0, 0, 64, 96),
                const Radius.circular(26),
              ),
            );
          canvas.drawRect(const Rect.fromLTWH(0, 0, 64, 96), Paint());
          if (blur) {
            canvas.drawRect(
              const Rect.fromLTWH(8, 8, 32, 32),
              Paint()
                ..imageFilter = ui.ImageFilter.blur(sigmaX: 2.5, sigmaY: 2.5),
            );
          }
          final picture = recorder.endRecording();
          (await picture.toImage(64, 96)).dispose();
          picture.dispose();
          debugPrint('offscreen warmup us=${sw.elapsedMicroseconds}');
        });
      }
      final source = find.byKey(const ValueKey('home-note-depth'));
      final home = tester.renderObject<RenderRepaintBoundary>(
        find
            .descendant(of: source, matching: find.bySubtype<RepaintBoundary>())
            .first,
      );
      for (var run = 0; run < 2; run++) {
        final sw = Stopwatch();
        final pumps = <int>[], totals = <int>[];
        final transforms = <Layer>{}, rounds = <Layer>{}, cuts = <Layer>{};
        var linked = 0, clipFrames = 0;
        final initial = home.debugLayer;
        var peak = 0, pixels = 0;
        final live = <ui.Image>{};
        final create = ui.Image.onCreate, dispose = ui.Image.onDispose;
        void countImage(ui.Image image) {
          create?.call(image);
          if (image.width >= 390 && image.height >= 850) {
            live.add(image);
            pixels += image.width * image.height;
            if (pixels > peak) peak = pixels;
          }
        }

        ui.Image.onCreate = countImage;
        ui.Image.onDispose = (image) {
          if (live.remove(image)) pixels -= image.width * image.height;
          dispose?.call(image);
        };
        try {
          await tester.tap(find.byType(NoteCard).hitTestable().first);
          for (var i = 0; i <= 16; i++) {
            sw
              ..reset()
              ..start();
            await tester.pump(Duration(milliseconds: i == 0 ? 0 : 16));
            pumps.add(sw.elapsedMicroseconds);
            // Do not count the test readback buffer against the app.
            ui.Image.onCreate = create;
            await raster();
            totals.add(sw.elapsedMicroseconds);
            ui.Image.onCreate = countImage;
            final transform = tester
                .renderObject<RenderTransform>(source)
                .debugLayer;
            if (transform is TransformLayer) {
              transforms.add(transform);
              void walk(Layer layer) {
                if (layer == initial) {
                  linked++;
                  return;
                }
                if (layer is ClipRRectLayer) rounds.add(layer);
                if (layer is ClipRectLayer) {
                  cuts.add(layer);
                  clipFrames++;
                }
                if (layer is ContainerLayer) {
                  for (var c = layer.firstChild; c != null; c = c.nextSibling) {
                    walk(c);
                  }
                }
              }

              walk(transform);
            }
          }
        } finally {
          ui.Image.onCreate = create;
          ui.Image.onDispose = dispose;
        }
        expect(home.debugLayer, same(initial));
        debugPrint(
          'detail depth=$depth blur=$blur run=$run '
          'transform=${transforms.length} rounded=${rounds.length} '
          'rect=${cuts.length} rectVisits=$clipFrames linked=$linked '
          'peakPixels=$peak pumpUs=$pumps serialUs=$totals',
        );
        await tester.pumpAndSettle();
        Navigator.of(tester.element(find.byType(NoteDetailSheet))).pop();
        await tester.pumpAndSettle();
      }
    });
  }

  // Isolate live scene replay before a sheet or blur exists. Each call to
  // toImage includes scene building and software raster at native test DPR.
  testWidgets('Home component replay', (tester) async {
    const dpr = 2.75;
    tester.view.physicalSize = const Size(1080, 2340);
    tester.view.devicePixelRatio = dpr;
    addTearDown(tester.view.reset);
    final h = await NexTestHarness.create();
    addTearDown(h.dispose);
    await h.preferences.setShowDamavand(false);
    for (var i = 0; i < 32; i++) {
      await h.services.captureText('Note $i for the first detail transition');
    }
    await h.services.refreshTimeline();
    final root = GlobalKey();
    final step = ValueNotifier((false, false, 0.0));
    addTearDown(step.dispose);
    await tester.pumpWidget(
      RepaintBoundary(
        key: root,
        child: ValueListenableBuilder(
          valueListenable: step,
          child: RepaintBoundary(child: h.app()),
          builder: (_, state, child) {
            final (scale, corners, t) = state;
            final s = scale ? 1 - .035 * t : 1.0;
            return Transform(
              alignment: Alignment.topCenter,
              transform: Matrix4.diagonal3Values(s, s, 1)
                ..setEntry(1, 3, scale ? 6 * t : 0),
              child: ClipRRect(
                clipBehavior: corners ? Clip.antiAlias : Clip.none,
                borderRadius: BorderRadius.circular(26 * t),
                child: child,
              ),
            );
          },
        ),
      ),
    );
    await tester.pumpAndSettle();
    final frame =
        root.currentContext!.findRenderObject()! as RenderRepaintBoundary;
    Future<int> raster() async => (await tester.runAsync(() async {
      final sw = Stopwatch()..start();
      final image = await frame.toImage(pixelRatio: dpr);
      sw.stop();
      image.dispose();
      return sw.elapsedMicroseconds;
    }))!;
    await raster();
    const pairs = [(false, false), (true, false), (false, true), (true, true)];
    final timings = {for (final pair in pairs) pair: <int>[]};
    for (var i = 1; i <= 16; i++) {
      final t = NexMotion.curve.transform(i * 16 / 260);
      for (final pair in i.isOdd ? pairs : pairs.reversed) {
        step.value = (pair.$1, pair.$2, t);
        await tester.pump();
        timings[pair]!.add(await raster());
      }
    }
    for (final entry in timings.entries) {
      debugPrint('Home replay ${entry.key} us=${entry.value}');
    }
  });
}
