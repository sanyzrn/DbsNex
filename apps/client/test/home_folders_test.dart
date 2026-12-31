import 'package:nex_client/platform/nex_preferences.dart';
import 'package:nex_client/widgets/home_folder_actions.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nex_ui/nex_ui.dart';
import 'package:nex_client/widgets/note_spotlight.dart';
import 'package:nex_client/platform/db_worker.dart';
import 'package:nex_client/platform/nex_services.dart';
import 'package:nex_client/screens/timeline/timeline_model.dart';
import 'package:nex_core/nex_core.dart';
import 'package:nex_data/nex_data.dart';

import 'support/nex_harness.dart';
import 'support/text_input.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late NexTestHarness h;
  late NexServices s;
  setUp(() async {
    h = await NexTestHarness.create();
    s = h.services;
  });
  tearDown(() => h.dispose());

  Future<HomeFolder> create(String id, List<String> ids) async {
    expect(
      await s.changeFolder(
        FolderChange(
          FolderAction.create,
          HomeFolder(id, 'Project $id'),
          selection: s.homeFolders.selection(ids),
        ),
      ),
      isNotNull,
    );
    return s.homeFolders.find(id)!;
  }

  test(
    'original notes survive grouping, filtering, search and dissolution',
    () async {
      final n = (await s.captureText('alpha needle'))!;
      await s.pinNote(n.id);
      await s.addTag(noteId: n.id, name: 'Work');
      final thread = await s.createThread('Test', noteIds: [n.id]);
      final folder = await create('a', [n.id]);
      final model = TimelineModel(services: s, preferences: h.preferences);
      addTearDown(model.dispose);
      await model.load();
      expect(model.homeNotes, isEmpty);
      expect(model.notes.single.id, n.id);
      await model.selectType(NoteType.text);
      expect(model.homeNotes.single.id, n.id);
      await model.selectType(null);
      expect(model.homeNotes, isEmpty);
      expect(
        (await h.db.search(const SearchFilters(query: 'needle'))).single.id,
        n.id,
      );
      expect((await s.threadsForNote(n.id)).single.id, thread.id);
      final member = (await h.db.folderContents(folder.id)).single;
      expect(member.tags.single.name, 'Work');
      expect(member.pinnedAt, isNotNull);
      final undo = await s.changeFolder(
        FolderChange(FolderAction.dissolve, folder),
      );
      expect(s.homeFolders.owner, isEmpty);
      expect((await h.db.getById(n.id))!.pinnedAt, member.pinnedAt);
      await create('b', [n.id]);
      await s.changeFolder(undo!);
      expect(s.homeFolders.find('a')!.visible, isEmpty);
      expect(s.homeFolders.owner[n.id], 'b');
    },
  );

  test('a stale mixed move is atomic and never duplicates members', () async {
    final ids = [
      for (var i = 0; i < 6; i++) (await s.captureText('Note $i'))!.id,
    ];
    final a = await create('a', ids);
    final b = await create('b', []);
    expect(a.preview, hasLength(4));
    expect(a.visible, hasLength(6));
    expect(
      await s.changeFolder(
        FolderChange(
          FolderAction.assign,
          b,
          selection: {ids.first: 'a', ids.last: null},
        ),
      ),
      isNull,
    );
    expect((await h.db.folderContents('a')), hasLength(6));
    await s.changeFolder(
      FolderChange(
        FolderAction.assign,
        b,
        selection: {ids.first: 'a', ids.last: 'a'},
      ),
    );
    expect(s.homeFolders.find('a')!.visible, hasLength(4));
    expect(
      s.homeFolders.find('b')!.visible,
      unorderedEquals([ids.first, ids.last]),
    );
    expect(await s.changeFolder(FolderChange(FolderAction.trash, a)), isNull);
    expect(await h.db.deletedNotes(), isEmpty);
  });

  test(
    'archive and scheduled content do not leak into folder previews',
    () async {
      final n = (await s.captureText('Private'))!;
      await create('a', [n.id]);
      await s.setAside(n.id);
      expect(s.homeFolders.find('a')!.preview, isEmpty);
      expect(await h.db.folderContents('a'), isEmpty);
      await s.bringBack(n.id);
      expect(s.homeFolders.find('a')!.visible, [n.id]);
      final scheduled = await s.scheduleNote(
        n.id,
        DateTime.now().toUtc().add(const Duration(days: 2)),
      );
      expect(scheduled, isNotNull);
      expect(s.homeFolders.find('a')!.preview, isEmpty);
      expect(await h.db.folderContents('a'), isEmpty);
      expect(
        await s.changeFolder(
          FolderChange(
            FolderAction.assign,
            s.homeFolders.find('a')!,
            selection: {n.id: null},
          ),
        ),
        isNull,
      );
    },
  );

  test(
    'trash and undo restore memberships while respecting later restores',
    () async {
      final ids = [
        for (var i = 0; i < 2; i++) (await s.captureText('Trash $i'))!.id,
      ];
      final f = await create('a', ids);
      final undo = (await s.changeFolder(FolderChange(FolderAction.trash, f)))!;
      expect(s.homeFolders.folders, isEmpty);
      expect(await h.db.deletedNotes(), hasLength(2));
      await s.changeFolder(undo);
      expect(s.homeFolders.find('a')!.visible, unorderedEquals(ids));
      expect(await h.db.deletedNotes(), isEmpty);
      expect(await s.changeFolder(undo), isNull);
      final second = (await s.changeFolder(
        FolderChange(FolderAction.trash, s.homeFolders.find('a')!),
      ))!;
      await s.undelete(ids.first);
      expect(s.homeFolders.find('a'), isNull);
      final partial = await s.changeFolder(second);
      expect(partial!.deleted.keys, [ids.last]);
      expect(partial.skipped, 1);
      expect(s.homeFolders.find('a')!.visible, [ids.last]);
    },
  );

  test('folder cosmetics keep position, time and membership intact', () async {
    final note = (await s.captureText('Original'))!;
    final original = await create('a', [note.id]);
    await create('b', []);
    final cover = NoteCardCover(background: '#333333', foreground: '#FFFFFF');
    for (final change in <HomeFolder Function(HomeFolder)>[
      (f) => f.edit(name: 'Renamed'),
      (f) => f.edit(cover: cover),
      (f) => f.edit(clearCover: true),
    ]) {
      final current = s.homeFolders.find('a')!;
      await s.changeFolder(FolderChange(FolderAction.update, change(current)));
      final index = await h.db.folderIndex();
      expect(index.folders.map((f) => f.id), ['b', 'a']);
      final updated = index.find('a')!;
      expect(updated.revision, current.revision + 1);
      expect(updated.updatedAt, original.updatedAt);
      expect(updated.visible, [note.id]);
    }
  });

  test(
    'rename, cover, sort and pin survive reopening a database backup',
    () async {
      final n = (await s.captureText('Backup'))!;
      final a = await create('a', [n.id]);
      await create('b', []);
      final cover = NoteCardCover(
        background: '#bbffee',
        foreground: '#001122',
        text: 'Sky',
      );
      await s.changeFolder(
        FolderChange(
          FolderAction.update,
          a.edit(name: 'Sky', pinned: true, byType: true, cover: cover),
        ),
      );
      final db = NexDatabase.open(s.dbPath);
      final snapshot = NexBackupArchive.snapshotDatabase(
        database: db,
        backupDir: s.backupDir,
      );
      db.close();
      final restored = NexDatabase.open(snapshot.path);
      addTearDown(restored.close);
      final index = SqliteHomeFolders(SqliteNoteRepository(restored)).index();
      expect(index.folders.first.name, 'Sky');
      expect(index.folders.first.visible, [n.id]);
      expect(index.folders.first.cover!.text, 'Sky');
      expect(index.folders.first.byType, isTrue);
      expect(index.folders.last.byType, isFalse);
      await s.changeFolder(
        FolderChange(
          FolderAction.update,
          index.folders.first.edit(clearCover: true),
        ),
      );
      expect(s.homeFolders.find('a')!.cover, isNull);
    },
  );

  test(
    'the worker transfers folder metadata, notes and undo receipts',
    () async {
      final worker = await NexDbWorker.spawn(
        dbPath: '${h.root.path}/other.sqlite',
        deviceId: 'test',
        mediaDir: s.mediaDir,
      );
      addTearDown(worker.close);
      final n = (await worker.captureText('Worker'))!;
      expect((await worker.folderIndex()).folders, isEmpty);
      await worker.changeFolder(
        FolderChange(
          FolderAction.create,
          const HomeFolder('a', 'Worker'),
          selection: {n.id: null},
        ),
      );
      final a = (await worker.folderIndex()).folders.single;
      expect((await worker.folderContents(a.id)).single.id, n.id);
      final undo = await worker.changeFolder(
        FolderChange(FolderAction.trash, a),
      );
      await worker.changeFolder(undo!);
      expect((await worker.folderIndex()).owner[n.id], a.id);
    },
  );

  test(
    'multiple full pages inside a folder do not strand older notes',
    () async {
      final outside = (await h.db.captureText('old note'))!;
      final ids = [
        for (var i = 0; i < 320; i++) (await h.db.captureText('group $i'))!.id,
      ];
      await create('a', ids);
      final model = TimelineModel(services: s, preferences: h.preferences);
      addTearDown(model.dispose);
      model.listen((_) {});
      await model.load();
      for (var i = 0; i < 16 && model.homeNotes.isEmpty; i++) {
        await Future<void>.delayed(Duration.zero);
      }
      expect(s.timelineWindow, NexServices.timelineBaseWindow);
      expect(model.homeNotes.single.id, outside.id);
      model.trimWindow();
      await Future<void>.delayed(Duration.zero);
      expect(model.homeNotes.single.id, outside.id);
    },
  );

  testWidgets('narrow folder cards and panels in both directions', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(320, 800);
    addTearDown(tester.view.reset);
    tester.platformDispatcher.textScaleFactorTestValue = 1.5;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    final n = (await s.captureText('A long note with some text'))!;
    final f = await create('a', [n.id]);
    await s.changeFolder(
      FolderChange(
        FolderAction.update,
        f.edit(name: 'مستندات و یادداشت‌های پروژه آزمایشی'),
      ),
    );
    await tester.pumpWidget(h.app());
    await tester.pumpAndSettle();
    final tile = find.byKey(const ValueKey('folder-a'));
    for (final locale in ['fa', 'en']) {
      await h.preferences.setLocale(locale);
      for (final grid in [true, false]) {
        await h.preferences.setTimelineGrid(grid);
        for (final density in NexCardDensity.values) {
          await h.preferences.setAppearanceMode(
            NexAppearanceMode.values[density.index],
          );
          await h.preferences.setCardDensity(density);
          await tester.pumpAndSettle();
          expect(tile, findsOneWidget);
          expect(tester.takeException(), isNull);
        }
        // With a tall greeting and large type the card's center can sit
        // behind the floating dock. Scroll it into reach before tapping.
        await Scrollable.ensureVisible(tester.element(tile), alignment: 0.3);
        await tester.pumpAndSettle();
        await tester.tap(tile);
        await tester.pumpAndSettle();
        expect(find.byKey(const ValueKey('folder-panel')), findsOneWidget);
        expect(tester.takeException(), isNull);
        await tester.binding.handlePopRoute();
        await tester.pumpAndSettle();
      }
    }
  });

  for (final scale in [1.0, 2.0, 2.5]) {
    testWidgets('small folder grid keeps two preview rows at scale $scale', (
      t,
    ) async {
      t.view.devicePixelRatio = 1;
      t.view.physicalSize = const Size(320, 800);
      addTearDown(t.view.reset);
      t.platformDispatcher.textScaleFactorTestValue = scale;
      addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
      final ids = [
        for (var i = 0; i < 4; i++) (await s.captureText('Member $i'))!.id,
      ];
      final f = await create('a', ids);
      await s.changeFolder(
        FolderChange(
          FolderAction.update,
          f.edit(name: 'مستندات و یادداشت‌های پروژه آزمایشی'),
        ),
      );
      await h.preferences.setLocale('fa');
      await h.preferences.setTimelineGrid(true);
      await h.preferences.setShowDaySummary(false);
      await t.pumpWidget(h.app());
      final tile = find.byKey(const ValueKey('folder-a'));
      final art = find.descendant(
        of: tile,
        matching: find.textContaining('Member '),
      );
      for (final density in [NexCardDensity.compact, NexCardDensity.standard]) {
        await h.preferences.setCardDensity(density);
        await t.pumpAndSettle();
        expect(art, findsNWidgets(2));
        final row = find.byKey(
          ValueKey('folder-preview-${f.preview.first.id}'),
        );
        expect(t.getSize(row).height, greaterThanOrEqualTo(20));
        expect(
          t.getRect(art.first).bottom,
          lessThanOrEqualTo(t.getRect(art.last).top),
        );
        expect(t.takeException(), isNull);
      }
    });
  }

  testWidgets('a reminder reveals the grouped card without answering it', (
    tester,
  ) async {
    final n = (await s.captureText('Find me'))!;
    final ids = [
      n.id,
      for (var i = 0; i < 16; i++) (await h.db.captureText('Later $i'))!.id,
    ];
    await create('a', ids);
    await tester.pumpWidget(h.app());
    await tester.pumpAndSettle();
    h.services.reminders.onOpenNote!(n.id);
    final target = find.byWidgetPredicate(
      (w) => w is NoteSpotlight && w.active,
    );
    for (var i = 0; i < 60 && target.evaluate().isEmpty; i++) {
      await tester.pump(const Duration(milliseconds: 20));
    }
    expect(
      find.descendant(of: target, matching: find.text('Find me')),
      findsOneWidget,
    );
    expect(s.ringing.value, contains(n.id));
    s.ringing.value = const {};
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
  });
  testWidgets('hold offers creation inline on a narrow phone', (t) async {
    t.view.physicalSize = const Size(340, 800);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    final note = (await s.captureText('My loose note'))!;
    await t.pumpWidget(h.app());
    await t.pumpAndSettle();
    await t.longPress(find.text(note.content!));
    await t.pumpAndSettle();
    final add = find.text('Add to folder');
    await t.ensureVisible(add);
    final before = t.getRect(add);
    await t.tap(add);
    await t.pumpAndSettle();
    final panel = t.getRect(find.byKey(const ValueKey('hold-folder-menu')));
    expect(t.getRect(add), before);
    expect(panel.left, greaterThanOrEqualTo(0));
    expect(panel.right, lessThanOrEqualTo(340));
    expect(panel.overlaps(t.getRect(add)), isFalse);
    await t.tap(find.text('Create new folder'));
    await t.pumpAndSettle();
    await enterNexText(t, find.byKey(const ValueKey('folder-name')), 'Work');
    await t.pumpAndSettle();
    await t.tap(find.byKey(const ValueKey('folder-save')));
    await t.pumpAndSettle();
    expect(s.homeFolders.owner[note.id], s.homeFolders.folders.single.id);
    await t.pumpWidget(const SizedBox());
  });

  testWidgets('search can move a note and marks its current folder in More', (
    tester,
  ) async {
    final n = (await s.captureText('a rare word: platypus'))!;
    await create('a', [n.id]);
    await create('b', []);
    await tester.pumpWidget(h.app());
    await tester.pumpAndSettle();
    await tester.tap(find.byType(TextField));
    await tester.pumpAndSettle();
    await enterNexText(tester, nexInputs(), 'platypus');
    await tester.pumpAndSettle(const Duration(milliseconds: 200));
    final result = find.text(n.content!);
    expect(result, findsOneWidget);
    await tester.longPress(result);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Add to folder'));
    await tester.pumpAndSettle();
    Finder tile(String id) => find.byKey(ValueKey('pick-folder-$id'));
    final picker = find.byKey(const ValueKey('hold-folder-menu'));
    final parent = find.text('Add to folder');
    expect(tester.getRect(picker).overlaps(tester.getRect(parent)), isFalse);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(picker, findsNothing);
    expect(s.homeFolders.owner[n.id], 'a');
    await tester.tap(parent);
    await tester.pumpAndSettle();
    expect(tester.widget<ListTile>(tile('a')).enabled, isFalse);
    await tester.tap(tile('b'));
    await tester.pumpAndSettle();
    expect(s.homeFolders.owner[n.id], 'b');
    await tester.tap(result);
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('More actions'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Add to folder'));
    await tester.pumpAndSettle();
    expect(tester.widget<ListTile>(tile('b')).enabled, isFalse);
    expect(tester.widget<ListTile>(tile('a')).enabled, isTrue);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('folder trash needs explicit confirmation and a single Undo', (
    tester,
  ) async {
    final n = (await s.captureText('preserved'))!;
    await create('a', [n.id]);
    await tester.pumpWidget(h.app());
    await tester.pumpAndSettle();
    Future<void> tap(Finder what) async {
      await tester.tap(what);
      await tester.pumpAndSettle();
    }

    await tap(find.text('Project a'));
    for (final confirm in [false, true]) {
      await tap(
        find.descendant(
          of: find.byKey(const ValueKey('folder-panel')),
          matching: find.byIcon(Icons.more_horiz),
        ),
      );
      await tap(find.text('Delete'));
      expect(find.text('Delete folder only'), findsOneWidget);
      await tap(find.text('Delete folder and items'));
      expect(await h.db.deletedNotes(), isEmpty);
      await tap(find.text(confirm ? 'Delete' : 'Cancel'));
      if (!confirm) expect(s.homeFolders.owner[n.id], 'a');
    }
    expect(await h.db.deletedNotes(), hasLength(1));
    expect(s.homeFolders.folders, isEmpty);
    await tap(find.text('Undo'));
    expect(find.text('Project a'), findsOneWidget);
    expect(s.homeFolders.owner[n.id], 'a');
    expect(await h.db.deletedNotes(), isEmpty);
    await tester.pumpWidget(const SizedBox());
  });

  final tile = find.byKey(const ValueKey('folder-a'));
  final pick = find.byKey(const ValueKey('folder-pick-a'));
  final panel = find.byKey(const ValueKey('folder-panel'));

  Future<void> tap(WidgetTester t, Finder target) async {
    await t.tap(target);
    await t.pumpAndSettle();
  }

  for (final grid in [false, true]) {
    testWidgets(
      'folder cover fills the face and stays out of the header grid=$grid',
      (t) async {
        t.view.devicePixelRatio = 1;
        t.view.physicalSize = const Size(320, 800);
        addTearDown(t.view.reset);
        t.platformDispatcher.textScaleFactorTestValue = 1.6;
        addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
        final note = (await s.captureText('Inside'))!;
        await create('a', [note.id]);
        await h.preferences.setLocale(grid ? 'fa' : 'en');
        await h.preferences.setTimelineGrid(grid);
        await h.preferences.setCardDensity(NexCardDensity.compact);
        await h.preferences.setShowDaySummary(false);
        await t.pumpWidget(h.app());
        await t.pumpAndSettle();
        final size = t.getSize(tile);
        final face = find.descendant(
          of: tile,
          matching: find.byType(NexCardCoverFace),
        );
        for (final text in ['', 'نام پروژه · Studio']) {
          await s.changeFolder(
            FolderChange(
              FolderAction.update,
              s.homeFolders
                  .find('a')!
                  .edit(
                    cover: NoteCardCover(
                      background: '#111122',
                      foreground: '#FFFFFF',
                      text: text,
                    ),
                  ),
            ),
          );
          await t.pumpAndSettle();
          expect(t.getSize(tile), size);
          final padding = grid
              ? EdgeInsets.zero
              : nexCardInsetsFor(t.element(tile));
          expect(
            t.getSize(face),
            Size(
              size.width - padding.horizontal,
              size.height - padding.vertical,
            ),
          );
          if (text.isNotEmpty) {
            expect(
              t.getCenter(find.text(text)).dy,
              closeTo(t.getCenter(face).dy, 1),
            );
            expect(
              t.getRect(pick).overlaps(t.getRect(find.text(text))),
              isFalse,
            );
          }
          await tap(t, pick);
          expect(t.widget<NexCardCoverFace>(face).selected, isTrue);
          expect(panel, findsNothing);
          await tap(t, tile);
          await tap(t, tile);
          expect(panel, findsOneWidget);
          expect(
            find.descendant(of: panel, matching: find.byType(NexCardCoverFace)),
            findsNothing,
          );
          expect(
            find.descendant(of: panel, matching: find.byType(FolderMiniatures)),
            findsNothing,
          );
          await t.binding.handlePopRoute();
          await t.pumpAndSettle();
        }
      },
    );

    testWidgets(
      'folder picks keep previews and restrict mixed actions grid=$grid',
      (t) async {
        final inside = (await s.captureText('inside'))!;
        final loose = (await s.captureText('loose'))!;
        await create('a', [inside.id]);
        final other = await create('b', []);
        await s.changeFolder(
          FolderChange(
            FolderAction.update,
            other.edit(
              cover: NoteCardCover(
                background: '#bbffee',
                foreground: '#001122',
                text: 'Sky',
              ),
            ),
          ),
        );
        await h.preferences.setTimelineGrid(grid);
        await t.pumpWidget(h.app());
        await t.pumpAndSettle();
        final preview = find.descendant(
          of: tile,
          matching: find.byKey(ValueKey('folder-preview-${inside.id}')),
        );
        expect(preview, findsOneWidget);
        await tap(t, pick);
        expect(panel, findsNothing);
        expect(preview, findsOneWidget);
        expect(
          find.descendant(of: tile, matching: find.byIcon(Icons.check_rounded)),
          findsOneWidget,
        );
        await tap(t, find.byKey(const ValueKey('folder-pick-b')));
        expect(find.text('Sky'), findsOneWidget);
        await tap(t, find.byKey(const ValueKey('folder-b')));
        await tap(t, find.byKey(ValueKey('pick-shield-${loose.id}')));
        expect(find.byTooltip('Copy'), findsNothing);
        await tap(t, find.byTooltip('Delete'));
        expect(find.text('Keep folder contents'), findsOneWidget);
        await t.binding.handlePopRoute();
        await t.pumpAndSettle();
        expect(await h.db.deletedNotes(), isEmpty);
        await tap(t, tile);
        expect(find.byTooltip('Copy'), findsOneWidget);
        expect(preview, findsOneWidget);
        await t.pumpWidget(const SizedBox());
      },
    );
  }

  testWidgets('Home stays recessed while the folder follows its own note', (
    t,
  ) async {
    final n = (await s.captureText('inside'))!;
    await create('a', [n.id]);
    await h.preferences.setSmoothnessDepthEnabled(true);
    await t.pumpWidget(h.app());
    await t.pumpAndSettle();
    final home = find.byKey(const ValueKey('home-note-depth'));
    double scale(Finder f) => t.widget<Transform>(f).transform.entry(0, 0);
    final point = t.getCenter(tile);
    await t.tapAt(point);
    await t.tapAt(point);
    await t.pumpAndSettle();
    expect(panel, findsOneWidget);
    final recessed = scale(home);
    expect(recessed, lessThan(1));
    final layer = find
        .ancestor(
          of: panel,
          matching: find.byKey(const ValueKey('note-depth-source')),
        )
        .first;
    expect(scale(layer), 1);
    await tap(t, find.descendant(of: panel, matching: find.text('inside')));
    expect(scale(home), recessed);
    expect(scale(layer), lessThan(1));
    for (final expected in [recessed, 1.0]) {
      await t.binding.handlePopRoute();
      await t.pumpAndSettle();
      expect(scale(home), expected);
    }
    await t.pumpWidget(const SizedBox());
  });

  for (final mixed in [false, true]) {
    testWidgets(
      'group menu dissolves folders safely and undoes loose trash mixed=$mixed',
      (t) async {
        final n = (await s.captureText('inside'))!;
        await create('a', [n.id]);
        final loose = mixed ? await s.captureText('loose') : null;
        await t.pumpWidget(h.app());
        await t.pumpAndSettle();
        await tap(t, find.byTooltip('Group actions').first);
        await tap(t, find.text('Delete this group'));
        await tap(
          t,
          find.text(mixed ? 'Keep folder contents' : 'Delete folder only'),
        );
        if (mixed) await tap(t, find.text('Delete'));
        expect(s.homeFolders.folders, isEmpty);
        expect((await h.db.deletedNotes()).map((n) => n.id), [
          if (loose != null) loose.id,
        ]);
        await tap(t, find.text('Undo'));
        expect(s.homeFolders.owner[n.id], 'a');
        expect(await h.db.deletedNotes(), isEmpty);
        await t.pumpWidget(const SizedBox());
      },
    );
  }

  for (final rtl in [false, true]) {
    testWidgets(
      'revealed folder actions take taps, outside closes and undo restores rtl=$rtl',
      (t) async {
        final n = (await s.captureText('inside'))!;
        await create('a', [n.id]);
        await h.preferences.setLocale(rtl ? 'fa' : 'en');
        await h.preferences.setTimelineGrid(false);
        await h.preferences.setSwipeAction(
          isLeading: true,
          action: SwipeAction.pin,
        );
        await t.pumpWidget(h.app());
        await t.pumpAndSettle();
        Future<void> reveal({required bool leading}) async {
          final dx = leading != rtl ? 1.0 : -1.0;
          final r = t.getRect(tile);
          await t.dragFrom(
            Offset(dx > 0 ? r.left + 30 : r.right - 30, r.center.dy),
            Offset(dx * r.width * .42, 0),
          );
          await t.pumpAndSettle();
        }

        await reveal(leading: true);
        await tap(t, find.text(rtl ? 'پین کردن' : 'Pin'));
        expect(s.homeFolders.find('a')!.pinned, isTrue);
        expect(
          find.descendant(
            of: tile,
            matching: find.byIcon(Icons.push_pin_rounded),
          ),
          findsNothing,
        );
        await reveal(leading: true);
        await tap(t, find.text(rtl ? 'برداشتن پین' : 'Unpin'));
        await reveal(leading: false);
        // An open swipe absorbs taps on the face to close the action.
        await t.tapAt(t.getCenter(tile));
        await t.pumpAndSettle();
        expect(panel, findsNothing);
        expect(find.text(rtl ? 'حذف' : 'Delete'), findsNothing);
        await reveal(leading: false);
        await tap(t, find.text(rtl ? 'حذف' : 'Delete'));
        expect(
          find.text(rtl ? 'حذف پوشه و محتویات' : 'Delete folder and items'),
          findsOneWidget,
        );
        await tap(t, find.text(rtl ? 'فقط حذف پوشه' : 'Delete folder only'));
        expect(s.homeFolders.folders, isEmpty);
        expect(await h.db.deletedNotes(), isEmpty);
        await tap(t, find.text(rtl ? 'برگرداندن' : 'Undo'));
        expect(s.homeFolders.owner[n.id], 'a');
        await h.preferences.setSwipeAction(
          isLeading: true,
          action: SwipeAction.addTag,
        );
        await t.pumpAndSettle();
        await reveal(leading: true);
        expect(
          t
              .widget<SwipeableNoteCard>(
                find.ancestor(
                  of: tile,
                  matching: find.byType(SwipeableNoteCard),
                ),
              )
              .controller!
              .openCard,
          isNull,
        );
        await t.pumpWidget(const SizedBox());
      },
    );
  }
}
