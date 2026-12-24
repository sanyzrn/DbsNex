import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nex_client/platform/landscape_options.dart';
import 'package:nex_client/platform/nex_services.dart';
import 'package:nex_client/screens/settings_sheet.dart';
import 'package:nex_ui/nex_ui.dart';

import 'support/nex_harness.dart';

void main() {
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
