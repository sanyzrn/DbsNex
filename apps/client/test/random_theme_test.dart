import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nex_client/platform/nex_preferences.dart';
import 'package:nex_client/platform/theme_presets.dart';
import 'package:nex_ui/nex_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  String resolvedSeed(NexPreferences prefs) =>
      prefs.accentSeed ??
      nexThemeSeedHex(
        nexThemePresets
            .firstWhere((p) => p.id == prefs.effectiveThemePreset)
            .seed,
      );

  test('pool includes all native theme seeds and 50 distinct valid colors', () {
    expect(nexRandomThemeAccentSeeds, hasLength(50));
    for (final preset in nexThemePresets) {
      expect(nexRandomThemeAccentSeeds, contains(nexThemeSeedHex(preset.seed)));
    }
    for (final seed in nexRandomThemeAccentSeeds) {
      expect(seed, matches(RegExp(r'^#[0-9A-F]{6}$')));
    }
  });

  test('curated accents keep their contrast in all appearances', () {
    for (final preset in nexThemePresets) {
      for (final mode in const [
        NexAppearanceMode.light,
        NexAppearanceMode.dark,
        NexAppearanceMode.night,
      ]) {
        if (!nexThemePresetSupportsMode(preset, mode)) continue;
        for (final seed in nexRandomThemeAccentSeeds) {
          final scheme = nexThemeForAppearance(
            mode,
            preset: preset.id,
            accent: seed == nexThemeSeedHex(preset.seed)
                ? null
                : nexParseTagColor(seed),
          ).colorScheme;
          final name = '${preset.id}/${mode.name}/$seed';
          expect(
            nexContrastRatio(scheme.primary, scheme.surface),
            greaterThanOrEqualTo(4.5),
            reason: name,
          );
          expect(
            nexContrastRatio(scheme.onPrimary, scheme.primary),
            greaterThanOrEqualTo(4.5),
            reason: name,
          );
        }
      }
    }
  });

  test(
    'random theme exhausts all triples, shuffles view and preserves options',
    () async {
      SharedPreferences.setMockInitialValues({
        'appearance.theme': 'system',
        'appearance.theme_preset': 'classic',
        'appearance.accent_seed': '#B61615',
        'appearance.ui_scale': 1.15,
        'appearance.timeline_grid': true,
        'appearance.liquid_glass_v3': true,
      });
      FlutterSecureStorage.setMockInitialValues({});
      var prefs = await NexPreferences.load();
      final combinations = {
        for (final preset in nexThemePresets)
          for (final mode in const [
            NexAppearanceMode.light,
            NexAppearanceMode.dark,
            NexAppearanceMode.night,
          ])
            if (nexThemePresetSupportsMode(preset, mode))
              for (final seed in nexRandomThemeAccentSeeds)
                (preset.id, mode, seed),
      };
      var previous = (
        prefs.effectiveThemePreset,
        NexAppearanceMode.light,
        resolvedSeed(prefs),
      );
      final seen = <(String, NexAppearanceMode, String)>{};
      final views = <bool>{};
      final random = Random(31);
      for (var i = 0; i < combinations.length; i++) {
        // Simulate leaving and resuming Nex halfway through each cycle.
        if (i == combinations.length ~/ 2) {
          prefs.dispose();
          prefs = await NexPreferences.load();
        }
        var notifications = 0;
        void onChanged() => notifications++;
        prefs.addListener(onChanged);
        await prefs.randomizeTheme(Brightness.light, random: random);
        views.add(prefs.timelineGrid);
        prefs.removeListener(onChanged);
        expect(notifications, 1, reason: 'single reveal per complete triple');
        final picked = (
          prefs.effectiveThemePreset,
          prefs.appearanceMode,
          resolvedSeed(prefs),
        );
        expect(picked, isNot(previous), reason: 'no consecutive repeat');
        expect(seen.add(picked), isTrue);
        previous = picked;
      }
      expect(seen, combinations);
      await prefs.randomizeTheme(Brightness.light);
      expect((
        prefs.effectiveThemePreset,
        prefs.appearanceMode,
        resolvedSeed(prefs),
      ), isNot(previous));
      expect(nexRandomThemeAccentSeeds, contains(resolvedSeed(prefs)));
      expect(prefs.uiScale, 1.15);
      expect(views, {false, true});
      expect(prefs.liquidGlass, isTrue);
      expect(prefs.effectiveLiquidGlass, isFalse);
      final backup =
          prefs.backupSettings()['preferences'] as Map<Object?, Object?>;
      expect(backup.containsKey('appearance.random_theme_bag'), isFalse);
      prefs.dispose();
    },
  );
  test(
    'native theme seed restores its original palette and legacy bag migrates',
    () async {
      SharedPreferences.setMockInitialValues({
        'appearance.theme': 'light',
        'appearance.theme_preset': 'classic',
        'appearance.accent_seed': '#B61615',
        'appearance.random_theme_bag': ['paper:night:#7A571C'],
      });
      FlutterSecureStorage.setMockInitialValues({});
      final prefs = await NexPreferences.load();
      await prefs.randomizeTheme(Brightness.light);
      expect(prefs.themePreset, 'paper');
      expect(prefs.appearanceMode, NexAppearanceMode.night);
      expect(prefs.accentSeed, isNull);
      expect(resolvedSeed(prefs), '#7A571C');
      prefs.dispose();

      SharedPreferences.setMockInitialValues({
        'appearance.random_theme_bag': ['paper:night', 'obsolete:invalid'],
      });
      final updated = await NexPreferences.load();
      await updated.randomizeTheme(Brightness.light);
      expect(nexRandomThemeAccentSeeds, contains(resolvedSeed(updated)));
      final storage = await SharedPreferences.getInstance();
      expect(
        storage.getStringList('appearance.random_theme_bag')!.length,
        greaterThan(1000),
      );
      updated.dispose();
    },
  );

  test(
    'rapid taps do not overlap theme writes or consume hidden results',
    () async {
      SharedPreferences.setMockInitialValues({});
      FlutterSecureStorage.setMockInitialValues({});
      final prefs = await NexPreferences.load();
      var notifications = 0;
      prefs.addListener(() => notifications++);
      final first = prefs.randomizeTheme(Brightness.light);
      final overlapping = prefs.randomizeTheme(Brightness.light);
      await Future.wait([first, overlapping]);
      expect(notifications, 1);
      final previous = (
        prefs.themePreset,
        prefs.appearanceMode,
        resolvedSeed(prefs),
      );
      await prefs.randomizeTheme(Brightness.light);
      expect(notifications, 2);
      expect((
        prefs.themePreset,
        prefs.appearanceMode,
        resolvedSeed(prefs),
      ), isNot(previous));
      prefs.dispose();
    },
  );
}
