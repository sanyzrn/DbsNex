import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nex_client/l10n/app_localizations.dart';
import 'package:nex_client/modules/module_segments.dart';
import 'package:nex_client/modules/module_plans.dart';
import 'package:nex_client/modules/module_registry.dart';
import 'package:nex_client/modules/nex_module_store.dart';
import 'package:nex_client/screens/module_settings_screen.dart';
import 'package:nex_client/screens/module_shelves.dart';
import 'package:nex_client/screens/modules_screen.dart';
import 'package:nex_client/widgets/nex_text_field.dart';

import 'support/nex_harness.dart';

/// Tools and modules, arranged (2.8.3): pins in plain sight and in an order
/// of one's own, modules in the order one wants them, shelves to narrow the
/// Modules page, the one action on a closed card, and "I want this" on what
/// is still to come.
void main() {
  late NexTestHarness harness;

  setUp(() async => harness = await NexTestHarness.create(name: 'nex_arr_'));
  tearDown(() => harness.dispose());

  Future<void> show(WidgetTester tester, Widget home) async {
    tester.view.physicalSize = const Size(800, 2400);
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
        home: home,
      ),
    );
    await tester.pumpAndSettle();
  }

  for (final locale in ['en', 'fa']) {
    testWidgets('Home dock opens compact shelf and local details ($locale)', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(390, 600);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final prefs = harness.preferences;
      await prefs.setLocale(locale);
      await prefs.setModuleOn('habits', true);
      await NexModuleStore(harness.services, 'habits').put('habit', 'daily', {
        'name': 'Private habit name',
        'schedule': 'daily',
        'goal': 1,
        'createdAt': DateTime.now()
            .subtract(const Duration(days: 2))
            .toIso8601String(),
      });
      await tester.pumpWidget(harness.app());
      await tester.pumpAndSettle();
      final l = lookupAppLocalizations(Locale(locale));
      await tester.tap(find.byTooltip(l.modulesTitle));
      await tester.pumpAndSettle();
      final shelfScroll = find
          .descendant(
            of: find.byType(ModulesScreen),
            matching: find.byWidgetPredicate(
              (widget) =>
                  widget is Scrollable &&
                  widget.axisDirection == AxisDirection.down,
            ),
          )
          .first;
      final compactCard = find.byKey(const ValueKey('module-habits-go'));
      await tester.scrollUntilVisible(
        compactCard,
        100,
        scrollable: shelfScroll,
      );
      expect(compactCard, findsOneWidget);
      expect(find.text(l.pinHabitsProgress(0, 1)), findsNothing);
      final modeButton = find.byKey(const ValueKey('modules-details'));
      await tester.ensureVisible(modeButton);
      await tester.pumpAndSettle();
      expect(find.text(l.modulesDetailMode), findsOneWidget);
      await tester.tap(modeButton.hitTestable());
      await tester.pumpAndSettle();
      expect(find.text(l.modulesCompactMode), findsOneWidget);
      final card = find.byKey(const ValueKey('details-habits'));
      // Details insert a privacy row above the lazy cards. The card may
      // not be built yet at this viewport height, especially in Persian.
      await tester.scrollUntilVisible(card, 100, scrollable: shelfScroll);
      await tester.pumpAndSettle();
      expect(card, findsOneWidget);
      expect(
        Directionality.of(tester.element(card)),
        locale == 'fa' ? TextDirection.rtl : TextDirection.ltr,
      );
      expect(
        find.descendant(
          of: card,
          matching: find.text(l.pinHabitsProgress(0, 1)),
        ),
        findsOneWidget,
      );
      expect(find.text('Private habit name'), findsNothing);
      await tester.scrollUntilVisible(
        modeButton,
        -100,
        scrollable: shelfScroll,
      );
      await tester.pumpAndSettle();
      await tester.tap(modeButton.hitTestable());
      await tester.pumpAndSettle();
      expect(find.text(l.modulesDetailMode), findsOneWidget);
      await tester.scrollUntilVisible(
        compactCard,
        100,
        scrollable: shelfScroll,
      );
      expect(compactCard, findsOneWidget);
      expect(card, findsNothing);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('installed preview can remove; keeping or deleting is explicit', (
    tester,
  ) async {
    final prefs = harness.preferences;
    final records = NexModuleStore(harness.services, 'habits');
    await prefs.setModuleOn('habits', true);
    await records.put('habit', 'one', {'name': 'Water'});
    await show(
      tester,
      ModulesScreen(services: harness.services, preferences: prefs),
    );
    final l10n = lookupAppLocalizations(const Locale('en'));
    Finder key(String value) => find.byKey(ValueKey(value));
    Future<void> openRemoval() async {
      final card = key('module-habits-go');
      await tester.ensureVisible(card);
      await tester.tap(card);
      await tester.pumpAndSettle();
      expect(key('module-habits-open'), findsOneWidget);
      await tester.tap(key('module-habits-remove'));
      await tester.pumpAndSettle();
      expect(key('module-habits-off-keep'), findsOneWidget);
      expect(key('module-habits-off-delete'), findsOneWidget);
      expect(prefs.isModuleOn('habits'), isTrue);
      expect(await records.get('habit', 'one'), isNotNull);
    }

    await openRemoval();
    await tester.tap(find.text(l10n.cancel));
    await tester.pumpAndSettle();
    expect(prefs.isModuleOn('habits'), isTrue);
    expect(await records.get('habit', 'one'), isNotNull);

    await openRemoval();
    await tester.tap(key('module-habits-off-keep'));
    await tester.pumpAndSettle();
    expect(prefs.isModuleOn('habits'), isFalse);
    expect(await records.get('habit', 'one'), isNotNull);
    expect(key('module-habits-go'), findsNothing);

    await prefs.setModuleOn('habits', true);
    await tester.pumpAndSettle();
    await openRemoval();
    await tester.tap(key('module-habits-off-delete'));
    await tester.pumpAndSettle();
    expect(prefs.isModuleOn('habits'), isFalse);
    expect(await records.get('habit', 'one'), isNull);
    expect(key('module-habits-go'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Tools has Arrange; a pin there is one tap, and what is on '
      'home is listed first', (tester) async {
    final prefs = harness.preferences;
    await prefs.setModuleOn('gold', true);
    await show(
      tester,
      ModulesScreen(services: harness.services, preferences: prefs),
    );
    await tester.tap(find.byKey(const ValueKey('modules-arrange')));
    await tester.pumpAndSettle();
    expect(find.byType(ModuleSettingsScreen), findsOneWidget);
    expect(find.text('On your home screen'), findsOneWidget);
    expect(find.text('No pinned module shortcuts yet.'), findsOneWidget);

    // Gold, from "Your modules", onto the home screen.
    final gold = find.byKey(const ValueKey('arrange-modules-module.gold'));
    expect(gold, findsOneWidget);
    await tester.tap(
      find.descendant(of: gold, matching: find.byTooltip('Pin to home')),
    );
    await tester.pumpAndSettle();
    expect(prefs.pinnedTools, ['module.gold']);
    expect(
      find.byKey(const ValueKey('arrange-home-module.gold')),
      findsOneWidget,
    );
  });

  testWidgets('dragging puts pinned tools and modules in a new order', (
    tester,
  ) async {
    final prefs = harness.preferences;
    for (final id in ['gold', 'words', 'habits']) {
      await prefs.setModuleOn(id, true);
    }
    const vault = ['vault.password', 'vault.card', 'vault.message'];
    await prefs.setPinnedTools([
      vault[0],
      'module.gold',
      vault[1],
      'module.words',
      vault[2],
    ]);
    await prefs.setModuleOrder(['habits', 'gold', 'words']);
    await show(
      tester,
      ModulesScreen(services: harness.services, preferences: prefs),
    );
    await tester.tap(find.byKey(const ValueKey('modules-arrange')));
    await tester.pumpAndSettle();
    for (final id in vault) {
      expect(find.byKey(ValueKey('arrange-home-$id')), findsNothing);
      expect(find.byKey(ValueKey('arrange-private-$id')), findsNothing);
    }
    final handle = find.descendant(
      of: find.byKey(const ValueKey('arrange-home-module.words')),
      matching: find.byIcon(Icons.drag_indicator),
    );
    final gesture = await tester.startGesture(tester.getCenter(handle));
    await tester.pump(const Duration(milliseconds: 100));
    await gesture.moveBy(const Offset(0, -120));
    await tester.pump();
    await gesture.up();
    await tester.pumpAndSettle();
    expect(prefs.pinnedTools, [
      vault[0],
      'module.words',
      vault[1],
      'module.gold',
      vault[2],
    ]);
    expect(prefs.moduleOrder, ['habits', 'gold', 'words']);

    final shelf = find.byKey(const ValueKey('arrange-modules-module.gold'));
    final grip = find.descendant(
      of: shelf,
      matching: find.byIcon(Icons.drag_indicator),
    );
    final shelfDrag = await tester.startGesture(tester.getCenter(grip));
    await tester.pump(const Duration(milliseconds: 100));
    await shelfDrag.moveBy(const Offset(0, -120));
    await tester.pump();
    await shelfDrag.up();
    await tester.pumpAndSettle();
    expect(prefs.moduleOrder, ['gold', 'habits', 'words']);
    await tester.tap(
      find.descendant(of: shelf, matching: find.byTooltip('Unpin from home')),
    );
    await tester.pumpAndSettle();
    expect(prefs.pinnedTools, [vault[0], 'module.words', vault[1], vault[2]]);
    expect(prefs.moduleOrder, ['gold', 'habits', 'words']);
  });

  testWidgets('Modules: a count, shelves that narrow it, and Add on the '
      'closed card', (tester) async {
    final prefs = harness.preferences;
    await show(
      tester,
      ModulesScreen(services: harness.services, preferences: prefs),
    );
    final available = nexModules
        .where((m) => m.available && m.listedInModules)
        .length;
    expect(find.text('Explore  $available'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('modules-explore')));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const ValueKey('modules-shelf-money')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('module-gold')), findsOneWidget);
    expect(find.byKey(const ValueKey('module-words')), findsNothing);
    expect(nexModuleCategory('gold'), 'money');
    expect(nexModuleCategory('somebody_elses'), 'everyday');

    await tester.tap(
      find.descendant(
        of: find.byKey(const ValueKey('module-gold')),
        matching: find.text(
          nexModules
              .firstWhere((module) => module.id == 'gold')
              .title(lookupAppLocalizations(const Locale('en'))),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('module-gold-add')), findsOneWidget);
    expect(find.byKey(const ValueKey('module-gold-remove')), findsNothing);
    await tester.tap(find.byKey(const ValueKey('nex-sheet-handle')));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const ValueKey('module-gold-quick-add')));
    await tester.pump();
    await tester.pump();
    await tester.pumpAndSettle();
    expect(prefs.isModuleOn('gold'), isTrue);
    expect(find.byKey(const ValueKey('module-gold-quick-add')), findsNothing);
    await tester.pump(const Duration(seconds: 7));
    await tester.pumpAndSettle();
  });

  for (final locale in ['fa', 'en']) {
    testWidgets('Explore can remove an added module in its row ($locale)', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(320, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final prefs = harness.preferences;
      final records = NexModuleStore(harness.services, 'habits');
      await prefs.setLocale(locale);
      await prefs.setModuleOn('habits', true);
      await records.put('habit', 'one', {'name': 'Water'});
      await tester.pumpWidget(
        MaterialApp(
          locale: Locale(locale),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context).copyWith(
              textScaler: const TextScaler.linear(1.6),
              disableAnimations: true,
            ),
            child: child!,
          ),
          home: ModulesScreen(services: harness.services, preferences: prefs),
        ),
      );
      await tester.pumpAndSettle();
      final l10n = lookupAppLocalizations(Locale(locale));
      Finder key(String value) => find.byKey(ValueKey(value));
      final explore = find.descendant(
        of: find.byType(NexAdaptiveSegments<bool>),
        matching: find.textContaining(l10n.modulesExplore),
      );
      await tester.ensureVisible(explore);
      await tester.tap(explore);
      await tester.pumpAndSettle();
      final row = key('module-habits');
      final action = key('module-habits-quick-remove');
      final add = key('module-habits-quick-add');
      final vertical = find
          .descendant(
            of: find.byType(ModulesScreen),
            matching: find.byWidgetPredicate(
              (widget) =>
                  widget is Scrollable &&
                  widget.axisDirection == AxisDirection.down,
            ),
          )
          .first;
      await tester.scrollUntilVisible(action, 100, scrollable: vertical);
      await Scrollable.ensureVisible(tester.element(action), alignment: 0.5);
      await tester.pumpAndSettle();
      expect(action.hitTestable(), findsOneWidget);
      final before = tester.getSize(row);
      final actionX = tester.getCenter(action).dx;
      final button = tester.widget<IconButton>(action);
      expect((button.icon as Icon).icon, Icons.remove_rounded);
      expect(button.tooltip, l10n.moduleRemove);
      expect(button.color, Theme.of(tester.element(action)).colorScheme.error);
      expect(tester.getSize(action), const Size.square(48));
      expect(
        find.descendant(of: row, matching: find.text(l10n.modulesAdded)),
        findsNothing,
      );
      expect(tester.getSize(key('module-cycle')).height, before.height);

      await tester.tap(action);
      await tester.pumpAndSettle();
      expect(key('module-habits-off-keep'), findsOneWidget);
      expect(prefs.isModuleOn('habits'), isTrue);
      await tester.tap(key('module-habits-off-keep'));
      await tester.pumpAndSettle();
      expect(prefs.isModuleOn('habits'), isFalse);
      expect(await records.get('habit', 'one'), isNotNull);
      expect(action, findsNothing);
      expect(add, findsOneWidget);
      expect(tester.getSize(row), before);
      expect(tester.getCenter(add).dx, actionX);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('a module still to come can be wanted, and said so', (
    tester,
  ) async {
    final prefs = harness.preferences;
    final plan = nexModulePlans.first;
    await show(
      tester,
      ModulesScreen(services: harness.services, preferences: prefs),
    );
    await tester.tap(find.byKey(const ValueKey('modules-explore')));
    await tester.pumpAndSettle();
    final want = find.byKey(ValueKey('plan-${plan.id}-want'));
    await tester.scrollUntilVisible(
      want,
      300,
      scrollable: find.byType(Scrollable).first,
    );
    expect(
      find.descendant(of: want, matching: find.text('I want this')),
      findsOneWidget,
    );
    await tester.ensureVisible(want);
    await tester.pumpAndSettle();
    await tester.tap(want);
    await tester.pumpAndSettle();
    expect(prefs.wantedModules, {plan.id});
    expect(find.text('Tell them'), findsOneWidget);
    expect(
      find.descendant(of: want, matching: find.text('You want this')),
      findsOneWidget,
    );
    await tester.tap(want);
    await tester.pumpAndSettle();
    expect(prefs.wantedModules, isEmpty);
    // Taking the mark back takes the invitation to tell the developer too.
    expect(find.text('Tell them'), findsNothing);
    await tester.pump(const Duration(seconds: 7));
    await tester.pumpAndSettle();
  });

  testWidgets(
    'taking back one wanted module leaves the other module\'s banner and action',
    (tester) async {
      final prefs = harness.preferences;
      final first = nexModulePlans[0];
      final second = nexModulePlans[1];
      final l10n = lookupAppLocalizations(const Locale('en'));
      await show(
        tester,
        ModulesScreen(services: harness.services, preferences: prefs),
      );
      await tester.tap(find.byKey(const ValueKey('modules-explore')));
      await tester.pumpAndSettle();

      Future<void> want(NexModulePlan plan) async {
        final button = find.byKey(ValueKey('plan-${plan.id}-want'));
        await tester.scrollUntilVisible(
          button,
          300,
          scrollable: find.byType(Scrollable).first,
        );
        await tester.ensureVisible(button);
        await tester.pumpAndSettle();
        await tester.tap(button);
        await tester.pumpAndSettle();
      }

      await want(first);
      await want(second);
      expect(prefs.wantedModules, {first.id, second.id});

      // Take the first mark back: only its banner goes. The second mark and
      // its offer to tell the developer stay.
      await want(first);
      expect(prefs.wantedModules, {second.id});
      expect(find.text(l10n.moduleWantBanner), findsOneWidget);

      await tester.tap(find.text(l10n.moduleWantTell));
      await tester.pumpAndSettle();
      final idea = find.byKey(const ValueKey('module-idea-text'));
      expect(idea, findsOneWidget);
      final text = tester.widget<NexTextField>(idea).controller.text;
      expect(text, contains(second.title(l10n)));
      expect(text, isNot(contains(first.title(l10n))));
      await tester.pump(const Duration(seconds: 7));
      await tester.pumpAndSettle();
    },
  );
}
