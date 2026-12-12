import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nex_core/nex_core.dart';

import 'package:nex_client/platform/nex_preferences.dart';
import 'package:nex_client/platform/nex_services.dart';
import 'package:nex_client/platform/note_search.dart';

import 'support/nex_harness.dart';

void main() {
  late NexTestHarness harness;
  late NexServices services;
  late NexPreferences preferences;

  setUp(() async {
    harness = await NexTestHarness.create(name: 'nex_saved_views_');
    services = harness.services;
    preferences = harness.preferences;
    await preferences.setLocale('en');
  });

  tearDown(() => harness.dispose());

  test('saved view persists criteria across restart, not a snapshot', () async {
    final workLink = (await services.captureLink('https://work.example/spec'))!;
    final workText = (await services.captureText('work meeting notes'))!;
    final homeLink = (await services.captureLink('https://home.example/food'))!;
    await services.addTag(noteId: workLink.id, name: 'Work');
    await services.addTag(noteId: workText.id, name: 'Work');
    await services.addTag(noteId: homeLink.id, name: 'Personal');

    final tags = await services.listTags();
    final workTag = tags.singleWhere((t) => t.name == 'Work');

    final saved = await preferences.saveFilterView(
      name: 'Work Links',
      query: 'spec',
      tagIds: [workTag.id],
      types: const [NoteType.link],
      datePreset: NoteDatePreset.last7Days,
    );
    expect(saved, isNotNull);

    // Simulate an app restart by reloading preferences from storage.
    final restarted = await NexPreferences.load();
    addTearDown(restarted.dispose);
    expect(restarted.savedFilterViews, hasLength(1));
    final restored = restarted.savedFilterViews.single;
    expect(restored.id, saved!.id);
    expect(restored.name, 'Work Links');
    expect(restored.query, 'spec');
    expect(restored.tagIds, [workTag.id]);
    expect(restored.types, [NoteType.link]);
    expect(restored.datePreset, NoteDatePreset.last7Days);

    // Start with unrelated query and filters; applying replaces them all.
    final search = NoteSearchController(services: services);
    addTearDown(search.dispose);
    await search.loadTags();
    search.query.text = 'unrelated';
    search.toggleType(NoteType.photo);
    search.setDatePreset(NoteDatePreset.today);

    await search.applySavedView(restored);
    expect(search.query.text, 'spec');
    expect(search.tags, {workTag.id});
    expect(search.types, {NoteType.link});
    expect(search.datePreset, NoteDatePreset.last7Days);
    expect(search.results.map((n) => n.id), [workLink.id]);

    // Adding a matching note later updates results automatically (dynamic).
    final secondWorkLink = (await services.captureLink(
      'https://work.example/spec-v2',
    ))!;
    await services.addTag(noteId: secondWorkLink.id, name: 'Work');
    await search.applySavedView(restored);
    expect(
      search.results.map((n) => n.id),
      unorderedEquals([workLink.id, secondWorkLink.id]),
    );

    // Renaming and deleting a view never touches any library notes.
    final beforeNotes = await services.timeline(limit: 20);
    expect(await restarted.renameFilterView(restored.id, 'Work Specs'), isTrue);
    final afterRenamePrefs = await NexPreferences.load();
    addTearDown(afterRenamePrefs.dispose);
    expect(afterRenamePrefs.savedFilterViews.single.name, 'Work Specs');
    expect(
      (await services.timeline(limit: 20)).map((n) => (n.id, n.rev)).toList(),
      beforeNotes.map((n) => (n.id, n.rev)).toList(),
    );

    expect(await afterRenamePrefs.deleteFilterView(restored.id), isTrue);
    final afterDeletePrefs = await NexPreferences.load();
    addTearDown(afterDeletePrefs.dispose);
    expect(afterDeletePrefs.savedFilterViews, isEmpty);
    expect(
      (await services.timeline(limit: 20)).map((n) => (n.id, n.rev)).toList(),
      beforeNotes.map((n) => (n.id, n.rev)).toList(),
    );
  });

  testWidgets(
    'save, restore in one tap, switch, rename and delete views in the UI',
    (tester) async {
      final workLink = (await services.captureLink(
        'https://work.example/roadmap',
      ))!;
      final workNote = (await services.captureText('standup action items'))!;
      final personalLink = (await services.captureLink(
        'https://recipe.example/soup',
      ))!;
      await services.addTag(noteId: workLink.id, name: 'Work');
      await services.addTag(noteId: workNote.id, name: 'Work');
      await services.addTag(noteId: personalLink.id, name: 'Personal');

      await tester.pumpWidget(harness.app());
      await tester.pumpAndSettle();

      // Open Search and open the Search Filter sheet to combine Work + Link.
      await tester.tap(find.byType(TextField).first);
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Show filters'));
      await tester.pumpAndSettle();

      await tester.tap(find.widgetWithText(FilterChip, 'Work'));
      await tester.tap(find.widgetWithText(FilterChip, 'Link'));
      await tester.pumpAndSettle();

      // Save the filter combination directly from the filter sheet.
      await tester.tap(find.byKey(const ValueKey('filter-sheet-save-view')));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const ValueKey('saved-view-name-field')),
        'Work Links',
      );
      await tester.tap(find.widgetWithText(FilledButton, 'Save'));
      await tester.pumpAndSettle();

      // Close the filter sheet.
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();

      expect(preferences.savedFilterViews, hasLength(1));
      final view = preferences.savedFilterViews.single;
      expect(view.name, 'Work Links');
      expect(view.query, isEmpty);
      expect(view.types, [NoteType.link]);
      expect(view.tagIds, hasLength(1));

      // Results show only the Work Link, not the Work note or Personal link.
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 220)),
      );
      await tester.pumpAndSettle();
      expect(find.text('https://work.example/roadmap'), findsOneWidget);
      expect(find.textContaining('standup action items'), findsNothing);
      expect(find.text('https://recipe.example/soup'), findsNothing);

      // Exit search, then add a brand-new Work Link to prove dynamic criteria.
      await tester.tap(find.byTooltip('Close'));
      await tester.pumpAndSettle();
      final freshWorkLink = (await services.captureLink(
        'https://work.example/design-doc',
      ))!;
      await services.addTag(noteId: freshWorkLink.id, name: 'Work');
      await services.refreshTimeline();
      await tester.pumpAndSettle();

      // Restore "Work Links" in one tap from the empty search screen.
      // Let the top "Saved" banner clear before tapping the search bar.
      await tester.pump(const Duration(seconds: 4));
      await tester.pumpAndSettle();
      await tester.tap(find.byType(TextField).first);
      await tester.pumpAndSettle();
      final row = find.byKey(ValueKey('saved-view-row-${view.id}'));
      expect(row, findsOneWidget);
      await tester.tap(row);
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 200)),
      );
      await tester.pumpAndSettle();

      // Both Work Links appear; unrelated notes do not.
      expect(find.text('https://work.example/roadmap'), findsOneWidget);
      expect(find.text('https://work.example/design-doc'), findsOneWidget);
      expect(find.textContaining('standup action items'), findsNothing);
      expect(find.text('https://recipe.example/soup'), findsNothing);

      // Save a second view ("Standup") and switch between the two in one tap.
      await tester.enterText(find.byType(TextField).first, 'standup');
      await tester.testTextInput.receiveAction(TextInputAction.search);
      await tester.tap(find.byTooltip('Show filters'));
      await tester.pumpAndSettle();
      await tester.tap(find.textContaining('Clear'));
      await tester.pumpAndSettle();
      await tester.binding.handlePopRoute();
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 220)),
      );
      await tester.pumpAndSettle();
      expect(find.textContaining('standup action items'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('save-filter-view-button')));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const ValueKey('saved-view-name-field')),
        'Standup',
      );
      await tester.tap(find.widgetWithText(FilledButton, 'Save'));
      await tester.pumpAndSettle();

      // Switch back to "Work Links" in one tap from the results strip.
      await tester.tap(find.byKey(ValueKey('saved-view-chip-${view.id}')));
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 200)),
      );
      await tester.pumpAndSettle();
      expect(
        tester.widget<TextField>(find.byType(TextField).first).controller!.text,
        isEmpty,
      );
      expect(find.text('https://work.example/roadmap'), findsOneWidget);
      expect(find.text('https://work.example/design-doc'), findsOneWidget);
      expect(find.textContaining('standup action items'), findsNothing);

      // Rename the active view from its menu without touching any notes.
      await tester.tap(find.byKey(ValueKey('saved-view-menu-${view.id}')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Rename'));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const ValueKey('saved-view-name-field')),
        'Team Bookmarks',
      );
      await tester.tap(find.widgetWithText(FilledButton, 'Save'));
      await tester.pumpAndSettle();
      expect(
        preferences.savedFilterViews.any((v) => v.name == 'Team Bookmarks'),
        isTrue,
      );
      expect(find.text('Team Bookmarks'), findsOneWidget);

      // Delete the view from its menu, verify Undo restores it, then delete it
      // permanently; notes stay intact throughout.
      await tester.tap(find.byKey(ValueKey('saved-view-menu-${view.id}')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Delete'));
      await tester.pumpAndSettle();
      expect(preferences.savedFilterViews.any((v) => v.id == view.id), isFalse);
      await tester.tap(find.text('Undo'));
      await tester.pumpAndSettle();
      expect(preferences.savedFilterViews.any((v) => v.id == view.id), isTrue);
      await tester.tap(find.byKey(ValueKey('saved-view-menu-${view.id}')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Delete'));
      await tester.pumpAndSettle();
      expect(preferences.savedFilterViews.any((v) => v.id == view.id), isFalse);
      expect(await services.timeline(limit: 10), hasLength(4));

      await tester.pumpWidget(const SizedBox());
    },
  );

  testWidgets('a view exposes an unavailable tag and lets it be removed', (
    tester,
  ) async {
    const url = 'https://work.example/roadmap';
    final note = (await services.captureLink(url))!;
    await services.captureText('unrelated');
    await services.addTag(noteId: note.id, name: 'Work');
    final tag = (await services.listTags()).singleWhere(
      (t) => t.name == 'Work',
    );
    final view = (await preferences.saveFilterView(
      name: 'Work links',
      types: [NoteType.link],
      tagIds: [tag.id],
    ))!;
    await services.deleteTag(tag.id);
    await tester.pumpWidget(harness.app());
    await tester.pumpAndSettle();
    await tester.tap(find.byType(TextField).first);
    await tester.pumpAndSettle();
    final row = find.byKey(ValueKey('saved-view-row-${view.id}'));
    expect(
      find.descendant(
        of: row,
        matching: find.textContaining('Unavailable tag'),
      ),
      findsOneWidget,
    );
    await tester.tap(row);
    await tester.pumpAndSettle();
    expect(find.text(url), findsNothing);

    await tester.tap(find.byTooltip('Show filters'));
    await tester.pumpAndSettle();
    final unavailable = find.widgetWithText(FilterChip, 'Unavailable tag');
    expect(tester.widget<FilterChip>(unavailable).selected, isTrue);
    await tester.tap(unavailable);
    await tester.pump(const Duration(milliseconds: 160));
    await tester.pumpAndSettle();
    expect(unavailable, findsNothing);
    expect(
      tester
          .widget<FilterChip>(find.widgetWithText(FilterChip, 'Link'))
          .selected,
      isTrue,
    );
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.text(url), findsOneWidget);
    expect(preferences.savedFilterViews.single.tagIds, [tag.id]);
  });

  testWidgets('saved views work in Persian RTL and from Home filters', (
    tester,
  ) async {
    await preferences.setLocale('fa');
    final link = (await services.captureLink('https://docs.example/guide'))!;
    await services.addTag(noteId: link.id, name: 'کار');
    final tags = await services.listTags();
    final workTag = tags.singleWhere((t) => t.name == 'کار');
    final view = (await preferences.saveFilterView(
      name: 'پیوندهای کاری',
      tagIds: [workTag.id],
      types: const [NoteType.link],
    ))!;

    await tester.pumpWidget(harness.app());
    await tester.pumpAndSettle();

    // Open Home's filter sheet and jump directly into the saved view.
    await tester.tap(find.byIcon(Icons.tune).first);
    await tester.pumpAndSettle();
    final savedTile = find.byKey(ValueKey('home-filter-saved-view-${view.id}'));
    expect(savedTile, findsOneWidget);
    expect(Directionality.of(tester.element(savedTile)), TextDirection.rtl);
    await tester.tap(savedTile);
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 200)),
    );
    await tester.pumpAndSettle();

    expect(find.text('https://docs.example/guide'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets(
    'saving a new view at the limit refuses without dropping existing views',
    (tester) async {
      await services.captureText('alpha note');
      final savedIds = <String>[];
      for (var i = 0; i < NexPreferences.maxSavedViews; i++) {
        final view = await preferences.saveFilterView(
          name: 'View $i',
          query: 'query-$i',
        );
        expect(view, isNotNull);
        savedIds.add(view!.id);
      }
      expect(preferences.savedFilterViewsAtLimit, isTrue);

      // Direct storage call at limit refuses and preserves all existing views.
      final rejected = await preferences.saveFilterView(
        name: 'Overflow',
        query: 'overflow',
      );
      expect(rejected, isNull);
      expect(
        preferences.savedFilterViews.map((v) => v.id),
        unorderedEquals(savedIds),
      );

      // Renaming an existing view at limit still works without dropping any.
      expect(
        await preferences.renameFilterView(savedIds.first, 'Renamed 0'),
        isTrue,
      );
      expect(
        preferences.savedFilterViews,
        hasLength(NexPreferences.maxSavedViews),
      );

      // In the UI, tapping Save view at the limit explains the limit and keeps
      // every existing saved view untouched.
      await tester.pumpWidget(harness.app());
      await tester.pumpAndSettle();
      await tester.tap(find.byType(TextField).first);
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField).first, 'alpha');
      await tester.testTextInput.receiveAction(TextInputAction.search);
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 220)),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const ValueKey('save-filter-view-button')));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('saved-view-name-field')), findsNothing);
      expect(
        find.text(
          'You already have 50 saved views. Delete one to save another.',
        ),
        findsOneWidget,
      );
      expect(
        preferences.savedFilterViews.map((v) => v.id),
        unorderedEquals(savedIds),
      );

      // Deleting one view frees a slot so a new view can be saved cleanly.
      expect(await preferences.deleteFilterView(savedIds.first), isTrue);
      expect(preferences.savedFilterViewsAtLimit, isFalse);
      final replacement = await preferences.saveFilterView(
        name: 'Fresh View',
        query: 'alpha',
      );
      expect(replacement, isNotNull);
      expect(
        preferences.savedFilterViews,
        hasLength(NexPreferences.maxSavedViews),
      );
      await tester.pumpWidget(const SizedBox());
    },
  );
}
