import 'package:flutter/foundation.dart'
    show debugDefaultTargetPlatformOverride;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nex_client/l10n/app_localizations.dart';
import 'package:nex_client/platform/nex_preferences.dart';
import 'package:nex_client/platform/nex_services.dart';
import 'package:nex_client/screens/note_detail_sheet.dart';
import 'package:nex_client/screens/timeline_screen.dart';
import 'package:nex_client/widgets/nex_banner.dart';
import 'package:nex_client/widgets/tag_picker.dart';
import 'package:nex_core/nex_core.dart';
import 'package:nex_ui/nex_ui.dart';

import 'support/nex_harness.dart';

/// Home and note management polish: the list keeps the reader's place across
/// search and filters, and open search results never keep a deleted note.
void main() {
  Future<NexTestHarness> createHarness(WidgetTester tester) async {
    tester.view.physicalSize = const Size(400, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final harness = await NexTestHarness.create(name: 'nex_home_items_ux_');
    addTearDown(harness.dispose);
    return harness;
  }

  Future<void> pumpApp(WidgetTester tester, NexTestHarness harness) async {
    await tester.pumpWidget(harness.app());
    await tester.pumpAndSettle();
  }

  for (final grid in [false, true]) {
    testWidgets('filter and archive reflow survivors (grid $grid)', (
      tester,
    ) async {
      final h = await createHarness(tester);
      await h.preferences.setTimelineGrid(grid);
      final keep = (await h.services.captureText('Keep this'))!;
      final tag = await h.services.addTag(noteId: keep.id, name: 'Work');
      final remove = (await h.services.captureText('Remove this'))!;
      await h.services.refreshTimeline();
      await pumpApp(tester, h);
      final timeline = tester.state<TimelineScreenState>(
        find.byType(TimelineScreen),
      );
      Offset position() => tester.getTopLeft(find.text('Keep this'));
      Future<void> check(Future<void> Function() mutate) async {
        final before = position();
        await mutate();
        await tester.pump();
        await tester.pump();
        expect(
          find.byKey(const ValueKey('timeline-delete-dust')),
          findsNothing,
        );
        expect((position() - before).distance, lessThan(1.0));
        await tester.pump(const Duration(milliseconds: 150));
        final intermediate = position();
        await tester.pumpAndSettle();
        final after = position();
        expect((after - before).distance, greaterThan(8.0));
        expect((intermediate - before).distance, greaterThan(1.0));
        expect((after - intermediate).distance, greaterThan(1.0));
      }

      await check(() => timeline.model.selectTags({tag.id}));
      await check(timeline.model.clearFilters);
      await check(() async {
        await h.services.setAside(remove.id);
      });
      await check(() => h.services.bringBack(remove.id));
    });

    testWidgets(
      'a filter reverses in place and respects reduced motion, grid=$grid',
      (tester) async {
        final h = await createHarness(tester);
        await h.preferences.setTimelineGrid(grid);
        final keep = (await h.services.captureText('Survivor'))!;
        final tag = await h.services.addTag(noteId: keep.id, name: 'Work');
        final other = (await h.services.captureText('Other'))!;
        await h.services.refreshTimeline();
        await pumpApp(tester, h);
        final model = tester
            .state<TimelineScreenState>(find.byType(TimelineScreen))
            .model;
        Offset position() => tester.getTopLeft(find.text('Survivor'));
        final start = position();
        await model.selectTags({tag.id});
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 155));
        final mid = position();
        expect((mid - start).distance, greaterThan(1));
        await model.clearFilters();
        await tester.pump();
        expect((position() - mid).distance, lessThan(1));
        tester.platformDispatcher.accessibilityFeaturesTestValue =
            const FakeAccessibilityFeatures(disableAnimations: true);
        addTearDown(
          tester.platformDispatcher.clearAccessibilityFeaturesTestValue,
        );
        await tester.pump();
        expect((position() - start).distance, lessThan(1));
        await tester.pumpAndSettle();
        await model.selectTags({tag.id});
        await tester.pump();
        final filtered = position();
        expect((filtered - start).distance, greaterThan(8));
        await tester.pumpAndSettle();
        expect(position(), filtered);
        await model.clearFilters();
        await tester.pumpAndSettle();
        await h.services.setAside(other.id);
        await tester.pump();
        await tester.pump();
        expect(position(), filtered);
        await h.services.bringBack(other.id);
        await tester.pump();
        await tester.pump();
        expect(position(), start);
        expect(
          find.byKey(const ValueKey('timeline-delete-dust')),
          findsNothing,
        );
      },
    );

    for (final reduced in [false, true]) {
      testWidgets(
        'archive above the viewport keeps the reading position, grid=$grid reduced=$reduced',
        (tester) async {
          tester.platformDispatcher.accessibilityFeaturesTestValue =
              FakeAccessibilityFeatures(disableAnimations: reduced);
          addTearDown(
            tester.platformDispatcher.clearAccessibilityFeaturesTestValue,
          );
          final h = await createHarness(tester);
          await h.preferences.setTimelineGrid(grid);
          final notes = [
            for (var i = 0; i < 42; i++)
              (await h.services.captureText('Reading $i'))!,
          ];
          await h.services.refreshTimeline();
          await pumpApp(tester, h);
          final scroll = tester
              .widget<CustomScrollView>(find.byType(CustomScrollView).first)
              .controller!;
          scroll.jumpTo(1420);
          await tester.pumpAndSettle();
          final label = notes.map((n) => find.text(n.content!)).firstWhere((f) {
            if (f.evaluate().isEmpty) return false;
            final y = tester.getTopLeft(f).dy;
            return y > 260 && y < 600;
          });
          final top = tester.getTopLeft(label).dy;
          for (final restore in [false, true]) {
            for (final n in notes.reversed.take(grid ? 2 : 1)) {
              if (restore) {
                await h.services.bringBack(n.id);
              } else {
                await h.services.setAside(n.id);
              }
            }
            await tester.pump();
            expect(tester.getTopLeft(label).dy, closeTo(top, 1));
            await tester.pump(const Duration(milliseconds: 170));
            expect(tester.getTopLeft(label).dy, closeTo(top, 1));
            await tester.pumpAndSettle();
            expect(tester.getTopLeft(label).dy, closeTo(top, 1));
          }
        },
      );
    }
  }

  testWidgets('the first and last tag update Home chrome on a tag-only read', (
    tester,
  ) async {
    final harness = await createHarness(tester);
    final note = (await harness.services.captureText('A home note'))!;
    await pumpApp(tester, harness);
    final timeline = tester.state<TimelineScreenState>(
      find.byType(TimelineScreen),
    );
    expect(find.byType(TagFilterRow), findsNothing);
    final tag = await harness.db.addTag(noteId: note.id, name: 'Work');
    await timeline.model.loadFilterTags();
    await tester.pumpAndSettle();
    expect(find.byType(TagFilterRow), findsOneWidget);
    expect(find.text('Work'), findsOneWidget);
    await harness.db.removeTag(noteId: note.id, tagId: tag.id);
    await timeline.model.loadFilterTags();
    await tester.pumpAndSettle();
    expect(find.byType(TagFilterRow), findsNothing);
    expect(find.text('A home note'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  double homeOffset(WidgetTester tester) => tester
      .state<ScrollableState>(
        find
            .descendant(
              of: find.byType(CustomScrollView).first,
              matching: find.byType(Scrollable),
            )
            .first,
      )
      .position
      .pixels;

  testWidgets('closing search restores where the reader was on home', (
    tester,
  ) async {
    final harness = await createHarness(tester);
    for (var i = 0; i < 30; i++) {
      await harness.services.captureText('Home note $i');
    }
    await harness.services.refreshTimeline();
    await pumpApp(tester, harness);

    await tester.drag(
      find.byType(CustomScrollView).first,
      const Offset(0, -1200),
    );
    await tester.pumpAndSettle();
    final before = homeOffset(tester);
    expect(before, greaterThan(200));

    await tester.tap(find.byType(TextField).first);
    await tester.pumpAndSettle();
    expect(homeOffset(tester), closeTo(0, 1));

    await tester.tap(find.byTooltip('Close'));
    await tester.pumpAndSettle();
    expect(homeOffset(tester), closeTo(before, 1));
  });

  testWidgets('a filter opens at the top and clearing it restores home', (
    tester,
  ) async {
    final harness = await createHarness(tester);
    for (var i = 0; i < 10; i++) {
      await harness.services.captureText('Older note $i');
    }
    for (var i = 0; i < 12; i++) {
      final note = await harness.services.captureText('Work match $i');
      await harness.services.addTag(noteId: note!.id, name: 'Work');
    }
    for (var i = 0; i < 20; i++) {
      await harness.services.captureText('Other note $i');
    }
    await harness.services.refreshTimeline();
    await pumpApp(tester, harness);

    await tester.drag(
      find.byType(CustomScrollView).first,
      const Offset(0, -2500),
    );
    await tester.pumpAndSettle();
    final before = homeOffset(tester);
    expect(before, greaterThan(1000));

    await tester.tap(find.text('Work').first);
    await tester.pump();
    expect(homeOffset(tester), closeTo(0, 1));
    expect(find.text('Work match 11'), findsOneWidget);
    await tester.pumpAndSettle();
    final timeline = tester.state<TimelineScreenState>(
      find.byType(TimelineScreen),
    );
    expect(timeline.model.notes, hasLength(12));
    expect(
      homeOffset(tester),
      closeTo(0, 1),
      reason: 'the first filtered note must be at the top, not off screen',
    );
    expect(find.text('Work match 11'), findsOneWidget);

    // Tapping the active tag again clears the filter; the reader returns to
    // the place the filter found them.
    await tester.tap(find.text('Work').first);
    await tester.pump();
    expect(homeOffset(tester), closeTo(before, 1));
    await tester.pumpAndSettle();
    expect(timeline.model.filtering, isFalse);
    expect(homeOffset(tester), closeTo(before, 1));
  });

  testWidgets('deleting a search result drops it, and Undo brings it back', (
    tester,
  ) async {
    final harness = await createHarness(tester);
    await harness.services.captureText('platypus rare note');
    await harness.services.captureText('something else');
    await harness.services.refreshTimeline();
    await pumpApp(tester, harness);

    await tester.tap(find.byType(TextField).first);
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).first, 'platypus');
    await tester.pump(const Duration(milliseconds: 250));
    await tester.pumpAndSettle();
    expect(find.text('platypus rare note'), findsOneWidget);

    await tester.tap(find.text('platypus rare note'));
    await tester.pumpAndSettle();
    final sheet = find.byType(NoteDetailSheet);
    expect(sheet, findsOneWidget);
    await tester.tap(
      find.descendant(of: sheet, matching: find.byIcon(Icons.more_horiz)),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Delete'));
    await tester.pumpAndSettle();

    expect(sheet, findsNothing);
    expect(
      find.text('platypus rare note'),
      findsNothing,
      reason: 'open search results must not keep a deleted note',
    );
    final l10n = AppLocalizations.of(
      tester.element(find.byType(TimelineScreen)),
    );
    expect(find.text(l10n.undo), findsOneWidget);

    await tester.tap(find.text(l10n.undo));
    await tester.pumpAndSettle();
    expect(
      find.text('platypus rare note'),
      findsOneWidget,
      reason: 'Undo restores the note in the results still on screen',
    );
  });

  testWidgets(
    'filters stay reachable in the app bar and clear in one tap when search and tag row are off',
    (tester) async {
      final harness = await createHarness(tester);
      await harness.preferences.setShowSearchField(false);
      await harness.preferences.setShowTagRow(false);
      final work = (await harness.services.captureText('work note'))!;
      await harness.services.addTag(noteId: work.id, name: 'Work');
      await harness.services.captureText('plain note');
      await harness.services.refreshTimeline();
      await pumpApp(tester, harness);

      final barFilter = find.byKey(const ValueKey('home-filter-in-bar'));
      expect(barFilter, findsOneWidget);

      await tester.tap(barFilter);
      await tester.pumpAndSettle();
      final l10n = AppLocalizations.of(
        tester.element(find.byType(TimelineScreen)),
      );
      expect(find.byKey(const ValueKey('home-filter-clear')), findsNothing);
      await tester.tap(find.text(l10n.filterHasReminder));
      await tester.pumpAndSettle();

      final timeline = tester.state<TimelineScreenState>(
        find.byType(TimelineScreen),
      );
      expect(timeline.model.onlyReminders, isTrue);

      final clearBtn = find.byKey(const ValueKey('home-filter-clear'));
      expect(clearBtn, findsOneWidget);
      await tester.tap(clearBtn);
      await tester.pumpAndSettle();
      expect(timeline.model.filtering, isFalse);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.text('plain note'), findsOneWidget);
    },
  );

  testWidgets('deleting the last note of a selected tag prunes the ghost tag', (
    tester,
  ) async {
    final harness = await createHarness(tester);
    final work = (await harness.services.captureText('only work note'))!;
    await harness.services.addTag(noteId: work.id, name: 'Work');
    final home = (await harness.services.captureText('home note'))!;
    await harness.services.addTag(noteId: home.id, name: 'Home');
    await harness.services.refreshTimeline();
    await pumpApp(tester, harness);

    final timeline = tester.state<TimelineScreenState>(
      find.byType(TimelineScreen),
    );
    await tester.tap(find.text('Work').first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Home').first);
    await tester.pumpAndSettle();
    expect(timeline.model.selectedTagIds, hasLength(2));

    await harness.services.deleteNote(work.id);
    await tester.pumpAndSettle();
    expect(timeline.model.selectedTagIds, hasLength(1));

    await tester.tap(find.text('Home').first);
    await tester.pumpAndSettle();
    expect(timeline.model.filtering, isFalse);
    expect(find.text('home note'), findsOneWidget);
  });

  testWidgets(
    'bulk tagging counts notes, respects the 3-tag cap, and closes selection',
    (tester) async {
      final harness = await createHarness(tester);
      final first = (await harness.services.captureText('first note'))!;
      await harness.services.addTag(noteId: first.id, name: 'alpha');
      await harness.services.addTag(noteId: first.id, name: 'beta');
      final second = (await harness.services.captureText('second note'))!;
      await harness.services.addTag(noteId: second.id, name: 'gamma');
      final third = (await harness.services.captureText('third note'))!;
      await harness.services.addTag(noteId: third.id, name: 'delta');
      await harness.services.refreshTimeline();
      await pumpApp(tester, harness);

      await tester.tap(find.byKey(ValueKey('note-pick-${first.id}')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(ValueKey('pick-shield-${second.id}')));
      await tester.pumpAndSettle();

      await tester.tap(find.byTooltip('Add tag'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('gamma').last);
      await tester.tap(find.text('delta').last);
      await tester.pumpAndSettle();
      await tester.tap(find.byType(FilledButton));
      await tester.pumpAndSettle();

      // Banner counts updated notes (2), not (note, tag) pairs (3), and
      // selection closes like the other bulk actions.
      expect(find.text('Tagged 2 notes'), findsOneWidget);
      expect(find.byKey(const ValueKey('selection-bar')), findsNothing);

      final updated = await harness.services.timeline();
      final updatedFirst = updated.firstWhere((n) => n.id == first.id);
      expect(updatedFirst.tags, hasLength(nexMaxTagsPerNote));
      nexHideBanner();
      await tester.pumpAndSettle();
    },
  );

  testWidgets('externally removed selected note clears the selection bar', (
    tester,
  ) async {
    final harness = await createHarness(tester);
    final note = (await harness.services.captureText('vanishing note'))!;
    await harness.services.captureText('remaining note');
    await harness.services.refreshTimeline();
    await pumpApp(tester, harness);

    await tester.tap(find.byKey(ValueKey('note-pick-${note.id}')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('selection-bar')), findsOneWidget);

    await harness.services.deleteNote(note.id);
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('selection-bar')), findsNothing);
  });

  testWidgets('TagPickerSheet Add commits a typed new tag directly', (
    tester,
  ) async {
    late Future<List<TagChoice>?> pending;
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('fa'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(
          body: Builder(
            builder: (context) => ElevatedButton(
              onPressed: () => pending = TagPickerSheet.show(
                context,
                tags: const [],
                alreadyOn: const {},
              ),
              child: const Text('open'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextField), 'C++');
    await tester.pumpAndSettle();
    final button = tester.widget<FilledButton>(find.byType(FilledButton));
    expect(button.onPressed, isNotNull);

    await tester.tap(find.byType(FilledButton));
    await tester.pumpAndSettle();
    final choices = await pending;
    expect(choices, hasLength(1));
    expect(choices!.single.name, 'C++');
  });

  testWidgets(
    'Save view stays tappable while keyboard holds search results, and recent chip unfocuses',
    (tester) async {
      final harness = await createHarness(tester);
      await harness.preferences.rememberSearch('zebra');
      await harness.services.captureText('zebra note');
      await harness.services.refreshTimeline();
      await pumpApp(tester, harness);

      await tester.tap(find.byType(TextField).first);
      await tester.pumpAndSettle();
      // Simulate an open on-screen keyboard.
      tester.view.viewInsets = const FakeViewPadding(bottom: 300);
      addTearDown(() => tester.view.viewInsets = FakeViewPadding.zero);
      await tester.enterText(find.byType(TextField).first, 'zebra');
      await tester.pump(const Duration(milliseconds: 250));
      await tester.pumpAndSettle();

      // Save view must remain interactive even while the keyboard is up.
      final saveChip = find.byKey(const ValueKey('save-filter-view-button'));
      expect(saveChip, findsOneWidget);
      await tester.tap(saveChip);
      await tester.pumpAndSettle();
      expect(find.byType(NexAlertDialog), findsOneWidget);
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();

      // Clear query, then tap recent search chip: focus leaves the field so
      // the result can open on the very next tap.
      await tester.tap(find.byTooltip('Clear'));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('recent-search-zebra')));
      await tester.pumpAndSettle();
      final field = tester.widget<TextField>(find.byType(TextField).first);
      expect(field.focusNode!.hasFocus, isFalse);
      await tester.tap(find.text('zebra note'));
      await tester.pumpAndSettle();
      expect(find.byType(NoteDetailSheet), findsOneWidget);
    },
  );

  testWidgets('swiping a pinned card shows Unpin with a filled pin icon', (
    tester,
  ) async {
    final harness = await createHarness(tester);
    await harness.preferences.setSwipeAction(
      isLeading: true,
      action: SwipeAction.pin,
    );
    final note = (await harness.services.captureText('already pinned'))!;
    await harness.services.pinNote(note.id);
    await harness.services.refreshTimeline();
    await pumpApp(tester, harness);

    final rect = tester.getRect(find.text('already pinned'));
    await tester.dragFrom(Offset(40, rect.center.dy), const Offset(140, 0));
    await tester.pumpAndSettle();
    expect(find.text('Unpin'), findsOneWidget);
    expect(find.byIcon(Icons.push_pin), findsWidgets);
  });

  testWidgets('Show pinned unfolds a collapsed Pinned group', (tester) async {
    final harness = await createHarness(tester);
    final first = (await harness.services.captureText('pinned one'))!;
    final second = (await harness.services.captureText('second to pin'))!;
    await harness.services.pinNote(first.id);
    await harness.services.refreshTimeline();
    await pumpApp(tester, harness);

    // Collapse the Pinned group.
    await tester.tap(find.text('Pinned').first);
    await tester.pumpAndSettle();
    expect(find.text('pinned one'), findsNothing);

    // Pin another note from its hold menu and tap Show pinned on the banner.
    await tester.longPress(find.text('second to pin'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Pin'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Show pinned'));
    await tester.pumpAndSettle();

    expect(find.text('pinned one'), findsOneWidget);
    expect(find.text('second to pin'), findsOneWidget);
    expect(second.id, isNotEmpty);
    nexHideBanner();
    await tester.pumpAndSettle();
  });

  testWidgets('desktop rail localizes Persian tags and exits search on tap', (
    tester,
  ) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.windows;
    try {
      tester.view.physicalSize = const Size(1280, 800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final harness = await NexTestHarness.create(name: 'nex_desktop_ux_');
      addTearDown(harness.dispose);
      await harness.preferences.setLocale('fa');
      final work = (await harness.services.captureText('کار مهم'))!;
      await harness.services.addTag(noteId: work.id, name: 'work');
      await harness.services.captureText('یادداشت دیگر');
      await harness.services.refreshTimeline();
      await tester.pumpWidget(harness.app());
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 300)),
      );
      await tester.pump(const Duration(milliseconds: 300));
      await tester.pumpAndSettle();

      // Sidebar shows the localized Persian label for "work" ("کار").
      expect(find.text('کار'), findsWidgets);

      // Enter search, then click the tag in the sidebar: search closes and
      // the tag filter applies cleanly.
      await tester.tap(find.byType(TextField).first);
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField).first, 'یادداشت');
      await tester.pump(const Duration(milliseconds: 250));
      await tester.pumpAndSettle();

      await tester.tap(find.text('کار').first);
      await tester.pumpAndSettle();
      final timeline = tester.state<TimelineScreenState>(
        find.byType(TimelineScreen),
      );
      expect(timeline.model.selectedTagIds, hasLength(1));
      expect(find.text('کار مهم'), findsOneWidget);
      expect(find.text('یادداشت دیگر'), findsNothing);

      await tester.pumpWidget(const SizedBox());
    } finally {
      debugDefaultTargetPlatformOverride = null;
    }
  });
}
