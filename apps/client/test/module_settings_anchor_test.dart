import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nex_client/l10n/app_localizations.dart';
import 'package:nex_client/screens/module_settings_screen.dart';

import 'support/nex_harness.dart';

void main() {
  late NexTestHarness harness;
  setUp(() async => harness = await NexTestHarness.create());
  tearDown(() => harness.dispose());

  for (final (language, initiallyPinned, scale) in [
    ('en', false, 1.0),
    ('fa', true, 1.65),
  ]) {
    testWidgets('a pin and its Undo keep the tapped row still ($language)', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(330, 650);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final locale = Locale(language);
      final l = lookupAppLocalizations(locale);
      final prefs = harness.preferences;
      final modules = [
        'pause',
        'parking',
        'habits',
        'warranty',
        'converter',
        'expenses',
        'gold',
        'assets',
        'price_lens',
        'lent_borrowed',
      ];
      for (final id in modules) {
        await prefs.setModuleOn(id, true);
      }
      await prefs.setModuleOrder(modules);
      if (initiallyPinned) {
        await prefs.setPinnedTools(['module.pause', 'module.parking']);
      }
      await tester.pumpWidget(
        MaterialApp(
          locale: locale,
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context)
                .copyWith(textScaler: TextScaler.linear(scale)),
            child: child!,
          ),
          home: ModuleSettingsScreen(
            services: harness.services,
            preferences: prefs,
          ),
        ),
      );
      await tester.pumpAndSettle();
      final row = find.byKey(const ValueKey('arrange-modules-module.habits'));
      final adjacent = find.byKey(
        const ValueKey('arrange-modules-module.warranty'),
      );
      final home = find.byKey(
        const ValueKey('arrange-home-module.habits'),
        skipOffstage: false,
      );
      final view = find.byType(CustomScrollView).first;
      final viewportScrollable = find
          .descendant(of: view, matching: find.byType(Scrollable))
          .first;
      if (!tester.any(row)) {
        await tester.scrollUntilVisible(
          row,
          100,
          scrollable: viewportScrollable,
        );
      }
      await Scrollable.ensureVisible(tester.element(row), alignment: 0.45);
      await tester.pumpAndSettle();
      final position = tester
          .state<ScrollableState>(viewportScrollable)
          .position;
      expect(position.pixels, greaterThan(0));
      final oldPixels = position.pixels;
      final rowTop = tester.getTopLeft(row).dy;
      final adjacentTop = tester.getTopLeft(adjacent).dy;
      void expectStable() {
        expect(tester.getTopLeft(row).dy, closeTo(rowTop, 0.25));
        expect(tester.getTopLeft(adjacent).dy, closeTo(adjacentTop, 0.25));
      }

      await tester.tap(
        find.descendant(of: row, matching: find.byTooltip(l.pinToHome)),
      );
      await tester.pump();
      expect(prefs.isToolPinned('module.habits'), isTrue);
      expect(home, findsOneWidget);
      expectStable(); // The first painted frame, not only after settling.
      expect(position.pixels, greaterThan(oldPixels));
      await tester.pumpAndSettle();
      expectStable();

      await tester.tap(find.text(l.undo).hitTestable());
      await tester.pump();
      expect(prefs.isToolPinned('module.habits'), isFalse);
      expect(home, findsNothing);
      expectStable();
      expect(position.pixels, closeTo(oldPixels, 0.25));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('Undo puts an unpinned row back in its old place', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final l = lookupAppLocalizations(const Locale('en'));
    final prefs = harness.preferences;
    for (final id in ['gold', 'pause', 'parking']) {
      await prefs.setModuleOn(id, true);
    }
    await prefs.setPinnedTools([
      'module.pause',
      'module.gold',
      'module.parking',
    ]);
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('en'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: ModuleSettingsScreen(
          services: harness.services,
          preferences: prefs,
        ),
      ),
    );
    await tester.pumpAndSettle();
    final row = find.byKey(const ValueKey('arrange-home-module.gold'));
    await tester.tap(
      find.descendant(of: row, matching: find.byTooltip(l.unpinFromHome)),
    );
    await tester.pumpAndSettle();
    expect(prefs.pinnedTools, ['module.pause', 'module.parking']);
    await tester.tap(find.text(l.undo).hitTestable());
    await tester.pumpAndSettle();
    expect(prefs.pinnedTools, [
      'module.pause',
      'module.gold',
      'module.parking',
    ]);
    expect(tester.takeException(), isNull);
  });
}
