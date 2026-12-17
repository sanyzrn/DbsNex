import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nex_ui/nex_ui.dart';
import 'package:nex_ui/widgets/nex_route_background.dart';

/// The Cupertino back gesture only listens inside a 20-pixel strip at the
/// leading edge — the corner of a large phone a thumb has to stretch for, and
/// the same corner the back arrow already occupies. This is the gesture with
/// the rest of the page added to it.
void main() {
  Future<void> pushSecond(
    WidgetTester tester, {
    TextDirection direction = TextDirection.ltr,
    bool swipeBackEnabled = true,
    double bottomGestureInset = 0,
    Widget? body,
  }) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: nexLightTheme(),
        // Above the Navigator, so the transition itself sees it — the page
        // slides the way the language runs, and so does the gesture.
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(
            systemGestureInsets: EdgeInsets.only(bottom: bottomGestureInset),
          ),
          child: Directionality(textDirection: direction, child: child!),
        ),
        home: Builder(
          builder: (context) => Scaffold(
            body: Center(
              child: ElevatedButton(
                onPressed: () => Navigator.of(context).push(
                  NexPageRoute<void>(
                    swipeBackEnabled: swipeBackEnabled,
                    builder: (_) => Scaffold(
                      appBar: AppBar(title: const Text('second')),
                      body: body ?? const Center(child: Text('second body')),
                    ),
                  ),
                ),
                child: const Text('go'),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('go'));
    await tester.pumpAndSettle();
    expect(
      find.text('second body'),
      body == null ? findsOneWidget : findsNothing,
    );
  }

  for (final inset in [0.0, 30.0]) {
    testWidgets('the system Home strip is not scrollable ($inset)', (
      tester,
    ) async {
      final controller = ScrollController();
      addTearDown(controller.dispose);
      await pushSecond(
        tester,
        direction: TextDirection.rtl,
        bottomGestureInset: inset,
        body: ListView(
          controller: controller,
          children: const [SizedBox(height: 1800)],
        ),
      );
      final list = find.byType(ListView);
      final bounds = tester.getRect(list);

      await tester.dragFrom(
        bounds.bottomCenter - const Offset(0, 10),
        const Offset(0, -180),
      );
      await tester.pumpAndSettle();
      if (inset == 0) {
        expect(controller.offset, greaterThan(0));
      } else {
        expect(controller.offset, 0);
      }

      final before = controller.offset;
      await tester.dragFrom(
        bounds.bottomCenter - const Offset(0, 40),
        const Offset(0, -180),
      );
      await tester.pumpAndSettle();
      expect(controller.offset, greaterThan(before));
    });
  }

  testWidgets('a drag from the middle of the page goes back', (tester) async {
    await pushSecond(tester);

    // Nowhere near the edge: this is the drag the Cupertino recogniser
    // declines to see.
    await tester.fling(find.text('second body'), const Offset(300, 0), 1200);
    await tester.pumpAndSettle();

    expect(find.text('second'), findsNothing);
    expect(find.text('go'), findsOneWidget);
  });

  testWidgets('a route can reserve horizontal drags for its content', (
    tester,
  ) async {
    await pushSecond(tester, swipeBackEnabled: false);

    await tester.fling(find.text('second body'), const Offset(350, 0), 1200);
    await tester.pumpAndSettle();
    expect(find.text('second body'), findsOneWidget);

    await tester.fling(find.text('second body'), const Offset(-350, 0), 1200);
    await tester.pumpAndSettle();
    expect(find.text('second body'), findsOneWidget);
  });

  testWidgets('a drag reveals the previous page behind it', (tester) async {
    await pushSecond(tester);

    final gesture = await tester.startGesture(
      tester.getCenter(find.text('second body')),
    );
    await gesture.moveBy(const Offset(180, 0));
    await tester.pump();

    expect(find.text('go'), findsOneWidget);
    expect(tester.getCenter(find.text('go')).dx, 400);
    expect(tester.getCenter(find.text('second body')).dx, greaterThan(400));

    await gesture.up();
    await tester.pumpAndSettle();
  });

  testWidgets('a patterned backdrop stays fixed on push, Back and drag', (
    tester,
  ) async {
    final boundary = GlobalKey();
    final navigator = GlobalKey<NavigatorState>();
    const painter = _StripeBackdrop();
    await tester.pumpWidget(
      MaterialApp(
        navigatorKey: navigator,
        builder: (_, child) => RepaintBoundary(
          key: boundary,
          child: Builder(
            builder: (context) => CustomPaint(
              painter: painter,
              child: NexRouteBackground(
                anchor: context,
                base: Colors.white,
                painter: painter,
                child: child!,
              ),
            ),
          ),
        ),
        home: const Scaffold(backgroundColor: Colors.transparent),
      ),
    );
    Future<List<int>?> samples() => tester.runAsync(() async {
      final box =
          boundary.currentContext!.findRenderObject()! as RenderRepaintBoundary;
      final image = await box.toImage();
      try {
        final bytes = (await image.toByteData(
          format: ui.ImageByteFormat.rawRgba,
        ))!;
        return [
          for (final x in [42, 63, 602, 623])
            bytes.getUint32((50 * image.width + x) * 4),
        ];
      } finally {
        image.dispose();
      }
    });

    final baseline = await samples();
    expect(baseline, isNotNull);
    expect(baseline!.toSet(), hasLength(2));
    navigator.currentState!.push(
      NexPageRoute<void>(
        builder: (_) => const Scaffold(backgroundColor: Colors.transparent),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 155));
    expect(await samples(), baseline);
    await tester.pumpAndSettle();
    final drag = await tester.startGesture(const Offset(380, 250));
    await drag.moveBy(const Offset(155, 0));
    await tester.pump();
    expect(await samples(), baseline);
    await drag.cancel();
    await tester.pumpAndSettle();
    navigator.currentState!.pop();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 105));
    expect(await samples(), baseline);
    await tester.pumpAndSettle();
  });

  /// The colour the moving page is painting itself with, or null when it is
  /// letting whatever is behind it through.
  Color? pageSurface(WidgetTester tester) => tester
      .widgetList<ColoredBox>(
        find.descendant(
          of: find.byType(Transform),
          matching: find.byType(ColoredBox),
        ),
      )
      .map((box) => box.color)
      .where((color) => color.a > 0)
      .firstOrNull;

  testWidgets('the page is opaque from the first frame of the gesture', (
    tester,
  ) async {
    await pushSecond(tester);
    expect(pageSurface(tester), isNull, reason: 'at rest it should be clear');

    // `revealPrevious` runs as the gesture is recognised, so the page below
    // starts painting before this one has travelled a single pixel. Keying the
    // surface off distance meant these frames showed both pages at once — the
    // brief flicker at the start of every swipe.
    final gesture = await tester.startGesture(
      tester.getCenter(find.text('second body')),
    );
    await tester.pump();
    expect(pageSurface(tester), isNotNull);

    await gesture.up();
    await tester.pumpAndSettle();
  });

  testWidgets('a drag the wrong way keeps its surface too', (tester) async {
    await pushSecond(tester);

    // Dragging away from back clamps the travel to zero and leaves it there,
    // so the whole gesture ran with the page see-through and the one below
    // showing through it — the same fault as the flicker, for longer.
    final gesture = await tester.startGesture(
      tester.getCenter(find.text('second body')),
    );
    await gesture.moveBy(const Offset(-160, 0));
    await tester.pump();

    expect(tester.getCenter(find.text('second body')).dx, 400);
    expect(pageSurface(tester), isNotNull);

    await gesture.up();
    await tester.pumpAndSettle();

    // And it lets go again once everything is back at rest, or the chosen
    // background would be hidden behind every page for good.
    expect(pageSurface(tester), isNull);
  });

  testWidgets('under RTL, back is the other way', (tester) async {
    await pushSecond(tester, direction: TextDirection.rtl);

    // Dragging the LTR way must not pop: in Persian the page arrived from the
    // left, so it leaves to the left.
    await tester.fling(find.text('second body'), const Offset(300, 0), 1200);
    await tester.pumpAndSettle();
    expect(find.text('second'), findsOneWidget);

    await tester.fling(find.text('second body'), const Offset(-300, 0), 1200);
    await tester.pumpAndSettle();
    expect(find.text('second'), findsNothing);
  });

  testWidgets('a short drag settles back instead of popping', (tester) async {
    await pushSecond(tester);

    final start = tester.getCenter(find.text('second body'));
    final gesture = await tester.startGesture(start);
    // Slowly, and well under a third of the width, so neither the distance
    // nor the velocity counts.
    for (var i = 0; i < 8; i++) {
      await gesture.moveBy(const Offset(6, 0));
      await tester.pump(const Duration(milliseconds: 40));
    }
    await gesture.up();
    await tester.pumpAndSettle();

    expect(find.text('second'), findsOneWidget);
    // And it is back where it started, not left sitting 48 pixels over.
    expect(
      tester.getCenter(find.text('second body')).dx,
      closeTo(start.dx, 0.5),
    );
  });

  testWidgets('something scrollable inside the page keeps its own drag', (
    tester,
  ) async {
    await pushSecond(
      tester,
      body: SizedBox(
        height: 80,
        child: ListView(
          scrollDirection: Axis.horizontal,
          children: [
            for (var i = 0; i < 30; i++)
              SizedBox(width: 100, child: Center(child: Text('chip $i'))),
          ],
        ),
      ),
    );

    await tester.fling(find.text('chip 1'), const Offset(300, 0), 1200);
    await tester.pumpAndSettle();

    // The row of chips won the arena, so the page is still here.
    expect(find.text('second'), findsOneWidget);
  });

  testWidgets('a route that refuses to pop keeps its gesture', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: nexLightTheme(),
        home: Builder(
          builder: (context) => Scaffold(
            body: Center(
              child: ElevatedButton(
                onPressed: () => Navigator.of(context).push(
                  NexPageRoute<void>(
                    builder: (_) => const PopScope(
                      // What a form guarding unsaved work does.
                      canPop: false,
                      child: Scaffold(body: Center(child: Text('guarded'))),
                    ),
                  ),
                ),
                child: const Text('go'),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('go'));
    await tester.pumpAndSettle();

    final before = tester.getCenter(find.text('guarded'));
    await tester.fling(find.text('guarded'), const Offset(300, 0), 1200);
    await tester.pumpAndSettle();

    // Still here, and — the part that was broken — back where it started
    // rather than left translated 300 pixels over with the gesture latched
    // off for the rest of the route's life.
    expect(find.text('guarded'), findsOneWidget);
    expect(tester.getCenter(find.text('guarded')).dx, closeTo(before.dx, 0.5));

    // And it still answers, which is what "latched off" would have broken.
    await tester.fling(find.text('guarded'), const Offset(300, 0), 1200);
    await tester.pumpAndSettle();
    expect(tester.getCenter(find.text('guarded')).dx, closeTo(before.dx, 0.5));
  });
}

class _StripeBackdrop extends CustomPainter {
  const _StripeBackdrop();

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawColor(Colors.white, BlendMode.src);
    final ink = Paint()..color = Colors.blue;
    for (var x = 37.0; x < size.width; x += 80) {
      canvas.drawRect(Rect.fromLTWH(x, 0, 20, size.height), ink);
    }
  }

  @override
  bool shouldRepaint(_StripeBackdrop oldDelegate) => false;
}
