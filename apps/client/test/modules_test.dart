import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nex_client/platform/feedback_service.dart';
import 'package:nex_client/l10n/app_localizations.dart';
import 'package:nex_client/modules/module_segments.dart';
import 'package:nex_client/modules/module_plans.dart';
import 'package:nex_client/modules/module_registry.dart';
import 'package:nex_client/screens/modules_screen.dart';
import 'package:nex_client/screens/pause/pause_screen.dart';
import 'package:nex_client/widgets/module_install.dart';
import 'package:nex_ui/nex_ui.dart';

import 'support/nex_harness.dart';

/// The module platform (ADR-040, `docs/17-modules.md`).
void main() {
  late NexTestHarness harness;

  setUp(() async => harness = await NexTestHarness.create(name: 'nex_mod_'));
  tearDown(() => harness.dispose());

  test('every module has its own stable, lower-case id', () {
    final ids = [for (final m in nexModules) m.id];
    expect(ids.toSet(), hasLength(ids.length));
    for (final id in ids) {
      expect(id, matches(RegExp(r'^[a-z][a-z0-9_]*$')));
    }
  });

  test('a new module is off until added, one key each', () async {
    final prefs = harness.preferences;
    expect(prefs.isModuleOn('planner'), isFalse);
    await prefs.setModuleOn('planner', true);
    expect(prefs.isModuleOn('planner'), isTrue);
    expect(prefs.isModuleOn('water'), isFalse);
  });

  test('every planned module has its words, and is not one already built', () {
    final ids = [for (final plan in nexModulePlans) plan.id];
    expect(ids.toSet(), hasLength(ids.length));
    for (final module in nexModules) {
      expect(ids, isNot(contains(module.id)));
    }
    final titles = <String>{};
    for (final locale in const [Locale('en'), Locale('fa')]) {
      final l10n = lookupAppLocalizations(locale);
      for (final plan in nexModulePlans) {
        expect(plan.title(l10n).trim(), isNotEmpty);
        expect(plan.about(l10n).trim(), isNotEmpty);
        titles.add(plan.title(l10n));
      }
    }
    // The switch falls through to the last plan's words; a new id that was
    // not given its own would show a duplicate title.
    expect(titles, hasLength(nexModulePlans.length * 2));
  });

  test('meditation and exercise are coming soon, not installable', () {
    for (final id in ['meditation', 'exercise']) {
      final plan = nexModulePlans.singleWhere((plan) => plan.id == id);
      expect(plan.stage, NexModuleStage.soon);
      expect(nexModuleActive(id, harness.preferences), isFalse);
    }
  });

  test('My Device is a planned entry, not an available module', () {
    final plan = nexModulePlans.singleWhere((plan) => plan.id == 'device-info');
    expect(plan.stage, NexModuleStage.planned);
    expect(nexModulesById.containsKey(plan.id), isFalse);
    expect(nexModuleActive(plan.id, harness.preferences), isFalse);
  });

  test('all modules start off in a fresh install', () {
    expect(nexModulesOn(harness.preferences), isEmpty);
  });

  for (final language in ['en', 'fa']) {
    for (final dark in [false, true]) {
      testWidgets('compact previews and search ($language, dark=$dark)', (
        tester,
      ) async {
        tester.view.physicalSize = const Size(360, 1000);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);
        final l10n = lookupAppLocalizations(Locale(language));
        final cycle = nexModules.first;
        await tester.pumpWidget(
          MaterialApp(
            locale: Locale(language),
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            theme: dark ? nexDarkTheme(liquidGlass: true) : nexLightTheme(),
            builder: (context, child) => MediaQuery(
              data: MediaQuery.of(context)
                  .copyWith(textScaler: const TextScaler.linear(1.6)),
              child: child!,
            ),
            home: ModulesScreen(
              services: harness.services,
              preferences: harness.preferences,
            ),
          ),
        );
        await tester.pumpAndSettle();
        final explore = find.textContaining(l10n.modulesExplore);
        await tester.scrollUntilVisible(
          explore,
          180,
          scrollable: find.byType(Scrollable).first,
        );
        await tester.ensureVisible(explore);
        await tester.tap(explore);
        await tester.pumpAndSettle();
        final card = find.byKey(const ValueKey('module-cycle'));
        expect(find.text(cycle.about(l10n)), findsNothing);
        await tester.scrollUntilVisible(
          card,
          180,
          scrollable: find.byType(Scrollable).first,
        );
        await Scrollable.ensureVisible(tester.element(card), alignment: 0.45);
        await tester.pumpAndSettle();
        await tester.tap(card);
        await tester.pumpAndSettle();
        expect(find.text(cycle.about(l10n)), findsOneWidget);
        expect(harness.preferences.cycleEnabled, isFalse);
        await tester.tap(find.byKey(const ValueKey('nex-sheet-handle')));
        await tester.pumpAndSettle();
        tester
            .state<ScrollableState>(find.byType(Scrollable).first)
            .position
            .jumpTo(0);
        await tester.pumpAndSettle();
        await tester.enterText(
          find.byKey(const ValueKey('modules-search')),
          'xyznomatch',
        );
        await tester.pumpAndSettle();
        expect(find.text(l10n.modulesSearchEmpty), findsOneWidget);
        expect(find.text(l10n.modulesResults), findsOneWidget);
        expect(find.byType(NexAdaptiveSegments<bool>), findsNothing);
        expect(card, findsNothing);
        final keyword = language == 'en'
            ? cycle.title(l10n).toUpperCase()
            : cycle.title(l10n).replaceAll('ک', 'ك').replaceAll('ی', 'ي');
        await tester.enterText(
          find.byKey(const ValueKey('modules-search')),
          keyword,
        );
        await tester.pumpAndSettle();
        expect(card, findsOneWidget);
        expect(find.byKey(const ValueKey('module-habits')), findsNothing);
        await tester.enterText(
          find.byKey(const ValueKey('modules-search')),
          language == 'fa' ? 'اذان' : 'prayer',
        );
        await tester.pumpAndSettle();
        final calendar = find.byKey(const ValueKey('plan-persian-calendar'));
        expect(calendar, findsOneWidget);
        expect(
          find.descendant(
            of: calendar,
            matching: find.text(l10n.moduleStageSoon),
          ),
          findsOneWidget,
        );
        expect(
          find.descendant(
            of: calendar,
            matching: find.byType(ButtonStyleButton),
          ),
          findsNothing,
        );
        await tester.enterText(
          find.byKey(const ValueKey('modules-search')),
          l10n.planDeviceInfoTitle,
        );
        await tester.pumpAndSettle();
        final device = find.byKey(const ValueKey('plan-device-info'));
        expect(device, findsOneWidget);
        expect(
          find.descendant(
            of: device,
            matching: find.text(l10n.moduleStagePlanned),
          ),
          findsOneWidget,
        );
        expect(
          find.byKey(const ValueKey('module-device-info-quick-add')),
          findsNothing,
        );
        expect(tester.takeException(), isNull);
      });
    }
  }

  testWidgets('the page lists discoverable modules, added ones first', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(800, 2000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    Future<void> show() async {
      await tester.pumpWidget(
        MaterialApp(
          locale: const Locale('en'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: ModulesScreen(
            services: harness.services,
            preferences: harness.preferences,
          ),
        ),
      );
      await tester.pumpAndSettle();
    }

    await show();
    expect(find.text('Nothing added yet'), findsOneWidget);
    final search = find.byKey(const ValueKey('modules-search'));
    final l10n = AppLocalizations.of(tester.element(search));
    await tester.enterText(search, l10n.planDeviceInfoTitle);
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('plan-device-info')), findsOneWidget);
    expect(find.text(l10n.modulesResults), findsOneWidget);
    expect(find.byType(NexAdaptiveSegments<bool>), findsNothing);
    await tester.enterText(search, '');
    await tester.pumpAndSettle();
    expect(find.text('Nothing added yet'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('modules-explore')));
    await tester.pumpAndSettle();
    for (final module in nexModules.where(
      (module) => !module.listedInModules,
    )) {
      expect(find.byKey(ValueKey('module-${module.id}')), findsNothing);
    }
    double? catalogHeight;
    for (final module in nexModules.where((module) => module.listedInModules)) {
      // Available and Soon cards occupy separate sections. Registry order
      // crosses those sections, so each lookup starts at the top of the list.
      tester
          .state<ScrollableState>(find.byType(Scrollable).first)
          .position
          .jumpTo(0);
      await tester.pumpAndSettle();
      final card = find.byKey(
        ValueKey('${module.available ? 'module' : 'plan'}-${module.id}'),
      );
      await tester.scrollUntilVisible(
        card,
        400,
        maxScrolls: 40,
        scrollable: find.byType(Scrollable).first,
      );
      expect(card, findsOneWidget);
      if (module.available) {
        final height = tester.getSize(card).height;
        catalogHeight ??= height;
        expect(height, catalogHeight, reason: module.id);
      }
      expect(find.byKey(ValueKey('module-${module.id}-add')), findsNothing);
    }
    tester
        .state<ScrollableState>(find.byType(Scrollable).first)
        .position
        .jumpTo(0);
    await tester.pumpAndSettle();

    await harness.preferences.setCycleEnabled(true);
    await tester.pumpAndSettle();
    expect(find.text('Nothing added yet'), findsNothing);
    await tester.tap(find.byKey(const ValueKey('module-cycle')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('module-cycle-open')), findsOneWidget);
    expect(find.byKey(const ValueKey('module-cycle-remove')), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('nex-sheet-handle')));
    await tester.pumpAndSettle();

    // What is coming is listed under it, with a badge and no button.
    await tester.scrollUntilVisible(
      find.byKey(const ValueKey('plan-telegram')),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    expect(
      find.descendant(
        of: find.byKey(const ValueKey('plan-telegram')),
        matching: find.text('Soon'),
      ),
      findsOneWidget,
    );
    expect(
      find.descendant(
        of: find.byKey(const ValueKey('plan-telegram')),
        matching: find.byType(ButtonStyleButton),
      ),
      findsNothing,
    );
    await tester.scrollUntilVisible(
      find.byKey(const ValueKey('modules-suggest')),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('Have an idea for a module? Tell us'), findsOneWidget);

    // It opens a sheet for the idea alone: no kind to pick, nothing to
    // attach.
    await tester.ensureVisible(find.byKey(const ValueKey('modules-suggest')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('modules-suggest')));
    await tester.pumpAndSettle();
    expect(find.text('An idea for a module'), findsOneWidget);
    expect(find.byKey(const ValueKey('module-idea-send')), findsOneWidget);
    expect(find.byType(SegmentedButton<FeedbackKind>), findsNothing);
    expect(find.byType(CheckboxListTile), findsNothing);
  });

  testWidgets(
    'adding is an installation you can watch, and removing undoes it',
    (tester) async {
      tester.view.physicalSize = const Size(800, 2000);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        MaterialApp(
          locale: const Locale('en'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: ModulesScreen(
            services: harness.services,
            preferences: harness.preferences,
          ),
        ),
      );
      await tester.pumpAndSettle();
      final prefs = harness.preferences;
      await tester.tap(find.byKey(const ValueKey('modules-explore')));
      await tester.pumpAndSettle();
      Finder key(String value) => find.byKey(ValueKey(value));
      final row = key('module-cycle');
      final add = key('module-cycle-quick-add');
      final remove = key('module-cycle-quick-remove');
      final fill = key('module-cycle-fill');
      final glyph = find.descendant(
        of: row,
        matching: find.byType(ModuleInstallGlyph),
      );
      ModuleInstallPhase glyphPhase() =>
          tester.widget<ModuleInstallGlyph>(glyph).phase;
      bool paintsOrbit() => tester
          .widgetList<CustomPaint>(
            find.descendant(of: glyph, matching: find.byType(CustomPaint)),
          )
          .any((paint) => paint.painter != null);

      final size = tester.getSize(row);
      expect(glyphPhase(), ModuleInstallPhase.idle);
      expect(paintsOrbit(), isFalse);
      await tester.tap(add);
      await tester.pump();
      await tester.pump(moduleInstallTime ~/ 2);
      expect(fill, findsOneWidget);
      expect(tester.getSize(fill), size);
      expect(glyphPhase(), ModuleInstallPhase.installing);
      expect(paintsOrbit(), isTrue);
      expect(tester.getSize(row), size);
      expect(find.byType(ModuleInstallProgress), findsNothing);
      expect(add, findsNothing);
      expect(remove, findsNothing);
      expect(prefs.cycleEnabled, isFalse);
      await tester.pumpAndSettle();
      expect(prefs.cycleEnabled, isTrue);
      expect(fill, findsNothing);
      expect(remove, findsOneWidget);
      expect(glyphPhase(), ModuleInstallPhase.idle);
      expect(paintsOrbit(), isFalse);
      expect(tester.getSize(row), size);
      expect(find.text('Cycle is in Modules now'), findsOneWidget);
      await tester.pump(const Duration(seconds: 7));
      await tester.pumpAndSettle();
      await tester.tap(remove);
      await tester.pumpAndSettle();
      await tester.tap(key('cycle-off-keep'));
      // Close the dialog, then sample the reverse fill before it settles.
      await tester.pump();
      for (var i = 0; i < 10 && !tester.any(fill); i++) {
        await tester.pump(moduleRemoveTime ~/ 12);
      }
      expect(fill, findsOneWidget);
      expect(glyphPhase(), ModuleInstallPhase.removing);
      expect(paintsOrbit(), isTrue);
      expect(tester.getSize(row), size);
      expect(add, findsNothing);
      expect(remove, findsNothing);
      await tester.pumpAndSettle();
      expect(prefs.cycleEnabled, isFalse);
      expect(add, findsOneWidget);
      expect(fill, findsNothing);
      expect(glyphPhase(), ModuleInstallPhase.idle);
      expect(paintsOrbit(), isFalse);
      expect(tester.getSize(row), size);
      await tester.pump(const Duration(seconds: 7));
      await tester.pumpAndSettle();
    },
  );

  testWidgets('an add finishes and its banner opens after leaving Modules', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(800, 2000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final prefs = harness.preferences;
    final l10n = lookupAppLocalizations(const Locale('en'));
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('en'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Builder(
          builder: (context) => Scaffold(
            body: Center(
              child: TextButton(
                onPressed: () => Navigator.push(
                  context,
                  NexPageRoute<void>(
                    builder: (_) => ModulesScreen(
                      services: harness.services,
                      preferences: prefs,
                    ),
                  ),
                ),
                child: const Text('open modules'),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    Future<void> openExplore() async {
      await tester.tap(find.text('open modules'));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('modules-explore')));
      await tester.pumpAndSettle();
    }

    // Leaving mid-installation still adds the module that was asked for.
    await openExplore();
    final habitsAdd = find.byKey(const ValueKey('module-habits-quick-add'));
    await tester.scrollUntilVisible(
      habitsAdd,
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(habitsAdd);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));
    Navigator.of(tester.element(find.byType(ModulesScreen))).pop();
    await tester.pumpAndSettle();
    expect(find.byType(ModulesScreen), findsNothing);
    expect(prefs.isModuleOn('habits'), isTrue);
    await tester.pump(const Duration(seconds: 7));
    await tester.pumpAndSettle();

    // The added banner outlives the page, and its Open still opens.
    await openExplore();
    final pauseAdd = find.byKey(const ValueKey('module-pause-quick-add'));
    await tester.scrollUntilVisible(
      pauseAdd,
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(pauseAdd);
    await tester.pumpAndSettle();
    expect(find.text(l10n.moduleAddedBanner(l10n.pauseTitle)), findsOneWidget);
    Navigator.of(tester.element(find.byType(ModulesScreen))).pop();
    await tester.pumpAndSettle();
    expect(find.byType(ModulesScreen), findsNothing);
    await tester.tap(find.text(l10n.moduleOpen));
    await tester.pumpAndSettle();
    expect(find.byType(PauseScreen), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('with animations removed, adding is immediate', (tester) async {
    tester.view.physicalSize = const Size(800, 2000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('en'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(disableAnimations: true),
          child: child!,
        ),
        home: ModulesScreen(
          services: harness.services,
          preferences: harness.preferences,
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('modules-explore')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('module-cycle-quick-add')));
    await tester.pump();
    await tester.pump();
    await tester.pump();
    expect(harness.preferences.cycleEnabled, isTrue);
    await tester.pump(const Duration(seconds: 7));
    await tester.pumpAndSettle();
  });
}
