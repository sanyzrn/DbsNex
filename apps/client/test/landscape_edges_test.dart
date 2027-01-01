import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nex_client/platform/landscape_options.dart';
import 'package:nex_client/platform/nex_services.dart';
import 'package:nex_client/screens/settings_sheet.dart';
import 'package:nex_client/widgets/landscape/landscape.dart';
import 'package:nex_ui/nex_ui.dart';

import 'support/home_menu_flows.dart';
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
      ..configure(
        height: 40,
        corner: 8,
        shift: 0,
        opacity: 1,
        base: Colors.white,
        flip: true,
      );
    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder)..drawColor(Colors.white, BlendMode.src);
    edges
        .painter(.9, 4, 0, (shader: shader, logicalSize: size, opacity: 1))
        .paint(canvas, size);
    // A subpixel sliver has no room for the inset cutout.
    canvas.save();
    canvas.translate(0, 60);
    edges.configure(
      height: .5,
      corner: 0,
      shift: 0,
      opacity: .5,
      base: Colors.white,
      flip: true,
    );
    edges
        .painter(.9, 4, 12, (shader: shader, logicalSize: size, opacity: 1))
        .paint(canvas, size);
    canvas.restore();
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

      expect(pixel(1, 62), Colors.white.toARGB32());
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

  for (final (rtl, ratio) in [
    for (final rtl in [true, false])
      for (final ratio in [1.5, 2.5]) (rtl, ratio),
  ]) {
    testWidgets('landscape edges (rtl=$rtl, DPR=$ratio)', (tester) async {
      tester.view.physicalSize = ratio == 1.5
          ? const Size(576, 1280)
          : const Size(1080, 2340);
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
      Future<void> checkEdges([String phase = 'depth']) async {
        final pixels = await tester.runAsync(() async {
          final image = await (layer.debugLayer! as OffsetLayer).toImage(
            Rect.fromLTWH(0, 0, layer.size.width, 321 / ratio),
            pixelRatio: ratio,
          );
          try {
            final data = (await image.toByteData())!;
            return [
              for (final y in [0, 5, 90, 320])
                for (var i = 0; i < 4; i++)
                  for (final x in [i, image.width - i - 1])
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
          reason: 'night sky on light theme, $phase',
        );
      }

      final settings = find.byType(SettingsSheet);
      for (final swipe in [false, true]) {
        await tapHomeSettings(tester);
        await tester.pumpAndSettle();
        final width = layer.size.width;
        if (swipe) {
          final sign = rtl ? -1.0 : 1.0;
          final gesture = await tester.startGesture(Offset(width / 2, 350));
          await gesture.moveBy(Offset(sign * 30, 0));
          await gesture.moveBy(Offset(sign * width * .45, 0));
          await tester.pump();
          await gesture.up();
        } else {
          Navigator.of(tester.element(settings)).pop();
        }
        await tester.pump();
        expect(tester.widget<Damavand>(sky).holdFrame, isTrue);

        // A swipe clears the screen early. Sample both sides of the drag
        // reset (180 ms), the route dismissal (220 ms) and live frames.
        var elapsed = 0;
        for (final us in [
          if (swipe) ...[
            for (var i = 10; i <= 21; i++) i * 8333,
            179000,
            180000,
            181000,
          ],
          for (var i = 22; i <= 26; i++) i * 8333,
          220000,
          for (var i = 1; i <= 18; i++) 220000 + i * 8333,
        ]) {
          await tester.pump(Duration(microseconds: us - elapsed));
          elapsed = us;
          final phase = 'swipe=$swipe, ${us}us';
          await checkEdges(phase);
          if (us < 220000) {
            final page = tester.getRect(settings);
            final visible = rtl ? page.right : width - page.left;
            expect(
              visible,
              swipe ? lessThanOrEqualTo(.001) : closeTo(0, .001),
              reason: phase,
            );
          }
        }
        expect(settings, findsNothing);
        expect(tester.widget<Damavand>(sky).holdFrame, isFalse);
        expect(tester.widget<Damavand>(sky).running, isTrue);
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
      if (!rtl) {
        // The faded gutter must replace the clamped snapshot. Its colour
        // should be independent of the pixels already underneath.
        final edges = tester.widget<Damavand>(sky).edges!
          ..configure(
            height: 40,
            corner: 0,
            shift: -25,
            opacity: .5,
            base: Colors.white,
            flip: true,
          );
        final recorder = ui.PictureRecorder();
        final canvas = Canvas(recorder);
        for (final background in [Colors.black, Colors.white]) {
          canvas.drawRect(
            const Rect.fromLTWH(0, 0, 4, 4),
            Paint()..color = background,
          );
          edges.paintBlurMargins(canvas, layer.size, 4);
          canvas.translate(8, 0);
        }
        final picture = recorder.endRecording();
        final image = picture.toImageSync(12, 4);
        picture.dispose();
        try {
          final data = (await tester.runAsync(() => image.toByteData()))!;
          expect(data.getUint32(0), data.getUint32(32));
          expect(data.getUint8(0), inInclusiveRange(125, 210));
        } finally {
          image.dispose();
        }
      }
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(tester.getRect(sky), original);
    });
  }
}
