import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nex_ui/nex_ui.dart';

void main() {
  for (final direction in TextDirection.values) {
    testWidgets(
      'stationary backdrop through push, pop and back-swipe ($direction)',
      (tester) async {
        const ink = Color(0xffe40057);
        final ltr = direction == TextDirection.ltr;
        final backdrop = GlobalKey();
        final navigator = GlobalKey<NavigatorState>();
        final paintLowerPage = ValueNotifier(false);
        const lowerKey = ValueKey('lower ink');
        const upperKey = ValueKey('upper page');
        addTearDown(paintLowerPage.dispose);

        await tester.pumpWidget(
          MaterialApp(
            navigatorKey: navigator,
            theme: nexLightTheme(liquidGlass: true),
            builder: (context, child) => Directionality(
              textDirection: direction,
              child: RepaintBoundary(
                key: backdrop,
                child: NexAppBackground(
                  pattern: ltr
                      ? NexBackgroundPattern.aurora
                      : NexBackgroundPattern.plain,
                  texture: ltr ? NexThemeTexture.none : NexThemeTexture.circuit,
                  child: child!,
                ),
              ),
            ),
            home: const Scaffold(body: SizedBox.expand()),
          ),
        );

        void push(Widget body) {
          navigator.currentState!.push(
            NexPageRoute<void>(builder: (_) => Scaffold(body: body)),
          );
        }

        push(
          ValueListenableBuilder(
            valueListenable: paintLowerPage,
            builder: (_, paint, _) => Stack(
              fit: StackFit.expand,
              children: [
                if (paint)
                  const Positioned(
                    top: 480,
                    height: 40,
                    left: 0,
                    right: 0,
                    child: ColoredBox(key: lowerKey, color: ink),
                  ),
              ],
            ),
          ),
        );
        await tester.pumpAndSettle();

        Future<ByteData> frame() async {
          final boundary =
              backdrop.currentContext!.findRenderObject()!
                  as RenderRepaintBoundary;
          final bytes = await tester.runAsync(() async {
            final image = await boundary.toImage();
            try {
              return await image.toByteData(format: ui.ImageByteFormat.rawRgba);
            } finally {
              image.dispose();
            }
          });
          return bytes!;
        }

        int pixel(ByteData image, int x, int y) =>
            image.getUint32((y * 800 + x) * 4);

        final baseline = await frame();
        final overlap = ltr ? 690 : 133;
        final rows = [for (var y = 480; y < 590; y++) y];
        expect(
          {for (final y in rows) pixel(baseline, overlap, y)}.length,
          greaterThan(1),
          reason: 'the sample crosses visible backdrop detail',
        );

        Rect upperBounds() => tester.getRect(find.byKey(upperKey));

        Future<void> pumpIntoSlide() async {
          await tester.pump();
          for (var i = 0; i < 30; i++) {
            await tester.pump(const Duration(milliseconds: 10));
            final bounds = upperBounds();
            final travel = ltr ? bounds.left : 800 - bounds.right;
            if (travel >= 85 && travel <= 465) return;
          }
          fail('The upper page never crossed the middle of the screen.');
        }

        Future<void> expectMovingFrame() async {
          final upper = upperBounds();
          expect(upper.contains(Offset(overlap.toDouble(), 500)), isTrue);
          final current = await frame();
          for (final y in rows) {
            expect(
              pixel(current, overlap, y),
              pixel(baseline, overlap, y),
              reason: 'the moving page covers older content with the backdrop',
            );
          }
          final lowerBounds = tester.getRect(
            find.byKey(lowerKey, skipOffstage: false),
          );
          final left = ltr ? lowerBounds.left.clamp(0, 800) : upper.right;
          final right = ltr ? upper.left : lowerBounds.right.clamp(0, 800);
          expect(right - left, greaterThan(20));
          final lower = pixel(current, ((left + right) / 2).round(), 500);
          // Cupertino's edge shadow can dim the lower page during a slide.
          expect(lower >> 24, greaterThan(190));
          expect((lower >> 16) & 0xff, lessThan(10));
          expect((lower >> 8) & 0xff, greaterThan(65));
        }

        paintLowerPage.value = true;
        await tester.pump();
        push(const SizedBox.expand(key: upperKey));
        await pumpIntoSlide();
        await expectMovingFrame();
        await tester.pumpAndSettle();
        expect(
          pixel(await frame(), overlap, 500),
          pixel(baseline, overlap, 500),
        );

        navigator.currentState!.pop();
        await pumpIntoSlide();
        await expectMovingFrame();
        await tester.pumpAndSettle();
        expect(pixel(await frame(), overlap, 500), 0xe40057ff);

        push(const SizedBox.expand(key: upperKey));
        await tester.pumpAndSettle();
        final gesture = await tester.startGesture(const Offset(400, 320));
        await gesture.moveBy(Offset(ltr ? 180 : -180, 0));
        await tester.pump();
        await expectMovingFrame();
        await gesture.cancel();
        await tester.pumpAndSettle();
        expect(
          pixel(await frame(), overlap, 500),
          pixel(baseline, overlap, 500),
        );

        final back = await tester.startGesture(const Offset(400, 320));
        await back.moveBy(Offset(ltr ? 360 : -360, 0));
        await tester.pump();
        await expectMovingFrame();
        await back.up();
        await tester.pumpAndSettle();
        expect(pixel(await frame(), overlap, 500), 0xe40057ff);
      },
    );
  }

  for (final pattern in [
    NexBackgroundPattern.plain,
    NexBackgroundPattern.aurora,
  ]) {
    testWidgets(
      'destination page child does not repaint per frame during slide ($pattern)',
      (tester) async {
        final navigator = GlobalKey<NavigatorState>();
        var childPaints = 0;

        await tester.pumpWidget(
          MaterialApp(
            navigatorKey: navigator,
            theme: nexLightTheme(),
            builder: (context, child) =>
                NexAppBackground(pattern: pattern, child: child!),
            home: const Scaffold(body: SizedBox.expand()),
          ),
        );
        await tester.pumpAndSettle();

        navigator.currentState!.push(
          NexPageRoute<void>(
            builder: (_) => Scaffold(
              body: CustomPaint(
                painter: _PaintCounter(() => childPaints++),
                child: const SizedBox.expand(),
              ),
            ),
          ),
        );
        await tester.pump();
        for (var i = 0; i < 20; i++) {
          await tester.pump(const Duration(milliseconds: 16));
        }
        await tester.pumpAndSettle();
        expect(childPaints, 1);

        navigator.currentState!.pop();
        await tester.pump();
        for (var i = 0; i < 20; i++) {
          await tester.pump(const Duration(milliseconds: 16));
        }
        await tester.pumpAndSettle();
        expect(childPaints, 1);
      },
    );
  }
}

class _PaintCounter extends CustomPainter {
  _PaintCounter(this.onPaint);
  final VoidCallback onPaint;

  @override
  void paint(Canvas canvas, Size size) => onPaint();

  @override
  bool shouldRepaint(covariant _PaintCounter oldDelegate) => false;
}
