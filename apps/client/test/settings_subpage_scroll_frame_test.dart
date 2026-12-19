import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nex_client/l10n/app_localizations.dart';
import 'package:nex_client/screens/about_screen.dart';
import 'package:nex_client/screens/assistant_screen.dart';
import 'package:nex_client/screens/brief_screen.dart';
import 'package:nex_ui/nex_ui.dart';

import 'support/nex_harness.dart';

void main() {
  for (final language in ['en', 'fa']) {
    for (final page in ['about', 'assistant', 'brief']) {
      testWidgets('$page ($language) scrolls inside one fixed card frame', (
        tester,
      ) async {
        tester.view.physicalSize = const Size(390, 600);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);
        final h = await NexTestHarness.create(onboarded: false);
        addTearDown(h.dispose);
        await h.preferences.setShowDaySummary(true);

        await tester.pumpWidget(
          MaterialApp(
            locale: Locale(language),
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            theme: nexLightTheme(),
            home: switch (page) {
              'about' => AboutScreen(
                services: h.services,
                preferences: h.preferences,
              ),
              'assistant' => AssistantScreen(preferences: h.preferences),
              _ => BriefScreen(preferences: h.preferences),
            },
          ),
        );
        await tester.pumpAndSettle();

        final frame = find.byType(NexScrollFrame);
        final header = find.byType(NexAppBar);
        expect(frame, findsOneWidget);
        final widget = tester.widget<NexScrollFrame>(frame);
        expect(widget.roundTop, isTrue);
        expect(widget.cardInset, NexSpacing.md);
        expect(widget.cardRadius, NexRadius.lg);
        final scroll = find
            .descendant(of: frame, matching: find.byType(Scrollable))
            .first;
        final position = tester.state<ScrollableState>(scroll).position;
        expect(position.maxScrollExtent, greaterThan(0));
        final frameBefore = tester.getRect(frame);
        final headerBefore = tester.getRect(header);
        final banner = find.byIcon(Icons.auto_awesome).first;
        if (page == 'assistant') {
          expect(tester.getRect(banner).bottom, lessThan(frameBefore.top));
        }
        final bannerBefore = page == 'assistant'
            ? tester.getRect(banner)
            : null;

        position.jumpTo(position.maxScrollExtent / 2);
        await tester.pumpAndSettle();
        expect(position.pixels, greaterThan(0));
        expect(tester.getRect(frame), frameBefore);
        expect(tester.getRect(header), headerBefore);
        if (bannerBefore != null) {
          expect(tester.getRect(banner), bannerBefore);
        }
        expect(tester.takeException(), isNull);
        await tester.pumpWidget(const SizedBox.shrink());
      });
    }
  }

  testWidgets('short recap settings do not gain extra scroll', (tester) async {
    final h = await NexTestHarness.create(onboarded: false);
    addTearDown(h.dispose);
    await h.preferences.setShowDaySummary(false);
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: BriefScreen(preferences: h.preferences),
      ),
    );
    await tester.pumpAndSettle();
    final frame = find.byType(NexScrollFrame);
    final scroll = find.descendant(
      of: frame,
      matching: find.byType(Scrollable),
    );
    expect(tester.state<ScrollableState>(scroll).position.maxScrollExtent, 0);
    await tester.pumpWidget(const SizedBox.shrink());
  });
}
