import 'package:flutter_test/flutter_test.dart';
import 'package:nex_client/screens/timeline/timeline_model.dart';
import 'package:nex_client/platform/nex_services.dart';
import 'package:nex_core/nex_core.dart';
import 'package:nex_data/nex_data.dart';

import 'support/nex_harness.dart';

/// W4.2: what the timeline shows can be checked without building it.
void main() {
  late NexTestHarness harness;
  late TimelineModel model;

  setUp(() async {
    harness = await NexTestHarness.create(name: 'nex_timeline_model_');
    model = TimelineModel(
      services: harness.services,
      preferences: harness.preferences,
    );
  });

  tearDown(() async {
    model.dispose();
    await harness.dispose();
  });

  test('folder Home drops deleted rows before the refresh arrives', () async {
    final services = harness.services;
    await services.changeFolder(
      FolderChange(FolderAction.create, const HomeFolder('f', 'Folder')),
    );
    final note = (await services.captureText('Delete'))!;
    await model.load();
    final index = services.homeFolders;
    expect(model.homeNotes.single.id, note.id);
    model.removeNotes([note.id]);
    expect(model.homeNotes, isEmpty);
    expect(model.folders.folders, same(index.folders));
    expect(index.outside.single.id, note.id);
  });

  test(
    'Home seeds paging without broadcasting scrolls as library changes',
    () async {
      final seed = NexDatabase.open(harness.dbPath);
      try {
        seed.db.execute('''
        WITH RECURSIVE ids(i) AS (VALUES(1) UNION ALL SELECT i+1 FROM ids WHERE i < 350)
        INSERT INTO notes (id,type,content,created_at,updated_at,device_id,rev,sync_state)
        SELECT 'id-'||i, 'text', 'entry '||i, '2025-01-01T00:00:00Z',
          '2025-01-01T00:00:00Z', 'test', 1, 'synced' FROM ids
      ''');
      } finally {
        seed.close();
      }
      final services = harness.services;
      final refreshed = <int>[];
      final sub = services.libraryRefreshes.listen(
        (items) => refreshed.add(items.length),
      );
      addTearDown(sub.cancel);
      var deliveredChanges = 0;
      model.listen((_) => deliveredChanges++);
      await model.load();
      expect(model.notes, hasLength(200));
      var filterUpdates = 0;
      model.filterChanges.addListener(() => filterUpdates++);
      for (final count in [250, 300, 350]) {
        expect(await services.loadMoreTimeline(), isTrue);
        await Future<void>.delayed(Duration.zero);
        expect(model.notes, hasLength(count));
        expect(model.lastChange, TimelineChange.window);
      }
      expect(model.notes.map((note) => note.id).toSet(), hasLength(350));
      model.trimWindow();
      await Future<void>.delayed(Duration.zero);
      expect(model.notes, hasLength(200));
      expect(model.lastChange, TimelineChange.window);
      expect(deliveredChanges, 0, reason: 'paging is a view-only change');
      expect(harness.db.timelineReads, 1);
      expect(refreshed, isEmpty);

      // A real refresh must still reach the widget, even for identical rows.
      await services.refreshTimeline();
      await Future<void>.delayed(Duration.zero);
      expect(refreshed, [200]);
      expect(
        filterUpdates,
        0,
        reason: 'paging and trimming keep the same filters',
      );
      await model.selectType(NoteType.checklist);
      expect(model.notes, isEmpty);
      expect(filterUpdates, 1);
      await model.clearFilters();
      expect(model.notes, hasLength(200));
      expect(filterUpdates, 2);
    },
  );

  test('clearing a filter releases completed and in-flight pages', () async {
    final seed = NexDatabase.open(harness.dbPath);
    try {
      seed.db.execute('''
        WITH RECURSIVE ids(i) AS (VALUES(1) UNION ALL SELECT i+1 FROM ids WHERE i < 800)
        INSERT INTO notes (id,type,content,created_at,updated_at,device_id,rev,sync_state)
        SELECT 'id-'||i, CASE WHEN i = 1 THEN 'link' ELSE 'text' END,
          'entry '||i, CASE WHEN i = 1 THEN '2025-01-01T00:00:00Z'
          ELSE '2026-01-01T00:00:00Z' END,
          '2026-01-01T00:00:00Z', 'test', 1, 'synced' FROM ids
      ''');
    } finally {
      seed.close();
    }
    final services = harness.services;
    model.listen((_) {});
    await model.load();
    expect(model.notes, hasLength(200));

    await model.selectType(NoteType.link);
    final pending = services.loadMoreTimeline(by: 200);
    await model.clearFilters();
    await pending;
    await Future<void>.delayed(Duration.zero);
    expect(services.timelineWindow, 200);
    expect(model.notes, hasLength(200));

    await model.selectType(NoteType.link);
    expect(await services.loadMoreTimeline(by: 600), isTrue);
    await Future<void>.delayed(Duration.zero);
    expect(model.notes.single.id, 'id-1');
    model.trimWindow();
    expect(services.timelineWindow, 800);
    final reads = harness.db.timelineReads;
    await model.clearFilters();
    await Future<void>.delayed(Duration.zero);
    expect(model.notes, hasLength(200));
    expect(services.timelineWindow, 200);
    expect(harness.db.timelineReads, reads);
  });

  test(
    'tagging the last bare note hides and clears the untagged filter',
    () async {
      final note = (await harness.services.captureText('bare'))!;
      await model.load();
      await model.loadFilterTags();
      expect(model.hasUntagged, isTrue);
      await model.selectUntagged(true);
      await harness.services.addTag(noteId: note.id, name: 'work');
      await model.load();
      await model.loadFilterTags();
      expect(model.hasUntagged, isFalse);
      expect(model.onlyUntagged, isFalse);
      expect(model.notes.single.id, note.id);
    },
  );

  test(
    'untagged is exclusive with tags and layers with type and reminders',
    () async {
      final bare = (await harness.services.captureText('bare'))!;
      final tagged = (await harness.services.captureText('tagged'))!;
      final tag = await harness.services.addTag(
        noteId: tagged.id,
        name: 'work',
      );
      await harness.services.setDueAt(
        bare.id,
        DateTime.now().add(const Duration(days: 1)),
      );
      await model.load();
      await model.selectTags({tag.id});
      await model.selectUntagged(true);
      expect(model.selectedTagIds, isEmpty);
      expect(model.notes.map((n) => n.id), [bare.id]);
      await model.selectType(NoteType.text);
      await model.selectOnlyReminders(true);
      expect(model.notes.map((n) => n.id), [bare.id]);
      await model.selectType(NoteType.checklist);
      expect(model.notes, isEmpty);
      await model.selectTags({tag.id});
      expect(model.onlyUntagged, isFalse);
      await model.selectUntagged(true);
      await model.clearFilters();
      expect(model.filtering, isFalse);
      expect(model.onlyUntagged, isFalse);
      expect(model.notes, hasLength(2));
      expect(
        (await harness.services.listTags()).any(
          (t) => t.name == 'Untagged' || t.name == 'بدون تگ',
        ),
        isFalse,
      );
    },
  );

  test(
    'nothing is known before the first read, which is not "empty"',
    () async {
      expect(model.all, isNull);
      await model.load();
      expect(model.all, isEmpty);
      expect(model.loadFailed, isFalse);
    },
  );

  test(
    'filters layer: tags OR-ed, then union of content and reminders',
    () async {
      final work = (await harness.services.captureText('work item'))!;
      final home = (await harness.services.captureText('home item'))!;
      await harness.services.captureText('untagged');
      final list = (await harness.services.captureChecklist([
        const ChecklistItem(text: 'milk', done: false),
      ]))!;
      final workTag = await harness.services.addTag(
        noteId: work.id,
        name: 'work',
      );
      final homeTag = await harness.services.addTag(
        noteId: home.id,
        name: 'home',
      );
      await harness.services.addTag(noteId: list.id, name: 'home');
      await model.load();
      expect(model.notes, hasLength(4));

      await model.selectTags({workTag.id, homeTag.id});
      expect(
        model.notes.map((n) => n.id),
        unorderedEquals([work.id, home.id, list.id]),
      );
      expect(model.filtering, isTrue);

      await model.selectType(NoteType.checklist);
      expect(model.notes.map((n) => n.id), [list.id]);

      await model.selectOnlyReminders(true);
      expect(model.notes.single.id, list.id);

      await model.clearFilters();
      expect(model.notes, hasLength(4));
      expect(model.filtering, isFalse);
    },
  );

  test('folded groups are remembered across a restart', () async {
    model.setCollapsedGroups({'week', 'older'});
    final again = TimelineModel(
      services: harness.services,
      preferences: harness.preferences,
    );
    addTearDown(again.dispose);
    expect(again.collapsedGroups, {'week', 'older'});
  });

  test(
    'a one-off reminder that has rung is retired; a repeating one is not',
    () async {
      final once = (await harness.services.captureText('once'))!;
      final weekly = (await harness.services.captureText('weekly'))!;
      final past = DateTime.now().toUtc().subtract(const Duration(hours: 1));
      await harness.services.setDueAt(once.id, past);
      await harness.services.setDueAt(
        weekly.id,
        past,
        repeat: NoteRepeat.weekly,
      );
      await model.load();

      await model.retireSpentReminders();

      expect((await harness.services.getById(once.id))!.dueAt, isNull);
      expect((await harness.services.getById(weekly.id))!.dueAt, isNotNull);
    },
  );

  test('each notification says what changed', () async {
    await harness.services.captureText('one');
    final kinds = <TimelineChange>[];
    model.addListener(() => kinds.add(model.lastChange));
    await model.load();
    await model.selectTags(const {});
    model.setCollapsedGroups(const {});
    expect(kinds, [
      TimelineChange.notes,
      TimelineChange.filters,
      TimelineChange.folds,
    ]);
  });

  test('a tag read that changed the row notifies as tags, not notes', () async {
    final note = (await harness.services.captureText('to tag'))!;
    final tag = await harness.services.addTag(noteId: note.id, name: 'work');
    await model.load();
    final kinds = <TimelineChange>[];
    model.addListener(() => kinds.add(model.lastChange));
    // A rename the notes themselves never hear about: the stream is not
    // fired, so the next tag read is the only thing that can notice.
    await harness.db.renameTag(tag.id, 'renamed');
    await model.loadFilterTags();
    expect(kinds, [TimelineChange.tags]);
    expect(model.filterTags.single.name, 'renamed');
    // And an unchanged read notifies nothing at all.
    await model.loadFilterTags();
    expect(kinds, [TimelineChange.tags]);
  });

  test(
    'a changed commitments read notifies as commitments, not notes',
    () async {
      await model.load();
      final kinds = <TimelineChange>[];
      model.addListener(() => kinds.add(model.lastChange));
      final day = DateTime(2026, 1, 20);
      NexCommitment rent() => NexCommitment(
        id: 'c-rent',
        title: 'Rent',
        cadence: NexCadence.months,
        every: 1,
        dueAt: DateTime(2026, 2, 1),
        createdAt: day,
        updatedAt: day,
      );
      await harness.services.worker.saveCommitment(rent());
      await model.loadCommitments(now: day);
      expect(kinds, [TimelineChange.commitments]);
      expect(model.commitments.single.title, 'Rent');
    },
  );
}
