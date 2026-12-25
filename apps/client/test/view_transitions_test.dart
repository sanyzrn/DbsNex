import 'dart:math';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nex_ai/cloud.dart';
import 'package:nex_client/platform/appearance_mode.dart';
import 'package:nex_client/platform/nex_services.dart';
import 'package:nex_client/platform/timeline_shelves.dart';
import 'package:nex_client/widgets/note_grid_card.dart';
import 'package:nex_ui/nex_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/home_menu_flows.dart';
import 'support/nex_harness.dart';

/// The home's own changes of view are transitions, not cuts (2.8.2): list
/// or grid, a tag, and the brief folding.
void main() {
  late NexTestHarness harness;
  final ids = <String>[];

  setUp(() async {
    ids.clear();
    harness = await NexTestHarness.create(
      name: 'nex_view_fade_',
      onboarded: true,
    );
    for (var i = 0; i < 6; i++) {
      final note = await harness.services.captureText('written $i');
      ids.add(note!.id);
      await harness.services.addTag(
        noteId: note.id,
        name: i.isEven ? 'work' : 'home',
      );
    }
    await harness.services.refreshTimeline();
  });

  tearDown(() => harness.dispose());

  Future<void> open(WidgetTester tester) async {
    tester.view.devicePixelRatio = 2.75;
    tester.view.physicalSize = const Size(1080, 2340);
    addTearDown(tester.view.reset);
    await tester.pumpWidget(harness.app());
    await tester.pumpAndSettle();
  }

  final dissolve = find.byKey(const ValueKey('timeline-view-dissolve'));

  double bodyOpacity(WidgetTester tester) => tester
      .widgetList<SliverFadeTransition>(find.byType(SliverFadeTransition))
      .first
      .opacity
      .value;

  Finder face(String id) => find
      .descendant(
        of: find.byWidgetPredicate(
          (w) =>
              w is NoteCard && w.note.id == id ||
              w is NexNoteGridCard && w.note.id == id,
        ),
        matching: find.byType(Material),
      )
      .first;

  for (final density in NexCardDensity.values) {
    testWidgets(
      'changing the layout moves the second card into its column and back at $density',
      (tester) async {
        await harness.preferences.setCardDensity(density);
        await open(tester);
        final id = ids[4];
        for (final grid in [true, false]) {
          final before = tester.getRect(face(id));
          await harness.preferences.setTimelineGrid(grid);
          await tester.pump();
          expect(tester.getRect(face(id)), rectMoreOrLessEquals(before));
          await tester.pump(const Duration(milliseconds: 145));
          final during = tester.getRect(face(id));
          expect(dissolve, findsNothing);
          expect(bodyOpacity(tester), 1);
          expect(harness.preferences.timelineGrid, grid);
          await tester.pumpAndSettle();
          final after = tester.getRect(face(id));
          bool between(double x, double a, double b) =>
              a < b ? x > a && x < b : x < a && x > b;
          expect(between(during.width, before.width, after.width), isTrue);
          expect(between(during.top, before.top, after.top), isTrue);
          expect(between(during.left, before.left, after.left), isTrue);
        }
      },
    );
  }

  Future<void> openControl(
    WidgetTester tester,
    String key, {
    bool settle = true,
  }) async {
    final choice = find.byKey(ValueKey('layout-$key'));
    if (choice.evaluate().isNotEmpty) return;
    final group = key.startsWith('density-') ? 'view' : key.split('-').first;
    await tester.tap(find.byKey(ValueKey('layout-console-$group')));
    if (settle) {
      await tester.pumpAndSettle();
    } else {
      await tester.pump();
      await tester.pump(NexMotion.standard);
    }
    expect(choice.hitTestable(), findsOneWidget);
  }

  Future<void> choose(WidgetTester tester, String key) async {
    await openControl(tester, key);
    await tester.tap(find.byKey(ValueKey('layout-$key')));
    await tester.pump();
  }

  Future<void> checkMotion(WidgetTester tester, String key, Finder card) async {
    await openControl(tester, key);
    final before = tester.getRect(card);
    await choose(tester, key);
    expect(tester.getRect(card), rectMoreOrLessEquals(before), reason: key);
    await tester.pump(const Duration(milliseconds: 140));
    final during = tester.getRect(card);
    expect(dissolve, findsNothing);
    expect(bodyOpacity(tester), 1);
    await tester.pumpAndSettle();
    final after = tester.getRect(card);
    expect(before, isNot(after), reason: key);
    expect(during, isNot(before), reason: key);
    expect(during, isNot(after), reason: key);
  }

  for (final grid in [false, true]) {
    testWidgets(
      'Home Layout resizes live cards in both directions, grid=$grid',
      (tester) async {
        await harness.preferences.setTimelineGrid(grid);
        await open(tester);
        await openFullHomeLayout(tester);
        for (final size in ['compact', 'standard', 'readable', 'compact']) {
          await checkMotion(tester, 'density-$size', face(ids.last));
        }
      },
    );

    testWidgets('Home Layout regroups the visible note only once, grid=$grid', (
      tester,
    ) async {
      await harness.preferences.setTimelineGrid(grid);
      // Links lead by time, follow the writing by kind and appear on two
      // shelves by tag. The first appearance should fly, the echo must not.
      final link = (await harness.services.captureLink(
        'https://example.org/hello',
      ))!;
      await harness.services.addTag(noteId: link.id, name: 'home');
      await harness.services.addTag(noteId: link.id, name: 'work');
      await harness.services.refreshTimeline();
      await harness.preferences.setCardDensity(NexCardDensity.compact);
      await harness.preferences.setShowGreeting(false);
      await harness.preferences.setShowDaySummary(false);
      await harness.preferences.setShowTips(false);
      await open(tester);
      await openFullHomeLayout(tester);
      final card = face(link.id);
      await checkMotion(tester, 'arrange-type', card);
      final start = tester.getRect(card);
      await choose(tester, 'arrange-tag');
      final copies = find.byKey(ValueKey('note-pick-${link.id}'));
      expect(copies, findsNWidgets(2));
      expect(tester.getRect(card), rectMoreOrLessEquals(start));
      final echo = tester.getRect(copies.last);
      await tester.pump(const Duration(milliseconds: 150));
      expect(tester.getRect(copies.last), echo);
      expect(tester.getRect(card), isNot(start));
      expect(dissolve, findsNothing);
      await tester.pumpAndSettle();
      await choose(tester, 'arrange-time');
      await tester.pumpAndSettle();
      expect(copies, findsOneWidget);
    });
  }

  testWidgets('a quick reversal starts at the painted face and round mark', (
    tester,
  ) async {
    await open(tester);
    final id = ids[4];
    final mark = find.byKey(ValueKey('note-pick-$id'));
    final card = face(id);
    final initial = tester.getRect(card);
    for (var i = 0; i < 4; i++) {
      final current = tester.getRect(card);
      final point = tester.getCenter(mark);
      await harness.preferences.setTimelineGrid(i.isEven);
      await tester.pump();
      expect(mark, findsOneWidget);
      expect(tester.getRect(card), rectMoreOrLessEquals(current));
      expect(tester.getCenter(mark), offsetMoreOrLessEquals(point));
      await tester.pump(const Duration(milliseconds: 125));
      expect(tester.getRect(card), isNot(current));
    }
    await tester.pumpAndSettle();
    expect(tester.getRect(card), initial);
    expect(mark, findsOneWidget);
    expect(dissolve, findsNothing);
  });

  testWidgets('rapid mixed Home Layout changes keep one live card in RTL', (
    tester,
  ) async {
    await harness.preferences.setLocale('fa');
    await harness.preferences.setShowGreeting(false);
    await harness.preferences.setShowDaySummary(false);
    await harness.preferences.setShowTips(false);
    await open(tester);
    await openFullHomeLayout(tester);
    final id = ids[4];
    final card = face(id);
    final initial = tester.getRect(card);
    for (final key in [
      'view-grid',
      'density-compact',
      'arrange-tag',
      'density-standard',
      'arrange-time',
      'view-list',
    ]) {
      await openControl(tester, key, settle: false);
      final choice = find.byKey(ValueKey('layout-$key'));
      final last = tester.getRect(card);
      await tester.tap(choice);
      await tester.pump();
      expect(tester.getRect(card), rectMoreOrLessEquals(last), reason: key);
      expect(find.byKey(ValueKey('note-pick-$id')), findsOneWidget);
      expect(dissolve, findsNothing);
      await tester.pump(const Duration(milliseconds: 110));
    }
    await tester.pumpAndSettle();
    expect(tester.getRect(card), initial);
  });

  for (final reduce in [false, true]) {
    testWidgets('reading anchor follows a scrolled layout, reduced=$reduce', (
      tester,
    ) async {
      tester.platformDispatcher.accessibilityFeaturesTestValue =
          FakeAccessibilityFeatures(disableAnimations: reduce);
      addTearDown(
        tester.platformDispatcher.clearAccessibilityFeaturesTestValue,
      );
      for (var i = 0; i < 54; i++) {
        await harness.services.captureText('Reading $i');
      }
      await harness.services.refreshTimeline();
      await open(tester);
      final tagRow = find.byType(TagFilterRow);
      final scroll = tester
          .state<ScrollableState>(
            find.ancestor(of: tagRow, matching: find.byType(Scrollable)).first,
          )
          .position;
      scroll.jumpTo(2180);
      await tester.pumpAndSettle();
      final line = tester.getBottomLeft(tagRow).dy;
      final row = tester
          .widgetList<NoteCard>(find.byType(NoteCard))
          .firstWhere((w) => tester.getTopLeft(face(w.note.id)).dy > line + 8);
      final card = face(row.note.id);
      final top = tester.getTopLeft(card).dy;
      await harness.preferences.setTimelineGrid(true);
      await tester.pump();
      final first = tester.getRect(card);
      await tester.pumpAndSettle();
      expect(scroll.pixels, greaterThan(1000));
      expect(tester.getTopLeft(card).dy, closeTo(top, 1));
      if (reduce) expect(first, tester.getRect(card));
      await openFullHomeLayout(tester);
      for (final change in [
        'density-compact',
        'view-list',
        'density-readable',
        'arrange-type',
      ]) {
        await choose(tester, change);
        final frame = tester.getRect(card);
        await tester.pumpAndSettle();
        final end = tester.getRect(card);
        if (reduce) expect(frame, end, reason: change);
        expect(end.top, inInclusiveRange(line - 5, 350), reason: change);
        expect(scroll.pixels, greaterThan(500));
      }
    });
  }

  testWidgets('random theme keeps the reading anchor when view changes', (
    tester,
  ) async {
    for (var i = 0; i < 54; i++) {
      await harness.services.captureText('Reading $i');
    }
    await harness.services.refreshTimeline();
    await harness.preferences.setAppearanceMode(NexAppearanceMode.light);
    await harness.preferences.setTimelineGrid(false);
    await open(tester);
    final tagRow = find.byType(TagFilterRow);
    final scroll = tester
        .state<ScrollableState>(
          find.ancestor(of: tagRow, matching: find.byType(Scrollable)).first,
        )
        .position;
    scroll.jumpTo(2180);
    await tester.pumpAndSettle();
    final line = tester.getBottomLeft(tagRow).dy;
    final row = tester
        .widgetList<NoteCard>(find.byType(NoteCard))
        .firstWhere((w) => tester.getTopLeft(face(w.note.id)).dy > line + 8);
    final card = face(row.note.id);
    final top = tester.getTopLeft(card).dy;
    // Choose a deterministic seed whose first boolean is grid; the single
    // bag entry keeps that draw independent of a shuffle.
    var seed = 0;
    while (!Random(seed).nextBool()) {
      seed++;
    }
    final storage = await SharedPreferences.getInstance();
    await storage.setStringList('appearance.random_theme_bag', [
      'paper:night:#1976D2',
    ]);
    await harness.preferences.randomizeTheme(
      Brightness.light,
      random: Random(seed),
    );
    await tester.pumpAndSettle();
    expect(harness.preferences.timelineGrid, isTrue);
    expect(Theme.of(tester.element(card)).brightness, Brightness.dark);
    expect(scroll.pixels, greaterThan(1000));
    expect(tester.getTopLeft(card).dy, closeTo(top, 1));
    expect(tester.takeException(), isNull);
  });

  testWidgets('regrouping keeps the note visible from its second tag shelf', (
    tester,
  ) async {
    await harness.preferences.setTimelineArrangement(
      NexTimelineArrangement.tag,
    );
    for (var i = 0; i < 10; i++) {
      await harness.services.captureText('Older note $i');
    }
    late String noteId;
    late String firstTagId;
    late String secondTagId;
    for (var i = 0; i < 6; i++) {
      final note = (await harness.services.captureText('Two tags $i'))!;
      noteId = note.id;
      final firstTag = await harness.services.addTag(
        noteId: noteId,
        name: 'first shelf',
      );
      final secondTag = await harness.services.addTag(
        noteId: noteId,
        name: 'second shelf',
      );
      firstTagId = firstTag.id;
      secondTagId = secondTag.id;
    }
    for (var i = 0; i < 10; i++) {
      await harness.services.captureText('Newer note $i');
    }
    await harness.preferences.setTimelineShelfOrder(
      NexTimelineArrangement.tag,
      ['tag:$firstTagId', 'tag:$secondTagId'],
    );
    await harness.services.refreshTimeline();
    await open(tester);

    final duplicate = find.descendant(
      of: find.byKey(ValueKey('group-body-tag:$secondTagId')),
      matching: find.byWidgetPredicate(
        (w) => w is NoteCard && w.note.id == noteId,
      ),
    );
    final tags = find.byType(TagFilterRow);
    final list = find
        .ancestor(of: tags, matching: find.byType(Scrollable))
        .first;
    final scroll = tester.state<ScrollableState>(list).position;
    await tester.scrollUntilVisible(duplicate, 240, scrollable: list);
    await tester.pumpAndSettle();
    final duplicateFace = find
        .descendant(of: duplicate, matching: find.byType(Material))
        .first;
    final edge = tester.getBottomLeft(tags).dy;
    scroll.jumpTo(
      scroll.pixels + tester.getTopLeft(duplicateFace).dy - edge - 24,
    );
    await tester.pumpAndSettle();
    final before = tester.getTopLeft(duplicateFace).dy;
    expect(before, closeTo(edge + 24, 1));

    await harness.preferences.setTimelineArrangement(
      NexTimelineArrangement.time,
    );
    await tester.pumpAndSettle();
    expect(tester.getTopLeft(face(noteId)).dy, closeTo(before, 5));
  });

  testWidgets('a tag moves survivors and fades only the outgoing cards', (
    tester,
  ) async {
    await open(tester);
    expect(find.byType(NoteCard), findsNWidgets(6));
    final kept = face(ids[3]);
    final before = tester.getTopLeft(kept);
    await tester.tap(
      find.descendant(
        of: find.byType(TagFilterRow),
        matching: find.text('home'),
      ),
    );
    await tester.pump();
    expect(tester.getTopLeft(kept), offsetMoreOrLessEquals(before));
    await tester.pump(const Duration(milliseconds: 145));
    final during = tester.getTopLeft(kept);
    expect(dissolve, findsNothing);
    expect(bodyOpacity(tester), 1);
    expect(find.byType(NoteCard), findsNWidgets(3));
    final departures = find.byKey(const ValueKey('timeline-card-departures'));
    final canvas = _DepartureCanvas();
    tester
        .widget<CustomPaint>(departures)
        .painter!
        .paint(canvas, tester.getSize(departures));
    expect(canvas.pixels, inInclusiveRange(1, 602000));
    expect(canvas.clip.top, greaterThan(0));
    await tester.pumpAndSettle();
    final after = tester.getTopLeft(kept);
    expect(during.dy, inExclusiveRange(after.dy, before.dy));
    expect(find.byType(NoteCard), findsNWidgets(3));
  });

  testWidgets('with animations off, a change of view is the plain cut', (
    tester,
  ) async {
    await tester.pumpWidget(
      MediaQuery(
        data: const MediaQueryData(disableAnimations: true),
        child: harness.app(),
      ),
    );
    await tester.pumpAndSettle();
    await harness.preferences.setTimelineGrid(true);
    await tester.pump();
    expect(dissolve, findsNothing);
    await tester.pumpAndSettle();
    expect(find.byType(NexNoteGridCard), findsWidgets);
  });

  testWidgets('folding the classic brief fades the final lines '
      'during the closing animation', (tester) async {
    await harness.preferences.setShowDamavand(false);
    await harness.preferences.setAiEnabled(true);
    await harness.preferences.setAiProvider(
      const AiProviderConfig(provider: AiProvider.openai, apiKey: 'k'),
    );
    await harness.preferences.setAiDaySummary(
      text: 'A calm day ahead\nCall the plumber\nFinish the draft',
      dateKey: 'cached',
    );
    await harness.preferences.setDaySummaryFolded(false);
    await tester.pumpWidget(harness.app());
    for (var i = 0; i < 20; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    final recap = find.byKey(const ValueKey('timeline-recap'));
    final last = find.descendant(
      of: recap,
      matching: find.text('Finish the draft'),
    );
    expect(last, findsOneWidget);
    final open = tester.getSize(recap).height;

    await tester.tap(find.text('A calm day ahead'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 80));
    // Still there, on its way out, and fading.
    expect(last, findsOneWidget);
    final fading = tester.widget<FadeTransition>(
      find.ancestor(of: last, matching: find.byType(FadeTransition)).first,
    );
    expect(fading.opacity.value, inExclusiveRange(0, 1));
    final closing = tester.getSize(recap).height;
    expect(closing, lessThan(open));

    for (var i = 0; i < 10; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(last, findsNothing);
    expect(tester.getSize(recap).height, lessThan(closing));
    expect(tester.takeException(), isNull);
  });
}

class _DepartureCanvas extends Fake implements Canvas {
  int pixels = 0;
  late Rect clip;

  @override
  void save() {}
  @override
  void restore() {}
  @override
  void clipRect(
    Rect rect, {
    ui.ClipOp clipOp = ui.ClipOp.intersect,
    bool doAntiAlias = true,
  }) {
    clip = rect;
  }

  @override
  void drawImageRect(ui.Image image, Rect src, Rect dst, Paint paint) {
    pixels += image.width * image.height;
  }
}
