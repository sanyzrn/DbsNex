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
      tester.view.padding = const FakeViewPadding(top: 32, bottom: 24);
      tester.view.viewPadding = const FakeViewPadding(top: 32, bottom: 24);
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
        final dock = find.byKey(const ValueKey('plan-calendar-dock'));
        final weekRibbon = find.byKey(const ValueKey('plan-week-ribbon'));
        final today = find.byKey(const ValueKey('plan-jump-today'));
        final month = find.byKey(const ValueKey('plan-month-button'));
        final add = find.byKey(const ValueKey('plan-quick-add-fab'));
        final dockBounds = tester.getRect(dock);
        expect(dockBounds.bottom, lessThanOrEqualTo(460 - 24));
        expect(
          tester.getRect(scroll).bottom,
          lessThanOrEqualTo(dockBounds.top),
        );
        expect(
          tester.getRect(weekRibbon).bottom,
          lessThan(tester.getRect(today).top),
        );
        for (final action in [today, month, add]) {
          expect(dockBounds.contains(tester.getCenter(action)), isTrue);
          expect(
            tester.getSize(action).height,
            greaterThanOrEqualTo(nexMinTapTarget),
          );
        }
        if (language == 'fa') {
          expect(
            tester.getCenter(month).dx,
            greaterThan(tester.getCenter(today).dx),
          );
          expect(
            tester.getCenter(add).dx,
            lessThan(tester.getCenter(today).dx),
          );
        } else {
          expect(
            tester.getCenter(month).dx,
            lessThan(tester.getCenter(today).dx),
          );
          expect(
            tester.getCenter(add).dx,
            greaterThan(tester.getCenter(today).dx),
          );
        }
        final lens = find.byKey(const ValueKey('plan-lens-toggle'));
        final summary = find
            .ancestor(of: lens, matching: find.byType(NexSurface))
            .first;
        expect(
          tester.getSize(lens).width,
          closeTo(tester.getSize(summary).width - 2 * (NexSpacing.sm + 2), 1),
        );
        final controller = tester.widget<CustomScrollView>(scroll).controller!;
        await tester.drag(scroll, const Offset(0, -80));
        await tester.pumpAndSettle();
        expect(controller.offset, greaterThan(0));
        expect(tester.getRect(dock), dockBounds);
        expect(tester.getRect(title), titleBounds);

        // The Today action remains in the fixed bottom calendar and returns
        // to the current day at the top in one tap.
        await tester.tap(today);
        await tester.pumpAndSettle();
        expect(controller.offset, 0);
        expect(tester.getRect(dock), dockBounds);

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
