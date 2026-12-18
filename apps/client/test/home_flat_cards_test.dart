import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nex_client/l10n/app_localizations.dart';
import 'package:nex_client/platform/nex_preferences.dart';
import 'package:nex_client/platform/nex_services.dart';
import 'package:nex_client/screens/settings_sheet.dart';
import 'package:nex_client/widgets/note_grid_card.dart';
import 'package:nex_core/nex_core.dart';
import 'package:nex_ui/nex_ui.dart';

import 'support/home_menu_flows.dart';
import 'support/nex_harness.dart';

void main() {
  test('each kind has an opaque flat fill and readable soft ink in all three modes', () {
    for (final (mode, palette) in [
      (Brightness.light, NexFlatHomePalette.light),
      (Brightness.dark, NexFlatHomePalette.dark),
      (Brightness.dark, NexFlatHomePalette.night),
    ]) {
      final fills = <Color>{};
      for (final kind in NoteType.values) {
        final style = NexFlatHomeCard.resolve(
          kind.wireName,
          mode,
          palette: palette,
        );
        final picked = NexFlatHomeCard.resolve(
          kind.wireName,
          mode,
          palette: palette,
          picked: true,
        );
        expect(style.wash.from, style.wash.to);
        expect(style.wash.from.a, 1);
        expect(fills.add(style.wash.from), isTrue);
        expect(picked.wash.from, isNot(style.wash.from));
        for (final card in [style, picked]) {
          for (final ink in [card.ink, card.wash.muted, card.wash.tint]) {
            final a = ink.computeLuminance();
            final b = card.wash.from.computeLuminance();
            final contrast = a > b
                ? (a + .05) / (b + .05)
                : (b + .05) / (a + .05);
            expect(ink, isNot(Colors.black));
            expect(
              contrast,
              greaterThanOrEqualTo(4.5),
              reason: '$mode $kind $ink',
            );
          }
        }
      }
    }
  });

  for (final grid in [false, true]) {
    testWidgets('Home only: flip live and restore the old look (grid=$grid)', (
      tester,
    ) async {
      final h = await NexTestHarness.create(
        preferences: {'appearance.timeline_grid': grid},
      );
      addTearDown(h.dispose);
      await h.services.captureText('Test a soft Home card');
      await tester.pumpWidget(h.app());
      await tester.pumpAndSettle();
      final noteFinder = grid
          ? find.byType(NexNoteGridCard)
          : find.byType(NoteCard);
      final inkFinder = find.descendant(
        of: noteFinder,
        matching: find.byType(Ink),
      );
      Gradient? gradient() {
        for (final ink in tester.widgetList<Ink>(inkFinder)) {
          final d = ink.decoration;
          if (grid && d is ShapeDecoration) return d.gradient;
          if (!grid && d is BoxDecoration) return d.gradient;
        }
        throw StateError('card background not found');
      }

      final initial = gradient();
      final bounds = tester.getSize(noteFinder.first);
      expect(initial, isA<LinearGradient>());
      expect(h.preferences.homeFlatCards, isFalse);
      final oldGlobal = tester
          .widget<MaterialApp>(find.byType(MaterialApp))
          .theme;
      await h.preferences.setHomeFlatCards(true);
      await tester.pumpAndSettle();
      expect(gradient(), isNull);
      expect(tester.getSize(noteFinder.first), bounds);
      expect(
        tester.widget<MaterialApp>(find.byType(MaterialApp)).theme,
        oldGlobal,
      );
      expect((await NexPreferences.load()).homeFlatCards, isTrue);
      await h.preferences.setHomeFlatCards(false);
      await tester.pumpAndSettle();
      expect(gradient(), initial);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('Kip palette follows appearance while Settings keeps its theme', (
    tester,
  ) async {
    final h = await NexTestHarness.create();
    addTearDown(h.dispose);
    await h.services.captureText('A home note');
    await tester.pumpWidget(h.app());
    await tester.pumpAndSettle();
    final dock = find.byType(NexNavigationDock);
    ThemeData home() => Theme.of(tester.element(dock));
    final original = home();
    expect(original.extension<NexFlatHomePalette>(), isNull);
    await h.preferences.setHomeFlatCards(true);
    for (final (mode, background, accent, cardFill) in [
      (NexAppearanceMode.light, 0xFFFFFFFF, 0xFF222133, 0xFFF4F5F9),
      (NexAppearanceMode.dark, 0xFF17181E, 0xFFCEC4F2, 0xFF22252F),
      (NexAppearanceMode.night, 0xFF08090B, 0xFFC7B293, 0xFF131419),
    ]) {
      await h.preferences.setAppearanceMode(mode);
      await tester.pumpAndSettle();
      final theme = home();
      expect(theme.scaffoldBackgroundColor, Color(background));
      expect(theme.floatingActionButtonTheme.backgroundColor, Color(accent));
      final material = find.descendant(
        of: find.byType(NoteCard),
        matching: find.byType(Material),
      );
      expect(
        tester.widgetList<Material>(material).map((w) => w.color),
        contains(Color(cardFill)),
      );
    }
    await openHomeSettings(tester);
    final settings = Theme.of(tester.element(find.byType(SettingsSheet)));
    expect(settings.extension<NexFlatHomePalette>(), isNull);
    await tester.pageBack();
    await tester.pumpAndSettle();
    await h.preferences.setAppearanceMode(NexAppearanceMode.light);
    await h.preferences.setHomeFlatCards(false);
    await tester.pumpAndSettle();
    expect(home().extension<NexFlatHomePalette>(), isNull);
    expect(home().colorScheme, original.colorScheme);
  });

  testWidgets('the Appearance switch can be turned off and on', (tester) async {
    final h = await NexTestHarness.create();
    addTearDown(h.dispose);
    await tester.pumpWidget(
      MaterialApp(
        theme: nexLightTheme(),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: SettingsSheet(preferences: h.preferences, services: h.services),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Appearance').first);
    await tester.pumpAndSettle();
    final title = find.text('Borderless cards (experimental)');
    await tester.scrollUntilVisible(title, 260);
    await tester.ensureVisible(title);
    await tester.pumpAndSettle();
    await tester.tap(title);
    await tester.pumpAndSettle();
    expect(h.preferences.homeFlatCards, isTrue);
    await tester.tap(title);
    await tester.pumpAndSettle();
    expect(h.preferences.homeFlatCards, isFalse);
  });
}
