import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nex_client/l10n/app_localizations.dart';
import 'package:nex_client/platform/appearance_mode.dart';
import 'package:nex_client/platform/theme_presets.dart';
import 'package:nex_client/screens/settings_sheet.dart';
import 'package:nex_ui/nex_ui.dart';

import 'support/nex_harness.dart';

void main() {
  for (final locale in ['en', 'fa']) {
    for (final reduced in [false, true]) {
      testWidgets(
        '$locale reduced=$reduced: Appearance opens its theme gallery',
        (tester) async {
          final h = await NexTestHarness.create();
          addTearDown(h.dispose);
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
          final row = tester.widget<ListTile>(
            find.descendant(of: themes, matching: find.byType(ListTile)),
          );
          // The gallery is back: the row is live and opens the palettes.
          expect(row.enabled, isTrue);
          expect(row.onTap, isNotNull);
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
