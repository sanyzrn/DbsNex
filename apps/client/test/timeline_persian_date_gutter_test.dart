import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nex_client/l10n/app_localizations.dart';
import 'package:nex_client/platform/nex_services.dart';
import 'package:nex_ui/nex_ui.dart';

import 'support/nex_harness.dart';

void main() {
  for (final grid in [false, true]) {
    testWidgets('Persian date and menu stay on their sides in grid=$grid', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final h = await NexTestHarness.create(
        preferences: {
          'appearance.locale': 'fa',
          'appearance.timeline_grid': grid,
        },
      );
      addTearDown(h.dispose);
      await h.preferences.setShowGreeting(false);
      await h.services.captureText('یادداشت نمونه');
      await h.services.refreshTimeline();
      await tester.pumpWidget(h.app());
      await tester.pumpAndSettle();
      final frame = find.byKey(const ValueKey('timeline-viewport-frame'));
      final l10n = AppLocalizations.of(tester.element(frame));
      final title = find.descendant(
        of: frame,
        matching: find.text(l10n.timelineGroupToday),
      );
      final menu = find.descendant(
        of: frame,
        matching: find.byTooltip(l10n.groupActions),
      );
      final dots = find.descendant(
        of: menu,
        matching: find.byIcon(Icons.more_horiz),
      );
      final bounds = tester.getRect(frame);
      final titleRect = tester.getRect(title);
      final dotsRect = tester.getRect(dots);
      expect(titleRect.center.dx, greaterThan(bounds.center.dx));
      expect(dotsRect.center.dx, lessThan(bounds.center.dx));
      expect(bounds.right - titleRect.right, NexSpacing.md * 2);
      // The laid-out icon box has two extra px of whitespace before its
      // visible circles; compare the render-box edges with optical tolerance.
      expect(
        (bounds.right - titleRect.right) - (dotsRect.left - bounds.left),
        inInclusiveRange(0, 3),
      );
      await tester.tap(dots);
      await tester.pumpAndSettle();
      expect(find.text(l10n.groupDelete), findsOneWidget);
      expect(find.text('یادداشت نمونه'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }
}
