import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nex_client/l10n/app_localizations.dart';
import 'package:nex_client/screens/module_settings_screen.dart';
import 'package:nex_client/screens/tools/tool_pin_rows.dart';
import 'package:nex_client/screens/tools/tools_settings_screen.dart';
import 'package:nex_ui/nex_ui.dart';

import 'support/nex_harness.dart';

void main() {
  for (final (vault, locale) in [(true, 'fa'), (false, 'en')]) {
    testWidgets('pin frame matches drag without shrinking the tap ($locale)', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(320, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final harness = await NexTestHarness.create();
      addTearDown(harness.dispose);
      final p = harness.preferences;
      await p.setModuleOn('pause', true);
      await p.setModuleOn('parking', true);
      await p.setPinnedTools([
        'vault.card',
        'vault.message',
        'module.pause',
        'module.parking',
      ]);

      await tester.pumpWidget(
        MaterialApp(
          locale: Locale(locale),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: vault
              ? ToolsSettingsScreen(preferences: p)
              : ModuleSettingsScreen(
                  services: harness.services,
                  preferences: p,
                ),
        ),
      );
      await tester.pumpAndSettle();
      final id = vault ? 'vault.card' : 'module.pause';
      final row = find.byKey(
        ValueKey(vault ? 'arrange-private-$id' : 'arrange-home-$id'),
      );
      final pin = find.descendant(
        of: row,
        matching: find.byType(NexToolPinButton),
      );
      final pinFrame = find.descendant(
        of: pin,
        matching: find.byWidgetPredicate(
          (w) => w is Material && w.type == MaterialType.button,
        ),
      );
      final grip = find.descendant(
        of: row,
        matching: find.byType(ReorderableDragStartListener),
      );
      final gripFrame = find.descendant(
        of: grip,
        matching: find.byType(DecoratedBox),
      );
      expect(tester.getSize(pinFrame), const Size.square(32));
      expect(
        tester.getSize(
          find.descendant(of: pin, matching: find.byIcon(Icons.push_pin)),
        ),
        const Size.square(20),
      );
      expect(tester.getSize(pinFrame), tester.getSize(gripFrame));
      expect(tester.getSize(pin), const Size.square(nexMinTapTarget));
      expect(tester.getCenter(pinFrame).dy, tester.getCenter(gripFrame).dy);
      expect(tester.getRect(row).contains(tester.getCenter(pinFrame)), isTrue);
      // The tap just beyond the painted edge still belongs to the pin.
      await tester.tapAt(tester.getCenter(pinFrame) + const Offset(20, 0));
      await tester.pumpAndSettle();
      expect(p.isToolPinned(id), isFalse);

      final unpinnedRow = find.byKey(
        ValueKey(vault ? 'pin-private-$id' : 'arrange-modules-$id'),
      );
      final unpinned = find.descendant(
        of: unpinnedRow,
        matching: find.byType(NexToolPinButton),
      );
      final unpinnedFrame = find.descendant(
        of: unpinned,
        matching: find.byWidgetPredicate(
          (w) => w is Material && w.type == MaterialType.button,
        ),
      );
      await tester.ensureVisible(unpinned);
      expect(tester.getSize(unpinnedFrame), const Size.square(32));
      expect(
        tester.getSize(
          find.descendant(
            of: unpinned,
            matching: find.byIcon(Icons.push_pin_outlined),
          ),
        ),
        const Size.square(20),
      );
      expect(tester.getSize(unpinned), const Size.square(nexMinTapTarget));
      expect(tester.takeException(), isNull);
    });
  }
}
