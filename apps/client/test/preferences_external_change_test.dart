import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nex_client/l10n/app_localizations.dart';
import 'package:nex_client/platform/nex_services.dart';
import 'package:nex_client/screens/home_layout_sheet.dart';
import 'package:nex_client/screens/timeline_screen.dart';
import 'package:nex_ui/nex_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_platform_interface.dart';

import 'support/home_menu_flows.dart';
import 'support/nex_harness.dart';

void main() {
  testWidgets(
    'resuming applies language and Home layout saved by another Nex instance',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(390, 844);
      addTearDown(tester.view.reset);

      final h = await pumpNexApp(
        tester,
        preferences: {
          'appearance.locale': 'en',
          'appearance.timeline_grid': true,
          'appearance.card_density': 'readable',
        },
      );
      final note = (await h.services.captureText('A note from before'))!;
      await h.services.refreshTimeline();
      await tester.pumpAndSettle();
      final gridTile = find.byKey(ValueKey('grid-${note.id}'));
      expect(gridTile, findsOneWidget);
      expect(h.preferences.locale?.languageCode, 'en');

      for (final state in [
        AppLifecycleState.inactive,
        AppLifecycleState.hidden,
        AppLifecycleState.paused,
      ]) {
        tester.binding.handleAppLifecycleStateChanged(state);
      }
      await tester.pumpAndSettle();

      // The second engine — the one "Open with Nex" put in the source app's
      // task — writes to the shared Android preferences file. This engine's
      // cached SharedPreferences copy does not see those writes yet.
      final store = SharedPreferencesStorePlatform.instance;
      await store.setValue('String', 'flutter.appearance.locale', 'fa');
      await store.setValue('Bool', 'flutter.appearance.timeline_grid', false);
      await store.setValue(
        'String',
        'flutter.appearance.card_density',
        'compact',
      );
      expect(h.preferences.locale?.languageCode, 'en');
      expect(h.preferences.timelineGrid, isTrue);
      expect(h.preferences.cardDensity, NexCardDensity.readable);

      // A reminder/notification path can reload the same cache first without
      // rebuilding Home. The resume check must still publish the change.
      await (await SharedPreferences.getInstance()).reload();
      expect(h.preferences.timelineGrid, isFalse);
      expect(gridTile, findsOneWidget);

      // Returning to this instance resumes it.
      for (final state in [
        AppLifecycleState.hidden,
        AppLifecycleState.inactive,
        AppLifecycleState.resumed,
      ]) {
        tester.binding.handleAppLifecycleStateChanged(state);
      }
      await tester.pumpAndSettle();

      expect(h.preferences.locale?.languageCode, 'fa');
      expect(h.preferences.timelineGrid, isFalse);
      expect(h.preferences.cardDensity, NexCardDensity.compact);
      expect(
        Localizations.localeOf(tester.element(find.byType(TimelineScreen)))
            .languageCode,
        'fa',
      );
      expect(gridTile, findsNothing);

      await openFullHomeLayout(tester);
      final sheet = find.byType(HomeLayoutSheet);
      expect(AppLocalizations.of(tester.element(sheet)).localeName, 'fa');
      expect(
        find.descendant(
          of: find.byKey(const ValueKey('layout-console-view')),
          matching: find.byIcon(Icons.view_agenda_outlined),
        ),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey('layout-console-density')),
        findsNothing,
      );
      final compactChoice = find.byKey(
        const ValueKey('layout-density-compact'),
      );
      expect(compactChoice, findsOneWidget);
      final semantics = tester.widget<Semantics>(
        find
            .descendant(of: compactChoice, matching: find.byType(Semantics))
            .first,
      );
      expect(semantics.properties.selected, isTrue);
    },
  );
}
