import 'dart:io';

import 'package:nex_core/nex_core.dart';
import 'package:nex_data/nex_data.dart';
import 'package:test/test.dart';

void main() {
  late NexDatabase db;
  late SqliteHomeFolders folders;
  late String path;
  late DateTime now;
  setUp(() {
    final tmp = Directory.systemTemp.createTempSync('folder_index_');
    path = '${tmp.path}/notes.db';
    db = NexDatabase.open(path);
    addTearDown(() {
      db.close();
      tmp.deleteSync(recursive: true);
    });
    now = DateTime.utc(2027);
    folders = SqliteHomeFolders(SqliteNoteRepository(db), clock: () => now);
    for (final id in ['a', 'b', 'c', 'd']) {
      db.db.execute(
        """INSERT INTO notes(id,type,content,created_at,updated_at,device_id,rev,sync_state)
        VALUES(?,'text',?,?,?,'device',1,'pending')""",
        [id, id, now.toIso8601String(), now.toIso8601String()],
      );
    }
    folders.change(
      const FolderChange(
        FolderAction.create,
        HomeFolder('f', 'Folder'),
        selection: {'a': null, 'b': null},
      ),
    );
  });
  for (final action in [FolderAction.dissolve, FolderAction.trash]) {
    for (final again in [false, true]) {
      test('Undo $action preserves a separate restore, re-trashed=$again', () {
        final notes = folders.notes;
        notes.softDelete('a');
        final undo = folders.change(
          FolderChange(action, folders.index().find('f')!),
        )!;
        notes.undelete('a');
        if (again) notes.softDelete('a');
        final outcome = folders.change(undo)!;
        expect(outcome.skipped, 1);
        expect(outcome.deleted.containsKey('a'), isFalse);
        if (again) {
          expect(notes.getById('a'), isNull);
          notes.undelete('a');
        }
        expect(folders.index().owner, {'b': 'f'});
      });
    }
    test(
      'Undo $action preserves an untouched Trash link without restoring the note',
      () {
        folders.notes.softDelete('a');
        final undo = folders.change(
          FolderChange(action, folders.index().find('f')!),
        )!;
        expect(folders.change(undo)!.skipped, 0);
        expect(folders.notes.getById('a'), isNull);
        folders.notes.undelete('a');
        expect(folders.index().owner, {'a': 'f', 'b': 'f'});
      },
    );
  }

  test('folder preview, pages and type sort agree at microsecond precision', () {
    db.db.execute(
      "UPDATE notes SET updated_at='2026-01-01T00:00:00.123Z' WHERE id='a'",
    );
    db.db.execute(
      "UPDATE notes SET updated_at='2026-01-01T00:00:00.123456Z' WHERE id='b'",
    );
    expect(folders.contents('f', limit: 1).single.id, 'b');
    expect(folders.contents('f', offset: 1, limit: 1).single.id, 'a');
    final folder = folders.index().find('f')!;
    expect(folder.visible, ['b', 'a']);
    expect(folder.preview.map((p) => p.id), folder.visible);
    expect(folders.contents('f', limit: 2).map((n) => n.id), folder.visible);
    expect(
      folders.contents('f', byType: true).map((n) => n.id),
      folder.visible,
    );
    expect(folders.contents('f', first: 'a').map((n) => n.id), ['a', 'b']);
  });

  test('editing any visible member lifts its folder, cosmetics do not', () {
    final original = folders.index().find('f')!;
    now = now.add(const Duration(days: 1));
    folders.change(
      const FolderChange(
        FolderAction.create,
        HomeFolder('g', 'Newer'),
        selection: {'c': null},
      ),
    );
    expect(folders.index().folders.map((f) => f.id), ['g', 'f']);
    now = now.add(const Duration(days: 1));
    folders.notes.updateContentAt('a', 'edited a', now);
    final edited = folders.index(homeLimit: 2);
    expect(edited.folders.map((f) => f.id), ['f', 'g']);
    expect(edited.find('f')!.activityAt, now);
    expect(edited.find('f')!.updatedAt, original.updatedAt);
    now = now.add(const Duration(days: 1));
    folders.notes.updateContentAt('b', 'edited b', now);
    final second = folders.index().find('f')!;
    expect(second.activityAt, now);
    expect(second.visible.first, 'b');
    folders.notes.setNoteCardCover(
      'a',
      NoteCardCover(background: '#333333', foreground: '#FFFFFF'),
    );
    expect(folders.index().find('f')!.activityAt, second.activityAt);
    expect(folders.index().find('f')!.visible.first, 'b');
  });

  test('ordered pages and Home window reuse only unchanged data', () {
    final first = folders.index(homeLimit: 1);
    expect(folders.index(homeLimit: 1), same(first));
    expect(first.outside.single.id, 'd');
    expect(folders.index(homeLimit: 2).outside.map((n) => n.id), ['d', 'c']);
    expect(folders.contents('f', limit: 1).single.id, 'b');
    expect(folders.contents('f', limit: 1, offset: 1).single.id, 'a');
    expect(folders.contents('f', limit: 1, first: 'a').single.id, 'a');
    db.db.execute("UPDATE notes SET content='edited',rev=rev+1 WHERE id='b'");
    expect(folders.index().find('f')!.preview.first.label, 'edited');
    final other = NexDatabase.open(path);
    addTearDown(other.close);
    other.db.execute("UPDATE notes SET deleted_at=? WHERE id='b'", [
      now.toIso8601String(),
    ]);
    expect(folders.contents('f', limit: 1).single.id, 'a');
    expect(folders.index().find('f')!.visible, ['a']);
  });
  test('scheduled and archived members return without a database write', () {
    final due = now.add(const Duration(hours: 1));
    final back = now.add(const Duration(hours: 2));
    db.db.execute("UPDATE notes SET scheduled_until=? WHERE id='a'", [
      due.toIso8601String(),
    ]);
    db.db.execute(
      "UPDATE notes SET set_aside_at=?,set_aside_until=? WHERE id='b'",
      [now.toIso8601String(), back.toIso8601String()],
    );
    expect(folders.index().find('f')!.visible, isEmpty);
    now = due;
    expect(folders.index().find('f')!.visible, ['a']);
    now = back;
    expect(folders.contents('f', limit: 1).single.id, 'b');
    expect(folders.index().find('f')!.visible, ['b', 'a']);
    now = due;
    expect(folders.index().find('f')!.visible, ['a']);
  });
  test('a rolled-back read never becomes the published snapshot', () {
    folders.index();
    db.db.beginImmediate();
    db.db.execute("DELETE FROM home_members WHERE note_id='a'");
    expect(folders.index().owner['a'], isNull);
    db.db.execute('ROLLBACK');
    expect(folders.index().owner['a'], 'f');
  });
}
