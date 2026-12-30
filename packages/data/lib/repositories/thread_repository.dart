import 'package:nex_core/nex_core.dart';
import 'package:sqlite3/sqlite3.dart';

import '../schema/database.dart';
import '../schema/write_lock.dart';
import 'note_repository.dart';

/// SQLite storage for threads — see [NoteThread] for what one is and is not.
///
/// Synchronous, like every repository here; it runs inside the database
/// worker's isolate. A thread never owns a note: every read joins through the
/// membership table and filters deleted notes out at read time, so deleting,
/// restoring or purging a note needs nothing from this class.
class SqliteThreadRepository {
  SqliteThreadRepository(this._db, this._notes, {this.localDeviceId});

  final NexDatabase _db;
  final SqliteNoteRepository _notes;
  final String? localDeviceId;

  Database get db => _db.db;

  static String _now() => DateTime.now().toUtc().toIso8601String();

  /// Every live thread, the most recently active first.
  List<NoteThread> list() => _list();

  // Restrict the rows before computing their counts and last activity.
  // A note detail only needs its own threads, often none at all.
  List<NoteThread> _list({String where = '', List<Object?> args = const []}) {
    final now = _now();
    final rows = db.select(
      '''
SELECT t.*,
  (SELECT COUNT(*) FROM note_threads nt JOIN notes n ON n.id = nt.note_id
     WHERE nt.thread_id = t.id AND n.deleted_at IS NULL
       AND (n.scheduled_until IS NULL OR n.scheduled_until <= ?)) AS note_count,
  (SELECT MAX(n.created_at) FROM note_threads nt JOIN notes n ON n.id = nt.note_id
     WHERE nt.thread_id = t.id AND n.deleted_at IS NULL
       AND (n.scheduled_until IS NULL OR n.scheduled_until <= ?)) AS last_activity
FROM threads t
WHERE t.deleted_at IS NULL $where
ORDER BY COALESCE(last_activity, t.updated_at) DESC, t.rowid DESC
''',
      [now, now, ...args],
    );
    return [for (final row in rows) _fromRow(row)];
  }

  NoteThread? getById(String id) =>
      _list(where: 'AND t.id = ?', args: [id]).firstOrNull;

  /// The live threads [noteId] is in, by name.
  List<NoteThread> forNote(String noteId) {
    return _list(
      where:
          'AND t.id IN (SELECT thread_id FROM note_threads WHERE note_id = ?)',
      args: [noteId],
    )..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
  }

  /// The live notes in [threadId], oldest first: a thread reads as a story.
  ///
  /// A note waiting for its time is not part of any story yet: the same
  /// visibility rule the timeline, the shelves and search apply, so the
  /// thread cannot leak a note the home has not delivered.
  List<Note> notes(String threadId) {
    // Dart emits either 3 or 6 fractional digits. Comparing raw ISO text
    // puts .010100Z before the earlier .010Z. Pad the UTC sort key to six
    // digits without rounding away microseconds; equal instants keep rowid order.
    final now = _now();
    final rows = db.select(
      '''
SELECT n.* FROM notes n
JOIN note_threads nt ON nt.note_id = n.id
WHERE nt.thread_id = ? AND n.deleted_at IS NULL
  AND (n.scheduled_until IS NULL OR n.scheduled_until <= ?)
ORDER BY substr(replace(n.created_at, 'Z', '000000'), 1, 26) ASC, n.rowid ASC
''',
      [threadId, now],
    );
    // One query for every note's tags, not one per note: a thread is a
    // story, and a long one is the notes it holds — at 5,000 notes the
    // per-note ask was a thousand-fold the work of the batched ask beside
    // it (the same `tagsForNotes` the timeline's own read uses).
    final tags = _notes.tagsForNotes([
      for (final row in rows) row['id']! as String,
    ]);
    return [
      for (final row in rows)
        Note.fromRow(row, tags: tags[row['id']! as String] ?? const []),
    ];
  }

  /// A new thread named [name], holding [noteIds].
  NoteThread create(String name, {List<String> noteIds = const []}) {
    final trimmed = name.trim();
    if (trimmed.isEmpty) throw ArgumentError('A thread needs a name');
    final id = newUuidV7();
    final now = _now();
    db.beginImmediate();
    try {
      db.execute(
        'INSERT INTO threads (id, name, created_at, updated_at, device_id) '
        'VALUES (?, ?, ?, ?, ?)',
        [id, trimmed, now, now, localDeviceId ?? ''],
      );
      for (final noteId in noteIds) {
        _add(id, noteId, now);
      }
      db.execute('COMMIT');
    } catch (_) {
      db.rollbackQuietly();
      rethrow;
    }
    return getById(id)!;
  }

  void rename(String id, String name) {
    final trimmed = name.trim();
    if (trimmed.isEmpty) throw ArgumentError('A thread needs a name');
    db.execute(
      'UPDATE threads SET name = ?, updated_at = ?, rev = rev + 1 '
      'WHERE id = ? AND deleted_at IS NULL',
      [trimmed, _now(), id],
    );
  }

  /// Deletes the thread. Its notes are untouched: they were never in it.
  void delete(String id) {
    final now = _now();
    db.execute(
      'UPDATE threads SET deleted_at = ?, updated_at = ?, rev = rev + 1 '
      'WHERE id = ? AND deleted_at IS NULL',
      [now, now, id],
    );
  }

  /// The membership and the thread's stamp in one transaction, so a process
  /// killed between them cannot leave a thread that holds a note and still
  /// sorts as if it did not (1.99.96 reviews, DATA-06).
  void add(String threadId, String noteId) =>
      db.together(() => _add(threadId, noteId, _now()));

  void _add(String threadId, String noteId, String now) {
    db.execute(
      'INSERT OR IGNORE INTO note_threads (note_id, thread_id, added_at) '
      'VALUES (?, ?, ?)',
      [noteId, threadId, now],
    );
    db.execute(
      'UPDATE threads SET updated_at = ?, rev = rev + 1 WHERE id = ?',
      [now, threadId],
    );
  }

  void remove(String threadId, String noteId) {
    db.execute('DELETE FROM note_threads WHERE note_id = ? AND thread_id = ?', [
      noteId,
      threadId,
    ]);
  }

  /// How far back a note is looked for when a new one might continue it.
  static const lookback = Duration(days: 45);

  /// How many recent notes are compared, at most.
  static const lookbackLimit = 400;

  /// Whether [noteId] clearly continues a thread, or an earlier note that
  /// could start one. Null — which is most of the time — when nothing is
  /// clear enough to be worth interrupting anybody with.
  ThreadSuggestion? suggest(String noteId) {
    final note = _notes.getById(noteId);
    if (note == null) return null;
    final words = ThreadAffinity.wordsOf(note);
    // Walk newest first, retaining the previous timeline-index scan
    // order for ties (including the boundary at lookbackLimit).
    final since = note.createdAt.toUtc().subtract(lookback).toIso8601String();
    final now = _now();
    final rows = db.select(
      '''
SELECT * FROM notes INDEXED BY idx_notes_created_at
WHERE deleted_at IS NULL AND id != ? AND created_at >= ?
  AND (scheduled_until IS NULL OR scheduled_until <= ?)
ORDER BY created_at DESC, (pinned_at IS NOT NULL),
  substr(replace(pinned_at, 'Z', '000000'), 1, 26),
  substr(replace(updated_at, 'Z', '000000'), 1, 26), rowid
LIMIT ?
''',
      [noteId, since, now, lookbackLimit],
    );
    if (rows.isEmpty) return null;

    final candidates = [noteId, for (final row in rows) row['id']! as String];
    final memberships = <String, Set<String>>{};
    for (final row in db.select(
      'SELECT nt.note_id, nt.thread_id FROM note_threads nt '
      'JOIN threads t ON t.id = nt.thread_id WHERE t.deleted_at IS NULL '
      "AND nt.note_id IN (${List.filled(candidates.length, '?').join(',')}) "
      'ORDER BY nt.rowid',
      candidates,
    )) {
      memberships
          .putIfAbsent(row['note_id'] as String, () => {})
          .add(row['thread_id'] as String);
    }
    final alreadyIn = memberships[noteId] ?? const <String>{};

    // One tags query for all the compared notes — the loop below used to ask
    // once per note, and `lookbackLimit` is four hundred of them.
    final candidateTags = _notes.tagsForNotes([
      for (final row in rows) row['id']! as String,
    ]);

    final threadScores = <String, double>{};
    Note? bestLoose;
    var bestLooseScore = 0.0;
    for (final row in rows) {
      final other = Note.fromRow(
        row,
        tags: candidateTags[row['id']! as String] ?? const [],
      );
      final score = ThreadAffinity.score(note, other, wordsA: words);
      if (score <= 0) continue;
      final threads = memberships[other.id];
      if (threads == null || threads.isEmpty) {
        if (score > bestLooseScore) {
          bestLooseScore = score;
          bestLoose = other;
        }
        continue;
      }
      for (final threadId in threads) {
        if (alreadyIn.contains(threadId)) continue;
        if (score > (threadScores[threadId] ?? 0)) {
          threadScores[threadId] = score;
        }
      }
    }

    final best = threadScores.entries
        .where((entry) => entry.value >= ThreadAffinity.joinScore)
        .fold<MapEntry<String, double>?>(
          null,
          (best, entry) =>
              best == null || entry.value > best.value ? entry : best,
        );
    if (best != null) {
      final thread = getById(best.key);
      if (thread != null) return ThreadSuggestion.join(thread: thread);
    }
    final loose = bestLoose;
    if (loose != null &&
        alreadyIn.isEmpty &&
        bestLooseScore >= ThreadAffinity.startScore) {
      final name = ThreadAffinity.nameFrom(loose);
      if (name.isNotEmpty) {
        return ThreadSuggestion.start(withNoteId: loose.id, name: name);
      }
    }
    return null;
  }

  NoteThread _fromRow(Row row) => NoteThread(
    id: row['id'] as String,
    name: row['name'] as String,
    createdAt: DateTime.parse(row['created_at'] as String).toLocal(),
    updatedAt: DateTime.parse(row['updated_at'] as String).toLocal(),
    noteCount: (row['note_count'] as int?) ?? 0,
    lastActivityAt: switch (row['last_activity']) {
      final String at => DateTime.parse(at).toLocal(),
      _ => null,
    },
  );
}
