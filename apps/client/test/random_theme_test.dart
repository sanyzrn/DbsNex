import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nex_client/platform/nex_preferences.dart';
import 'package:nex_client/platform/theme_presets.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test(
    'random theme exhausts all appearances, persists and preserves options',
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
            (preset.id, mode),
      };
      var previous = (prefs.effectiveThemePreset, NexAppearanceMode.light);
      for (var cycle = 0; cycle < 2; cycle++) {
        final seen = <(String, NexAppearanceMode)>{};
        for (var i = 0; i < combinations.length; i++) {
          // Simulate leaving and resuming Nex halfway through each cycle.
          if (i == combinations.length ~/ 2) {
            prefs.dispose();
            prefs = await NexPreferences.load();
          }
          var notifications = 0;
          void onChanged() => notifications++;
          prefs.addListener(onChanged);
          await prefs.randomizeTheme(Brightness.light);
          prefs.removeListener(onChanged);
          expect(notifications, 1, reason: 'single reveal per complete pair');
          final picked = (prefs.effectiveThemePreset, prefs.appearanceMode);
          expect(picked, isNot(previous), reason: 'no consecutive repeat');
          expect(seen.add(picked), isTrue);
          previous = picked;
        }
        expect(seen, combinations);
      }
      expect(prefs.accentSeed, '#B61615');
      expect(prefs.uiScale, 1.15);
      expect(prefs.timelineGrid, isTrue);
      expect(prefs.liquidGlass, isTrue);
      expect(prefs.effectiveLiquidGlass, isFalse);
      final backup =
          prefs.backupSettings()['preferences'] as Map<Object?, Object?>;
      expect(backup.containsKey('appearance.random_theme_bag'), isFalse);
      prefs.dispose();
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
      final previous = (prefs.themePreset, prefs.appearanceMode);
      await prefs.randomizeTheme(Brightness.light);
      expect(notifications, 2);
      expect((prefs.themePreset, prefs.appearanceMode), isNot(previous));
      prefs.dispose();
    },
  );
}
