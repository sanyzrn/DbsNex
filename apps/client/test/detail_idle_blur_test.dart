import 'dart:async';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nex_client/platform/smoothness_lab.dart';
import 'package:nex_client/widgets/nex_dialog.dart';

void main() {
  for (final duringOpen in [true, false]) {
    testWidgets(
      'nested repaint reaches the visible blur during ${duringOpen ? "open" : "rest"}',
      (tester) async {
        final color = ValueNotifier(Colors.red.shade900);
        addTearDown(color.dispose);
        final key = GlobalKey<NexNoteDepthSurfaceState>();
        await tester.pumpWidget(
          MaterialApp(
            home: NexNoteDepthSurface(
              key: key,
              child: RepaintBoundary(
                child: ValueListenableBuilder<Color>(
                  valueListenable: color,
                  builder: (_, value, _) => ColoredBox(color: value),
                ),
              ),
            ),
          ),
        );
        unawaited(
          nexShowNoteDepthSheet<void>(
            context: tester.element(find.byType(ColoredBox).last),
            source: key.currentState,
            config: const NexSmoothnessLabConfig(
              liveDepthBlur: false,
              depthBlurSigma: 2.5,
            ),
            builder: (_) => const SizedBox(width: double.infinity, height: 80),
          ),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 60));
        if (!duringOpen) await tester.pumpAndSettle();
        expect(key.currentState!.debugBlurCaptureCount, 1);
        color.value = Colors.blue.shade900;
        await tester.pumpAndSettle(const Duration(milliseconds: 16));
        await tester.binding.delayed(const Duration(milliseconds: 150));
        if (tester.binding.hasScheduledFrame) await tester.pumpAndSettle();
        final blur = find.byKey(const ValueKey('note-depth-blur'));
        final layer = tester.renderObject<RenderRepaintBoundary>(
          find.ancestor(of: blur, matching: find.byType(RepaintBoundary)).first,
        );
        final blue = await tester.runAsync(() async {
          final image = await layer.toImage();
          try {
            final data = (await image.toByteData(
              format: ui.ImageByteFormat.rawRgba,
            ))!;
            return data.getUint8(2) > data.getUint8(0);
          } finally {
            image.dispose();
          }
        });
        expect(blue, isTrue);
        expect(key.currentState!.debugBlurCaptureCount, 2);
        await tester.binding.handlePopRoute();
        await tester.pumpAndSettle();
      },
    );
  }
}
