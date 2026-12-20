import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nex_client/platform/nex_preferences.dart';
import 'package:nex_client/platform/nex_services.dart';
import 'package:nex_ui/nex_ui.dart';

import 'support/nex_harness.dart';

void main() {
  testWidgets(
    'a reveal installs the destination once and keeps the same Home cards',
    (tester) async {
      final h = await NexTestHarness.create(
        preferences: {
          'appearance.timeline_grid': false,
          'appearance.theme': 'light',
        },
      );
      addTearDown(h.dispose);
      await h.services.captureText('A short note');
      await h.services.refreshTimeline();
      await tester.pumpWidget(h.app());
      await tester.pumpAndSettle();
      final card = find.byType(NoteCard);
      final element = tester.element(card);
      for (final apply in <Future<void> Function()>[
        () => h.preferences.setAppearanceMode(NexAppearanceMode.dark),
        () => h.preferences.setAppearanceMode(NexAppearanceMode.night),
        () => h.preferences.setAppearanceMode(NexAppearanceMode.light),
        () => h.preferences.setThemePreset('saffron'),
        () => h.preferences.setThemePreset('paper'),
        () => h.preferences.setThemePreset('classic'),
      ]) {
        await apply();
        await tester.pump();
        final target = Theme.of(tester.element(card)).colorScheme;
        var builds = 0;
        debugOnRebuildDirtyWidget = (el, _) {
          if (el.widget is NoteCard) builds++;
        };
        try {
          for (int i = 0; i < 5; i++) {
            await tester.pump(const Duration(milliseconds: 48));
            expect(tester.element(card), same(element));
            expect(Theme.of(element).colorScheme, target);
          }
        } finally {
          debugOnRebuildDirtyWidget = null;
        }
        expect(builds, 0, reason: 'the circle animates independently of Home');
        await tester.pumpAndSettle();
      }
    },
  );

  test(
    'picking a palette clears a custom accent in the same notification',
    () async {
      final h = await NexTestHarness.create();
      addTearDown(h.dispose);
      final p = h.preferences;
      await p.setAccentSeed('#00AABB');
      final observed = <(String, String?)>[];
      p.addListener(() => observed.add((p.themePreset, p.accentSeed)));
      await p.setThemePreset('paper', resetAccent: true);
      await p.setThemePreset('paper', resetAccent: true);
      expect(observed, [('paper', null)]);
    },
  );
}
