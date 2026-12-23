import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nex_client/platform/nex_services.dart';
import 'package:nex_client/screens/note_detail_sheet.dart';
import 'package:nex_client/screens/threads_screen.dart';
import 'package:nex_client/screens/timeline_screen.dart';
import 'package:nex_ui/nex_ui.dart';

import 'support/nex_harness.dart';

/// The exit animation's 220ms are the screen's own. Nothing that rebuilds
/// rows — a post-close row read, the timeline refresh its answer can decide
/// on, the refresh a collection always issues — belongs inside them: a
/// rebuild behind the falling sheet is a dropped frame in exactly the frames
/// a person watches. These tests hold both sides of that promise: the work
/// waits until the sheet has left the screen, and it still happens.
void main() {
  Future<void> settle(WidgetTester tester) async {
    // Bounded pumping: a page that never stops animating has nothing to
    // settle on, so no `pumpAndSettle` anywhere in here.
    for (var i = 0; i < 30; i++) {
      await tester.pump(const Duration(milliseconds: 50));
    }
  }

  testWidgets(
    'a note changed behind the sheet refreshes Home after the exit animation',
    (tester) async {
      tester.view.physicalSize = const Size(412, 880);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final harness = await NexTestHarness.create(name: 'nex_close_timing_');
      addTearDown(harness.dispose);
      final note = (await harness.services.captureText('a plain note'))!;
      await harness.services.refreshTimeline();
      await tester.pumpWidget(harness.app());
      await settle(tester);

      final card = find.byWidgetPredicate(
        (widget) => widget is NoteCard && widget.note.id == note.id,
      );
      await tester.tap(card);
      await settle(tester);
      expect(find.byType(NoteDetailSheet), findsOneWidget);

      // A change the sheet never sees and nothing refreshes for: the row the
      // post-close read compares against is now stale.
      await harness.db.setCaption(note.id, 'changed behind the sheet');

      var sheetOnScreen = true;
      var rebuildsDuringExit = 0;
      var rebuildsAfterExit = 0;
      debugOnRebuildDirtyWidget = (element, _) {
        if (element.widget is NoteCard) {
          if (sheetOnScreen) {
            rebuildsDuringExit++;
          } else {
            rebuildsAfterExit++;
          }
        }
      };
      Navigator.of(tester.element(find.byType(NoteDetailSheet))).pop();
      for (var i = 0; i < 30; i++) {
        await tester.pump(const Duration(milliseconds: 16));
        sheetOnScreen = find.byType(NoteDetailSheet).evaluate().isNotEmpty;
        if (!sheetOnScreen) break;
      }
      await settle(tester);

      // The read and the refresh still happen — only after the exit.
      for (var i = 0; i < 4; i++) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 40)),
        );
        await tester.pump(const Duration(milliseconds: 50));
      }
      debugOnRebuildDirtyWidget = null;

      expect(find.byType(NoteDetailSheet), findsNothing);
      expect(rebuildsDuringExit, 0);
      expect(rebuildsAfterExit, greaterThan(0));
    },
  );

  testWidgets('a collection note close refreshes after the exit animation', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(412, 880);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final harness = await NexTestHarness.create(
      name: 'nex_close_timing_threads_',
    );
    addTearDown(harness.dispose);
    final note = (await harness.services.captureText('a plain note'))!;
    final thread = await harness.services.createThread('alpha');
    await harness.services.addToThread(thread.id, note.id);
    await tester.pumpWidget(harness.app());
    await settle(tester);

    final nav = Navigator.of(tester.element(find.byType(TimelineScreen)));
    unawaited(
      nav.push(
        MaterialPageRoute<void>(
          builder: (_) => ThreadsScreen(
            services: harness.services,
            preferences: harness.preferences,
          ),
        ),
      ),
    );
    await settle(tester);

    // A thread's own screen holds its notes; the list only names them.
    await tester.tap(find.text('alpha'));
    await settle(tester);

    final threadCards = find.descendant(
      of: find.byType(ThreadScreen),
      matching: find.byType(NoteCard),
    );
    expect(threadCards, findsOneWidget);
    await tester.tap(threadCards.first);
    await settle(tester);
    expect(find.byType(NoteDetailSheet), findsOneWidget);

    // The collection refresh is unconditional: it used to start the moment
    // the pop did — a timeline read while the sheet was still on screen.
    // The worker counts every timeline read, so the test can tell a read
    // that ran inside the exit animation from one that waited it out.
    final readsBefore = harness.db.timelineReads;
    var counted = readsBefore;
    var sheetOnScreen = true;
    var readsDuringExit = 0;
    Navigator.of(tester.element(find.byType(NoteDetailSheet))).pop();
    for (var i = 0; i < 30; i++) {
      await tester.pump(const Duration(milliseconds: 16));
      // A read counts as inside the exit only if the sheet is still in the
      // tree after the frame that started it.
      sheetOnScreen = find.byType(NoteDetailSheet).evaluate().isNotEmpty;
      final readsNow = harness.db.timelineReads;
      if (readsNow > counted) {
        if (sheetOnScreen) readsDuringExit += readsNow - counted;
        counted = readsNow;
      }
      if (!sheetOnScreen && harness.db.timelineReads > readsBefore) break;
    }
    await settle(tester);

    expect(find.byType(NoteDetailSheet), findsNothing);
    expect(readsDuringExit, 0);
    // The refresh itself still happens, once the sheet has left.
    expect(harness.db.timelineReads, greaterThan(readsBefore));
    // Threads keeps its rows through the return; the screen is still there.
    expect(find.byType(ThreadScreen), findsOneWidget);
  });
}
