import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nex_client/l10n/app_localizations.dart';
import 'package:nex_client/platform/nex_services.dart';
import 'package:nex_client/screens/timeline_screen.dart';
import 'package:nex_client/widgets/note_grid_card.dart';
import 'package:nex_core/nex_core.dart';
import 'package:nex_ui/nex_ui.dart';

import 'support/nex_harness.dart';

void main() {
  Finder tile(Note note) => find.byKey(ValueKey('grid-${note.id}'));

  for (final (rtl, reduced) in [(false, false), (true, false), (false, true)]) {
    testWidgets('grid delete and Undo reflow, RTL=$rtl reduced=$reduced', (
      tester,
    ) async {
      final h = await NexTestHarness.create(
        preferences: {'appearance.timeline_grid': true},
      );
      addTearDown(h.dispose);
      tester.view.physicalSize = const Size(390, 1100);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      tester.platformDispatcher.accessibilityFeaturesTestValue =
          FakeAccessibilityFeatures(disableAnimations: reduced);
      addTearDown(
        tester.platformDispatcher.clearAccessibilityFeaturesTestValue,
      );
      await h.preferences.setCardDensity(NexCardDensity.standard);
      await h.preferences.setShowGreeting(false);
      await h.preferences.setShowDaySummary(false);
      final notes = <Note>[];
      for (var i = 0; i < 5; i++) {
        notes.insert(0, (await h.services.captureText('Card $i'))!);
      }

      // Use the production screen and real database, varying just the locale.
      await tester.pumpWidget(
        MaterialApp(
          locale: Locale(rtl ? 'fa' : 'en'),
          theme: nexLightTheme(),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: TimelineScreen(
            services: h.services,
            preferences: h.preferences,
          ),
        ),
      );
      await tester.pumpAndSettle();
      final fixed = tile(notes[0]);
      final removed = tile(notes[1]);
      final moving = tile(
        notes[2],
      ); // First card in row 2 → last slot in row 1.
      final origin = tester.getTopLeft(moving);
      final destination = tester.getTopLeft(removed);
      final fixedOrigin = tester.getTopLeft(fixed);
      final identity = tester.element(moving);
      expect(origin.dy, greaterThan(destination.dy));
      expect(origin.dx != destination.dx, isTrue);

      final timeline = tester.state<TimelineScreenState>(
        find.byType(TimelineScreen),
      );
      await timeline.deleteWithUndo(notes[1]);
      await tester.pump();
      expect(removed, findsNothing);
      expect(tester.getTopLeft(fixed), fixedOrigin);
      if (reduced) {
        expect(tester.getTopLeft(moving), destination);
      } else {
        expect(tester.getTopLeft(moving), origin);
        await tester.pump(const Duration(milliseconds: 125));
        final inFlight = tester.getTopLeft(moving);
        expect(inFlight, isNot(origin));
        expect(inFlight, isNot(destination));
        expect(inFlight.dy, inExclusiveRange(destination.dy, origin.dy));
      }
      await tester.pumpAndSettle();
      expect(tester.getTopLeft(moving), destination);
      expect(tester.element(moving), same(identity));

      final l10n = AppLocalizations.of(timeline.context);
      await tester.tap(find.text(l10n.undo));
      // Wait only for the async DB write; do not settle the animation.
      for (var i = 0; i < 50 && removed.evaluate().isEmpty; i++) {
        await tester.pump(const Duration(milliseconds: 5));
      }
      expect(removed, findsOneWidget);
      if (!reduced) {
        expect(tester.getTopLeft(moving).dy, lessThan(origin.dy));
      }
      await tester.pumpAndSettle();
      expect(tester.getTopLeft(fixed), fixedOrigin);
      expect(tester.getTopLeft(moving), origin);
      expect(tester.getTopLeft(removed), destination);
      expect(tester.element(moving), same(identity));
      expect(find.byType(NexNoteGridCard), findsNWidgets(5));
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
    });
  }
  testWidgets('a second delete continues from the current position', (
    tester,
  ) async {
    final h = await NexTestHarness.create(
      preferences: {'appearance.timeline_grid': true},
    );
    addTearDown(h.dispose);
    tester.view.physicalSize = const Size(390, 1250);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await h.preferences.setShowGreeting(false);
    await h.preferences.setShowDaySummary(false);
    await h.preferences.setCardDensity(NexCardDensity.readable);
    final notes = <Note>[];
    for (var i = 0; i < 5; i++) {
      final body = i.isEven
          ? 'Tile $i'
          : List.filled(28, 'long row $i').join(' ');
      notes.insert(0, (await h.services.captureText(body))!);
    }
    await tester.pumpWidget(h.app());
    await tester.pumpAndSettle();
    final timeline = tester.state<TimelineScreenState>(
      find.byType(TimelineScreen),
    );
    final follower = tile(notes[3]);
    final start = tester.getTopLeft(follower);
    await timeline.deleteWithUndo(notes[1]);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    final midway = tester.getTopLeft(follower);
    expect(midway, isNot(start));
    await timeline.deleteWithUndo(notes[2]);
    await tester.pump();
    final restart = tester.getTopLeft(follower);
    expect((restart - midway).distance, lessThan(0.01));
    expect(tile(notes[1]), findsNothing);
    expect(tile(notes[2]), findsNothing);
    await tester.pumpAndSettle();
    await tester.tap(find.text(AppLocalizations.of(timeline.context).undo));
    await tester.pumpAndSettle();
    expect(tester.getTopLeft(follower), start);
    expect(find.byType(NexNoteGridCard), findsNWidgets(5));
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
  });
}
