import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nex_client/platform/nex_services.dart';
import 'package:nex_client/screens/note_detail_sheet.dart';
import 'package:nex_client/widgets/nex_dialog.dart' show NexSheetHandle;
import 'package:nex_ui/nex_ui.dart';

import 'support/nex_harness.dart';

void main() {
  for (final reduce in [false, true]) {
    testWidgets('opening a note moves only Home; reduced motion=$reduce', (
      tester,
    ) async {
      tester.binding.platformDispatcher.accessibilityFeaturesTestValue =
          FakeAccessibilityFeatures(disableAnimations: reduce);
      addTearDown(
        tester.binding.platformDispatcher.clearAccessibilityFeaturesTestValue,
      );
      tester.view.physicalSize = const Size(412, 880);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final harness = await NexTestHarness.create(
        preferences: {'appearance.timeline_grid': false},
      );
      addTearDown(harness.dispose);
      final note = (await harness.services.captureText('A quiet afternoon'))!;
      await harness.services.refreshTimeline();
      await tester.pumpWidget(harness.app());
      await tester.pumpAndSettle();

      final depth = find.byKey(const ValueKey('home-note-depth'));
      final card = find.byWidgetPredicate(
        (widget) => widget is NoteCard && widget.note.id == note.id,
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
      } else {
        expect(scale(), 1);
      }
      await tester.pumpAndSettle();
      expect(sheet, findsOneWidget);
      expect(scale(), closeTo(reduce ? 1 : .965, .0001));
      expect(offset(), closeTo(reduce ? 0 : 6, .0001));
      expect(
        tester.getRect(sheet).width,
        closeTo(before.width, 40),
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
