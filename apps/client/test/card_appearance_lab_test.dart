import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nex_client/l10n/app_localizations.dart';
import 'package:nex_client/platform/nex_preferences.dart';
import 'package:nex_client/platform/nex_services.dart';
import 'package:nex_client/platform/theme_presets.dart';
import 'package:nex_client/screens/smoothness_lab_screen.dart';
import 'package:nex_client/widgets/note_grid_card.dart';
import 'package:nex_ui/nex_ui.dart';

import 'support/nex_harness.dart';

void main() {
  test('extreme color settings maintain readable foregrounds', () {
    for (final preset in nexThemePresets) {
      for (final mode in [
        NexAppearanceMode.light,
        NexAppearanceMode.dark,
        NexAppearanceMode.night,
      ]) {
        final scheme = nexThemeForAppearance(
          mode,
          preset: preset.id,
        ).colorScheme;
        for (final kind in [
          'text',
          'voice',
          'photo',
          'file',
          'checklist',
          'link',
        ]) {
          for (final percent in [0, 40, 100]) {
            final wash = nexNoteWash(
              kind,
              scheme,
              appearance: NexCardAppearance(tintPercent: percent),
            );
            for (final ground in [wash.from, wash.to]) {
              for (final ink in [wash.primaryInk, wash.muted, wash.kindInk]) {
                expect(
                  nexContrast(ink, ground),
                  greaterThanOrEqualTo(4.5),
                  reason: '${preset.id} ${mode.name} $kind $percent',
                );
              }
            }
          }
        }
      }
    }
  });

  test('local card settings persist and reset independently', () async {
    final h = await NexTestHarness.create(name: 'card_lab_prefs_');
    addTearDown(h.dispose);
    final prefs = h.preferences;
    expect(prefs.cardAppearance.isDefault, isTrue);
    await prefs.setSmoothnessDepthEnabled(false);
    await prefs.setCardAppearanceBorder(false);
    await prefs.setCardAppearanceGradient(false);
    await prefs.setCardAppearanceTint(999);
    await prefs.setCardAppearanceRadius(0);
    final config = prefs.cardAppearance;
    expect(config.border, isFalse);
    expect(config.gradient, isFalse);
    expect(config.tintPercent, NexCardAppearance.maxTintPercent);
    expect(config.cornerRadius, 0);
    expect(
      (prefs.backupSettings()['preferences'] as Map).keys.where(
        (key) => key.toString().startsWith('lab.smoothness.'),
      ),
      isEmpty,
    );
    final reloaded = await NexPreferences.load();
    expect(reloaded.cardAppearance, config);
    await prefs.resetCardAppearance();
    expect(prefs.cardAppearance.isDefault, isTrue);
    expect(prefs.smoothnessLab.depthEnabled, isFalse);
  });

  for (final locale in ['fa', 'en']) {
    testWidgets('four independent controls and reset in $locale', (
      tester,
    ) async {
      final h = await NexTestHarness.create(name: 'card_lab_controls_');
      addTearDown(h.dispose);
      tester.view.physicalSize = const Size(320, 760);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        MaterialApp(
          locale: Locale(locale),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: SmoothnessLabScreen(preferences: h.preferences),
        ),
      );
      await tester.pumpAndSettle();
      final scroll = find.byType(Scrollable).first;
      Future<void> tap(String id) async {
        final finder = find.byKey(ValueKey(id));
        await tester.scrollUntilVisible(finder, 250, scrollable: scroll);
        await tester.ensureVisible(finder);
        await tester.pumpAndSettle();
        await tester.tap(finder);
        await tester.pumpAndSettle();
      }

      await tap('card-lab-border');
      await tap('card-lab-gradient');
      final tint = find.byKey(const ValueKey('card-lab-intensity'));
      await tester.scrollUntilVisible(tint, 200, scrollable: scroll);
      tester.widget<Slider>(tint).onChanged!(30);
      await tester.pumpAndSettle();
      final radius = find.byKey(const ValueKey('card-lab-radius'));
      await tester.scrollUntilVisible(radius, 200, scrollable: scroll);
      tester.widget<Slider>(radius).onChanged!(6);
      await tester.pumpAndSettle();
      expect(
        h.preferences.cardAppearance,
        const NexCardAppearance(
          border: false,
          gradient: false,
          tintPercent: 30,
          cornerRadius: 6,
        ),
      );
      await tap('card-lab-reset');
      expect(h.preferences.cardAppearance.isDefault, isTrue);
      expect(tester.takeException(), isNull);
    });
  }

  for (final grid in [false, true]) {
    testWidgets(
      'live card surface and radius change without resizing, grid=$grid',
      (tester) async {
        final h = await NexTestHarness.create(
          name: 'card_lab_live_',
          preferences: {
            'appearance.timeline_grid': grid,
            'home.damavand': false,
          },
        );
        addTearDown(h.dispose);
        await h.services.captureText('A sample note');
        await h.services.refreshTimeline();
        tester.view.physicalSize = const Size(400, 900);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);
        await tester.pumpWidget(h.app());
        await tester.pumpAndSettle();
        final card = grid
            ? find.byType(NexNoteGridCard).first
            : find.byType(NoteCard).first;
        final size = tester.getSize(card);
        Ink ink() => tester
            .widgetList<Ink>(
              find.descendant(of: card, matching: find.byType(Ink)),
            )
            .firstWhere((w) => w.decoration is ShapeDecoration);
        await h.preferences.setCardAppearanceGradient(false);
        await h.preferences.setCardAppearanceBorder(false);
        await h.preferences.setCardAppearanceRadius(5);
        await h.preferences.setCardAppearanceTint(30);
        await tester.pumpAndSettle();
        expect(tester.getSize(card), size);
        final scheme = Theme.of(tester.element(card)).colorScheme;
        final expected = nexNoteWash(
          'text',
          scheme,
          appearance: h.preferences.cardAppearance,
        );
        if (grid) {
          final deco = ink().decoration! as ShapeDecoration;
          expect(deco.gradient, isNull);
          expect(deco.color, expected.from);
          final shape = deco.shape as RoundedRectangleBorder;
          expect(shape.borderRadius, BorderRadius.circular(5));
          expect(shape.side.color, Colors.transparent);
        } else {
          final inks = tester.widgetList<Ink>(
            find.descendant(of: card, matching: find.byType(Ink)),
          );
          expect(
            inks.any(
              (i) =>
                  i.decoration is BoxDecoration &&
                  (i.decoration as BoxDecoration).color == expected.from &&
                  (i.decoration as BoxDecoration).gradient == null,
            ),
            isTrue,
          );
          final shapes = tester
              .widgetList<Material>(
                find.descendant(of: card, matching: find.byType(Material)),
              )
              .map((w) => w.shape)
              .whereType<RoundedRectangleBorder>();
          expect(
            shapes.any(
              (shape) =>
                  shape.borderRadius == BorderRadius.circular(5) &&
                  shape.side.color == Colors.transparent,
            ),
            isTrue,
          );
        }
        await h.preferences.resetCardAppearance();
        await tester.pumpAndSettle();
        expect(tester.getSize(card), size);
        expect(tester.takeException(), isNull);
      },
    );
  }
}
