import 'package:flutter/foundation.dart'
    show debugDefaultTargetPlatformOverride;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nex_client/desktop/desktop_note_card.dart';
import 'package:nex_client/l10n/app_localizations.dart';
import 'package:nex_client/platform/nex_services.dart';
import 'package:nex_client/screens/timeline_screen.dart';
import 'package:nex_client/widgets/note_grid_card.dart';
import 'package:nex_data/nex_data.dart';
import 'package:nex_ui/nex_ui.dart';

import 'support/nex_harness.dart';

void main() {
  Finder tile(Note note) => find.byKey(ValueKey('grid-${note.id}'));
  Finder desktopCard(Note note) => find.byWidgetPredicate(
    (w) => w is NexDesktopNoteCard && w.note.id == note.id,
  );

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
      const dustKey = ValueKey('timeline-delete-dust');
      expect(removed, findsNothing);
      expect(find.byKey(dustKey), reduced ? findsNothing : findsOneWidget);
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
      expect(find.byKey(dustKey), findsNothing);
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

  testWidgets('Undo mid-animation continues smoothly without jumps', (
    tester,
  ) async {
    final h = await NexTestHarness.create(
      preferences: {'appearance.timeline_grid': true},
    );
    addTearDown(h.dispose);
    tester.view.physicalSize = const Size(390, 1100);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await h.preferences.setCardDensity(NexCardDensity.standard);
    await h.preferences.setShowGreeting(false);
    await h.preferences.setShowDaySummary(false);
    final notes = <Note>[];
    for (var i = 0; i < 5; i++) {
      notes.insert(0, (await h.services.captureText('Card $i'))!);
    }
    await tester.pumpWidget(h.app());
    await tester.pumpAndSettle();
    final timeline = tester.state<TimelineScreenState>(
      find.byType(TimelineScreen),
    );
    final moving = tile(notes[2]);
    final origin = tester.getTopLeft(moving);
    final removed = tile(notes[1]);
    final destination = tester.getTopLeft(removed);

    await timeline.deleteWithUndo(notes[1]);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 140));
    final midway = tester.getTopLeft(moving);
    expect(midway, isNot(origin));
    expect(midway, isNot(destination));

    await tester.tap(find.text(AppLocalizations.of(timeline.context).undo));
    for (var i = 0; i < 50 && removed.evaluate().isEmpty; i++) {
      await tester.pump(const Duration(milliseconds: 5));
    }
    expect(removed, findsOneWidget);
    final atUndo = tester.getTopLeft(moving);
    expect(atUndo.dy, inExclusiveRange(destination.dy, origin.dy));
    await tester.pump(const Duration(milliseconds: 90));
    // Reversing smoothly back toward origin without snapping.
    expect(tester.getTopLeft(moving).dy, greaterThan(atUndo.dy));
    await tester.pumpAndSettle();
    expect(tester.getTopLeft(moving), origin);
    expect(tester.getTopLeft(removed), destination);
    expect(find.byType(NexNoteGridCard), findsNWidgets(5));
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  for (final (label, size, density) in [
    ('compact 3-col phone', const Size(390, 1100), NexCardDensity.compact),
    ('wide tablet', const Size(820, 1100), NexCardDensity.standard),
  ]) {
    testWidgets('cross-row glide works at $label viewport', (tester) async {
      final h = await NexTestHarness.create(
        preferences: {'appearance.timeline_grid': true},
      );
      addTearDown(h.dispose);
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await h.preferences.setCardDensity(density);
      await h.preferences.setShowGreeting(false);
      await h.preferences.setShowDaySummary(false);
      final notes = <Note>[];
      for (var i = 0; i < 7; i++) {
        notes.insert(0, (await h.services.captureText('Card $i'))!);
      }
      await tester.pumpWidget(h.app());
      await tester.pumpAndSettle();
      final timeline = tester.state<TimelineScreenState>(
        find.byType(TimelineScreen),
      );
      final removed = tile(notes[1]);
      final row1Y = tester.getTopLeft(removed).dy;
      final row2Start = notes.indexWhere(
        (n) => tester.getTopLeft(tile(n)).dy > row1Y,
      );
      expect(row2Start, greaterThan(1));
      final mover = tile(notes[row2Start]);
      final origin = tester.getTopLeft(mover);
      final destination = tester.getTopLeft(tile(notes[row2Start - 1]));
      expect(origin.dy, greaterThan(destination.dy));

      await timeline.deleteWithUndo(notes[1]);
      await tester.pump();
      expect(tester.getTopLeft(mover), origin);
      await tester.pump(const Duration(milliseconds: 140));
      final inFlight = tester.getTopLeft(mover);
      expect(inFlight.dy, inExclusiveRange(destination.dy, origin.dy));
      await tester.pumpAndSettle();
      expect(tester.getTopLeft(mover), destination);

      await tester.tap(find.text(AppLocalizations.of(timeline.context).undo));
      await tester.pumpAndSettle();
      expect(tester.getTopLeft(mover), origin);
      expect(find.byType(NexNoteGridCard), findsNWidgets(7));
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
    });
  }

  testWidgets('desktop grid cards glide across rows on delete and Undo', (
    tester,
  ) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.windows;
    try {
      final h = await NexTestHarness.create();
      addTearDown(h.dispose);
      tester.view.physicalSize = const Size(1280, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await h.preferences.setShowGreeting(false);
      await h.preferences.setShowDaySummary(false);
      final notes = <Note>[];
      for (var i = 0; i < 6; i++) {
        notes.insert(0, (await h.services.captureText('Desktop $i'))!);
      }
      await tester.pumpWidget(h.app());
      await tester.pumpAndSettle();

      final timeline = tester.state<TimelineScreenState>(
        find.byType(TimelineScreen),
      );
      final removed = desktopCard(notes[1]);
      final row1Y = tester.getTopLeft(removed).dy;
      final row2Start = notes.indexWhere(
        (n) => tester.getTopLeft(desktopCard(n)).dy > row1Y,
      );
      expect(row2Start, greaterThan(1));
      final mover = desktopCard(notes[row2Start]);
      final origin = tester.getTopLeft(mover);
      final destination = tester.getTopLeft(desktopCard(notes[row2Start - 1]));

      await timeline.deleteWithUndo(notes[1]);
      await tester.pump();
      expect(tester.getTopLeft(mover), origin);
      await tester.pump(const Duration(milliseconds: 140));
      final inFlight = tester.getTopLeft(mover);
      expect(inFlight.dy, inExclusiveRange(destination.dy, origin.dy));
      await tester.pumpAndSettle();
      expect(tester.getTopLeft(mover), destination);

      await tester.tap(find.text(AppLocalizations.of(timeline.context).undo));
      await tester.pumpAndSettle();
      expect(tester.getTopLeft(mover), origin);
      expect(find.byType(NexDesktopNoteCard), findsNWidgets(6));
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
    } finally {
      debugDefaultTargetPlatformOverride = null;
    }
  });

  testWidgets('next group heading glides when a group shrinks or empties', (
    tester,
  ) async {
    final h = await NexTestHarness.create(
      preferences: {'appearance.timeline_grid': true},
    );
    addTearDown(h.dispose);
    tester.view.physicalSize = const Size(390, 1100);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await h.preferences.setCardDensity(NexCardDensity.standard);
    await h.preferences.setShowGreeting(false);
    await h.preferences.setShowDaySummary(false);

    final now = DateTime.now().toUtc();
    final yesterday = now.subtract(const Duration(days: 1)).toIso8601String();
    final db = NexDatabase.open(h.dbPath);
    db.db.execute(
      'INSERT INTO notes (id, type, content, created_at, updated_at, '
      "device_id, rev, sync_state) VALUES ('y1', 'text', 'Yesterday note', "
      "?, ?, 't', 1, 'synced')",
      [yesterday, yesterday],
    );
    db.close();
    await h.services.refreshTimeline();

    final t1 = (await h.services.captureText('Today 1'))!;
    final t2 = (await h.services.captureText('Today 2'))!;
    final t3 = (await h.services.captureText('Today 3'))!;
    await h.services.refreshTimeline();

    await tester.pumpWidget(h.app());
    await tester.pumpAndSettle();
    final timeline = tester.state<TimelineScreenState>(
      find.byType(TimelineScreen),
    );
    final yesterdayHeading = find.text('Yesterday');
    final headingStart = tester.getTopLeft(yesterdayHeading);

    // Deleting one note drops Today from 2 rows to 1 row: Yesterday glides up.
    await timeline.deleteWithUndo(t1);
    await tester.pump();
    expect(tester.getTopLeft(yesterdayHeading), headingStart);
    await tester.pump(const Duration(milliseconds: 140));
    final headingMid = tester.getTopLeft(yesterdayHeading);
    expect(headingMid.dy, lessThan(headingStart.dy));
    await tester.pumpAndSettle();
    final headingAfterRowShrink = tester.getTopLeft(yesterdayHeading);
    expect(headingAfterRowShrink.dy, lessThan(headingMid.dy));

    // Deleting the remaining Today notes empties the Today group cleanly.
    await timeline.deleteWithUndo(t2);
    await tester.pump();
    await timeline.deleteWithUndo(t3);
    await tester.pumpAndSettle();
    expect(find.text('Today'), findsNothing);
    expect(yesterdayHeading, findsOneWidget);

    await tester.tap(find.text(AppLocalizations.of(timeline.context).undo));
    await tester.pumpAndSettle();
    expect(find.text('Today'), findsOneWidget);
    expect(tester.getTopLeft(yesterdayHeading), headingStart);
    expect(find.byType(NexNoteGridCard), findsNWidgets(4));
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('bulk selection delete and Undo glide smoothly in grid view', (
    tester,
  ) async {
    final h = await NexTestHarness.create(
      preferences: {'appearance.timeline_grid': true},
    );
    addTearDown(h.dispose);
    tester.view.physicalSize = const Size(390, 1100);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await h.preferences.setCardDensity(NexCardDensity.standard);
    await h.preferences.setShowGreeting(false);
    await h.preferences.setShowDaySummary(false);
    final notes = <Note>[];
    for (var i = 0; i < 4; i++) {
      notes.insert(0, (await h.services.captureText('Bulk $i'))!);
    }
    await tester.pumpWidget(h.app());
    await tester.pumpAndSettle();

    final l10n = AppLocalizations.of(
      tester.element(find.byType(TimelineScreen)),
    );
    final survivor = tile(notes[2]);
    final origin = tester.getTopLeft(survivor);
    final target = tester.getTopLeft(tile(notes[0]));

    await tester.longPress(tile(notes[0]));
    await tester.pumpAndSettle();
    await tester.tap(find.text(l10n.selectNotes));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(ValueKey('pick-shield-${notes[1].id}')));
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip(l10n.delete));
    // Wait for the DB deletes to be mirrored into the timeline.
    for (var i = 0; i < 40 && tile(notes[0]).evaluate().isNotEmpty; i++) {
      await tester.pump(const Duration(milliseconds: 5));
    }
    expect(tile(notes[0]), findsNothing);
    expect(tile(notes[1]), findsNothing);
    expect(find.byKey(const ValueKey('timeline-delete-dust')), findsOneWidget);
    expect(find.text(l10n.undo), findsOneWidget);
    await tester.pump(const Duration(milliseconds: 120));
    final inFlight = tester.getTopLeft(survivor);
    expect(inFlight.dy, inExclusiveRange(target.dy, origin.dy));
    await tester.pumpAndSettle();
    expect(tester.getTopLeft(survivor), target);

    await tester.tap(find.text(l10n.undo));
    await tester.pumpAndSettle();
    expect(tester.getTopLeft(survivor), origin);
    expect(find.byType(NexNoteGridCard), findsNWidgets(4));
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
  });
}
