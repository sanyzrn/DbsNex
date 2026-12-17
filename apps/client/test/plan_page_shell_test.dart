import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nex_client/l10n/app_localizations.dart';
import 'package:nex_client/widgets/commitments_sheet.dart';
import 'package:nex_client/widgets/recurring_calendar.dart';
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

      if (asPlan) {
        final calendar = find.byType(RecurringCalendar);
        final cards = find.descendant(
          of: calendar,
          matching: find.byType(NexViewportCard),
        );
        expect(cards, findsAtLeastNWidgets(2));
        final periodCard = cards.first;
        final initialTop = tester.getTopLeft(periodCard).dy;
        await tester.drag(periodCard, const Offset(0, -100));
        await tester.pumpAndSettle();
        expect(tester.getTopLeft(periodCard).dy, lessThan(initialTop));
        expect(tester.getRect(title), titleBounds);

        await tester.tap(find.byType(FloatingActionButton));
        await tester.pumpAndSettle();
        expect(find.text(l10n.scheduledTitle), findsOneWidget);
        expect(find.text(l10n.commitmentsTitle), findsOneWidget);
      }
    });
  }
}
