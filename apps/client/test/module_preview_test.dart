import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nex_client/modules/module_registry.dart';
import 'package:nex_client/modules/module_rollout.dart';
import 'package:nex_client/modules/module_api.dart';
import 'package:nex_client/platform/nex_preferences.dart';
import 'package:nex_client/platform/nex_services.dart';
import 'package:nex_client/screens/modules_screen.dart';

import 'support/nex_harness.dart';

void main() {
  final moduleIds = nexModules
      .whereType<NexStoredModule>()
      .map((m) => m.id)
      .toSet();
  // Only the ones listed in module_rollout.dart are available (Cycle, which is
  // not a stored add-on); the add-ons are Soon again until each is finished.
  final reviewed = moduleIds.where(nexModuleAvailable).toSet();
  final paused = moduleIds.difference(reviewed);
  late NexTestHarness harness;
  setUp(
    () async => harness = await NexTestHarness.create(name: 'nex_preview_'),
  );
  tearDown(() => harness.dispose());

  test('all shipped add-ons are available; their code '
      'stays', () {
    // Cycle; Pause, which is first-party; and the add-ons reviewed and turned
    // on since 2.4.0 — five more of them in 2.8.1.
    const back = {
      'occasions',
      'words',
      'habits',
      'converter',
      'warranty',
      'gold',
      'smoke_free',
      'lent_borrowed',
      'prompt_studio',
      'security_tools',
      // 2.8.4.
      'parking',
      'medicine',
      'cheques',
      'maintenance',
      'expenses',
      'price_lens',
      'assets',
      'family_fund',
      // 2.9.14.
      'installments',
      'notebooks',
      'beauty_services',
      'orders_projects',
      'sessions_learning',
      'home_care',
      'personal_journals',
      'my_library',
      'damavand',
    };
    expect(nexAvailableModuleIds, {'cycle', 'pause', ...back});
    expect(reviewed, back);
    expect(paused, moduleIds.difference(back));
    expect(paused, isEmpty);
    expect(
      moduleIds,
      containsAll(['prompt_studio', 'security_tools', 'cheques']),
    );
    expect(moduleIds, hasLength(27));
  });

  test(
    'a paused add-on keeps its installation choice and is not active',
    () async {
      // No add-on is Soon since 2.8.4: one a later build has not shipped.
      await harness.preferences.setModuleOn('future_module', true);
      expect(harness.preferences.isModuleOn('future_module'), isTrue);
      expect(nexModulesOn(harness.preferences), isEmpty);
      final reloaded = await NexPreferences.load();
      addTearDown(reloaded.dispose);
      expect(reloaded.isModuleOn('future_module'), isTrue);
    },
  );

  test('all modules default off, including the 2.9.14 add-ons', () {
    expect(moduleIds, hasLength(27));
    expect(
      nexModules.whereType<NexStoredModule>().map((m) => m.id).toSet(),
      moduleIds,
    );
    expect(nexModulesOn(harness.preferences), isEmpty);
    expect(harness.preferences.cycleEnabled, isFalse);
    expect(harness.preferences.isModuleOn('future_module'), isFalse);
  });

  test(
    'removing a preview module survives reload without disabling others',
    () async {
      for (final id in moduleIds) {
        await harness.preferences.setModuleOn(id, true);
      }
      await harness.preferences.setModuleOn('habits', false);
      final reloaded = await NexPreferences.load();
      addTearDown(reloaded.dispose);
      expect(reloaded.isModuleOn('habits'), isFalse);
      for (final id in moduleIds.difference({'habits'})) {
        expect(reloaded.isModuleOn(id), isTrue, reason: id);
      }
      await reloaded.setModuleOn('habits', true);
      for (final id in moduleIds) {
        expect(reloaded.isModuleOn(id), isTrue, reason: id);
      }
    },
  );

  test(
    'identical record keys stay isolated across all stored modules',
    () async {
      for (final id in moduleIds) {
        await NexModuleStore(
          harness.services,
          id,
        ).put('sample', 'same-id', {'owner': id});
      }
      await harness.services.moduleDeleteAll('habits');
      for (final id in moduleIds) {
        expect(
          await NexModuleStore(harness.services, id).get('sample', 'same-id'),
          id == 'habits' ? isNull : {'owner': id},
        );
      }
      expect(await harness.services.timeline(), isEmpty);
      expect(await harness.services.cyclePeriods(), isEmpty);
    },
  );

  for (final locale in ['en', 'fa']) {
    testWidgets('every reviewed add-on has a Modules launch action ($locale)', (
      tester,
    ) async {
      for (final id in moduleIds) {
        await harness.preferences.setModuleOn(id, true);
      }
      tester.view.physicalSize = const Size(400, 4200);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        MaterialApp(
          locale: Locale(locale),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          theme: locale == 'fa'
              ? nexDarkTheme(liquidGlass: true)
              : nexLightTheme(),
          home: ModulesScreen(
            services: harness.services,
            preferences: harness.preferences,
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(
        nexModulesOn(harness.preferences).map((m) => m.id).toSet(),
        reviewed,
      );
      final listed = reviewed
          .where((id) => nexModulesById[id]?.listedInModules ?? false)
          .toSet();
      for (final id in moduleIds) {
        expect(harness.preferences.isModuleOn(id), isTrue);
        expect(
          find.byKey(ValueKey('module-$id-go')),
          listed.contains(id) ? findsOneWidget : findsNothing,
        );
      }
      expect(tester.takeException(), isNull);
      expect(await harness.services.timeline(), isEmpty);
    });
  }
}
