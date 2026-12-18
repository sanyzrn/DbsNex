import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nex_client/l10n/app_localizations.dart';
import 'package:nex_client/screens/settings_sheet.dart';
import 'package:nex_client/screens/widget_settings_screen.dart';
import 'package:nex_ui/nex_ui.dart';

import 'support/nex_harness.dart';

void main() {
  Future<NexTestHarness> harness() async {
    final h = await NexTestHarness.create(onboarded: false);
    addTearDown(h.dispose);
    return h;
  }

  Future<void> pump(WidgetTester tester, NexTestHarness h, Widget home) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: nexLightTheme(),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: home,
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets(
    'Widget settings clears the system strip and keeps its card corners',
    (tester) async {
      tester.view.physicalSize = const Size(420, 900);
      tester.view.devicePixelRatio = 1;
      tester.view.padding = const FakeViewPadding(bottom: 24);
      tester.view.viewPadding = const FakeViewPadding(bottom: 24);
      addTearDown(tester.view.reset);
      final h = await harness();
      await pump(
        tester,
        h,
        WidgetSettingsScreen(services: h.services, preferences: h.preferences),
      );
      final list = tester.widget<ListView>(find.byType(ListView));
      final padding = list.padding! as EdgeInsets;
      expect(padding.bottom, greaterThanOrEqualTo(NexSpacing.lg + 24));
      expect(
        find.byWidgetPredicate(
          (widget) =>
              widget is NexSurface &&
              widget.borderRadius == BorderRadius.circular(NexRadius.lg) &&
              widget.clipBehavior == Clip.antiAlias,
        ),
        findsNWidgets(3),
      );
    },
  );

  testWidgets('overlapping kind chip taps keep both selections', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(420, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final h = await harness();
    await pump(
      tester,
      h,
      WidgetSettingsScreen(services: h.services, preferences: h.preferences),
    );
    final l10n = lookupAppLocalizations(const Locale('en'));
    await tester.tap(find.widgetWithText(FilterChip, l10n.noteType('text')));
    await tester.tap(find.widgetWithText(FilterChip, l10n.noteType('voice')));
    await tester.pumpAndSettle();
    expect(h.preferences.widgetTypes, containsAll(<String>['text', 'voice']));
  });

  testWidgets('the widgets category is offered on Android alone', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(420, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    addTearDown(() => debugDefaultTargetPlatformOverride = null);
    final h = await harness();
    await pump(
      tester,
      h,
      SettingsSheet(services: h.services, preferences: h.preferences),
    );
    final row = find.byKey(const ValueKey('settings-category-widgets'));
    Future<void> showOn(TargetPlatform platform) {
      debugDefaultTargetPlatformOverride = platform;
      return pump(
        tester,
        h,
        SettingsSheet(services: h.services, preferences: h.preferences),
      );
    }

    await showOn(TargetPlatform.iOS);
    expect(row, findsNothing);
    await showOn(TargetPlatform.linux);
    expect(row, findsNothing);
    await showOn(TargetPlatform.android);
    expect(row, findsOneWidget);
    debugDefaultTargetPlatformOverride = null;
    expect(tester.takeException(), isNull);
  });
}
