import 'dart:async';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nex_client/platform/smoothness_lab.dart';
import 'package:nex_client/widgets/nex_dialog.dart';
import 'package:nex_ui/nex_ui.dart';

void main() {
  for (final (depth, blur) in [(true, false), (true, true), (false, true)]) {
    testWidgets('one retained outline depth=$depth blur=$blur', (tester) async {
      tester.view.physicalSize = const Size(1080, 2340);
      tester.view.devicePixelRatio = 2.75;
      addTearDown(tester.view.reset);
      final source = GlobalKey<NexNoteDepthSurfaceState>();
      final create = ui.Image.onCreate;
      var sharp = 0;
      ui.Image.onCreate = (image) {
        create?.call(image);
        if (image.width >= 1080 && image.height >= 2340) sharp++;
      };
      addTearDown(() => ui.Image.onCreate = create);
      await tester.pumpWidget(
        MaterialApp(
          theme: nexLightTheme(),
          home: NexNoteDepthSurface(
            key: source,
            child: Scaffold(
              body: ListView.builder(
                itemCount: 60,
                itemBuilder: (_, i) =>
                    SizedBox(height: 60, child: Text('Row $i')),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.drag(find.byType(ListView), const Offset(0, -180));
      await tester.pumpAndSettle();
      final transform = find.byKey(const ValueKey('note-depth-source')).first;
      final boundary = tester.renderObject<RenderRepaintBoundary>(
        find
            .descendant(
              of: transform,
              matching: find.bySubtype<RepaintBoundary>(),
            )
            .first,
      );
      final initial = boundary.debugLayer!;
      final outline = tester.renderObject<RenderClipRRect>(
        find.descendant(of: transform, matching: find.byType(ClipRRect)).first,
      );
      expect(outline.debugLayer, isNull);
      final state = source.currentState!;
      expect(state.debugBlurCaptureCount, 0);
      unawaited(
        nexShowNoteDepthSheet<void>(
          context: source.currentContext!,
          source: state,
          config: NexSmoothnessLabConfig(
            depthEnabled: depth,
            depthBlurEnabled: blur,
            liveDepthBlur: false,
            depthBlurSigma: 2.5,
          ),
          builder: (_) => const SizedBox(width: double.infinity, height: 440),
        ),
      );
      await tester.pump();
      expect(state.debugBlurCaptureCount, 0);
      final clips = <Layer>{};
      final stacks = Set<Widget>.identity();
      for (var i = 0; i < 16; i++) {
        await tester.pump(const Duration(milliseconds: 16));
        expect(boundary.debugLayer, same(initial));
        expect(initial.attached, isTrue);
        stacks.add(
          tester.widget(
            find.descendant(of: transform, matching: find.byType(Stack)).first,
          ),
        );
        if (outline.debugLayer case final ClipRRectLayer layer) {
          clips.add(layer);
          final shape = layer.clipRRect!;
          final scale = tester
              .widget<Transform>(transform)
              .transform
              .entry(0, 0);
          final radius =
              (NexRadius.xl + NexRadius.pill) / 2 * (1 - scale) / .035;
          expect(shape.tlRadiusX, closeTo(radius, .001));
          expect(shape.trRadiusX, closeTo(radius, .001));
          if (shape.bottom < outline.size.height) {
            expect(shape.brRadiusX, 0);
            expect(shape.blRadiusX, 0);
          }
          if (i >= 8) expect(shape.height, lessThan(outline.size.height));
          expect(initial.parent, same(layer));
        }
      }
      expect(clips, hasLength(1));
      expect(stacks.length, lessThanOrEqualTo(blur ? 3 : 1));
      expect(state.debugBlurCaptureCount, blur ? 1 : 0);
      expect(sharp, 0, reason: 'no full-resolution capture on scroll or entry');
      await tester.pumpAndSettle();
      Navigator.of(source.currentContext!).pop();
      await tester.pumpAndSettle();
      expect(outline.debugLayer, isNull);
      expect(state.debugHasCachedBlur, isFalse);
      expect(sharp, 0);
    });
  }
}
