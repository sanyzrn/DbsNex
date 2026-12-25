import 'dart:io';

import 'package:nex_core/nex_core.dart';
import 'package:nex_data/nex_data.dart';
import 'package:test/test.dart';

void main() {
  late Directory root;
  late NexDatabase db;
  late SqliteNoteRepository repo;
  late String path;
  void open() {
    db = NexDatabase.open(path);
    repo = SqliteNoteRepository(db, localDeviceId: 'test');
  }

  setUp(() {
    root = Directory.systemTemp.createTempSync('nex_card_cover_');
    path = '${root.path}/library.sqlite';
    open();
  });
  tearDown(() {
    db.close();
    root.deleteSync(recursive: true);
  });
  Note create(String text) =>
      CaptureService(repo, deviceId: 'test').submitTextCapture(text)!;

  final cover = NoteCardCover(
    background: '#001122',
    foreground: '#FECCBA',
    text: 'ایده‌های من 👋',
  );

  test(
    'migration, local persistence, backup and undo preserve independent cover',
    () {
      final note = create('Original note');
      final other = create('Another note');
      // Simulate updating a library from before this decoration existed.
      db.db.execute('ALTER TABLE notes DROP COLUMN card_cover');
      db.close();
      open();
      expect(repo.getById(note.id)!.cardCover, isNull);
      final before = repo.listTimeline().map((n) => n.id).toList();
      repo.setNoteCardCover(note.id, cover);
      final saved = repo.getById(note.id)!;
      expect(saved.cardCover, cover);
      expect(saved.content, note.content);
      expect(saved.updatedAt, note.updatedAt);
      expect(saved.rev, note.rev);
      expect(saved.syncState, note.syncState);
      expect(nexSameNote(note, saved), isFalse);
      expect(saved.copyWith(content: 'edit').cardCover, cover);
      expect(saved.copyWith(clearCardCover: true).cardCover, isNull);
      expect(saved.toJson().containsKey('card_cover'), isFalse);
      expect(
        repo.search(const SearchFilters(query: 'Original')).single.id,
        note.id,
      );
      expect(repo.search(const SearchFilters(query: 'ایده')), isEmpty);
      expect(repo.listTimeline().map((n) => n.id), before);
      expect(repo.getById(other.id)!.cardCover, isNull);

      final backup = db.createBackup('${root.path}/backup');
      repo.setNoteCardCover(note.id, null);
      expect(repo.getById(note.id)!.cardCover, isNull);
      db.close();
      NexDatabase.restoreFromBackup(liveDbPath: path, backupFile: backup.path);
      open();
      expect(repo.getById(note.id)!.cardCover, cover);
      repo.softDelete(note.id);
      repo.setNoteCardCover(
        note.id,
        null,
      ); // a stale action must not change trash
      expect(repo.getById(note.id, includeDeleted: true)!.cardCover, cover);
      repo.undelete(note.id);
      expect(repo.getById(note.id)!.cardCover, cover);
      repo.setNoteCardCover(note.id, null);
      db.close();
      open();
      expect(repo.getById(note.id)!.cardCover, isNull);
    },
  );

  test(
    'remote revisions keep local decoration and malformed metadata is safe',
    () {
      final note = create('Original');
      repo.setNoteCardCover(note.id, cover);
      repo.applyRemoteNote(
        id: note.id,
        type: note.type,
        content: 'Updated on another device',
        createdAt: note.createdAt,
        updatedAt: note.updatedAt.add(const Duration(seconds: 1)),
        deviceId: 'remote',
        rev: note.rev + 1,
        tagIds: const [],
      );
      expect(repo.getById(note.id)!.cardCover, cover);
      repo.db.execute('UPDATE notes SET card_cover = ? WHERE id = ?', [
        'bad',
        note.id,
      ]);
      expect(repo.getById(note.id)!.cardCover, isNull);
    },
  );
}
