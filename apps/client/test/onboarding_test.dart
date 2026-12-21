import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nex_ui/nex_ui.dart';
import 'package:path/path.dart' as p;
import 'package:shared_preferences/shared_preferences.dart';

import 'package:nex_client/app.dart';
import 'package:nex_ai/cloud.dart';
import 'package:nex_client/platform/backup_policy.dart';
import 'package:nex_client/platform/nex_preferences.dart';
import 'package:nex_client/platform/nex_services.dart';
import 'package:nex_client/screens/onboarding_screen.dart';
import 'package:nex_client/screens/timeline_screen.dart';
import 'package:nex_client/widgets/first_run_tour.dart';

import 'support/in_process_db.dart';

/// The one test file that does *not* mark onboarding done in setUp — every
/// other one does, because an empty preference store is a first-ever launch.
void main() {
  late Directory tmp;
  late NexServices services;
  late NexPreferences preferences;

  Future<NexServices> testServices(Directory tmp) async {
    final dbPath = p.join(tmp.path, 'nex.sqlite');
    final mediaDir = p.join(tmp.path, 'media');
    final backupDir = p.join(tmp.path, 'backups');
    Directory(mediaDir).createSync(recursive: true);
    Directory(backupDir).createSync(recursive: true);
    return NexServices.forTest(
      worker: InProcessDb(dbPath: dbPath, deviceId: 'test'),
      deviceId: 'test',
      preferences: await NexPreferences.load(),
      backupPolicy: BackupPolicy(await SharedPreferences.getInstance()),
      dbPath: dbPath,
      mediaDir: mediaDir,
      backupDir: backupDir,
    );
  }

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    tmp = Directory.systemTemp.createTempSync('nex_onboarding_');
    services = await testServices(tmp);
    preferences = await NexPreferences.load();
    await preferences.setLocale('en');
  });

  tearDown(() async {
    await services.dispose();
    if (tmp.existsSync()) tmp.deleteSync(recursive: true);
  });

  /// Taps through the pages of prose to the step that asks for something.
  ///
  /// Counted rather than hard-coded: this used to be `for (i < 4)` in three
  /// places, so every page added to onboarding broke three tests that had
  /// nothing to do with it.
  Future<void> reachSetup(WidgetTester tester) async {
    for (var guard = 0; guard < 12; guard++) {
      if (find.text('A few quick choices').evaluate().isNotEmpty) return;
      await tester.tap(find.text('Next'));
      await tester.pumpAndSettle();
    }
    fail('never reached the setup step');
  }

  testWidgets('a fresh install starts in Persian even on an English device', (
    tester,
  ) async {
    tester.binding.platformDispatcher.localeTestValue = const Locale(
      'en',
      'US',
    );
    addTearDown(tester.binding.platformDispatcher.clearLocaleTestValue);
    SharedPreferences.setMockInitialValues({});
    preferences = await NexPreferences.load();
    expect(preferences.locale, const Locale('fa'));
    expect(preferences.onboardingComplete, isFalse);
    final reloaded = await NexPreferences.load();
    addTearDown(reloaded.dispose);
    expect(reloaded.locale, const Locale('fa'));
    expect(reloaded.onboardingComplete, isFalse);

    await tester.pumpWidget(
      NexApp(services: services, preferences: preferences),
    );
    await tester.pumpAndSettle();
    final context = tester.element(find.byType(OnboardingScreen));
    expect(Localizations.localeOf(context).languageCode, 'fa');
    expect(Directionality.of(context), TextDirection.rtl);
  });

  for (final locale in ['en', 'fa', 'system', null]) {
    test(
      'an existing install preserves its language choice: $locale',
      () async {
        SharedPreferences.setMockInitialValues({
          'nex.device_id': 'existing',
          'appearance.locale': ?locale,
        });
        final existing = await NexPreferences.load();
        addTearDown(existing.dispose);
        expect(
          existing.locale,
          locale == null || locale == 'system' ? null : Locale(locale),
        );
      },
    );
  }

  testWidgets('the Next button can be read in all four modes', (tester) async {
    // The bug this pins was invisible to the token tests, because it was not
    // a token: the label was handed `textTheme.titleSmall`, whose colour is
    // the page's ink, and that overrode the foreground the button sets. In
    // the dark theme it came out near-white on a pale blue — 1.82:1 — while
    // the arrow beside it, which takes no colour of its own and therefore
    // kept the button's, looked right.
    for (final mode in NexAppearanceMode.values) {
      await preferences.setAppearanceMode(mode);
      await tester.pumpWidget(
        NexApp(services: services, preferences: preferences),
      );
      await tester.pumpAndSettle();

      final label = tester.widget<Text>(find.text('Next'));
      // From the label's own element, not `find.byType(FilledButton)`:
      // `FilledButton.icon` builds a `_FilledButtonWithIcon`, and `byType`
      // compares runtime types exactly, so that finder matches nothing.
      final theme = Theme.of(tester.element(find.text('Next')));
      final fill = theme.filledButtonTheme.style!.backgroundColor!.resolve({})!;
      final ink = label.style?.color;
      expect(
        ink,
        isNotNull,
        reason:
            'a label with no colour of its own inherits the page ink, which '
            'is the whole failure — $mode',
      );
      expect(
        nexContrastRatio(ink!, fill),
        greaterThanOrEqualTo(4.5),
        reason: 'Next is unreadable on its own fill in $mode',
      );
    }
  });

  testWidgets('a first launch opens on onboarding, not the timeline', (
    tester,
  ) async {
    expect(preferences.onboardingComplete, isFalse);
    await tester.pumpWidget(
      NexApp(services: services, preferences: preferences),
    );
    await tester.pumpAndSettle();

    expect(find.byType(OnboardingScreen), findsOneWidget);
    expect(find.byType(TimelineScreen), findsNothing);
  });

  testWidgets('an install that has run before never sees onboarding', (
    tester,
  ) async {
    // The migration's whole job: any preference at all means this app has been
    // used, and nobody with a library gets introduced to it. The device id is
    // written by bootstrap on every launch after the first, so it stands in
    // for "not a fresh install" here.
    SharedPreferences.setMockInitialValues({'nex.device_id': 'abc'});
    final existing = await NexPreferences.load();

    expect(existing.onboardingComplete, isTrue);
  });

  testWidgets('finishing without a name is allowed and stores nothing', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(900, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      NexApp(services: services, preferences: preferences),
    );
    await tester.pumpAndSettle();

    await reachSetup(tester);
    expect(find.text('A few quick choices'), findsOneWidget);

    // A name is no longer demanded. Finishing without one goes straight
    // through, and nothing is written on the user's behalf.
    await tester.tap(find.text('Start using Nex'));
    await tester.pumpAndSettle();

    expect(preferences.displayName, isNull);
    expect(preferences.onboardingComplete, isTrue);
    expect(find.byType(TimelineScreen), findsOneWidget);
    expect(find.byType(OnboardingScreen), findsNothing);
  });

  testWidgets('a name typed on the last page is saved through', (tester) async {
    tester.view.physicalSize = const Size(900, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      NexApp(services: services, preferences: preferences),
    );
    await tester.pumpAndSettle();

    await reachSetup(tester);
    await tester.enterText(find.byType(TextField).first, 'Saeed');
    await tester.pumpAndSettle();
    await tester.tap(find.text('Start using Nex'));
    await tester.pumpAndSettle();

    expect(preferences.displayName, 'Saeed');
    expect(preferences.onboardingComplete, isTrue);
    // Swapped, not stacked: there is nothing behind the timeline to go back to.
    expect(find.byType(TimelineScreen), findsOneWidget);
    expect(find.byType(OnboardingScreen), findsNothing);
  });

  testWidgets('Skip skips, and lands somewhere you can write', (tester) async {
    tester.view.physicalSize = const Size(900, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      NexApp(services: services, preferences: preferences),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Skip'));
    await tester.pumpAndSettle();

    // Skip used to jump to the one page it could not leave, which made the
    // word untrue. Every choice on that page is in Settings under the same
    // labels, so there is nothing here worth holding a fresh install for.
    expect(preferences.onboardingComplete, isTrue);
    expect(find.byType(TimelineScreen), findsOneWidget);
    expect(find.byType(OnboardingScreen), findsNothing);
    // Nothing was invented on the user's behalf on the way past.
    expect(preferences.displayName, anyOf(isNull, isEmpty));
  });

  testWidgets('a fresh install is not toured before it has a note', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(900, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      NexApp(services: services, preferences: preferences),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Skip'));
    await tester.pumpAndSettle();

    // Two tutorials back to back was the complaint: five pages of prose and
    // then four stops of overlay, before anywhere to write. The timeline is
    // empty, so the tour has nothing to point at and does not open.
    expect(find.byType(FirstRunTour), findsNothing);
    expect(preferences.tourComplete, isFalse);

    // It is still owed, and falls due once there is a note to talk about —
    // or would be, were the walkthrough not switched off. Written against
    // the flag rather than against today's answer, so that whichever way
    // `nexFirstRunTourEnabled` is set, this still says what the rule is.
    await services.captureText('the first thing I wrote');
    await services.refreshTimeline();
    await tester.pumpAndSettle();

    expect(
      find.byType(FirstRunTour),
      nexFirstRunTourEnabled ? findsOneWidget : findsNothing,
      reason: 'see nexFirstRunTourEnabled',
    );
  });

  testWidgets('the setup page applies each choice as it is made', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(900, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      NexApp(services: services, preferences: preferences),
    );
    await tester.pumpAndSettle();
    await reachSetup(tester);

    // The theme and the language take effect under the user as they pick,
    // rather than waiting for the last button — picking Persian and only
    // finding out on the next screen that it took would be a worse way to ask.
    expect(preferences.themeMode, ThemeMode.system);
    await tester.tap(find.text('Dark'));
    await tester.pumpAndSettle();
    expect(preferences.themeMode, ThemeMode.dark);

    // List or grid, asked before there are any notes (2.6.28).
    expect(preferences.timelineGrid, isFalse);
    await tester.ensureVisible(find.text('Grid'));
    await tester.tap(find.text('Grid'));
    await tester.pumpAndSettle();
    expect(preferences.timelineGrid, isTrue);

    await tester.tap(find.text('فارسی'));
    await tester.pumpAndSettle();
    expect(preferences.locale?.languageCode, 'fa');

    // The AI's language is not asked at the door (UX-04): intelligence is
    // off until a provider is added, so it keeps its default.
    expect(find.text('زبان خروجی هوش مصنوعی'), findsNothing);
    expect(preferences.aiOutputLanguage, AiOutputLanguage.auto);
  });

  testWidgets(
    'the last page shows the greeting the name buys, as it is typed',
    (tester) async {
      tester.view.physicalSize = const Size(900, 2400);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(
        NexApp(services: services, preferences: preferences),
      );
      await tester.pumpAndSettle();
      await reachSetup(tester);

      // No name: the phrase on its own, with no dangling comma.
      expect(find.textContaining(RegExp(r'[,،]\s*$')), findsNothing);

      // The opening varies by hour ("Morning, Saeed" or "Hey Saeed").
      // Require a complete greeting around the typed name in both languages.
      await tester.enterText(find.byType(TextField).first, 'Saeed');
      await tester.pumpAndSettle();
      expect(find.textContaining(RegExp(r'^.+ Saeed, .+$')), findsOneWidget);

      await tester.enterText(find.byType(TextField).first, 'سعید');
      await tester.pumpAndSettle();
      expect(find.textContaining(RegExp(r'^.+سعید[، ]+.+$')), findsOneWidget);

      // Nothing is written until the end: the preview is only a preview.
      expect(preferences.displayName, isNull);
    },
  );

  testWidgets('the progress bar says where you are to a screen reader', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(900, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final semantics = tester.ensureSemantics();

    await tester.pumpWidget(
      NexApp(services: services, preferences: preferences),
    );
    await tester.pumpAndSettle();
    // Six on a phone: the modules page (2.8.4) comes before the choices.
    expect(find.bySemanticsLabel('Step 1 of 6'), findsOneWidget);

    await tester.tap(find.text('Next'));
    await tester.pumpAndSettle();
    expect(find.bySemanticsLabel('Step 2 of 6'), findsOneWidget);
    semantics.dispose();
  });

  testWidgets('the modules page adds a module as it is tapped (2.8.4)', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(900, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      NexApp(services: services, preferences: preferences),
    );
    await tester.pumpAndSettle();
    for (var guard = 0; guard < 8; guard++) {
      if (find.text('Small tools, when you want them').evaluate().isNotEmpty) {
        break;
      }
      await tester.tap(find.text('Next'));
      await tester.pumpAndSettle();
    }
    expect(find.text('Small tools, when you want them'), findsOneWidget);
    // Cycle asks its own questions in Tools; it is not offered here.
    expect(find.byKey(const ValueKey('onboarding-module-cycle')), findsNothing);
    final habits = find.byKey(const ValueKey('onboarding-module-habits'));
    await tester.ensureVisible(habits);
    await tester.tap(habits);
    await tester.pumpAndSettle();
    expect(preferences.isModuleOn('habits'), isTrue);
    expect(tester.widget<FilterChip>(habits).selected, isTrue);
    // Every add-on available on a phone is offered (2.8.4: all of them).
    expect(
      find.byKey(const ValueKey('onboarding-module-price_lens')),
      findsOneWidget,
    );
  });
}
