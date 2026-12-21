import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nex_client/platform/nex_services.dart';
import 'package:nex_client/screens/note_detail_sheet.dart';
import 'package:nex_client/widgets/nex_dialog.dart';
import 'package:nex_client/widgets/note_grid_card.dart';
import 'package:nex_ui/nex_ui.dart';

import 'support/nex_harness.dart';

void main() {
  testWidgets('only the immediately preceding sheet recedes', (tester) async {
    tester.view.physicalSize = const Size(412, 880);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        home: NexNoteDepthSurface(
          transformKey: const ValueKey('test-home-depth'),
          child: Scaffold(
            body: Builder(
              builder: (context) => TextButton(
                onPressed: () => nexShowSheet<void>(
                  context: context,
                  builder: (context) => TextButton(
                    onPressed: () => nexShowNoteDepthSheet<void>(
                      context: context,
                      builder: (_) =>
                          const SizedBox(height: 220, child: Text('A detail')),
                    ),
                    child: const Text('Open detail'),
                  ),
                ),
                child: const Text('Open parent'),
              ),
            ),
          ),
        ),
      ),
    );
    final home = find.byKey(const ValueKey('test-home-depth'));
    final parent = find.ancestor(
      of: find.text('Open detail'),
      matching: find.byKey(const ValueKey('note-depth-source')),
    );
    double scale(Finder finder) =>
        tester.widget<Transform>(finder).transform.entry(0, 0);

    await tester.tap(find.text('Open parent'));
    await tester.pumpAndSettle();
    expect(scale(home), 1);
    expect(scale(parent), 1);
    await tester.tap(find.text('Open detail'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 125));
    expect(scale(home), 1);
    expect(scale(parent), inExclusiveRange(.965, 1));
    await tester.pumpAndSettle();
    expect(scale(parent), closeTo(.965, .0001));
    final handle = find.byType(NexSheetHandle).last;
    final drag = await tester.startGesture(tester.getCenter(handle));
    await drag.moveBy(const Offset(0, 22));
    await drag.moveBy(const Offset(0, 10));
    await tester.pump();
    expect(scale(parent), inExclusiveRange(.965, 1));
    expect(scale(home), 1);
    await tester.pump(const Duration(milliseconds: 350));
    await drag.up();
    await tester.pumpAndSettle();
    expect(find.text('A detail'), findsOneWidget);
    expect(scale(parent), closeTo(.965, .0001));
    expect(scale(home), 1);
    Navigator.of(tester.element(find.text('A detail'))).pop();
    await tester.pumpAndSettle();
    expect(scale(parent), 1);
    expect(scale(home), 1);
  });

  for (final (reduce, grid) in [
    (false, false),
    (true, false),
    (false, true),
    (true, true),
  ]) {
    testWidgets('Home depth grid=$grid reduced=$reduce', (tester) async {
      tester.binding.platformDispatcher.accessibilityFeaturesTestValue =
          FakeAccessibilityFeatures(disableAnimations: reduce);
      addTearDown(
        tester.binding.platformDispatcher.clearAccessibilityFeaturesTestValue,
      );
      tester.view.physicalSize = const Size(412, 880);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final harness = await NexTestHarness.create(
        preferences: {'appearance.timeline_grid': grid},
      );
      addTearDown(harness.dispose);
      final note = (await harness.services.captureText('A quiet afternoon'))!;
      await harness.services.refreshTimeline();
      await tester.pumpWidget(harness.app());
      await tester.pumpAndSettle();

      final depth = find.byKey(const ValueKey('home-note-depth'));
      final card = find.byWidgetPredicate(
        (widget) => grid
            ? widget is NexNoteGridCard && widget.note.id == note.id
            : widget is NoteCard && widget.note.id == note.id,
      );
      final sheet = find.byType(NoteDetailSheet);
      double scale() => tester.widget<Transform>(depth).transform.entry(0, 0);
      double offset() => tester.widget<Transform>(depth).transform.entry(1, 3);
      final before = tester.getRect(card);
      expect(scale(), 1);
      await tester.tap(card);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 125));
      expect(
        find.ancestor(of: card, matching: find.byType(ImageFiltered)),
        findsNothing,
        reason: 'the moving Home surface must not filter the entire timeline',
      );
      if (!reduce) {
        expect(scale(), lessThan(1));
        expect(scale(), greaterThan(.965));
        // A change in the route's offset can reuse the detail display list.
        final boundary = tester.renderObject<RenderRepaintBoundary>(
          find.byKey(const ValueKey('note-detail-paint')),
        );
        final recorded = boundary.debugLayer!.firstChild;
        expect(recorded, isNotNull);
        final mid = scale();
        await tester.pump(const Duration(milliseconds: 24));
        expect(scale(), lessThan(mid));
        expect(boundary.debugLayer!.firstChild, same(recorded));
      } else {
        expect(scale(), 1);
      }
      await tester.pumpAndSettle();
      expect(sheet, findsOneWidget);
      expect(scale(), closeTo(reduce ? 1 : .965, .0001));
      expect(offset(), closeTo(reduce ? 0 : 6, .0001));
      expect(
        tester.getRect(sheet).width,
        closeTo(tester.getSize(depth).width, 40),
        reason: 'the detail sheet is not part of the transformed Home layer',
      );

      if (!reduce) {
        // The drag briefly starts returning Home to its normal size. On a
        // short slow drag the sheet settles back and Home recedes in sync.
        final handle = find.byType(NexSheetHandle);
        final gesture = await tester.startGesture(tester.getCenter(handle));
        await gesture.moveBy(const Offset(0, 36));
        await gesture.moveBy(const Offset(0, 35));
        await tester.pump();
        expect(scale(), greaterThan(.965));
        await tester.pump(const Duration(milliseconds: 350));
        await gesture.up();
        await tester.pumpAndSettle();
        expect(scale(), closeTo(.965, .0001));
        expect(sheet, findsOneWidget);
      }

      Navigator.of(tester.element(sheet)).pop();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      if (!reduce) {
        expect(scale(), greaterThan(.965));
        expect(scale(), lessThan(1));
      } else {
        expect(scale(), 1);
      }
      await tester.pumpAndSettle();
      expect(sheet, findsNothing);
      expect(scale(), 1);
      expect(offset(), 0);
      expect(tester.getRect(card), before);
    });
  }
}
