import 'dart:io';

import 'package:nex_core/nex_core.dart' show NexCodeLanguage, NexCodeSnippet;
import 'package:nex_data/nex_data.dart';
import 'package:path/path.dart' as p;
import 'package:test/test.dart';

/// The counts an arranged home's shelves say they hold (2.7.0): over the
/// whole timeline, without pinned, set-aside or deleted notes, and a note with
/// two tags counted once under each.
void main() {
  late Directory tmp;
  late NexDatabase db;
  late SqliteNoteRepository repo;

  setUp(() {
    tmp = Directory.systemTemp.createTempSync('nex_shelf_counts_');
    db = NexDatabase.open(p.join(tmp.path, 'nex.sqlite'));
    repo = SqliteNoteRepository(db, localDeviceId: 'd');
  });

  tearDown(() {
    db.close();
    tmp.deleteSync(recursive: true);
  });

  Note insert(NoteType type, {String? content}) {
    final now = DateTime.now().toUtc();
    return repo.insert(
      Note(
        id: newUuidV7(),
        type: type,
        content:
            content ??
            (type == NoteType.link ? 'https://example.com' : 'words'),
        createdAt: now,
        updatedAt: now,
        deviceId: 'test',
        rev: 1,
        syncState: SyncState.pending,
      ),
    );
  }

  test('shelf and filter snapshots follow rollbacks and external changes', () {
    final maintenance = LibraryMaintenance(repo);
    final tag = repo.upsertTag(name: 'local');
    final note = insert(NoteType.text);
    repo.attachTag(noteId: note.id, tagId: tag.id);
    List<TagUsage> tags() => maintenance.tagUsage(timelineOnly: true);
    int usage() => tags().singleWhere((entry) => entry.tag.id == tag.id).count;
    repo.timelineShelfCounts().clear();
    tags().clear();
    expect(repo.timelineShelfCounts()['type:text'], 1);
    expect(usage(), 1);
    db.db.execute('BEGIN');
    repo.softDelete(note.id);
    expect(repo.timelineShelfCounts()['type:text'], isNull);
    expect(usage(), 0);
    db.db.execute('ROLLBACK');
    expect(repo.timelineShelfCounts()['type:text'], 1);
    expect(usage(), 1);

    final other = NexDatabase.open(db.path);
    try {
      SqliteNoteRepository(other).softDelete(note.id);
    } finally {
      other.close();
    }
    expect(repo.timelineShelfCounts()['type:text'], isNull);
    expect(usage(), 0);
  });

  test('shelf counts expire on an arrival and after a clock reset', () {
    final note = insert(NoteType.text);
    final due = DateTime.utc(2035);
    var now = due.subtract(const Duration(minutes: 1));
    db.db.execute('UPDATE notes SET scheduled_until = ? WHERE id = ?', [
      due.toIso8601String(),
      note.id,
    ]);
    final clocked = SqliteNoteRepository(db, now: () => now);
    expect(clocked.timelineShelfCounts()['type:text'], isNull);
    now = due;
    expect(clocked.timelineShelfCounts()['type:text'], 1);
    now = due.subtract(const Duration(seconds: 1));
    expect(clocked.timelineShelfCounts()['type:text'], isNull);
  });

  test('kinds, tags and untagged, over the home timeline only', () {
    final work = repo.upsertTag(name: 'work');
    final home = repo.upsertTag(name: 'home');
    final a = insert(NoteType.text);
    final b = insert(NoteType.text);
    insert(NoteType.link);
    final pinned = insert(NoteType.text);
    final aside = insert(NoteType.photo);
    final gone = insert(NoteType.photo);

    repo.attachTag(noteId: a.id, tagId: work.id);
    repo.attachTag(noteId: a.id, tagId: home.id);
    repo.attachTag(noteId: b.id, tagId: work.id);
    repo.attachTag(noteId: pinned.id, tagId: work.id);
    repo.pinNote(pinned.id);
    repo.setAside(aside.id);
    repo.softDelete(gone.id);

    final counts = repo.timelineShelfCounts();
    expect(counts['type:text'], 2, reason: 'the pinned text is on its shelf');
    expect(counts['type:link'], 1);
    expect(counts.containsKey('type:photo'), isFalse);
    expect(counts['tag:${work.id}'], 2);
    expect(counts['tag:${home.id}'], 1);
    expect(counts['untagged'], 1, reason: 'the link');
  });

  test(
    'counts only standalone code fences under code and keeps pins separate',
    () {
      final code = NexCodeSnippet(
        code: 'print(1)',
        language: NexCodeLanguage.dart,
      ).markdown;
      insert(NoteType.text, content: code);
      insert(NoteType.text, content: '   ~~~js\nlet n = 1;\n~~~');
      insert(NoteType.text, content: '$code\nProse below the fence');
      insert(NoteType.text, content: 'plain words');
      final pinned = insert(NoteType.text, content: code);
      repo.pinNote(pinned.id);

      expect(repo.timelineShelfCounts(), {
        'type:text': 2,
        'type:code': 2,
        'untagged': 4,
      });
    },
  );

  test('an empty library counts nothing untagged', () {
    expect(repo.timelineShelfCounts(), {'untagged': 0});
  });
}
