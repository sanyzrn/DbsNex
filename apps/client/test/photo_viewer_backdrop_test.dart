import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nex_client/l10n/app_localizations.dart';
import 'package:nex_client/widgets/photo_viewer.dart';
import 'package:nex_ui/nex_ui.dart';

void main() {
  const underlay = Color(0xFF287A53);
  const surfaceKey = ValueKey('visible-background');
  const photo = 'assets/branding/text_logo_light.png';

  for (final reduced in [false, true]) {
    testWidgets('photo opens and arrow returns in place (reduced=$reduced)', (
      tester,
    ) async {
      tester.binding.platformDispatcher.accessibilityFeaturesTestValue =
          FakeAccessibilityFeatures(disableAnimations: reduced);
      addTearDown(
        tester.binding.platformDispatcher.clearAccessibilityFeaturesTestValue,
      );
      final navigator = GlobalKey<NavigatorState>();
      await tester.pumpWidget(
        MaterialApp(
          navigatorKey: navigator,
          home: const Scaffold(body: SizedBox.expand(key: surfaceKey)),
        ),
      );
      final page = NexPhotoRoute(builder: (_) => NexPhotoViewer.file(photo));
      navigator.currentState!.push(page);
      await tester.pump();
      final viewer = find.byType(NexPhotoViewer);
      void expectFade() {
        expect(tester.getTopLeft(viewer), Offset.zero);
        expect(tester.getTopLeft(find.byKey(surfaceKey)), Offset.zero);
        final fades = find.ancestor(
          of: viewer,
          matching: find.byType(FadeTransition),
        );
        expect(
          tester
              .widgetList<FadeTransition>(fades)
              .any((fade) => fade.opacity.value > 0 && fade.opacity.value < 1),
          isTrue,
        );
      }

      if (!reduced) {
        await tester.pump(NexMotion.enter ~/ 2);
        expectFade();
      } else {
        expect(page.animation!.isCompleted, isTrue);
      }
      await tester.pumpAndSettle();
      expect(find.byType(NexBottomGestureShield), findsOneWidget);
      await tester.tap(find.byType(BackButton));
      await tester.pump();
      if (!reduced) {
        await tester.pump(NexMotion.exit ~/ 2);
        expectFade();
      } else {
        expect(page.animation!.isDismissed, isTrue);
      }
      await tester.pumpAndSettle();
      expect(viewer, findsNothing);
      expect(find.byKey(surfaceKey), findsOneWidget);
    });
  }

  testWidgets('a quick swipe during the fade leaves from the release point', (
    tester,
  ) async {
    final navigator = GlobalKey<NavigatorState>();
    await tester.pumpWidget(
      MaterialApp(
        navigatorKey: navigator,
        home: const Scaffold(body: SizedBox.expand(key: surfaceKey)),
      ),
    );
    final route = NexPhotoRoute(builder: (_) => NexPhotoViewer.file(photo));
    navigator.currentState!.push(route);
    await tester.pump();
    await tester.pump(NexMotion.enter ~/ 2);
    final viewer = find.byType(InteractiveViewer);
    final swipe = await tester.startGesture(const Offset(240, 150));
    await swipe.moveBy(const Offset(0, 50));
    await swipe.moveBy(const Offset(0, 150));
    await tester.pump();
    final released = tester.getTopLeft(viewer);
    expect(route.animation!.value, inExclusiveRange(0.0, 1.0));
    await swipe.up();
    await tester.pump();
    expect(tester.getTopLeft(viewer), released);
    await tester.pump(const Duration(milliseconds: 16));
    expect(tester.getTopLeft(viewer).dx, released.dx);
    expect(tester.getTopLeft(viewer).dy, greaterThan(released.dy));
    await tester.pumpAndSettle();
    expect(viewer, findsNothing);
    expect(find.byKey(surfaceKey), findsOneWidget);
  });

  for (final gallery in [false, true]) {
    testWidgets(
      '${gallery ? 'gallery' : 'single photo'} restores the backdrop and photo together on cancel',
      (tester) async {
        final root = GlobalKey();
        final navigator = GlobalKey<NavigatorState>();
        await tester.pumpWidget(
          RepaintBoundary(
            key: root,
            child: MaterialApp(
              navigatorKey: navigator,
              locale: Locale(gallery ? 'fa' : 'en'),
              localizationsDelegates: AppLocalizations.localizationsDelegates,
              supportedLocales: AppLocalizations.supportedLocales,
              home: const Scaffold(
                backgroundColor: underlay,
                body: SizedBox.expand(key: surfaceKey),
              ),
            ),
          ),
        );

        Future<Color> topPixel() async {
          final boundary =
              root.currentContext!.findRenderObject()! as RenderRepaintBoundary;
          final color = await tester.runAsync(() async {
            final image = boundary.toImageSync();
            try {
              final bytes = (await image.toByteData(
                format: ui.ImageByteFormat.rawRgba,
              ))!;
              final offset = (25 * image.width + 260) * 4;
              return Color.fromARGB(
                bytes.getUint8(offset + 3),
                bytes.getUint8(offset),
                bytes.getUint8(offset + 1),
                bytes.getUint8(offset + 2),
              );
            } finally {
              image.dispose();
            }
          });
          return color!;
        }

        final bytes = File(photo).readAsBytesSync();
        final route = NexPhotoRoute(
          builder: (_) => gallery
              ? const NexPhotoGallery(
                  photos: [NexGalleryPhoto(photo, caption: 'A photo')],
                )
              : NexPhotoViewer.memory(bytes),
        );
        navigator.currentState!.push(route);
        await tester.pumpAndSettle();
        expect(route.opaque, isTrue);
        expect(await topPixel(), Colors.black);

        double photoY() => tester.getTopLeft(find.byType(InteractiveViewer)).dy;
        final resting = photoY();
        final short = await tester.startGesture(const Offset(360, 250));
        await short.moveBy(const Offset(0, 25));
        await short.moveBy(const Offset(0, 15));
        await tester.pump();
        expect((await topPixel()).g, inExclusiveRange(0.0, underlay.g));
        await short.moveBy(const Offset(0, 40));
        await tester.pump();
        expect(route.opaque, isFalse);
        expect(await topPixel(), underlay);

        // A slow release below the threshold cancels the gesture.
        await tester.pump(const Duration(milliseconds: 350));
        final dragged = photoY();
        expect(dragged, greaterThan(resting));
        await short.up();
        await tester.pump();
        expect(photoY(), closeTo(dragged, .01));
        expect(await topPixel(), underlay);
        await tester.pump(const Duration(milliseconds: 90));
        expect(route.opaque, isFalse);
        expect(photoY(), inExclusiveRange(resting, dragged));
        final midway = await topPixel();
        expect(midway.g, inExclusiveRange(0.0, underlay.g));
        await tester.pump(const Duration(milliseconds: 90));
        expect(photoY(), closeTo(resting, .01));
        await tester.pumpAndSettle();
        expect(route.opaque, isTrue);
        expect(await topPixel(), Colors.black);
        expect(navigator.currentState!.canPop(), isTrue);

        tester.binding.platformDispatcher.accessibilityFeaturesTestValue =
            const FakeAccessibilityFeatures(disableAnimations: true);
        addTearDown(
          tester.binding.platformDispatcher.clearAccessibilityFeaturesTestValue,
        );
        await tester.pumpAndSettle();
        final reduced = await tester.startGesture(const Offset(360, 250));
        await reduced.moveBy(const Offset(0, 40));
        await reduced.moveBy(const Offset(0, 25));
        await tester.pump(const Duration(milliseconds: 350));
        expect(photoY(), greaterThan(resting));
        await reduced.up();
        await tester.pump();
        expect(photoY(), closeTo(resting, .01));
        expect(route.opaque, isTrue);
        expect(await topPixel(), Colors.black);
        tester.binding.platformDispatcher.clearAccessibilityFeaturesTestValue();
        await tester.pumpAndSettle();

        final dismissal = await tester.startGesture(const Offset(360, 250));
        await dismissal.moveBy(const Offset(0, 45));
        await dismissal.moveBy(const Offset(0, 160));
        await tester.pump();
        expect(await topPixel(), underlay);
        final released = tester.getTopLeft(find.byType(InteractiveViewer));
        await dismissal.up();
        await tester.pump();
        expect(tester.getTopLeft(find.byType(InteractiveViewer)), released);
        var lastY = released.dy;
        for (final ms in [16, 40, 56, 70]) {
          await tester.pump(Duration(milliseconds: ms));
          final position = tester.getTopLeft(find.byType(InteractiveViewer));
          expect(
            position.dx,
            closeTo(released.dx, .01),
            reason: 'release must not start a horizontal page transition',
          );
          expect(position.dy, greaterThan(lastY));
          lastY = position.dy;
          expect(
            await topPixel(),
            underlay,
            reason: 'the exposed page must stay visible through the exit',
          );
        }
        await tester.pumpAndSettle();
        expect(navigator.currentState!.canPop(), isFalse);
        expect(find.byKey(surfaceKey), findsOneWidget);
        expect(await topPixel(), underlay);
      },
    );
  }
}
