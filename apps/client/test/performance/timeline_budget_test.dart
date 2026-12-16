@Tags(['budget'])
library;

import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nex_client/screens/timeline/timeline_model.dart';
import 'package:nex_client/screens/timeline_screen.dart';
import 'package:nex_client/platform/nex_services.dart';
import 'package:nex_client/widgets/note_grid_card.dart';
import 'package:nex_data/nex_data.dart';
import 'package:nex_ui/nex_ui.dart';

import '../support/nex_harness.dart';

/// W6.3: the timeline at 5,000 notes — opening it, scrolling it, and a capture
/// reaching it — held to a budget in CI, next to the search budget in
/// `packages/data`.
///
/// Two kinds of limit, and they are not equally trusted:
///
/// - **Counts** are exact and would fail the same way on any machine: the first
///   read is one window, not the library; only what is on screen is built; and
///   scrolling rebuilds nothing that is already built. These are what catch a
///   regression — a `setState` on scroll, a list that stopped being lazy.
/// - **Times** are CPU time in a debug-mode test VM on a CI runner, with the
///   database in the same thread. They are roughly two and a half times what
///   they measured when written, so they catch an order-of-magnitude slip and
///   not ordinary noise. What a phone actually takes is what W3.4's local
///   measurements show, on the phone.
///
/// Tagged `budget`, so the ordinary suite skips it; its own CI job runs
///
///     flutter test --tags budget --run-skipped test/performance/
void main() {
  const notes = 5000;
  late NexTestHarness harness;

  setUp(() async {
    harness = await NexTestHarness.create(name: 'nex_timeline_budget_');
    final rnd = Random(20261001);
    final db = NexDatabase.open(harness.dbPath);
    final start = DateTime.utc(2024);
    db.db.execute('BEGIN IMMEDIATE');
    for (var t = 0; t < 12; t++) {
      db.db.execute(
        'INSERT INTO tags (id, name, created_at) VALUES (?, ?, ?)',
        ['tag-$t', 'tag $t', start.toIso8601String()],
      );
    }
    // One note every hour and a half or so, a seventh of them checklists and a
    // third tagged: enough date groups, card shapes and tag rows to be a
    // library rather than 5,000 copies of one card.
    for (var i = 0; i < notes; i++) {
      final at = start.add(Duration(minutes: i * 97)).toIso8601String();
      final checklist = i % 7 == 0;
      final content = checklist
          ? '- [x] bread\n- [ ] milk $i\n- [ ] eggs'
          : List.generate(6 + rnd.nextInt(40), (w) => 'word$w').join(' ');
      db.db.execute(
        'INSERT INTO notes (id, type, content, created_at, updated_at, '
        "device_id, rev, sync_state) VALUES (?, ?, ?, ?, ?, 'budget', 1, "
        "'synced')",
        ['note-$i', checklist ? 'checklist' : 'text', content, at, at],
      );
      if (i % 3 == 0) {
        db.db.execute('INSERT INTO note_tags (note_id, tag_id) VALUES (?, ?)', [
          'note-$i',
          'tag-${i % 12}',
        ]);
      }
    }
    db.db.execute('COMMIT');
    db.close();
    await harness.services.refreshTimeline();
  });

  tearDown(() => harness.dispose());

  void phone(WidgetTester tester) {
    tester.view.physicalSize = const Size(1080, 2340);
    tester.view.devicePixelRatio = 2.75;
    addTearDown(tester.view.reset);
  }

  /// Pumps the app until the first card is on screen, and says how long it
  /// took in CPU time.
  Future<int> open(WidgetTester tester) async {
    final watch = Stopwatch()..start();
    await tester.pumpWidget(harness.app());
    for (var i = 0; i < 200 && find.byType(NoteCard).evaluate().isEmpty; i++) {
      await tester.pump(const Duration(milliseconds: 16));
    }
    watch.stop();
    expect(find.byType(NoteCard), findsWidgets);
    return watch.elapsedMilliseconds;
  }

  TimelineModel model(WidgetTester tester) =>
      tester.state<TimelineScreenState>(find.byType(TimelineScreen)).model;

  int percentile(List<int> sorted, double p) =>
      sorted[min(sorted.length - 1, (sorted.length * p).floor())];

  testWidgets('the timeline opens on 5,000 notes with one window', (
    tester,
  ) async {
    phone(tester);
    // The first open in a test VM compiles the app; the second is the one
    // that says anything about the app.
    await open(tester);
    await tester.pumpAndSettle();
    await tester.pumpWidget(const SizedBox());
    await tester.pumpAndSettle();
    final ms = await open(tester);
    debugPrint('W6.3 open: $ms ms');

    expect(model(tester).notes, hasLength(200), reason: 'one window read');
    expect(
      find.byType(NoteCard).evaluate().length,
      lessThanOrEqualTo(12),
      reason: 'only what is on screen is built',
    );
    expect(ms, lessThan(1000), reason: 'first card on screen, in CPU time');
    await tester.pumpAndSettle();
  });

  testWidgets('scrolling builds only what arrives and rebuilds nothing', (
    tester,
  ) async {
    phone(tester);
    // Every element that builds is remembered from the first frame on, so
    // one that builds again later is a rebuild. (The hook's own `builtOnce`
    // flag is only kept while rebuild printing is switched on.)
    final built = <Element>{};
    var counting = false;
    var rebuilds = 0;
    var frameRebuilds = 0;
    debugOnRebuildDirtyWidget = (element, _) {
      if (!built.add(element) && counting && !_inStickyDay(element)) {
        frameRebuilds++;
      }
    };
    addTearDown(() => debugOnRebuildDirtyWidget = null);
    await open(tester);
    await tester.pumpAndSettle();
    final timeline = model(tester);
    counting = true;

    // 600 frames of a steady drag, about 400 cards: past the first window,
    // so the frames that load the next one are measured too — separately,
    // because in a test the database read happens on this thread, and
    // because those are the frames where the cards on screen rightly
    // rebuild with the new list.
    const frames = 600;
    final scroll = <int>[];
    final loads = <int>[];
    final gesture = await tester.startGesture(
      tester.getCenter(find.byType(CustomScrollView)),
    );
    final watch = Stopwatch();
    for (var i = 0; i < frames; i++) {
      final before = timeline.notes.length;
      frameRebuilds = 0;
      watch
        ..reset()
        ..start();
      await gesture.moveBy(const Offset(0, -80));
      await tester.pump(const Duration(milliseconds: 16));
      watch.stop();
      if (timeline.notes.length == before) {
        scroll.add(watch.elapsedMicroseconds);
        // The first scroll folds the recap card away on purpose, which
        // rebuilds the screen once; a steady drag after that should
        // rebuild nothing at all.
        if (i >= 10) rebuilds += frameRebuilds;
      } else {
        // New notes arrived: the visible cards rebuild with them, which is
        // what a new window should do.
        loads.add(watch.elapsedMicroseconds);
      }
    }
    await gesture.up();
    debugOnRebuildDirtyWidget = null;
    await tester.pumpAndSettle();

    scroll.sort();
    final p90 = percentile(scroll, .9) ~/ 1000;
    final p99 = percentile(scroll, .99) ~/ 1000;
    final load = loads.isEmpty ? 0 : loads.reduce(max) ~/ 1000;
    debugPrint(
      'W6.3 scroll: p90 $p90 ms, p99 $p99 ms, ${loads.length} window loads, '
      'slowest $load ms, $rebuilds rebuilds',
    );

    expect(loads, isNotEmpty, reason: 'the drag went past the first window');
    expect(
      rebuilds,
      0,
      reason:
          'a widget already built, other than the sticky day, rebuilt '
          'while scrolling',
    );
    expect(
      find.byType(NoteCard).evaluate().length,
      lessThanOrEqualTo(20),
      reason: 'cards scrolled past are let go',
    );
    expect(p90, lessThan(50));
    expect(p99, lessThan(120));
    expect(load, lessThan(500), reason: 'a frame that loads the next window');
  });

  testWidgets('a mid-window layout change paints without rebuilding cards', (
    tester,
  ) async {
    phone(tester);
    await open(tester);
    await tester.pumpAndSettle();
    final position = tester
        .state<ScrollableState>(
          find
              .ancestor(
                of: find.byType(TagFilterRow),
                matching: find.byType(Scrollable),
              )
              .first,
        )
        .position;
    position.jumpTo(6200);
    await tester.pumpAndSettle();
    final initial = position.pixels;
    final window = model(tester).notes.length;
    var builds = 0;
    var peak = 0;
    addTearDown(() => debugOnRebuildDirtyWidget = null);
    var initialBuilds = 0;
    for (var pass = 0; pass < 2; pass++) {
      debugOnRebuildDirtyWidget = (element, _) {
        if (element.widget is NoteCard || element.widget is NexNoteGridCard) {
          builds++;
        }
      };
      await harness.preferences.setTimelineGrid(pass.isEven);
      await tester.pump();
      initialBuilds = max(initialBuilds, builds);
      debugPrint('Layout pass $pass: $builds builds');
      builds = 0;
      // The new layout is in place. No frame of the motion should
      // rebuild a note or ask the repository to widen the window.
      for (var frame = 0; frame < 21; frame++) {
        await tester.pump(const Duration(milliseconds: 16));
        final count =
            find.byType(NoteCard).evaluate().length +
            find.byType(NexNoteGridCard).evaluate().length;
        peak = max(peak, count);
      }
      debugOnRebuildDirtyWidget = null;
      await tester.pumpAndSettle();
      expect(model(tester).notes.length, window);
      expect(builds, 0);
    }
    debugPrint(
      'Timeline layout: peak $peak mounted cards, $builds rebuilds during travel',
    );
    expect(position.pixels, closeTo(initial, 1));
    expect(peak, inInclusiveRange(1, 40));
    expect(initialBuilds, inInclusiveRange(1, 40));

    // The earlier month was skipped above the cache, not removed.
    position.jumpTo(0);
    await tester.pumpAndSettle();
    expect(
      tester.widgetList<NoteCard>(find.byType(NoteCard)).first.note.id,
      'note-${notes - 1}',
    );
  });

  testWidgets('filtering a window keeps animation work bounded', (
    tester,
  ) async {
    phone(tester);
    await open(tester);
    await tester.pumpAndSettle();
    final timeline = model(tester);
    var peak = 0;
    Future<void> sample() async {
      for (var frame = 0; frame < 25; frame++) {
        await tester.pump(const Duration(milliseconds: 16));
        peak = max(peak, find.byType(NoteCard).evaluate().length);
      }
      await tester.pumpAndSettle();
    }

    await timeline.selectTags({'tag-0'});
    await sample();
    expect(timeline.notes, isNotEmpty);
    expect(
      timeline.notes.every((note) => note.tags.any((tag) => tag.id == 'tag-0')),
      isTrue,
    );
    await timeline.clearFilters();
    await sample();
    expect(timeline.notes, hasLength(200));
    debugPrint('W6.3 filter/clear: peak $peak built cards');
    expect(
      peak,
      lessThanOrEqualTo(40),
      reason: 'visible rows and bounded previews, not the entire window',
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('a capture reaches the top of a 5,000-note timeline', (
    tester,
  ) async {
    phone(tester);
    await open(tester);
    await tester.pumpAndSettle();
    final card = find.byWidgetPredicate(
      (w) => w is NoteCard && w.note.content == 'the budget note',
    );

    final watch = Stopwatch()..start();
    // What the capture sheet does: store, then refresh the timeline.
    await harness.services.captureText('the budget note');
    await harness.services.refreshTimeline();
    for (var i = 0; i < 200 && card.evaluate().isEmpty; i++) {
      await tester.pump(const Duration(milliseconds: 16));
    }
    watch.stop();
    debugPrint('W6.3 capture: ${watch.elapsedMilliseconds} ms');

    expect(card, findsOneWidget);
    expect(watch.elapsedMilliseconds, lessThan(600));
  });
}

/// The sticky day (W7.1) is the one thing meant to change while scrolling:
/// it names the day passing under the filter row. Nothing else may rebuild.
bool _inStickyDay(Element element) =>
    element.widget is TimelineStickyDay ||
    element.findAncestorWidgetOfExactType<TimelineStickyDay>() != null;
