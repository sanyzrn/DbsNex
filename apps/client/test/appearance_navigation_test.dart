import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nex_client/l10n/app_localizations.dart';
import 'package:nex_client/platform/appearance_mode.dart';
import 'package:nex_client/platform/theme_presets.dart';
import 'package:nex_client/screens/settings_sheet.dart';
import 'package:nex_client/widgets/choice_cards.dart';
import 'package:nex_ui/nex_ui.dart';

import 'support/nex_harness.dart';

void main() {
  testWidgets('Appearance keeps the four-option controls in one row', (
    tester,
  ) async {
    final h = await NexTestHarness.create();
    addTearDown(h.dispose);
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final l10n = lookupAppLocalizations(const Locale('en'));
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('en'),
        theme: nexLightTheme(),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: SettingsSheet(services: h.services, preferences: h.preferences),
      ),
    );
    await tester.tap(find.text(l10n.appearance));
    await tester.pumpAndSettle();

    void checkRow<T>(Finder picker) {
      final choices = tester.widget<NexChoiceCards<T>>(picker);
      expect(choices.choices.length, 4);
      final labels = choices.choices
          .map(
            (choice) =>
                find.descendant(of: picker, matching: find.text(choice.label)),
          )
          .toList();
      final top = labels.map((label) => tester.getTopLeft(label).dy).toList();
      final left = labels.map((label) => tester.getTopLeft(label).dx).toSet();
      expect(left.length, 4);
      // A label can wrap independently but all four start on the same row.
      expect(top.every((y) => (y - top.first).abs() < 12), isTrue);
    }

    checkRow<NexAppearanceMode>(find.byType(NexChoiceCards<NexAppearanceMode>));
    checkRow<String>(find.byType(NexChoiceCards<String>));
    final mode = find.text(l10n.appearanceModeSetting);
    final theme = find.text(l10n.theme);
    final accent = find.text(l10n.accentColorSetting);
    final scaleFinder = find.byType(NexChoiceCards<double>);
    expect(tester.getTopLeft(mode).dy, lessThan(tester.getTopLeft(theme).dy));
    expect(tester.getTopLeft(theme).dy, lessThan(tester.getTopLeft(accent).dy));
    await tester.scrollUntilVisible(
      scaleFinder,
      100,
      scrollable: find.byType(Scrollable).last,
    );
    await tester.ensureVisible(scaleFinder);
    await tester.pumpAndSettle();
    checkRow<double>(scaleFinder);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
  });
  for (final locale in ['en', 'fa']) {
    for (final reduced in [false, true]) {
      testWidgets(
        '$locale reduced=$reduced: Appearance opens its theme gallery',
        (tester) async {
          final h = await NexTestHarness.create();
          addTearDown(h.dispose);
          await h.preferences.setThemePreset('forest');
          tester.view.physicalSize = const Size(390, 844);
          tester.view.devicePixelRatio = 1;
          addTearDown(tester.view.reset);
          final l10n = lookupAppLocalizations(Locale(locale));
          await tester.pumpWidget(
            MaterialApp(
              locale: Locale(locale),
              theme: locale == 'fa' ? nexDarkTheme() : nexLightTheme(),
              localizationsDelegates: AppLocalizations.localizationsDelegates,
              supportedLocales: AppLocalizations.supportedLocales,
              builder: (context, child) => MediaQuery(
                data: MediaQuery.of(context).copyWith(
                  disableAnimations: reduced,
                  textScaler: const TextScaler.linear(1.6),
                ),
                child: child!,
              ),
              home: SettingsSheet(
                services: h.services,
                preferences: h.preferences,
              ),
            ),
          );
          await tester.tap(find.text(l10n.appearance));
          await tester.pumpAndSettle();
          expect(
            find.descendant(
              of: find.byType(AppBar),
              matching: find.text(l10n.appearance),
            ),
            findsOneWidget,
          );
          expect(find.byKey(const ValueKey('palette-classic')), findsNothing);
          final themes = find.byKey(const ValueKey('appearance-themes'));
          await tester.scrollUntilVisible(
            themes,
            250,
            scrollable: find.byType(Scrollable).last,
          );
          await tester.ensureVisible(themes);
          await tester.pumpAndSettle();
          // The three quick palette previews are not the full gallery.
          expect(
            find.byKey(const ValueKey('appearance-theme-classic')),
            findsOneWidget,
          );
          expect(
            find.byKey(const ValueKey('appearance-theme-still')),
            findsOneWidget,
          );
          expect(
            find.byKey(const ValueKey('appearance-theme-forest')),
            findsOneWidget,
          );
          expect(
            find.byKey(const ValueKey('appearance-theme-paper')),
            findsNothing,
          );
          expect(find.text(l10n.themeViewAll), findsOneWidget);
          await h.preferences.setAccentSeed('#B61615');
          await tester.pumpAndSettle();
          final still = find.byKey(const ValueKey('appearance-theme-still'));
          await tester.ensureVisible(still);
          await tester.pumpAndSettle();
          await tester.tap(still);
          await tester.pumpAndSettle();
          expect(h.preferences.themePreset, 'still');
          expect(h.preferences.accentSeed, isNull);
          await tester.ensureVisible(themes);
          await tester.tap(themes);
          await tester.pumpAndSettle();
          // All palette tiles are available in each preview mode.
          for (final preset in nexThemePresets) {
            expect(
              find.byKey(ValueKey('palette-${preset.id}')),
              findsOneWidget,
              reason: preset.id,
            );
          }
          expect(nexThemePresets.length, 21);
          expect(
            nexThemePresets.map((p) => p.id).toSet().length,
            nexThemePresets.length,
          );
          final paper = find.byKey(const ValueKey('palette-paper'));
          Finder paperOn(Color page) => find.ancestor(
            of: paper,
            matching: find.byWidgetPredicate(
              (widget) => widget is Material && widget.color == page,
            ),
          );
          final original = h.preferences.appearanceMode;
          for (final (label, mode) in [
            (l10n.themeDark, NexAppearanceMode.dark),
            (l10n.themeNight, NexAppearanceMode.night),
            (l10n.themeLight, NexAppearanceMode.light),
          ]) {
            await tester.tap(find.text(label));
            await tester.pumpAndSettle();
            expect(
              paperOn(
                nexThemeForAppearance(
                  mode,
                  preset: 'paper',
                ).colorScheme.surface,
              ),
              findsOneWidget,
            );
            expect(h.preferences.appearanceMode, original);
          }
          await tester.pumpWidget(const SizedBox());
        },
      );
    }
  }
}
