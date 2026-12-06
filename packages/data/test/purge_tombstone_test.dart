import 'dart:io';

import 'package:nex_data/nex_data.dart';
import 'package:path/path.dart' as p;
import 'package:sqlite3/sqlite3.dart' show SqliteException;
import 'package:test/test.dart';

/// The tombstone rules of every purge path, and the transaction the tag
/// delete runs in.
///
/// A tombstone is the only record that a soft-deleted note was deleted.
/// Purging one whose deletion the server has not acknowledged means the
/// next pull finds no local row and no tombstone, and inserts the server's
/// copy right back — the note the person threw away returns. So when a
/// server is paired (`syncConfigured`), only tombstones it has
/// acknowledged may go; with no server there is nobody to put a purged note
/// back, and the purge is unconditional.
void main() {
  late NexDatabase db;
  late SqliteNoteRepository repo;
  late LibraryMaintenance maintenance;
  late Directory tmp;

  setUp(() {
    tmp = Directory.systemTemp.createTempSync('nex_purge_tombstone_');
    db = NexDatabase.open(p.join(tmp.path, 'nex.sqlite'));
    repo = SqliteNoteRepository(db, localDeviceId: 'test');
    maintenance = LibraryMaintenance(repo, mediaRoot: null);
  });

  tearDown(() {
    db.close();
    tmp.deleteSync(recursive: true);
  });

  Note noteWith(String content, {SyncState syncState = SyncState.pending}) {
    final now = DateTime.now().toUtc();
    return repo.insert(
      Note(
        id: newUuidV7(),
        type: NoteType.text,
        content: content,
        createdAt: now,
        updatedAt: now,
        deviceId: 'test',
        rev: 1,
        syncState: syncState,
      ),
    );
  }

  void softDelete(String id) => repo.softDelete(id);

  test('an un-pushed tombstone survives a synced-aware purge', () {
    final note = noteWith('gone but not pushed');
    softDelete(note.id);

    maintenance.purgeAllDeleted(syncConfigured: true);

    // The row is the tombstone: while the server has not taken it, it is
    // the one thing standing between the person and their deleted note
    // coming back on the next pull.
    expect(
      repo.db.select('SELECT id FROM notes WHERE id = ?', [note.id]),
      isNotEmpty,
      reason: 'an un-acknowledged tombstone must not be purged',
    );
    expect(
      repo.db.select('SELECT id FROM notes WHERE deleted_at IS NOT NULL'),
      hasLength(1),
    );
  });

  test('an un-pushed tombstone goes when no server is paired', () {
    final note = noteWith('gone and nobody is listening');
    softDelete(note.id);

    maintenance.purgeAllDeleted();

    expect(
      repo.db.select('SELECT id FROM notes WHERE id = ?', [note.id]),
      isEmpty,
      reason: 'no server means no resurrection, so the purge is complete',
    );
  });

  test('a tombstone the server acknowledged is purged', () {
    final note = noteWith('gone and pushed');
    softDelete(note.id);
    repo.markSynced(note.id);

    maintenance.purgeAllDeleted(syncConfigured: true);

    expect(
      repo.db.select('SELECT id FROM notes WHERE id = ?', [note.id]),
      isEmpty,
    );
  });

  test('a conflict tombstone is kept by a synced-aware purge', () {
    final note = noteWith('gone but conflicted');
    softDelete(note.id);
    repo.db.execute("UPDATE notes SET sync_state = 'conflict' WHERE id = ?", [
      note.id,
    ]);

    maintenance.purgeAllDeleted(syncConfigured: true);

    expect(
      repo.db.select('SELECT id FROM notes WHERE id = ?', [note.id]),
      isNotEmpty,
      reason: 'a conflict is not an acknowledgement',
    );
  });

  test('purgeNote holds the same rule for the one note it takes', () {
    final unpushed = noteWith('single, un-pushed');
    final pushed = noteWith('single, pushed');
    softDelete(unpushed.id);
    softDelete(pushed.id);
    repo.markSynced(pushed.id);

    expect(maintenance.purgeNote(unpushed.id, syncConfigured: true), isFalse);
    expect(maintenance.purgeNote(pushed.id, syncConfigured: true), isTrue);

    expect(
      repo.db.select('SELECT id FROM notes WHERE id = ?', [unpushed.id]),
      isNotEmpty,
    );
    expect(
      repo.db.select('SELECT id FROM notes WHERE id = ?', [pushed.id]),
      isEmpty,
    );
  });

  test('purgeDeletedBefore holds the same rule over its cutoff', () {
    final old = noteWith('old and un-pushed');
    final older = noteWith('older and pushed');
    softDelete(old.id);
    softDelete(older.id);
    repo.markSynced(older.id);
    repo.db.execute('UPDATE notes SET deleted_at = ? WHERE id = ?', [
      DateTime.now()
          .toUtc()
          .subtract(const Duration(days: 40))
          .toIso8601String(),
      older.id,
    ]);

    maintenance.purgeDeletedBefore(
      DateTime.now().toUtc().subtract(const Duration(days: 30)),
      syncConfigured: true,
    );

    expect(
      repo.db.select('SELECT id FROM notes WHERE id = ?', [old.id]),
      isNotEmpty,
      reason: 'inside the cutoff, but the tombstone has not been pushed',
    );
    expect(
      repo.db.select('SELECT id FROM notes WHERE id = ?', [older.id]),
      isEmpty,
    );
  });

  test('a purge takes the search row with the note, not at the next open', () {
    final note = noteWith('boiler pressure uniqueword');
    expect(
      repo.search(const SearchFilters(query: 'uniqueword')).map((n) => n.id),
      contains(note.id),
    );
    softDelete(note.id);

    maintenance.purgeNote(note.id);

    // Within the same session, without the repair pass a fresh open would
    // run: the row is gone, so the purged note stops answering searches at
    // once rather than until the next launch.
    expect(repo.search(const SearchFilters(query: 'uniqueword')), isEmpty);
    expect(
      repo.db.select('SELECT rowid FROM notes_fts WHERE note_id = ?', [
        note.id,
      ]),
      isEmpty,
    );
  });

  test('a purge takes the capture receipts of the notes it takes', () {
    final note = noteWith('with a receipt');
    repo.db.execute(
      'INSERT INTO capture_receipts (request_id, note_id) VALUES (?, ?)',
      ['req-1', note.id],
    );
    softDelete(note.id);

    maintenance.purgeNote(note.id);

    expect(
      repo.db.select('SELECT request_id FROM capture_receipts'),
      isEmpty,
      reason: 'a receipt for a purged note is an orphan with a promise',
    );
  });

  test('bulk purge removes only the receipts of purged notes', () {
    final pending = noteWith('pending');
    final synced = noteWith('synced');
    final live = noteWith('live');
    for (final note in [pending, synced, live]) {
      repo.db.execute(
        'INSERT INTO capture_receipts (request_id, note_id) VALUES (?, ?)',
        [note.id, note.id],
      );
    }
    softDelete(pending.id);
    softDelete(synced.id);
    repo.markSynced(synced.id);

    maintenance.purgeAllDeleted(syncConfigured: true);

    expect(
      repo.db
          .select('SELECT note_id FROM capture_receipts')
          .map((row) => row['note_id']),
      unorderedEquals([pending.id, live.id]),
    );
  });

  test('deleting a tag marks every note that wore it pending', () {
    final tag = repo.upsertTag(name: 'errand');
    final note = noteWith('take the package in');
    repo.attachTag(noteId: note.id, tagId: tag.id);
    repo.markSynced(note.id);

    maintenance.deleteTag(tag.id);

    expect(
      repo.db.select('SELECT id FROM tags WHERE id = ?', [tag.id]),
      isEmpty,
    );
    expect(
      repo.db.select('SELECT note_id FROM note_tags WHERE tag_id = ?', [
        tag.id,
      ]),
      isEmpty,
    );
    expect(
      repo.db.select('SELECT sync_state FROM notes WHERE id = ?', [
        note.id,
      ]).first['sync_state'],
      'pending',
      reason:
          'the links leaving a note is the note changing, and the '
          'change belongs in the outbox',
    );
  });

  test('a failed transaction leaves the connection writable', () {
    // The guarded rollback: an error that SQLite rolls back itself used to
    // meet "cannot rollback - no transaction is active" on the way out,
    // and the connection could be left believing it was still inside a
    // transaction. Whatever the body throws, the next write must go
    // through.
    final one = noteWith('first');
    expect(
      () => repo.db.together(() {
        repo.db.execute(
          'INSERT INTO notes (id, type, created_at, updated_at, device_id, '
          "rev, sync_state) VALUES (?, ?, ?, ?, ?, ?, 'pending')",
          [
            one.id,
            'text',
            DateTime.now().toUtc().toIso8601String(),
            DateTime.now().toUtc().toIso8601String(),
            'test',
            1,
          ],
        );
        // The same id twice: the primary key violation is the failure.
        repo.db.execute(
          'INSERT INTO notes (id, type, created_at, updated_at, device_id, '
          "rev, sync_state) VALUES (?, ?, ?, ?, ?, ?, 'pending')",
          [
            one.id,
            'text',
            DateTime.now().toUtc().toIso8601String(),
            DateTime.now().toUtc().toIso8601String(),
            'test',
            1,
          ],
        );
      }),
      throwsA(isA<SqliteException>()),
    );

    expect(repo.db.autocommit, isTrue);
    final after = noteWith('written after the failure');
    expect(repo.getById(after.id), isNotNull);
    expect(
      () => repo.db.together(() => repo.db.execute('SELECT 1')),
      returnsNormally,
      reason: 'the next transaction opens without a stuck one in the way',
    );
  });
}
