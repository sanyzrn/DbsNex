import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nex_ai/cloud.dart' show NexBriefStyle;
import 'package:nex_client/platform/nex_services.dart';
import 'package:nex_ui/nex_ui.dart';

import 'support/nex_harness.dart';

void main() {
  testWidgets('one fixed Home viewport contains recap and grid reflows', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 840);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final h = await NexTestHarness.create(
      preferences: {'appearance.timeline_grid': true},
    );
    addTearDown(h.dispose);
    await h.preferences.setShowGreeting(false);
    await h.preferences.setShowDaySummary(true);
    await h.preferences.setBriefStyle(NexBriefStyle.report);
    for (var i = 0; i < 10; i++) {
      await h.services.captureText('Card $i');
    }
    final note = (await h.services.captureText('Pin me'))!;
    await tester.pumpWidget(h.app());
    await tester.pumpAndSettle();

    final frame = find.byKey(const ValueKey('timeline-viewport-frame'));
    final clip = tester.widget<ClipRRect>(frame);
    expect(clip.clipper, isNull);
    expect(
      clip.borderRadius,
      const BorderRadius.all(Radius.circular(NexRadius.xl)),
    );
    final bounds = tester.getRect(frame);
    final recap = find.byKey(const ValueKey('timeline-recap-surface'));
    final tile = find.byKey(ValueKey('grid-${note.id}'));
    final viewport = find.byType(CustomScrollView);
    final bar = find.byType(NexAppBar);
    for (final content in [recap, tile, viewport]) {
      expect(find.descendant(of: frame, matching: content), findsOneWidget);
    }
    expect(find.descendant(of: frame, matching: bar), findsNothing);

    final scroll = tester.widget<CustomScrollView>(viewport).controller!;
    final initialOffset = scroll.offset;
    expect(await h.services.pinNote(note.id), isTrue);
    await h.services.refreshTimeline();
    await tester.pumpAndSettle();
    expect(tile, findsOneWidget);
    await h.services.unpinNote(note.id);
    await h.services.refreshTimeline();
    await tester.pumpAndSettle();
    expect(tile, findsOneWidget);
    expect(scroll.offset, initialOffset);
    expect(tester.getRect(frame), bounds);

    final recapTop = tester.getTopLeft(recap).dy;
    scroll.jumpTo(42);
    await tester.pumpAndSettle();
    expect(tester.getTopLeft(recap).dy, lessThan(recapTop));
    expect(tester.getRect(frame), bounds);
    expect(tester.takeException(), isNull);
  });
}
