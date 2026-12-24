import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nex_client/l10n/app_localizations.dart';
import 'package:nex_client/widgets/capture_sheet.dart';
import 'package:nex_ui/nex_ui.dart';

import 'support/nex_harness.dart';

void main() {
  late NexTestHarness harness;
  final marker = find.byKey(const ValueKey('capture-kind-marker'));

  setUp(() async {
    harness = await NexTestHarness.create(name: 'nex_capture_kind_capsule_');
  });
  tearDown(() async => harness.dispose());

  Future<void> open(
    WidgetTester tester, {
    String language = 'en',
    double width = 640,
    double scale = 1,
    bool reduceMotion = false,
  }) async {
    tester.view.physicalSize = Size(width, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        locale: Locale(language),
        theme: nexLightTheme(),
        supportedLocales: AppLocalizations.supportedLocales,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(
            textScaler: TextScaler.linear(scale),
            disableAnimations: reduceMotion,
          ),
          child: child!,
        ),
        home: Scaffold(
          body: Align(
            alignment: Alignment.bottomCenter,
            child: CaptureSheet(
              services: harness.services,
              preferences: harness.preferences,
              onCamera: () {},
              onGallery: () {},
              onFile: () {},
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  /// The isolated marker paints one translucent capsule. Its visible bounds
  /// reveal actual animation geometry, not just configured tween values.
  Future<Rect> bounds(WidgetTester tester) async {
    final boundary = tester.renderObject<RenderRepaintBoundary>(marker);
    return (await tester.runAsync(() async {
      final image = await boundary.toImage();
      try {
        final bytes = (await image.toByteData(
          format: ui.ImageByteFormat.rawRgba,
        ))!;
        var left = image.width;
        var top = image.height;
        var right = -1;
        var bottom = -1;
        for (var y = 0; y < image.height; y++) {
          for (var x = 0; x < image.width; x++) {
            if (bytes.getUint8((y * image.width + x) * 4 + 3) < 20) continue;
            if (x < left) left = x;
            if (x > right) right = x;
            if (y < top) top = y;
            if (y > bottom) bottom = y;
          }
        }
        expect(right, greaterThanOrEqualTo(left));
        return Rect.fromLTRB(
          left.toDouble(),
          top.toDouble(),
          (right + 1).toDouble(),
          (bottom + 1).toDouble(),
        );
      } finally {
        image.dispose();
      }
    }))!;
  }

  for (final language in ['en', 'fa']) {
    testWidgets('capsule stretches without moving labels ($language)', (
      tester,
    ) async {
      await open(tester, language: language);
      final l = AppLocalizations.of(tester.element(find.byType(CaptureSheet)));
      final labels = [l.captureKindNote, l.checklist, l.link, l.code];
      final rects = [
        for (final label in labels) tester.getRect(find.text(label)),
      ];
      final from = await bounds(tester);
      await tester.tap(find.text(l.link));
      await tester.pump();
      await tester.pump(NexMotion.pop ~/ 2);
      final middle = await bounds(tester);
      expect([
        for (final label in labels) tester.getRect(find.text(label)),
      ], rects);
      await tester.pumpAndSettle();
      final to = await bounds(tester);
      expect(middle.width, greaterThan((from.width + to.width) / 2));
      if (language == 'fa') {
        expect(middle.center.dx, lessThan(from.center.dx));
        expect(middle.center.dx, greaterThan(to.center.dx));
      } else {
        expect(middle.center.dx, greaterThan(from.center.dx));
        expect(middle.center.dx, lessThan(to.center.dx));
      }
      expect(
        to.contains(
          tester.getCenter(find.text(l.link)) - tester.getTopLeft(marker),
        ),
        isTrue,
      );
    });
  }

  testWidgets('wrapped large text and reduced motion land on the target', (
    tester,
  ) async {
    await open(
      tester,
      language: 'fa',
      width: 320,
      scale: 1.5,
      reduceMotion: true,
    );
    final l = AppLocalizations.of(tester.element(find.byType(CaptureSheet)));
    final from = await bounds(tester);
    final target = find.text(l.code);
    await tester.tap(target);
    await tester.pump();
    final selected = await bounds(tester);
    expect(selected, isNot(from));
    expect(
      selected.contains(tester.getCenter(target) - tester.getTopLeft(marker)),
      isTrue,
    );
    expect(tester.takeException(), isNull);
  });
}
