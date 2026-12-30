import 'dart:io';

import 'package:nex_core/nex_core.dart' show ChecklistItem, formatChecklist;
import 'package:nex_data/nex_data.dart';
import 'package:path/path.dart' as p;
import 'package:test/test.dart';

/// The search index's contract: one row per live note, derived the same way
/// everywhere, and repairable when a crash between paired statements strands
/// it. Every failure below shipped at least once.
void main() {
  late Directory tmp;
  late NexDatabase db;
  late SqliteNoteRepository repo;

  setUp(() {
    tmp = Directory.systemTemp.createTempSync('nex_fts_');
    db = NexDatabase.open(p.join(tmp.path, 'nex.sqlite'));
    repo = SqliteNoteRepository(db);
  });

  tearDown(() {
    db.close();
    tmp.deleteSync(recursive: true);
  });

  Note insert(Note note) => repo.insert(note);

  Note makeText(String content, {String? title}) {
    final now = DateTime.now().toUtc();
    return Note(
      id: newUuidV7(),
      type: NoteType.text,
      content: content,
      title: title,
      createdAt: now,
      updatedAt: now,
      deviceId: 'test',
      rev: 1,
      syncState: SyncState.pending,
    );
  }

  Note makeChecklist(List<String> items) {
    final now = DateTime.now().toUtc();
    return Note(
      id: newUuidV7(),
      type: NoteType.checklist,
      content: formatChecklist([
        for (final item in items) ChecklistItem(text: item, done: false),
      ]),
      createdAt: now,
      updatedAt: now,
      deviceId: 'test',
      rev: 1,
      syncState: SyncState.pending,
    );
  }

  List<String> searchIds(String query) =>
      repo.search(SearchFilters(query: query)).map((n) => n.id).toList();

  test('editing the body keeps the title in the search row', () {
    final note = insert(makeText('first draft', title: 'Berlin trip'));
    expect(searchIds('berlin'), contains(note.id));

    repo.updateContent(note.id, 'second draft');

    // The content change used to replace the whole FTS row with the raw body,
    // dropping the title: the note stopped answering to its own name.
    expect(searchIds('berlin'), contains(note.id));
    expect(searchIds('second'), contains(note.id));
  });

  test('writing a transcript keeps title and caption findable', () {
    final note = insert(makeText('irrelevant', title: 'Berlin trip'));
    repo.db.execute(
      "UPDATE notes SET type = 'voice', media_uri = '/tmp/a.m4a' WHERE id = ?",
      [note.id],
    );
    repo.setTranscriptText(note.id, 'spoken words about trains');

    expect(searchIds('berlin'), contains(note.id));
    expect(searchIds('trains'), contains(note.id));
  });

  test('search finds a literal fragment in the middle of a word', () {
    final note = insert(makeText('Generator notes'));
    final other = insert(makeText('motor notes'));

    expect(searchIds('tor'), containsAll([note.id, other.id]));
    expect(searchIds('NERA'), [note.id]);
    expect(searchIds('%'), isEmpty);
  });

  test('restoring a checklist from the trash makes it searchable again', () {
    final note = insert(makeChecklist(['buy oat milk']));
    repo.softDelete(note.id);
    expect(searchIds('oat'), isEmpty, reason: 'deleted is out of search');

    repo.undelete(note.id);

    expect(searchIds('oat'), contains(note.id));
  });

  test('a ticked item stays findable, and the marker is not the token', () {
    final note = insert(makeChecklist(['buy oat milk']));
    repo.toggleChecklistItem(note.id, 0);

    expect(searchIds('oat'), contains(note.id));
    expect(searchIds('[x]'), isEmpty);
  });

  // DATA-02 / DATA-09: a note and its search row are one write. Before,
  // the note row committed first, and a failure (or the process dying)
  // before the index statement left the two disagreeing until the note was
  // next edited.
  test('an edit or a delete whose index write fails changes nothing', () {
    final note = insert(makeText('first words'));
    // The index is out of reach, so every index write fails.
    repo.db.execute('ALTER TABLE notes_fts RENAME TO notes_fts_away');
    expect(
      () => repo.updateContent(note.id, 'second words'),
      throwsA(anything),
    );
    expect(repo.getById(note.id)!.content, 'first words');
    expect(() => repo.softDelete(note.id), throwsA(anything));
    expect(repo.getById(note.id), isNotNull);
    repo.db.execute('ALTER TABLE notes_fts_away RENAME TO notes_fts');
    expect(searchIds('first'), contains(note.id));
  });

  test('repairSearchIndex restores rows lost to a simulated crash', () {
    final a = insert(makeText('alpha has words'));
    final b = insert(makeText('beta has words'));

    // Simulate the failure window: a paired DELETE+INSERT interrupted, and a
    // purge from a build that did not clean FTS.
    repo.db.execute('DELETE FROM notes_fts WHERE note_id = ?', [a.id]);
    repo.db.execute(
      "UPDATE notes SET deleted_at = '2020-01-01T00:00:00.000Z' WHERE id = ?",
      [b.id],
    );
    repo.db.execute(
      "DELETE FROM notes WHERE id = '${newUuidV7()}' AND 0",
    ); // no-op, keeps FKs honest
    final ghost = insert(makeText('ghost words'));
    repo.db.execute('DELETE FROM notes WHERE id = ?', [ghost.id]);

    repo.repairSearchIndex();

    // The lost row is back, derived like a fresh capture.
    expect(searchIds('alpha'), contains(a.id));
    // The note is gone; its index row must not answer searches.
    expect(searchIds('ghost'), isEmpty);
    // And the live-but-trashed note stays out.
    expect(searchIds('beta'), isEmpty);
  });

  test(
    'bulk search matches the intact index including rank and fragments',
    () async {
      final note = insert(makeText('Generator sample', title: 'می‌روم كتاب'));
      insert(makeChecklist(['milk', 'bread', 'Generator']));
      final image = File(p.join(tmp.path, 'photo.jpg'))
        ..writeAsBytesSync([1, 2]);
      SqliteAttachmentRepository(repo, localDeviceId: 'test').add(
        note.id,
        kind: AttachmentKind.photo,
        mediaUri: image.path,
        mediaHash: sha256OfBytes(image.readAsBytesSync()),
        mimeType: 'image/jpeg',
        caption: 'mountaintop',
      );
      for (var i = 0; i < 260; i++) {
        insert(makeText('Generator ${"repeat " * (i % 5)}$i'));
      }
      const filters = [
        SearchFilters(query: 'Gene'),
        SearchFilters(query: 'Generator repeat'),
        SearchFilters(query: 'NERA'),
        SearchFilters(query: 'میروم'),
        SearchFilters(query: 'کتاب'),
        SearchFilters(query: 'mountain'),
        SearchFilters(query: 'bread', types: [NoteType.checklist]),
        SearchFilters(query: 'Gene', types: [NoteType.text]),
        SearchFilters(query: 'absent'),
      ];
      final expected = [
        for (final f in filters) repo.search(f).map((n) => n.id).toList(),
      ];
      expect(expected[0], hasLength(SqliteNoteRepository.rankedLimit));
      expect(expected[5], [note.id]);
      repo.db.execute("UPDATE notes_fts SET content = 'unrelated'");
      for (var i = 0; i < filters.length; i++) {
        final result = await repo.searchDuringRepair(filters[i]);
        expect(
          result.map((n) => n.id),
          orderedEquals(expected[i]),
          reason: filters[i].query,
        );
      }
      expect(
        searchIds('mountain'),
        isEmpty,
        reason: 'reader never modifies the library',
      );
      await repo.repairSearchIndexInBatches();
      expect(searchIds('mountain'), [note.id]);
    },
  );

  test('an upgrade leaves complete mixed postings untouched', () async {
    insert(makeText('می‌روم كتاب', title: 'یادداشت'));
    insert(makeChecklist(['milk', 'bread']));
    int changes() =>
        repo.db.select('SELECT total_changes()').single.values.first! as int;
    final before = changes();
    await repo.repairSearchIndexInBatches();
    expect(changes() - before, 1, reason: 'only the version marker');
    expect(searchIds('میروم'), hasLength(1));
    expect(searchIds('bread'), hasLength(1));
  });

  test('a second writer invalidates cached snapshot hits', () async {
    const filters = SearchFilters(query: 'sharedword');
    expect(await repo.searchSnapshot(filters), isEmpty);
    final other = NexDatabase.open(db.path);
    try {
      SqliteNoteRepository(other).insert(makeText('sharedword'));
      expect(await repo.searchSnapshot(filters), hasLength(1));
    } finally {
      other.close();
    }
  });

  test('repairSearchIndex is a no-op on a healthy library', () {
    final note = insert(makeText('healthy words'));
    final before = repo.db
        .select('SELECT COUNT(*) c FROM notes_fts')
        .first['c'];
    repo.repairSearchIndex();
    final after = repo.db.select('SELECT COUNT(*) c FROM notes_fts').first['c'];
    expect(before, after);
    expect(searchIds('healthy'), contains(note.id));
  });
  test(
    'versioned repair rebuilds old existing rows across batch boundaries',
    () async {
      for (var i = 0; i < 405; i++) {
        insert(makeText('upgradedword $i'));
      }
      repo.db.execute("UPDATE notes_fts SET content = 'legacy'");
      expect(repo.search(const SearchFilters(query: 'upgradedword')), isEmpty);
      await repo.repairSearchIndexInBatches();
      expect(
        repo.db
            .select(
              "SELECT COUNT(*) n FROM notes_fts WHERE content LIKE '%upgradedword%'",
            )
            .first['n'],
        405,
      );
      expect(
        repo.db
            .select(
              "SELECT value FROM nex_meta WHERE key = 'search_text_version'",
            )
            .single['value'],
        '${SqliteNoteRepository.searchTextVersion}',
      );
    },
  );
  test('filter pages are bounded and exhaustive; nonpaged tool callers keep all matches', () {
    for (var i = 0; i < 205; i++) {
      insert(makeText('paged $i'));
    }
    final all = repo.search(const SearchFilters(types: [NoteType.text]));
    final a = repo.search(
      const SearchFilters(types: [NoteType.text], pageSize: 100),
    );
    final b = repo.search(
      const SearchFilters(types: [NoteType.text], pageSize: 100, offset: 100),
    );
    final c = repo.search(
      const SearchFilters(types: [NoteType.text], pageSize: 100, offset: 200),
    );
    expect(a.length, 100);
    expect(b.length, 100);
    expect(c.length, 5);
    expect(
      [...a, ...b, ...c].map((n) => n.id),
      orderedEquals(all.map((n) => n.id)),
    );
  });
}
