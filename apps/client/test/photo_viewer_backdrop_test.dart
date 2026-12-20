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

  for (final gallery in [false, true]) {
    testWidgets(
      '${gallery ? 'gallery' : 'single photo'} reveals the actual route only while dragging',
      (tester) async {
        final root = GlobalKey();
        final navigator = GlobalKey<NavigatorState>();
        await tester.pumpWidget(
          RepaintBoundary(
            key: root,
            child: MaterialApp(
              navigatorKey: navigator,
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
        final route = NexPageRoute<void>(
          swipeBackEnabled: false,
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

        final short = await tester.startGesture(const Offset(360, 250));
        await short.moveBy(const Offset(0, 40));
        await short.moveBy(const Offset(0, 25));
        await tester.pump();
        expect(route.opaque, isFalse);
        expect(await topPixel(), underlay);

        // A slow release below the threshold cancels the gesture.
        await tester.pump(const Duration(milliseconds: 350));
        await short.up();
        await tester.pumpAndSettle();
        expect(route.opaque, isTrue);
        expect(await topPixel(), Colors.black);
        expect(navigator.currentState!.canPop(), isTrue);

        final dismissal = await tester.startGesture(const Offset(360, 250));
        await dismissal.moveBy(const Offset(0, 45));
        await dismissal.moveBy(const Offset(0, 160));
        await tester.pump();
        expect(await topPixel(), underlay);
        await dismissal.up();
        await tester.pumpAndSettle();
        expect(navigator.currentState!.canPop(), isFalse);
        expect(find.byKey(surfaceKey), findsOneWidget);
        expect(await topPixel(), underlay);
      },
    );
  }
}
