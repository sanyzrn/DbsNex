import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:nex_ui/nex_ui.dart';

import 'package:nex_client/l10n/app_localizations.dart';
import 'package:nex_client/platform/nex_preferences.dart';
import 'package:nex_client/platform/nex_services.dart';
import 'package:nex_client/screens/settings_sheet.dart';
import 'package:nex_client/widgets/nex_dialog.dart';

import 'support/nex_harness.dart';

/// W6.6: one field that finds any setting, and the row it finds is the real
/// row — a switch found here is switched here.
void main() {
  late NexTestHarness harness;
  late NexServices services;
  late NexPreferences preferences;

  setUp(() async {
    harness = await NexTestHarness.create(
      name: 'nex_settings_search_',
      onboarded: false,
    );
    services = harness.services;
    preferences = harness.preferences;
  });

  tearDown(() => harness.dispose());

  Future<void> open(WidgetTester tester, {String locale = 'en'}) async {
    tester.view.physicalSize = const Size(800, 2000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        locale: Locale(locale),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(
          body: SettingsSheet(services: services, preferences: preferences),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  Finder searchField() => find.byType(TextField).first;

  for (final (locale, title, query) in [
    ('en', 'Device sync beta', 'text sync'),
    ('fa', 'همگام‌سازی آزمایشی دستگاه‌ها', 'جفت‌سازی'),
  ]) {
    testWidgets('paused device sync is not offered in $locale', (tester) async {
      await open(tester, locale: locale);
      await tester.enterText(searchField(), query);
      await tester.pumpAndSettle();
      expect(find.text(title), findsNothing);
      await tester.enterText(searchField(), '');
      await tester.pumpAndSettle();
      final data = find.byKey(const ValueKey('settings-category-data'));
      await tester.ensureVisible(data);
      await tester.tap(data);
      await tester.pumpAndSettle();
      expect(find.text(title), findsNothing);
    });
  }

  for (final locale in ['en', 'fa']) {
    testWidgets('flick previews and hold choices in $locale', (tester) async {
      tester.platformDispatcher.accessibilityFeaturesTestValue =
          FakeAccessibilityFeatures(disableAnimations: locale == 'fa');
      addTearDown(
        tester.platformDispatcher.clearAccessibilityFeaturesTestValue,
      );
      await open(tester, locale: locale);
      tester.view.physicalSize = const Size(320, 3200);
      await tester.pumpAndSettle();
      Finder key(String id) => find.byKey(ValueKey(id));
      await tester.tap(key('settings-category-gestures'));
      await tester.pumpAndSettle();
      final left = key('flick-preview-left');
      final right = key('flick-preview-right');
      final pin = key('hold-action-pin');
      Widget card(Finder control) => tester.widget(
        find.ancestor(of: control, matching: find.byType(NexSurface)).first,
      );
      expect({
        card(key('swipe-leading-none')),
        card(left),
        card(pin),
      }, hasLength(3));
      expect(tester.getCenter(left).dx, lessThan(tester.getCenter(right).dx));
      await tester.tap(key('flick-left-file'));
      await tester.pumpAndSettle();
      expect(
        find.descendant(
          of: left,
          matching: find.byIcon(Icons.insert_drive_file_outlined),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: right,
          matching: find.byIcon(Icons.photo_camera_outlined),
        ),
        findsOneWidget,
      );
      expect(key('hold-preview'), findsNothing);
      expect(preferences.holdMenuActions.any((a) => a.name == 'pin'), isTrue);
      await tester.tap(pin);
      await tester.pumpAndSettle();
      expect(pin, findsOneWidget);
      expect(preferences.holdMenuActions.any((a) => a.name == 'pin'), isFalse);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('a word from inside a page finds the row that opens it', (
    tester,
  ) async {
    await open(tester);
    final l10n = AppLocalizations.of(tester.element(searchField()));
    for (final query in ['accent', 'liquid glass']) {
      await tester.enterText(searchField(), query);
      await tester.pumpAndSettle();
      // A retired feature must not find a settings page without it.
      final offered = query == 'accent';
      expect(find.text('Theme'), offered ? findsOneWidget : findsNothing);
      expect(find.text(l10n.haptics), findsNothing);
    }
  });

  for (final (locale, title) in [
    ('en', 'Haptic feedback'),
    ('fa', 'بازخورد لرزشی'),
  ]) {
    testWidgets('haptic feedback has its broader label in $locale', (
      tester,
    ) async {
      await open(tester, locale: locale);
      await tester.enterText(searchField(), title);
      await tester.pumpAndSettle();
      expect(find.widgetWithText(NexSwitchTile, title), findsOneWidget);
    });
  }

  testWidgets('found rows stay above the keyboard', (tester) async {
    // The report: with a few results the sheet shrank to the bottom of the
    // screen and the keyboard covered them. Opened the way the app opens it,
    // as a modal sheet, because a page body resizes for the keyboard itself.
    tester.view.physicalSize = const Size(800, 2000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(
          body: Builder(
            builder: (context) => TextButton(
              onPressed: () => nexShowSheet<void>(
                context: context,
                builder: (_) =>
                    SettingsSheet(services: services, preferences: preferences),
              ),
              child: const Text('open'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    tester.view.viewInsets = const FakeViewPadding(bottom: 800);
    addTearDown(tester.view.resetViewInsets);
    await tester.enterText(searchField(), 'backup');
    await tester.pumpAndSettle();
    final row = find.text('Backup & restore');
    expect(row, findsWidgets);
    await tester.ensureVisible(row.first);
    await tester.pumpAndSettle();
    expect(
      tester.getRect(row.first).bottom,
      lessThan(2000 - 800),
      reason: 'the row is above the keyboard',
    );
  });

  testWidgets(
    'Landscape opens its controls directly and search finds the same page',
    (tester) async {
      await open(tester);
      final category = find.byKey(
        const ValueKey('settings-category-landscape'),
      );
      final enable = find.byKey(const ValueKey('landscape-enable'));
      expect(enable, findsNothing);
      await tester.tap(category);
      await tester.pumpAndSettle();
      expect(enable, findsOneWidget);
      await tester.tap(enable);
      await tester.pumpAndSettle();
      expect(preferences.showDamavand, isTrue);
      await tester.pageBack();
      await tester.pumpAndSettle();
      await tester.enterText(searchField(), 'Wind strength');
      await tester.pumpAndSettle();
      await tester.tap(find.text('Damavand'));
      await tester.pumpAndSettle();
      expect(tester.widget<NexSwitchTile>(enable).value, isTrue);
    },
  );

  testWidgets('a switch found by search works where it is found', (
    tester,
  ) async {
    await open(tester);
    final before = preferences.threadSuggestions;
    await tester.enterText(searchField(), 'thread');
    await tester.pumpAndSettle();
    expect(find.byType(NexSwitchTile), findsWidgets);
    await tester.tap(find.text('Suggest threads after a capture'));
    await tester.pumpAndSettle();
    expect(preferences.threadSuggestions, !before);
  });

  testWidgets('a section name brings all of it; nonsense finds nothing', (
    tester,
  ) async {
    await open(tester);
    await tester.enterText(searchField(), 'gestures');
    await tester.pumpAndSettle();
    expect(find.text('Hold menu'), findsOneWidget);
    expect(find.text('Swipe actions'), findsOneWidget);
    final l10n = AppLocalizations.of(tester.element(searchField()));
    expect(find.text(l10n.swipeListViewHint), findsOneWidget);

    await tester.enterText(searchField(), 'zzzqqq');
    await tester.pumpAndSettle();
    expect(find.text('No setting matches that.'), findsOneWidget);

    await tester.enterText(searchField(), '');
    await tester.pumpAndSettle();
    expect(find.text('No setting matches that.'), findsNothing);
  });

  testWidgets('the backup count refreshes after returning from backups', (
    tester,
  ) async {
    await open(tester);
    await tester.enterText(searchField(), 'backup');
    await tester.pumpAndSettle();
    expect(find.text('No backups'), findsOneWidget);
    await tester.tap(find.text('Backup & restore'));
    await tester.pumpAndSettle();
    await tester.runAsync(() async {
      await services.backupNow();
    });
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.text('1 backup'), findsOneWidget);
  });

  testWidgets('Persian finds Persian, whichever keyboard typed it', (
    tester,
  ) async {
    await preferences.setLocale('fa');
    await open(tester, locale: 'fa');
    // Arabic yeh, as some keyboards type it.
    await tester.enterText(searchField(), 'رنگ تأكيدي');
    await tester.pumpAndSettle();
    expect(find.text('تم'), findsWidgets);
  });
}
