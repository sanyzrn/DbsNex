import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nex_ai/cloud.dart' show NexBriefStyle;
import 'package:nex_client/platform/nex_services.dart';
import 'package:nex_ui/nex_ui.dart';

import 'support/nex_harness.dart';

void main() {
  testWidgets('pinned tags paint an opaque header and two rounded corners', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final h = await NexTestHarness.create();
    addTearDown(h.dispose);
    await h.preferences.setShowTagRow(true);
    await h.preferences.setBriefStyle(NexBriefStyle.report);
    await h.preferences.setShowDaySummary(true);
    final tagged = (await h.services.captureText('Tagged note'))!;
    await h.services.addTag(noteId: tagged.id, name: 'Work');
    for (var i = 0; i < 16; i++) {
      await h.services.captureText('Scroll note $i');
    }
    await h.services.refreshTimeline();
    await tester.pumpWidget(h.app());
    await tester.pumpAndSettle();

    final backing = find.byKey(const ValueKey('filter-header-background'));
    final edge = find.byKey(const ValueKey('pinned-tag-edge'));
    final scroll = tester
        .widget<CustomScrollView>(find.byType(CustomScrollView).first)
        .controller!;
    BoxDecoration decoration() =>
        tester.widget<DecoratedBox>(backing).decoration as BoxDecoration;

    expect(decoration().color, isNull);
    expect(decoration().gradient, isNull);
    expect(edge, findsNothing);
    scroll.jumpTo(500);
    await tester.pumpAndSettle();

    final frame = find.byKey(const ValueKey('timeline-viewport-frame'));
    final clipFinder = find
        .descendant(of: frame, matching: find.byType(ClipPath))
        .first;
    final size = tester.getSize(clipFinder);
    Path viewportClip() => tester
        .widget<ClipPath>(clipFinder)
        .clipper!
        .getClip(tester.getSize(clipFinder));
    // The tags occupy both outer shoulders when pinned. Only the edge
    // below the tags should follow the cards, not the top of the tags.
    for (final x in [NexSpacing.md + 1, size.width - NexSpacing.md - 1]) {
      expect(viewportClip().contains(Offset(x, 6)), isTrue);
      expect(viewportClip().contains(Offset(x, size.height - 2)), isFalse);
    }

    final surface = Theme.of(tester.element(backing)).colorScheme.surface;
    expect(decoration().color, surface);
    expect(decoration().gradient, isNull);
    expect(edge, findsOneWidget);
    expect(tester.getRect(edge).top, tester.getRect(backing).bottom);
    const height = NexRadius.lg + NexRadius.xs;
    expect(tester.getSize(edge).height, height);
    expect(tester.widget<CustomPaint>(edge).painter, isNotNull);
    expect(
      find.ancestor(of: edge, matching: find.byType(IgnorePointer)),
      findsWidgets,
    );
    await tester.runAsync(() async {
      final painter = tester.widget<CustomPaint>(edge).painter!;
      final recorder = ui.PictureRecorder();
      painter.paint(Canvas(recorder), const Size(100, height));
      final picture = recorder.endRecording();
      final image = await picture.toImage(100, height.toInt());
      try {
        final bytes = (await image.toByteData(
          format: ui.ImageByteFormat.rawRgba,
        ))!;
        int alpha(int x, int y) => bytes.getUint8((y * 100 + x) * 4 + 3);
        expect(alpha(1, 1), 255);
        expect(alpha(98, 1), 255);
        expect(alpha(50, 1), 0);
        expect(alpha(NexSpacing.md.toInt() + 1, 1), 255);
        expect(alpha(NexSpacing.md.toInt() + 1, height.toInt() - 2), 0);
      } finally {
        image.dispose();
        picture.dispose();
      }
    });

    scroll.jumpTo(0);
    await tester.pumpAndSettle();
    expect(decoration().color, isNull);
    expect(edge, findsNothing);

    await h.preferences.setShowTagRow(false);
    await tester.pumpAndSettle();
    scroll.jumpTo(500);
    await tester.pumpAndSettle();
    expect(
      viewportClip().contains(const Offset(NexSpacing.md + 1, 6)),
      isFalse,
    );
    expect(edge, findsNothing);
    expect(tester.takeException(), isNull);
  });
}
