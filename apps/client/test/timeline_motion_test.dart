import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nex_client/l10n/app_localizations.dart';
import 'package:nex_ai/cloud.dart';
import 'package:nex_client/platform/nex_preferences.dart';
import 'package:nex_client/platform/nex_services.dart';
import 'package:nex_client/screens/timeline_screen.dart';
import 'package:nex_client/widgets/note_grid_card.dart';
import 'package:nex_core/nex_core.dart';
import 'package:nex_data/nex_data.dart'
    show FolderAction, FolderChange, HomeFolder;
import 'package:nex_ui/nex_ui.dart';

import 'support/nex_harness.dart';

void main() {
  Finder card(String id) =>
      find.byWidgetPredicate((w) => w is NoteCard && w.note.id == id);
  TimelineScreenState timeline(WidgetTester tester) =>
      tester.state(find.byType(TimelineScreen));

  Future<NexTestHarness> open(
    WidgetTester tester, {
    bool reduced = false,
  }) async {
    final h = await NexTestHarness.create();
    addTearDown(h.dispose);
    tester.view.physicalSize = const Size(400, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    tester.platformDispatcher.accessibilityFeaturesTestValue =
        FakeAccessibilityFeatures(disableAnimations: reduced);
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
    await h.preferences.setShowGreeting(false);
    await h.preferences.setShowDaySummary(false);
    return h;
  }

  testWidgets('List reflows across a disappearing and restored group', (
    t,
  ) async {
    final h = await open(t);
    await h.preferences.setTimelineGrid(false);
    final survivor = (await h.services.captureText('Survivor'))!;
    final gone = (await h.services.captureText('Pinned'))!;
    await h.services.pinNote(gone.id);
    await t.pumpWidget(h.app());
    await t.pumpAndSettle();
    double top() => t.getTopLeft(card(survivor.id)).dy;
    final start = top();
    await timeline(t).deleteWithUndo((await h.services.getById(gone.id))!);
    await t.pump();
    await t.pump(const Duration(milliseconds: 110));
    final mid = top();
    await t.pumpAndSettle();
    final end = top();
    expect(mid, inExclusiveRange(end, start));
    await t.tap(find.text('Undo'));
    await t.pump();
    await t.pump(const Duration(milliseconds: 110));
    final returning = top();
    await t.pumpAndSettle();
    expect(returning, inExclusiveRange(end, top()));
  });

  for (final grid in [false, true]) {
    testWidgets(
      'folder Home reflows a surviving card on delete and Undo grid=$grid',
      (t) async {
        final h = await open(t);
        await h.preferences.setTimelineGrid(grid);
        await h.services.changeFolder(
          FolderChange(FolderAction.create, const HomeFolder('f', 'Folder')),
        );
        final follower = (await h.services.captureText('Follower'))!;
        final gone = (await h.services.captureText('Delete'))!;
        await h.services.captureText('Keep');
        await t.pumpWidget(h.app());
        await t.pumpAndSettle();
        final moving = grid
            ? find.byKey(ValueKey('grid-${follower.id}'))
            : card(follower.id);
        double top() => t.getTopLeft(moving).dy;
        final start = top();
        await timeline(t).deleteWithUndo(gone);
        await t.pump();
        expect(top(), closeTo(start, 1));
        await t.pump(const Duration(milliseconds: 120));
        final mid = top();
        await t.pumpAndSettle();
        final end = top();
        expect(mid, inExclusiveRange(end, start));
        await t.tap(find.text('Undo'));
        await t.pump();
        await t.pump(const Duration(milliseconds: 100));
        final returning = top();
        await t.pumpAndSettle();
        expect(top(), closeTo(start, 1));
        expect(returning, inExclusiveRange(end, start));
      },
    );
  }

  for (final grid in [false, true]) {
    testWidgets('pinning keeps the reading position in Home grid=$grid', (
      tester,
    ) async {
      final h = await open(tester);
      await h.preferences.setTimelineGrid(grid);
      for (var i = 0; i < 38; i++) {
        await h.services.captureText('Reading position note $i');
      }
      await h.services.refreshTimeline();
      await tester.pumpWidget(h.app());
      await tester.pumpAndSettle();
      final scroll = tester
          .widget<CustomScrollView>(find.byType(CustomScrollView).first)
          .controller!;
      scroll.jumpTo(1700);
      await tester.pumpAndSettle();

      final visible = find.byType(grid ? NexNoteGridCard : NoteCard);
      String noteId(Widget widget) => switch (widget) {
        NexNoteGridCard(:final note) || NoteCard(:final note) => note.id,
        _ => throw StateError('Not a card'),
      };
      Finder byId(String id) => find.byWidgetPredicate(
        (w) => (w is NexNoteGridCard || w is NoteCard) && noteId(w) == id,
      );
      final cards =
          [
            for (final e in visible.evaluate())
              (noteId(e.widget), tester.getTopLeft(find.byWidget(e.widget)).dy),
          ].where((item) => item.$2 > 75 && item.$2 < 820).toList()..sort(
            (a, b) => a.$2.compareTo(b.$2),
          );
      expect(cards.length, greaterThan(3));
      final (anchor, top) = cards.first;
      final moved = cards[1].$1;
      final following = byId(cards[2].$1);
      final before = tester.getTopLeft(following);

      expect(await h.services.pinNote(moved), isTrue);
      await h.services.refreshTimeline();
      await tester.pump();
      expect(tester.getTopLeft(byId(anchor)).dy, closeTo(top, 1));
      expect((tester.getTopLeft(following) - before).distance, lessThan(1));
      await tester.pump(const Duration(milliseconds: 140));
      expect(tester.getTopLeft(byId(anchor)).dy, closeTo(top, 1));
      final during = (tester.getTopLeft(following) - before).distance;
      expect(during, greaterThan(1));
      await tester.pumpAndSettle();
      expect(tester.getTopLeft(byId(anchor)).dy, closeTo(top, 1));
      expect(
        (tester.getTopLeft(following) - before).distance,
        greaterThan(during + 1),
      );
      expect(scroll.offset, greaterThan(0));
      expect((await h.services.getById(moved))?.pinnedAt, isNotNull);

      await h.services.unpinNote(moved);
      await h.services.refreshTimeline();
      await tester.pump();
      expect(tester.getTopLeft(byId(anchor)).dy, closeTo(top, 1));
      await tester.pump(const Duration(milliseconds: 100));
      expect(tester.getTopLeft(byId(anchor)).dy, closeTo(top, 1));
      await tester.pumpAndSettle();
      expect(tester.getTopLeft(byId(anchor)).dy, closeTo(top, 1));
      expect((await h.services.getById(moved))?.pinnedAt, isNull);
      expect(tester.takeException(), isNull);
    });
  }

  for (final grid in [false, true]) {
    for (final reduced in [false, true]) {
      testWidgets(
        'last unpin closes the shelf gap, grid=$grid reduced=$reduced',
        (tester) async {
          final h = await open(tester, reduced: reduced);
          await h.preferences.setTimelineGrid(grid);
          final pinned = (await h.services.captureText('Old pinned note'))!;
          final kept = <Note>[
            for (var i = 0; i < 9; i++)
              (await h.services.captureText('Regular note $i'))!,
          ];
          expect(await h.services.pinNote(pinned.id), isTrue);
          await h.services.refreshTimeline();
          await tester.pumpWidget(h.app());
          await tester.pumpAndSettle();
          Finder byId(String id) => find.byWidgetPredicate(
            (w) => switch (w) {
              NexNoteGridCard(:final note) ||
              NoteCard(:final note) => note.id == id,
              _ => false,
            },
          );
          final follower = byId(kept.last.id);
          final before = tester.getTopLeft(follower).dy;
          await h.services.unpinNote(pinned.id);
          await h.services.refreshTimeline();
          await tester.pump();
          final first = tester.getTopLeft(follower).dy;
          await tester.pump(const Duration(milliseconds: 125));
          final during = tester.getTopLeft(follower).dy;
          await tester.pumpAndSettle();
          final end = tester.getTopLeft(follower).dy;
          expect(end, lessThan(before - 20));
          if (reduced) {
            expect(first, closeTo(end, 1));
          } else {
            expect(first, closeTo(before, 1));
            expect(during, lessThan(before - 1));
            expect(during, greaterThan(end + 1));
          }
          expect((await h.services.getById(pinned.id))?.pinnedAt, isNull);
          expect(tester.takeException(), isNull);
        },
      );
    }
  }

  for (final reduced in [false, true]) {
    testWidgets('deletion shrinks out, undo restores it, reduced=$reduced', (
      tester,
    ) async {
      final h = await open(tester, reduced: reduced);
      final deleted = (await h.services.captureText('Delete me'))!;
      final kept = (await h.services.captureText('Keep me'))!;
      await tester.pumpWidget(h.app());
      await tester.pumpAndSettle();
      final keptElement = tester.element(card(kept.id));
      await timeline(tester).deleteWithUndo(deleted);
      await tester.pump();
      expect(await h.services.getById(deleted.id), isNull);
      if (!reduced) {
        expect(
          card(deleted.id),
          findsOneWidget,
          reason: 'only the departing preview remains',
        );
        await tester.pump(const Duration(milliseconds: 90));
        final sizes = tester.widgetList<SizeTransition>(
          find.ancestor(
            of: card(deleted.id),
            matching: find.byType(SizeTransition),
          ),
        );
        expect(
          sizes.any(
            (size) => size.sizeFactor.value > 0 && size.sizeFactor.value < 1,
          ),
          isTrue,
        );
      }
      await tester.pumpAndSettle();
      expect(card(deleted.id), findsNothing);
      expect(
        tester.element(card(kept.id)),
        same(keptElement),
        reason: 'unchanged cards keep their state',
      );
      final l10n = AppLocalizations.of(
        tester.element(find.byType(TimelineScreen)),
      );
      await tester.tap(find.text(l10n.undo));
      await tester.pumpAndSettle();
      expect(card(deleted.id), findsOneWidget);
      expect((await h.services.getById(deleted.id))?.deletedAt, isNull);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets(
      'pin/unpin and rapid filters settle to the correct cards, reduced=$reduced',
      (tester) async {
        final h = await open(tester, reduced: reduced);
        final notes = <Note>[];
        for (var i = 0; i < 5; i++) {
          notes.add((await h.services.captureText('Note $i'))!);
        }
        final work = await h.services.addTag(noteId: notes[0].id, name: 'work');
        final home = await h.services.addTag(noteId: notes[1].id, name: 'home');
        await h.services.refreshTimeline();
        await tester.pumpWidget(h.app());
        await tester.pumpAndSettle();
        await h.services.pinNote(notes[0].id);
        await h.services.refreshTimeline();
        await tester.pumpAndSettle();
        expect(timeline(tester).model.notes.first.id, notes[0].id);
        expect(card(notes[0].id), findsOneWidget);
        await h.services.unpinNote(notes[0].id);
        await h.services.refreshTimeline();
        await tester.pumpAndSettle();
        expect(
          timeline(tester).model.notes.where((n) => n.pinnedAt != null),
          isEmpty,
        );
        final model = timeline(tester).model;
        await model.selectTags({work.id});
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 45));
        await model.selectTags({home.id});
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 45));
        await model.clearFilters();
        await tester.pumpAndSettle();
        expect(
          model.notes.map((n) => n.id),
          unorderedEquals(notes.map((n) => n.id)),
        );
        for (final note in notes) {
          expect(card(note.id), findsOneWidget);
        }
        await model.selectTags({'missing-tag'});
        await tester.pumpAndSettle();
        expect(find.byType(NoteCard), findsNothing);
        await model.clearFilters();
        await tester.pumpAndSettle();
        expect(find.byType(NoteCard), findsNWidgets(5));
        expect(tester.takeException(), isNull);
        await tester.pumpWidget(const SizedBox());
      },
    );

    testWidgets(
      'last deletion reaches the empty state without a jump or duplicate, reduced=$reduced',
      (tester) async {
        final h = await open(tester, reduced: reduced);
        final note = (await h.services.captureText('Last note'))!;
        await tester.pumpWidget(h.app());
        await tester.pumpAndSettle();
        await timeline(tester).deleteWithUndo(note);
        await tester.pumpAndSettle();
        expect(card(note.id), findsNothing);
        expect(timeline(tester).model.notes, isEmpty);
        expect(tester.takeException(), isNull);
        await tester.pumpWidget(const SizedBox());
      },
    );
  }

  testWidgets('deletes made in a row share one count and one Undo', (
    tester,
  ) async {
    final h = await open(tester);
    final first = (await h.services.captureText('First to go'))!;
    final second = (await h.services.captureText('Second to go'))!;
    await tester.pumpWidget(h.app());
    await tester.pumpAndSettle();
    final l10n = AppLocalizations.of(
      tester.element(find.byType(TimelineScreen)),
    );

    await timeline(tester).deleteWithUndo(first);
    await tester.pump();
    expect(find.text(l10n.noteDeleted), findsOneWidget);
    expect(find.text(l10n.undo), findsOneWidget);

    await timeline(tester).deleteWithUndo(second);
    await tester.pump();

    // One banner with one count, not two banners with two Undos.
    expect(find.text(l10n.noteDeleted), findsNothing);
    expect(find.text(l10n.groupDeleted(2)), findsOneWidget);
    expect(find.text(l10n.undo), findsOneWidget);

    var refreshes = 0;
    final subscription = h.services.timelineStream.listen((_) => refreshes++);
    addTearDown(subscription.cancel);
    await tester.tap(find.text(l10n.undo));
    await tester.pumpAndSettle();
    expect(refreshes, 1);
    expect(card(first.id), findsOneWidget);
    expect(card(second.id), findsOneWidget);
    expect((await h.services.getById(first.id))?.deletedAt, isNull);
    expect((await h.services.getById(second.id))?.deletedAt, isNull);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('updated brief text blends in and old semantics disappear', (
    tester,
  ) async {
    final h = await open(tester);
    await h.preferences.setShowDaySummary(true);
    await h.preferences.setAiEnabled(true);
    await h.preferences.setAiProvider(
      const AiProviderConfig(provider: AiProvider.openai, apiKey: 'test'),
    );
    Future<void> summary(String text) => h.preferences.setAiDaySummary(
      text: text,
      dateKey: NexPreferences.daySummaryDateKey(DateTime.now()),
      at: DateTime.now(),
      source: 'fixture',
    );
    await summary('The earlier brief');
    await h.services.captureText('A note for the brief');
    await tester.pumpWidget(h.app());
    await tester.pumpAndSettle();
    expect(find.text('The earlier brief'), findsOneWidget);
    await summary('A freshly updated brief');
    await h.services.refreshTimeline();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 80));
    expect(find.text('A freshly updated brief'), findsOneWidget);
    expect(
      find.text('The earlier brief'),
      findsOneWidget,
      reason: 'the old words are fading out',
    );
    await tester.pumpAndSettle();
    expect(find.text('The earlier brief'), findsNothing);
    expect(find.text('A freshly updated brief'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('retired glass choice never triggers a theme reveal', (
    tester,
  ) async {
    final h = await open(tester);
    await tester.pumpWidget(h.app());
    await tester.pumpAndSettle();
    Finder overlay() => find.byWidgetPredicate(
      (w) =>
          w is CustomPaint &&
          w.painter.runtimeType.toString() == '_RevealPainter',
    );
    for (final choice in [true, false]) {
      await h.preferences.setLiquidGlass(choice);
      await tester.pump();
      expect(h.preferences.effectiveLiquidGlass, isFalse);
      expect(overlay(), findsNothing);
    }
    await tester.pumpAndSettle();
    expect(overlay(), findsNothing);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('list deletion and Undo work in RTL and wide viewports', (
    tester,
  ) async {
    for (final (rtl, width) in [(true, 400.0), (false, 740.0)]) {
      final h = await open(tester);
      final first = (await h.services.captureText('Note A'))!;
      final second = (await h.services.captureText('Note B'))!;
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
      tester.view.physicalSize = Size(width, 1000);
      tester.view.devicePixelRatio = 1;
      await tester.pumpAndSettle();

      final below = card(first.id);
      final belowStart = tester.getTopLeft(below);
      await timeline(tester).deleteWithUndo(second);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 90));
      final slide = tester.widget<SlideTransition>(
        find
            .ancestor(
              of: card(second.id),
              matching: find.byType(SlideTransition),
            )
            .first,
      );
      expect(slide.textDirection, rtl ? TextDirection.rtl : TextDirection.ltr);
      await tester.pumpAndSettle();
      expect(card(second.id), findsNothing);
      expect(tester.getTopLeft(below).dy, lessThan(belowStart.dy));

      final l10n = AppLocalizations.of(
        tester.element(find.byType(TimelineScreen)),
      );
      await tester.tap(find.text(l10n.undo));
      await tester.pumpAndSettle();
      expect(card(second.id), findsOneWidget);
      expect(tester.getTopLeft(below), belowStart);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
    }
  });

  testWidgets('list Undo mid-animation continues without duplicates or jumps', (
    tester,
  ) async {
    final h = await open(tester);
    final bottom = (await h.services.captureText('Bottom note'))!;
    final middle = (await h.services.captureText('Middle note'))!;
    await tester.pumpWidget(h.app());
    await tester.pumpAndSettle();

    final startY = tester.getTopLeft(card(bottom.id)).dy;
    await timeline(tester).deleteWithUndo(middle);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 110));
    final midY = tester.getTopLeft(card(bottom.id)).dy;
    expect(midY, lessThan(startY));

    final l10n = AppLocalizations.of(
      tester.element(find.byType(TimelineScreen)),
    );
    await tester.tap(find.text(l10n.undo));
    for (var i = 0; i < 40 && card(middle.id).evaluate().isEmpty; i++) {
      await tester.pump(const Duration(milliseconds: 5));
    }
    // Exactly one restored card — never both departing and arriving previews.
    expect(card(middle.id), findsOneWidget);
    // Neighboring card continues smoothly from its current position.
    expect((tester.getTopLeft(card(bottom.id)).dy - midY).abs(), lessThan(6.0));
    await tester.pumpAndSettle();
    expect(card(middle.id), findsOneWidget);
    expect(tester.getTopLeft(card(bottom.id)).dy, closeTo(startY, 0.5));
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('list rapid consecutive deletions and Undo settle cleanly', (
    tester,
  ) async {
    final h = await open(tester);
    final third = (await h.services.captureText('Third'))!;
    final second = (await h.services.captureText('Second'))!;
    final first = (await h.services.captureText('First'))!;
    await tester.pumpWidget(h.app());
    await tester.pumpAndSettle();

    final startY = tester.getTopLeft(card(third.id)).dy;
    await timeline(tester).deleteWithUndo(first);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 80));
    await timeline(tester).deleteWithUndo(second);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 80));
    await tester.pumpAndSettle();
    expect(card(first.id), findsNothing);
    expect(card(second.id), findsNothing);
    expect(tester.getTopLeft(card(third.id)).dy, lessThan(startY));

    final l10n = AppLocalizations.of(
      tester.element(find.byType(TimelineScreen)),
    );
    await tester.tap(find.text(l10n.undo));
    await tester.pumpAndSettle();
    expect(card(first.id), findsOneWidget);
    expect(card(second.id), findsOneWidget);
    expect(tester.getTopLeft(card(third.id)).dy, closeTo(startY, 0.5));
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
  });
}
