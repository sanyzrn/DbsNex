import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nex_client/l10n/app_localizations.dart';
import 'package:nex_client/widgets/commitments_sheet.dart';
import 'package:nex_ui/nex_ui.dart';

import 'support/nex_harness.dart';

void main() {
  for (final (asPlan, language) in [
    (true, 'en'),
    (true, 'fa'),
    (false, 'en'),
  ]) {
    testWidgets('Plan/Recurring fixed page header ($asPlan, $language)', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(400, 460);
      tester.view.devicePixelRatio = 1;
      tester.view.padding = const FakeViewPadding(top: 32);
      tester.view.viewPadding = const FakeViewPadding(top: 32);
      addTearDown(tester.view.reset);
      final harness = await NexTestHarness.create();
      addTearDown(harness.dispose);
      await tester.pumpWidget(
        MaterialApp(
          locale: Locale(language),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: RecurringScreen(services: harness.services, asPlan: asPlan),
        ),
      );
      await tester.pumpAndSettle();

      final header = find.byType(NexAppBar);
      final l10n = AppLocalizations.of(tester.element(header));
      final title = find.text(asPlan ? l10n.planTitle : l10n.commitmentsTitle);
      final titleBounds = tester.getRect(title);
      final scroll = find.byType(CustomScrollView);
      expect(titleBounds.top, greaterThan(32));
      expect(tester.getTopLeft(scroll).dy, tester.getBottomLeft(header).dy);
      expect(tester.getTopLeft(scroll).dy, 32 + kToolbarHeight);
      final frame = find.byType(NexScrollFrame);
      expect(tester.getRect(frame), tester.getRect(scroll));
      expect(
        find.descendant(of: frame, matching: find.byType(FloatingActionButton)),
        findsNothing,
      );

      if (asPlan) {
        final weekRibbon = find.byKey(const ValueKey('plan-week-ribbon'));
        final initialTop = tester.getTopLeft(weekRibbon).dy;
        await tester.drag(weekRibbon, const Offset(0, -40));
        await tester.pumpAndSettle();
        expect(tester.getTopLeft(weekRibbon).dy, lessThan(initialTop));
        expect(tester.getRect(title), titleBounds);

        // The Today action remains in the header when the ribbon scrolls
        // away, and returns to the current day at the top in one tap.
        await tester.tap(find.byKey(const ValueKey('plan-jump-today')));
        await tester.pumpAndSettle();
        expect(tester.getTopLeft(weekRibbon).dy, initialTop);

        await tester.tap(find.byTooltip(l10n.moreActions));
        await tester.pumpAndSettle();
        expect(find.text(l10n.plannerManageScheduled), findsOneWidget);
        expect(find.text(l10n.plannerManageRecurring), findsOneWidget);
        await tester.binding.handlePopRoute();
        await tester.pumpAndSettle();

        await tester.tap(find.byKey(const ValueKey('plan-quick-add-fab')));
        await tester.pumpAndSettle();
        expect(find.text(l10n.plannerQuickAddTitle), findsOneWidget);
      }
    });
  }
}
