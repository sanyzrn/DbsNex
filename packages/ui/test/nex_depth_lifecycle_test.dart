import 'dart:async';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nex_ui/widgets/nex_note_depth.dart';

void main() {
  testWidgets('a stationary follower cannot keep the blur refreshing at idle', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1080, 2340);
    tester.view.devicePixelRatio = 2.75;
    addTearDown(tester.view.reset);
    final link = LayerLink();
    final key = GlobalKey<NexNoteDepthSurfaceState>();
    await tester.pumpWidget(
      MaterialApp(
        home: NexNoteDepthSurface(
          key: key,
          child: Stack(
            children: [
              CompositedTransformTarget(
                link: link,
                child: const SizedBox.expand(),
              ),
              CompositedTransformFollower(
                link: link,
                child: const Text('Anchor'),
              ),
            ],
          ),
        ),
      ),
    );
    final live = <ui.Image>{};
    var peak = 0;
    final create = ui.Image.onCreate;
    final dispose = ui.Image.onDispose;
    ui.Image.onCreate = (image) {
      create?.call(image);
      if (image.width >= 393 && image.height >= 851) {
        live.add(image);
        if (live.length > peak) peak = live.length;
      }
    };
    ui.Image.onDispose = (image) {
      live.remove(image);
      dispose?.call(image);
    };
    addTearDown(() {
      ui.Image.onCreate = create;
      ui.Image.onDispose = dispose;
    });
    final route = PageRouteBuilder<void>(
      opaque: false,
      pageBuilder: (_, _, _) => const SizedBox.shrink(),
    );
    final nav = Navigator.of(key.currentContext!);
    unawaited(nav.push(route));
    final state = key.currentState!;
    state.follow(route);
    await tester.pump();
    expect(peak, 0, reason: 'no snapshot on the opening frame');
    await tester.pump(const Duration(microseconds: 8333));
    expect(peak, 2, reason: 'raw and filtered image on the second frame');
    expect(live, hasLength(1));
    expect(live.single.width, 393);
    expect(live.single.height, 851);
    await tester.pumpAndSettle(const Duration(microseconds: 8333));
    expect(state.debugBlurCaptureCount, 1);
    for (var i = 0; i < 3; i++) {
      await tester.binding.delayed(const Duration(milliseconds: 150));
      if (tester.binding.hasScheduledFrame) await tester.pumpAndSettle();
    }
    expect(live, hasLength(1));
    expect(state.debugBlurCaptureCount, lessThanOrEqualTo(2));
    expect(
      peak,
      lessThanOrEqualTo(3),
      reason: 'only the old image can overlap a refresh',
    );
    expect(tester.binding.hasScheduledFrame, isFalse);
    nav.pop();
    await tester.pumpAndSettle();
    expect(live, isEmpty);
  });
  for (final gradual in [true, false]) {
    testWidgets('live blur uses the chosen radius, gradual=$gradual', (
      tester,
    ) async {
      final key = GlobalKey<NexNoteDepthSurfaceState>();
      await tester.pumpWidget(
        MaterialApp(
          home: NexNoteDepthSurface(
            key: key,
            child: const ColoredBox(color: Colors.white),
          ),
        ),
      );
      final route = PageRouteBuilder<void>(
        opaque: false,
        pageBuilder: (_, _, _) => const SizedBox.shrink(),
      );
      final nav = Navigator.of(key.currentContext!);
      unawaited(nav.push(route));
      final state = key.currentState!;
      state.follow(
        route,
        depth: false,
        liveBlur: true,
        gradualBlur: gradual,
        blurSigma: 4.0,
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      final finder = find.byKey(const ValueKey('note-depth-blur'));
      final full = ui.ImageFilter.blur(
        sigmaX: 4,
        sigmaY: 4,
        tileMode: ui.TileMode.clamp,
      ).toString();
      final partial = tester.widget<BackdropFilter>(finder).filter.toString();
      if (gradual) {
        expect(partial, isNot(full));
      } else {
        expect(partial, full);
      }
      await tester.pumpAndSettle();
      expect(tester.widget<BackdropFilter>(finder).filter.toString(), full);
      expect(state.debugBlurCaptureCount, 0);
      expect(state.debugHasCachedBlur, isFalse);
      nav.pop();
      await tester.pumpAndSettle();
      expect(finder, findsNothing);
      expect(state.debugBlurCaptureCount, 0);
      expect(tester.takeException(), isNull);
    });
  }
}
