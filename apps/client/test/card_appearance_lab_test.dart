import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nex_client/l10n/app_localizations.dart';
import 'package:nex_client/platform/nex_preferences.dart';
import 'package:nex_client/platform/nex_services.dart';
import 'package:nex_client/platform/theme_presets.dart';
import 'package:nex_client/screens/smoothness_lab_screen.dart';
import 'package:nex_client/widgets/note_grid_card.dart';
import 'package:nex_ui/nex_ui.dart';

import 'support/home_menu_flows.dart';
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

    await prefs.resetCardAppearanceTint();
    expect(
      prefs.cardAppearance,
      const NexCardAppearance(border: false, gradient: false, cornerRadius: 0),
    );
    expect((await NexPreferences.load()).cardAppearance, prefs.cardAppearance);
    await prefs.setCardAppearanceTint(30);
    await prefs.resetCardAppearanceRadius();
    expect(
      prefs.cardAppearance,
      const NexCardAppearance(border: false, gradient: false, tintPercent: 30),
    );
    expect((await NexPreferences.load()).cardAppearance, prefs.cardAppearance);

    await prefs.resetCardAppearance();
    expect(prefs.cardAppearance.isDefault, isTrue);
    expect(prefs.smoothnessLab.depthEnabled, isFalse);
  });

  for (final locale in ['fa', 'en']) {
    testWidgets('Appearance sliders and independent resets work in $locale', (
      tester,
    ) async {
      final h = await NexTestHarness.create(
        name: 'card_settings_controls_',
        preferences: {
          'appearance.locale': locale,
          'appearance.theme': locale == 'fa' ? 'night' : 'light',
        },
      );
      addTearDown(h.dispose);
      tester.view.physicalSize = const Size(320, 760);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(h.app());
      await tester.pumpAndSettle();
      await openHomeSettings(tester);
      final category = find.byKey(
        const ValueKey('settings-category-appearance'),
      );
      await tester.ensureVisible(category);
      await tester.pumpAndSettle();
      await tester.tap(category);
      await tester.pumpAndSettle();
      if (locale == 'fa') {
        tester.platformDispatcher.textScaleFactorTestValue = 1.5;
        tester.platformDispatcher.accessibilityFeaturesTestValue =
            const FakeAccessibilityFeatures(disableAnimations: true);
        addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
        addTearDown(
          tester.platformDispatcher.clearAccessibilityFeaturesTestValue,
        );
        await tester.pumpAndSettle();
      }
      final advanced = find.byKey(const ValueKey('appearance-advanced'));
      await tester.scrollUntilVisible(
        advanced,
        250,
        scrollable: find.byType(Scrollable).last,
      );
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('card-appearance-panel')), findsNothing);
      expect(find.byKey(const ValueKey('appearance-app-icon')), findsNothing);
      await tester.ensureVisible(advanced);
      await tester.tap(advanced);
      await tester.pumpAndSettle();
      expect(
        find.text(locale == 'fa' ? 'پیشرفته' : 'Advanced'),
        findsOneWidget,
      );
      expect(find.byKey(const ValueKey('card-appearance-panel')), findsNothing);
      final options = find.byKey(const ValueKey('appearance-card-options'));
      await tester.ensureVisible(options);
      await tester.pumpAndSettle();
      await tester.tap(options);
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey('card-appearance-panel')),
        findsOneWidget,
      );
      final scroll = find.byType(Scrollable).last;
      Future<void> tap(String id) async {
        final finder = find.byKey(ValueKey(id));
        await tester.scrollUntilVisible(finder, 250, scrollable: scroll);
        await tester.ensureVisible(finder);
        await tester.pumpAndSettle();
        await tester.tap(finder);
        await tester.pumpAndSettle();
      }

      final preview = find.byKey(
        const ValueKey('card-appearance-preview-list'),
      );
      await tester.scrollUntilVisible(preview, 200, scrollable: scroll);
      await tester.pumpAndSettle();
      ShapeDecoration decoration() =>
          tester.widget<DecoratedBox>(preview).decoration as ShapeDecoration;
      expect(decoration().gradient, isNotNull);
      await tap('card-appearance-border');
      await tap('card-appearance-gradient');
      final tint = find.byKey(const ValueKey('card-appearance-intensity'));
      final tintReset = find.byKey(
        const ValueKey('card-appearance-intensity-reset'),
      );
      await tester.scrollUntilVisible(tintReset, 200, scrollable: scroll);
      expect(tester.widget<IconButton>(tintReset).onPressed, isNull);
      expect(tester.getSize(tintReset).shortestSide, greaterThanOrEqualTo(48));
      await tester.scrollUntilVisible(tint, 200, scrollable: scroll);
      await tester.ensureVisible(tint);
      await tester.pumpAndSettle();
      expect(
        tester.getSize(tint).height,
        greaterThanOrEqualTo(nexMinTapTarget),
      );
      // Actual taps follow the logical direction, not a physical left-to-
      // right ramp. In Persian the saturated/high endpoint is on the left.
      final rtl = locale == 'fa';
      Future<void> tapTint(double fraction) async {
        await tester.ensureVisible(tint);
        await tester.pumpAndSettle();
        final rect = tester.getRect(tint);
        await tester.tapAt(
          Offset(rect.left + rect.width * fraction, rect.center.dy),
        );
        await tester.pumpAndSettle();
      }

      await tapTint(rtl ? .2 : .8);
      expect(h.preferences.cardAppearance.tintPercent, greaterThan(60));
      await tapTint(rtl ? .8 : .2);
      expect(h.preferences.cardAppearance.tintPercent, lessThan(40));
      tester.widget<Slider>(tint).onChanged!(30);
      await tester.pumpAndSettle();
      final radius = find.byKey(const ValueKey('card-appearance-radius'));
      final radiusReset = find.byKey(
        const ValueKey('card-appearance-radius-reset'),
      );
      await tester.scrollUntilVisible(radiusReset, 200, scrollable: scroll);
      expect(tester.widget<IconButton>(radiusReset).onPressed, isNull);
      expect(
        tester.getSize(radiusReset).shortestSide,
        greaterThanOrEqualTo(48),
      );
      await tester.scrollUntilVisible(radius, 200, scrollable: scroll);
      expect(
        tester.getSize(radius).height,
        greaterThanOrEqualTo(nexMinTapTarget),
      );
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
      await tester.scrollUntilVisible(preview, -200, scrollable: scroll);
      await tester.ensureVisible(preview);
      await tester.pumpAndSettle();
      final painted = decoration();
      final scheme = Theme.of(tester.element(preview)).colorScheme;
      final expected = nexNoteWash(
        'text',
        scheme,
        appearance: h.preferences.cardAppearance,
      );
      expect(painted.gradient, isNull);
      expect(painted.color, expected.from);
      final border = painted.shape as RoundedRectangleBorder;
      expect(border.side.color, Colors.transparent);
      expect(border.borderRadius, BorderRadius.circular(6));
      expect(find.byKey(const ValueKey('card-appearance-reset')), findsNothing);
      await tap('card-appearance-intensity-reset');
      expect(
        h.preferences.cardAppearance,
        const NexCardAppearance(
          border: false,
          gradient: false,
          cornerRadius: 6,
        ),
      );
      await tap('card-appearance-radius-reset');
      expect(
        h.preferences.cardAppearance,
        const NexCardAppearance(border: false, gradient: false),
      );
      expect(
        (await NexPreferences.load()).cardAppearance,
        h.preferences.cardAppearance,
      );
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('Developer Lab no longer offers appearance controls', (
    tester,
  ) async {
    final h = await NexTestHarness.create(name: 'card_settings_no_lab_');
    addTearDown(h.dispose);
    tester.view.physicalSize = const Size(400, 2200);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: SmoothnessLabScreen(preferences: h.preferences),
      ),
    );
    await tester.pumpAndSettle();
    final lab = find.byType(SmoothnessLabScreen);
    final l10n = AppLocalizations.of(tester.element(lab));
    expect(find.text(l10n.cardLabTitle), findsNothing);
    expect(find.byKey(const ValueKey('card-appearance-panel')), findsNothing);
    expect(find.byKey(const ValueKey('smoothness-depth-switch')), findsNothing);
    expect(
      find.byKey(const ValueKey('smoothness-load-immediate')),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);
  });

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
