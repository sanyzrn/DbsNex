import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nex_client/platform/landscape_options.dart';
import 'package:nex_client/platform/nex_services.dart';
import 'package:nex_client/screens/settings_sheet.dart';
import 'package:nex_client/widgets/landscape/landscape.dart';
import 'package:nex_ui/nex_ui.dart';

import 'support/nex_harness.dart';

void main() {
  testWidgets('exterior samples the composite blur through the sky corners', (
    tester,
  ) async {
    // Distinct offscreen colours prove that the margins sample the real
    // extended cache, rather than mirroring or clamping the interior.
    const size = Size(100, 100);
    final source = ui.PictureRecorder();
    Canvas(source)
      ..drawRect(
        const Rect.fromLTWH(5, 0, 50, 100),
        Paint()..color = Colors.blue,
      )
      ..drawRect(
        const Rect.fromLTWH(55, 0, 50, 100),
        Paint()..color = Colors.red,
      )
      ..drawRect(
        const Rect.fromLTWH(0, 0, 5, 100),
        Paint()..color = Colors.green,
      )
      ..drawRect(
        const Rect.fromLTWH(105, 0, 5, 100),
        Paint()..color = Colors.purple,
      );
    final picture = source.endRecording();
    final texture = picture.toImageSync(110, 100);
    picture.dispose();
    final shader = ui.ImageShader(
      texture,
      TileMode.clamp,
      TileMode.clamp,
      Matrix4.translationValues(-5, 0, 0).storage,
      filterQuality: FilterQuality.medium,
    );
    final edges = LandscapeEdges()
      ..configure(height: 40, corner: 8, shift: 0, opacity: 1, flip: true);
    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder)..drawColor(Colors.white, BlendMode.src);
    edges
        .painter(.9, 4, 0, (shader: shader, logicalSize: size, opacity: 1))
        .paint(canvas, size);
    final result = recorder.endRecording();
    final image = result.toImageSync(100, 100);
    try {
      final rgba = (await tester.runAsync(() => image.toByteData()))!;
      int pixel(int x, int y) {
        final i = (y * 100 + x) * 4;
        return Color.fromARGB(
          rgba.getUint8(i + 3),
          rgba.getUint8(i),
          rgba.getUint8(i + 1),
          rgba.getUint8(i + 2),
        ).toARGB32();
      }

      expect(pixel(1, 25), Colors.green.toARGB32());
      expect(pixel(98, 25), Colors.purple.toARGB32());
      // The header baseline is y=40 after transformation; the radius
      // extends beyond it, through y=47. Neither gutter should turn pale.
      expect(pixel(1, 44), Colors.green.toARGB32());
      expect(pixel(98, 44), Colors.purple.toARGB32());
      expect(pixel(1, 52), Colors.white.toARGB32());
      expect(pixel(98, 52), Colors.white.toARGB32());
      expect(
        pixel(50, 25),
        Colors.white.toARGB32(),
        reason: 'center is untouched',
      );
    } finally {
      image.dispose();
      result.dispose();
      shader.dispose();
      texture.dispose();
    }
  });

  for (final rtl in [true, false]) {
    testWidgets('no Settings sliver or pale depth gutters (rtl=$rtl)', (
      tester,
    ) async {
      const ratio = 1.5;
      tester.view.physicalSize = const Size(576, 1280);
      tester.view.devicePixelRatio = ratio;
      addTearDown(tester.view.reset);
      final h = await NexTestHarness.create();
      addTearDown(h.dispose);
      await h.preferences.setLocale(rtl ? 'fa' : 'en');
      await h.preferences.setShowDamavand(true);
      await h.preferences.setLandscapeOptions(
        const LandscapeOptions(
          custom: true,
          minutes: 0,
          season: Season.winter,
          weather: Weather.clear,
        ),
      );
      await h.preferences.setSmoothnessDepthEnabled(true);
      await h.preferences.setSmoothnessDepthBlurEnabled(!rtl);
      await h.services.captureText('test');
      await h.services.refreshTimeline();
      final root = GlobalKey();
      await tester.pumpWidget(RepaintBoundary(key: root, child: h.app()));
      await tester.pumpAndSettle();
      final sky = find.byKey(const ValueKey('home-damavand'));
      final original = tester.getRect(sky);
      final layer = tester.renderObject<RenderRepaintBoundary>(
        find.byKey(root),
      );

      // Sample the composited app. A snapshot of just the scene would miss
      // both the outgoing route on top and the page underneath the retreat.
      Future<void> checkEdges() async {
        final pixels = await tester.runAsync(() async {
          final image = await layer.toImage(pixelRatio: ratio);
          try {
            final data = (await image.toByteData())!;
            return [
              for (final y in [0, 5, 90, 320])
                for (final x in [0, 1, 2, 575, 574, 573])
                  data.getUint8(4 * (y * image.width + x)),
              data.getUint8(4 * (image.width ~/ 2)),
            ];
          } finally {
            image.dispose();
          }
        });
        expect(
          pixels,
          everyElement(lessThan(140)),
          reason: 'night sky on light theme',
        );
      }

      await tester.tap(find.byIcon(Icons.settings_outlined));
      await tester.pumpAndSettle();
      final settings = find.byType(SettingsSheet);
      Navigator.of(tester.element(settings)).pop();
      await tester.pump();
      // The unmodified slide left 2.52, 1.25 and 0.22 physical pixels.
      await tester.pump(const Duration(microseconds: 183326));
      for (var i = 0; i < 3; i++) {
        if (i > 0) await tester.pump(const Duration(microseconds: 16666));
        final page = tester.getRect(settings);
        expect(rtl ? page.right : 384 - page.left, closeTo(0, .001));
        await checkEdges();
      }
      await tester.pumpAndSettle();
      await tester.tap(find.byType(NoteCard).first);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      expect(tester.getRect(sky).width, lessThan(original.width));
      await checkEdges();
      await tester.pumpAndSettle();
      expect(tester.getRect(sky).width, closeTo(original.width * .965, .01));
      await checkEdges();
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(tester.getRect(sky), original);
    });
  }
}
