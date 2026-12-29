import 'dart:io';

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
