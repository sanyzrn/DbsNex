import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nex_client/l10n/app_localizations.dart';
import 'package:nex_client/modules/module_registry.dart';
import 'package:nex_client/modules/nex_module_store.dart';
import 'package:nex_client/modules/nex_stored_module.dart';
import 'package:nex_client/modules/parking/parking_models.dart';
import 'package:nex_client/screens/module_settings_screen.dart';
import 'package:nex_client/screens/modules_screen.dart';
import 'package:nex_client/screens/pause/pause_screen.dart';
import 'package:nex_client/screens/tools/pinned_tools.dart';
import 'package:nex_client/widgets/module_peek.dart';
import 'package:nex_client/widgets/tool_dates.dart';
import 'package:nex_ui/nex_ui.dart';

import 'modules/installments/fixtures.dart';
import 'support/nex_harness.dart';

void main() {
  late NexTestHarness harness;

  setUp(() async {
    harness = await NexTestHarness.create(name: 'nex_sec5_ux_');
  });
  tearDown(() => harness.dispose());

  Widget wrap(
    Widget home, {
    String locale = 'en',
    double textScale = 1.0,
    bool disableAnimations = true,
  }) => MaterialApp(
    locale: Locale(locale),
    localizationsDelegates: AppLocalizations.localizationsDelegates,
    supportedLocales: AppLocalizations.supportedLocales,
    builder: (context, child) => MediaQuery(
      data: MediaQuery.of(context).copyWith(
        textScaler: TextScaler.linear(textScale),
        disableAnimations: disableAnimations,
      ),
      child: child!,
    ),
    home: home,
  );

  testWidgets(
    'ModulesScreen hides details toggle when empty, supports pin badge/long-press, '
    'sheet Pin/Remove styling, category toggle-off, and clear search',
    (tester) async {
      tester.view.physicalSize = const Size(360, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);

      final l10n = lookupAppLocalizations(const Locale('en'));
      await tester.pumpWidget(
        wrap(
          ModulesScreen(
            services: harness.services,
            preferences: harness.preferences,
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Empty shelf hides the details toggle and local-facts privacy notice.
      expect(find.text(l10n.modulesEmpty), findsOneWidget);
      expect(find.byKey(const ValueKey('modules-details')), findsNothing);
      expect(find.text(l10n.modulesLocalFacts), findsNothing);
      expect(find.byKey(const ValueKey('modules-explore')), findsOneWidget);

      // Explore: tapping an active category chip toggles back to All.
      await tester.tap(find.byKey(const ValueKey('modules-explore')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('modules-shelf-money')));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('module-price_lens')), findsOneWidget);
      expect(find.byKey(const ValueKey('module-words')), findsNothing);

      await tester.tap(find.byKey(const ValueKey('modules-shelf-money')));
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(
        find.byKey(const ValueKey('module-words')),
        300,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.byKey(const ValueKey('module-words')), findsOneWidget);

      // Search empty state offers one-tap clear.
      tester
          .state<ScrollableState>(find.byType(Scrollable).first)
          .position
          .jumpTo(0);
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const ValueKey('modules-search')),
        'zzzz-no-module',
      );
      await tester.pumpAndSettle();
      expect(find.text(l10n.modulesSearchEmpty), findsOneWidget);
      final clear = find.byKey(const ValueKey('modules-search-clear'));
      expect(clear, findsOneWidget);
      await tester.tap(clear);
      await tester.pumpAndSettle();
      expect(find.text(l10n.modulesSearchEmpty), findsNothing);
      expect(find.byKey(const ValueKey('module-cycle')), findsOneWidget);

      // Enable Habits and switch back to My modules.
      await harness.preferences.setModuleOn('habits', true);
      await tester.tap(find.textContaining(l10n.modulesMine));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('modules-details')), findsOneWidget);

      final tile = find.byKey(const ValueKey('module-habits-go'));
      expect(tile, findsOneWidget);
      expect(
        find.descendant(
          of: tile,
          matching: find.byIcon(Icons.push_pin_rounded),
        ),
        findsNothing,
      );

      // Long-press on My modules pins the tile and displays the pin badge.
      await tester.longPress(tile);
      await tester.pumpAndSettle();
      expect(harness.preferences.isToolPinned('module.habits'), isTrue);
      expect(
        find.descendant(
          of: tile,
          matching: find.byIcon(Icons.push_pin_rounded),
        ),
        findsOneWidget,
      );

      // Dismiss pin banner before opening sheet.
      await tester.pump(const Duration(seconds: 7));
      await tester.pumpAndSettle();

      // Sheet shows Open (primary), Unpin (secondary), and error-styled Remove.
      await tester.tap(tile);
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('module-habits-open')), findsOneWidget);
      final pinAction = find.byKey(const ValueKey('module-habits-pin'));
      expect(pinAction, findsOneWidget);
      final removeFinder = find.byKey(const ValueKey('module-habits-remove'));
      expect(removeFinder, findsOneWidget);
      final removeBtn = tester.widget<TextButton>(removeFinder);
      final scheme = Theme.of(tester.element(removeFinder)).colorScheme;
      expect(removeBtn.style?.foregroundColor?.resolve({}), scheme.error);

      // Tapping secondary pin action in sheet unpins the module.
      await tester.tap(pinAction);
      await tester.pumpAndSettle();
      expect(harness.preferences.isToolPinned('module.habits'), isFalse);
      await tester.pump(const Duration(seconds: 7));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'ModuleSettingsScreen hides reorder hint for single pin and can open a module from sheet',
    (tester) async {
      tester.view.physicalSize = const Size(360, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);

      final l10n = lookupAppLocalizations(const Locale('en'));
      await harness.preferences.setModuleOn('pause', true);
      await harness.preferences.setModuleOn('gold', true);
      await harness.preferences.setPinnedTools(['module.pause']);

      await tester.pumpWidget(
        wrap(
          ModuleSettingsScreen(
            services: harness.services,
            preferences: harness.preferences,
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Only one pinned module: reorder hint should not be shown.
      expect(find.text(l10n.moduleSettingsHomeHint), findsNothing);

      // Pinning a second module reveals the reorder hint.
      await harness.preferences.togglePinnedTool('module.gold');
      await tester.pumpAndSettle();
      expect(find.text(l10n.moduleSettingsHomeHint), findsOneWidget);

      // Tapping Pause opens its sheet with primary Pin and secondary Open.
      await tester.tap(find.byKey(const ValueKey('arrange-home-module.pause')));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('module-pause-pin')), findsOneWidget);
      final openBtn = find.byKey(const ValueKey('module-pause-open'));
      expect(openBtn, findsOneWidget);
      await tester.tap(openBtn);
      await tester.pumpAndSettle();
      expect(find.byType(PauseScreen), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  for (final locale in ['en', 'fa']) {
    testWidgets(
      'NexGlanceRail uses remaining width for a single module beside vault ($locale)',
      (tester) async {
        tester.view.physicalSize = const Size(360, 800);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);

        await harness.preferences.setLocale(locale);
        await harness.preferences.setModuleOn('pause', true);
        await harness.preferences.setPinnedTools([
          'vault.password',
          'module.pause',
        ]);

        await tester.pumpWidget(
          wrap(
            Scaffold(
              body: PinnedTools(
                services: harness.services,
                preferences: harness.preferences,
              ),
            ),
            locale: locale,
          ),
        );
        await tester.pumpAndSettle();

        final moduleTile = find.byKey(
          const ValueKey('pinned-tool-module.pause'),
        );
        expect(moduleTile, findsOneWidget);
        // 360 - 32 (padding) - 56 (vault capsule) - 12 (gap) = 260dp.
        expect(tester.getSize(moduleTile).width, closeTo(260, 2));
        expect(tester.takeException(), isNull);
      },
    );
  }

  testWidgets('a centred desktop preview keeps its close button', (
    tester,
  ) async {
    await harness.preferences.setModuleOn('habits', true);
    final habits = nexModulesById['habits']! as NexStoredModule;
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('en'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        builder: (_, child) => NexDesktopScope(child: child!),
        home: Builder(
          builder: (context) => Scaffold(
            body: TextButton(
              onPressed: () => nexShowModulePeek(
                context,
                module: habits,
                services: harness.services,
                preferences: harness.preferences,
              ),
              child: const Text('Peek'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Peek'));
    await tester.pumpAndSettle();
    expect(find.byType(ModulePeek), findsOneWidget);
    expect(find.byKey(const ValueKey('nex-sheet-handle')), findsNothing);
    expect(find.byType(CloseButton), findsOneWidget);
    await tester.tap(find.byType(CloseButton));
    await tester.pumpAndSettle();
    expect(find.byType(ModulePeek), findsNothing);
  });

  testWidgets(
    'ModulePeek dismisses via its single handle and keeps RTL facts and actions',
    (tester) async {
      tester.view.physicalSize = const Size(320, 700);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);

      await harness.preferences.setModuleOn('installments', true);
      await harness.preferences.setModuleOn('parking', true);
      final installments = nexModulesById['installments']! as NexStoredModule;
      final parking = nexModulesById['parking']! as NexStoredModule;
      await NexModuleStore(harness.services, 'installments').put(
        'purchase',
        'p1',
        purchaseBody(
          title: 'Private laptop',
          rows: [rowBody('due', 500000, due: '2026-02-15')],
        ),
      );

      // Test the swipe handle in a real module preview.
      await tester.pumpWidget(
        wrap(
          Builder(
            builder: (context) => Scaffold(
              body: Column(
                children: [
                  TextButton(
                    onPressed: () => nexShowModulePeek(
                      context,
                      module: installments,
                      services: harness.services,
                      preferences: harness.preferences,
                    ),
                    child: const Text('peek-installments'),
                  ),
                  TextButton(
                    onPressed: () => nexShowModulePeek(
                      context,
                      module: parking,
                      services: harness.services,
                      preferences: harness.preferences,
                    ),
                    child: const Text('peek-parking'),
                  ),
                ],
              ),
            ),
          ),
          locale: 'fa',
          textScale: 1.4,
        ),
      );
      await tester.pumpAndSettle();

      final handle = find.byKey(const ValueKey('nex-sheet-handle'));
      for (final preview in ['peek-installments', 'peek-parking']) {
        await tester.tap(find.text(preview));
        await tester.pumpAndSettle();
        expect(find.byType(ModulePeek), findsOneWidget);
        expect(find.byType(CloseButton), findsNothing);
        expect(handle, findsOneWidget);
        await tester.fling(handle, const Offset(0, 250), 1200);
        await tester.pumpAndSettle();
        expect(find.byType(ModulePeek), findsNothing);
      }

      // Re-open with fixed clock where due is upcoming and tap private date row.
      await tester.pumpWidget(
        wrap(
          Builder(
            builder: (context) => Scaffold(
              body: ModulePeek(
                module: installments,
                services: harness.services,
                preferences: harness.preferences,
                clock: () => DateTime(2026, 2, 13),
              ),
            ),
          ),
          locale: 'en',
        ),
      );
      await tester.pumpAndSettle();
      final privateRow = find.widgetWithText(InkWell, '1 private date');
      expect(privateRow, findsOneWidget);
      expect(tester.widget<InkWell>(privateRow).onTap, isNotNull);

      // Verify BiDi direction on English parking place inside Persian UI.
      final now = DateTime.now();
      await NexModuleStore(harness.services, 'parking').put(
        ParkingModels.session,
        's1',
        ParkingModels.sessionBody(
          vehicle: 'Car',
          place: 'Office Garage B2',
          floor: '',
          spot: '',
          landmark: 'Near Elevator 3',
          startedAt: now.subtract(const Duration(minutes: 10)),
          expiresAt: now.add(const Duration(hours: 2)),
        ),
      );
      await tester.pumpWidget(
        wrap(
          Scaffold(
            body: ModulePeek(
              module: parking,
              services: harness.services,
              preferences: harness.preferences,
            ),
          ),
          locale: 'fa',
          textScale: 1.4,
        ),
      );
      await tester.pumpAndSettle();
      final factText = tester.widget<Text>(find.text('Near Elevator 3'));
      expect(factText.textDirection, TextDirection.ltr);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'NexToolDates uses clipped NexSurface and comfortable tap row height',
    (tester) async {
      tester.view.physicalSize = const Size(360, 800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);

      await harness.preferences.setModuleOn('maintenance', true);
      final soon = DateTime.now().add(const Duration(days: 2));
      final iso = DateTime(soon.year, soon.month, soon.day).toIso8601String();
      await NexModuleStore(harness.services, 'maintenance').put('asset', 'a1', {
        'nickname': 'Peugeot 206',
        'type': 'car',
        'meterKind': 'none',
        'insuranceExpiresAt': iso,
        'schema': 2,
      });

      await tester.pumpWidget(
        wrap(
          Scaffold(
            body: NexToolDates(
              services: harness.services,
              preferences: harness.preferences,
            ),
          ),
          locale: 'fa',
        ),
      );
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 200)),
      );
      await tester.pumpAndSettle();

      final surface = tester.widget<NexSurface>(
        find.byKey(const ValueKey('tool-dates')),
      );
      expect(surface.clipBehavior, Clip.antiAlias);
      final row = find.byWidgetPredicate(
        (w) =>
            w.key is ValueKey<String> &&
            (w.key! as ValueKey<String>).value.startsWith('tool-date-'),
      );
      expect(row, findsOneWidget);
      expect(tester.getSize(row).height, greaterThanOrEqualTo(44));
      await tester.pumpWidget(const SizedBox());
      expect(tester.takeException(), isNull);
    },
  );
}
