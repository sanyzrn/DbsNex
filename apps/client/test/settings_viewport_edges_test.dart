import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nex_client/l10n/app_localizations.dart';
import 'package:nex_client/screens/settings_sheet.dart';
import 'package:nex_ui/nex_ui.dart';

import 'support/nex_harness.dart';

void main() {
  testWidgets('Settings keeps both bars fixed when cards scroll', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 580);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final h = await NexTestHarness.create(onboarded: false);
    addTearDown(h.dispose);
    await tester.pumpWidget(
      MaterialApp(
        theme: nexLightTheme(),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: SettingsSheet(services: h.services, preferences: h.preferences),
      ),
    );
    await tester.pumpAndSettle();
    final list = find.byKey(const ValueKey('settings-home'));
    final scroll = find.descendant(of: list, matching: find.byType(Scrollable));
    final position = tester.state<ScrollableState>(scroll).position;
    final search = find.byKey(const ValueKey('settings-search-surface'));
    final appBar = find.byType(NexAppBar);
    final profile = find.byKey(const ValueKey('settings-profile-surface'));
    final originalTop = tester.getRect(appBar);
    final originalBottom = tester.getRect(search);
    final card = tester.getRect(profile);
    final frame = find.byType(NexScrollFrame);
    final frameBounds = tester.getRect(frame);
    expect(tester.getRect(list), frameBounds);
    expect(frameBounds.top, originalTop.bottom);
    expect(frameBounds.bottom, lessThanOrEqualTo(originalBottom.top));
    expect(find.descendant(of: frame, matching: search), findsNothing);
    expect(find.descendant(of: frame, matching: appBar), findsNothing);

    position.jumpTo(34);
    await tester.pumpAndSettle();
    expect(tester.getRect(profile).top, closeTo(card.top - 34, 0.01));
    expect(tester.getSize(profile), card.size);
    expect(tester.getRect(appBar), originalTop);
    expect(tester.getRect(search), originalBottom);
    expect(tester.getRect(frame), frameBounds);
    expect(tester.takeException(), isNull);
  });

  testWidgets('a category page clears the system strip', (tester) async {
    tester.view.physicalSize = const Size(320, 520);
    tester.view.devicePixelRatio = 1;
    tester.view.padding = const FakeViewPadding(bottom: 24);
    tester.view.viewPadding = const FakeViewPadding(bottom: 24);
    addTearDown(tester.view.reset);
    final h = await NexTestHarness.create(onboarded: false);
    addTearDown(h.dispose);
    await tester.pumpWidget(
      MaterialApp(
        theme: nexLightTheme(),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: SettingsSheet(services: h.services, preferences: h.preferences),
      ),
    );
    await tester.pumpAndSettle();
    final language = find.byKey(const ValueKey('settings-category-language'));
    await tester.scrollUntilVisible(
      language,
      120,
      scrollable: find.descendant(
        of: find.byKey(const ValueKey('settings-home')),
        matching: find.byType(Scrollable),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(language);
    await tester.pumpAndSettle();
    final category = find.byType(ListView);
    expect(
      find.ancestor(of: category, matching: find.byType(NexScrollFrame)),
      findsOneWidget,
    );
    final list = tester.widget<ListView>(category);
    final padding = list.padding! as EdgeInsets;
    expect(padding.bottom, greaterThanOrEqualTo(NexSpacing.lg + 24));
  });
}
