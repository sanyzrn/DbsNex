import 'dart:io';
import 'dart:typed_data';

import 'package:nex_core/nex_core.dart'
    show NoteType, nexSearchIndexText, stableUuidV5;
import 'package:path/path.dart' as p;
import 'package:sqlite3/sqlite3.dart';

import '../repositories/note_repository.dart' show suggestedStarterTags;
import 'restore_transaction.dart';
import '../search/vector_index.dart';
import 'write_lock.dart';

/// Opens (or creates) the Nex SQLite database and applies the Phase 1 schema.
///
/// FTS5 uses `unicode61` with `remove_diacritics=2` and separators that treat
/// ZWNJ (U+200C) as a separator — ADR-028.
class NexDatabase {
  NexDatabase._(this.db, this.path);

  final Database db;
  final String path;

  /// Retention count for automatic rotating backups (FR-7.1 "small fixed number").
  static const int backupRetention = 5;

  static NexDatabase open(String filePath) {
    final file = File(filePath);
    file.parent.createSync(recursive: true);
    // Before anything reads the library. A restore that was interrupted —
    // the app killed between setting the live files aside and committing —
    // left its journal behind, and the live path may now hold half of a
    // backup or nothing at all. Opening that would show the user an empty
    // or rolled-back library while their real one sat beside it unread.
    RestoreTransaction.recover(filePath);
    final db = sqlite3.open(filePath);
    final nex = NexDatabase._(db, filePath);
    try {
      nex._migrate();
      return nex;
    } catch (_) {
      db.close();
      rethrow;
    }
  }

  /// An existing library for background projections. Never creates, migrates,
  /// or recovers a library from a launcher tap.
  static NexDatabase openReadOnly(String filePath) {
    if (File('$filePath.restore-journal').existsSync()) {
      throw StateError('Library recovery pending');
    }
    final db = sqlite3.open(filePath, mode: OpenMode.readOnly);
    try {
      final version = db.select('PRAGMA user_version').first.values.first;
      if (version != schemaVersion) throw StateError('Library upgrade pending');
      return NexDatabase._(db, filePath);
    } catch (_) {
      db.close();
      rethrow;
    }
  }

  static NexDatabase openInMemory() {
    final db = sqlite3.openInMemory();
    final nex = NexDatabase._(db, ':memory:');
    try {
      nex._migrate();
      return nex;
    } catch (_) {
      db.close();
      rethrow;
    }
  }

  /// The library layout this build writes, stamped as `user_version`.
  ///
  /// Raise it with any change an older build could not read correctly. A
  /// build that finds a higher number refuses to open the library (DATA-06)
  /// instead of writing to it with an older idea of its tables — Cafe Bazaar
  /// and Myket both let someone install an older APK over a newer one.
  /// Libraries from before the stamp read as 0 and are simply upgraded.
  ///
  /// 3 (2.6.19): a note's search row is keyed by the note's `notes.rowid`
  /// (see [_alignFtsRowids]) rather than carrying an arbitrary FTS-assigned
  /// one. An older build's index writes key rows by label instead, so an
  /// older APK writing into a re-keyed library would strand rows the newer
  /// build can no longer address — the build refuses the library instead.
  ///
  /// 4 (2.8.20): video is a distinct note type. Older builds cannot read it.
  static const schemaVersion = 4;

  void _migrate() {
    final stamped = db.select('PRAGMA user_version').first.values.first as int;
    if (stamped > schemaVersion) {
      throw NewerLibraryException(stamped, schemaVersion);
    }
    // The share window and the main app have separate SQLite connections.
    // Allow a short writer to finish instead of dropping an incoming capture.
    db.execute('PRAGMA busy_timeout = 5000;');
    db.execute('PRAGMA foreign_keys = ON;');

    // Write-ahead logging, once and permanently (the mode is recorded in the
    // database header, so this is a no-op from the second open onwards).
    // Every write becomes an atomic commit against the `-wal` file instead of
    // page surgery in place, which is what makes a crash mid-write leave a
    // readable database behind rather than a corrupt one — and readers no
    // longer block the writer, so a capture during a search stops contending.
    //
    // `synchronous = NORMAL` is the pairing SQLite itself recommends under
    // WAL: consistent across app crashes, only a power loss can lose the
    // last moments, and the automatic backups are the recovery path for
    // that. The backup and restore paths already checkpoint (`create`) and
    // sweep the sidecar files (`restore`), which is what this mode expects.
    // In-memory databases ignore both pragmas and keep their own behaviour.
    db.execute('PRAGMA journal_mode = WAL;');
    db.execute('PRAGMA synchronous = NORMAL;');
    db.execute('''
CREATE TABLE IF NOT EXISTS notes (
  id TEXT PRIMARY KEY NOT NULL,
  -- No CHECK on the type. It used to enumerate the four types v1 shipped,
  -- which meant adding a fifth was a table rebuild rather than an enum case
  -- — and SQLite cannot drop a CHECK in place, so the constraint outlived
  -- every schema change on databases that already existed. `NoteType.fromWire`
  -- throws on an unknown value, in one place, in the language the rest of the
  -- validation lives in. See [_dropLegacyTypeCheck].
  type TEXT NOT NULL,
  content TEXT,
  media_uri TEXT,
  media_hash TEXT,
  duration_ms INTEGER,
  created_at TEXT NOT NULL,
  updated_at TEXT NOT NULL,
  deleted_at TEXT,
  device_id TEXT NOT NULL,
  rev INTEGER NOT NULL,
  sync_state TEXT NOT NULL CHECK (sync_state IN ('pending', 'synced', 'conflict'))
);
''');
    db.execute('''
CREATE TABLE IF NOT EXISTS capture_receipts (
  request_id TEXT PRIMARY KEY NOT NULL,
  note_id TEXT NOT NULL
);
''');
    db.execute('''
CREATE TABLE IF NOT EXISTS tags (
  id TEXT PRIMARY KEY NOT NULL,
  name TEXT NOT NULL UNIQUE,
  color TEXT,
  created_at TEXT NOT NULL
);
''');
    db.execute('''
CREATE TABLE IF NOT EXISTS note_tags (
  note_id TEXT NOT NULL REFERENCES notes(id) ON DELETE CASCADE,
  tag_id TEXT NOT NULL REFERENCES tags(id) ON DELETE CASCADE,
  PRIMARY KEY (note_id, tag_id)
);
''');

    // FTS5 content table for text-note bodies only (FR-4.2 / ADR-028).
    // ZWNJ (U+200C) listed in separators so Persian compounds tokenize cleanly.
    //
    // `prefix = '1 2 3'` (W2.3): the last word of every query is a prefix
    // ("boi" while typing "boiler"), and a short prefix expands to every
    // word that starts with it — hundreds of doclists merged per keystroke.
    // Prefix indexes for one to three characters make those lookups direct:
    // at 50,000 notes a two-letter prefix went from 150 ms to under 40.
    final zwnj = String.fromCharCode(0x200C);
    String ftsTable(String name) => _ftsTable(name, zwnj);
    db.execute(ftsTable('notes_fts'));
    // Libraries indexed before the prefix option: rebuilt once, in one
    // transaction, from the index's own content.
    final ftsSql =
        db
                .select(
                  "SELECT sql FROM sqlite_master WHERE name = 'notes_fts'",
                )
                .first['sql']
            as String;
    if (!ftsSql.contains('prefix')) {
      db.beginImmediate();
      try {
        db.execute('DROP TABLE IF EXISTS notes_fts_rebuilt');
        db.execute(ftsTable('notes_fts_rebuilt'));
        db.execute(
          'INSERT INTO notes_fts_rebuilt (note_id, content) '
          'SELECT note_id, content FROM notes_fts',
        );
        db.execute('DROP TABLE notes_fts');
        db.execute('ALTER TABLE notes_fts_rebuilt RENAME TO notes_fts');
        db.execute('COMMIT');
      } catch (_) {
        db.rollbackQuietly();
        rethrow;
      }
    }

    db.execute(
      'CREATE INDEX IF NOT EXISTS idx_notes_created_at ON notes(created_at DESC);',
    );
    db.execute(
      'CREATE INDEX IF NOT EXISTS idx_notes_deleted_at ON notes(deleted_at);',
    );
    // The tag-filtered timeline joins through note_tags from the tag side;
    // it was a full scan — fine at a few hundred notes, a tax that grows
    // with the library otherwise. (The two notes-table indexes live further
    // down, after [_dropLegacyTypeCheck]: the rebuild drops every index on
    // the table it replaces and only recreates the two it has always known
    // about, so anything created here would silently vanish on the exact
    // databases the rebuild exists to migrate.)
    db.execute(
      'CREATE INDEX IF NOT EXISTS idx_note_tags_tag_id ON note_tags(tag_id);',
    );

    // Phase 3: AI-derived columns (idempotent ADD COLUMN).
    _addColumnIfMissing('notes', 'transcript_text', 'TEXT');
    _addColumnIfMissing('notes', 'ocr_text', 'TEXT');
    _addColumnIfMissing('notes', 'summary_text', 'TEXT');
    // User-authored caption (optional, post-capture) + share/file MIME.
    _addColumnIfMissing('notes', 'caption', 'TEXT');
    _addColumnIfMissing('notes', 'mime_type', 'TEXT');
    // When this note wants to be brought back up. Deliberately on the note
    // rather than in a table of its own: one note has at most one reminder,
    // and a join to answer "does this card show a bell" would be paid on
    // every timeline read.
    _addColumnIfMissing('notes', 'due_at', 'TEXT');
    _addColumnIfMissing('notes', 'due_repeat', 'TEXT');
    // When **Done** was pressed for this note's reminder. Local only, and
    // deliberately beside the reminder rather than in a queue: the nudge
    // reads it after the hand-off list from the notification isolate has
    // long been drained.
    _addColumnIfMissing('notes', 'reminder_acked_at', 'TEXT');
    // A one-time reminder that takes its note to Recently deleted once it is
    // answered (2.8.4). Local only, beside the time it belongs to; an older
    // build ignores it and keeps an ordinary one-time reminder.
    _addColumnIfMissing('notes', 'due_clears', 'INTEGER');

    // Local-only organisation: up to five pinned notes, and a manual
    // position set by dragging in Rearrange mode. Neither is synced or
    // exported (see Note.pinnedAt / Note.sortOrder).
    _addColumnIfMissing('notes', 'pinned_at', 'TEXT');
    // Import the old priority flag exactly once, including archived and
    // trashed notes. Clearing a reaction must survive the next open.
    if (!db
        .select('PRAGMA table_info(notes)')
        .any((r) => r['name'] == 'emoji')) {
      db.together(() {
        final columns = db
            .select('PRAGMA table_info(notes)')
            .map((r) => r['name'])
            .toSet();
        if (columns.contains('emoji')) return;
        db.execute('ALTER TABLE notes ADD COLUMN emoji TEXT');
        if (columns.contains('is_urgent')) {
          db.execute(
            "UPDATE notes SET emoji = '🔥', is_urgent = 0 WHERE is_urgent = 1",
          );
        }
      });
    }
    // Local card decoration is backed up with the library, never synced.
    _addColumnIfMissing('notes', 'card_cover', 'TEXT');
    _addColumnIfMissing('notes', 'sort_order', 'INTEGER');
    // Put to one side, off the home timeline: when, and until when (null =
    // until brought back). Local only, like pinned_at.
    _addColumnIfMissing('notes', 'set_aside_at', 'TEXT');
    _addColumnIfMissing('notes', 'set_aside_until', 'TEXT');

    // Written now, surfacing at its own time. The note row stays — in the
    // library, in every backup, in everything sync carries — and this column
    // is the one thing that hides it until its moment. Local only, like
    // set_aside: which views hide it is this device's business (the queries
    // guard on it), and its arrival is a plain edit that travels by itself.
    // Before this column, taking a note out of the library meant deleting
    // its row outright, and a row deleted without a tombstone is a row the
    // next sync pull happily puts back — the note stopped waiting the moment
    // any sync ran.
    _addColumnIfMissing('notes', 'scheduled_until', 'TEXT');

    // An optional headline, on any note. Deliberately not asked for at
    // capture — see `Note.title`.
    _addColumnIfMissing('notes', 'title', 'TEXT');
    // A link note's own description, read off the page it points at. The
    // machine-derived text field for links, the way transcript_text is for
    // voice and ocr_text is for photos.
    _addColumnIfMissing('notes', 'link_excerpt', 'TEXT');

    _dropLegacyTypeCheck();

    // Created after [_dropLegacyTypeCheck] on purpose — see the note above.
    // The outbox is scanned on every sync cycle and after every write; the
    // reminder rebuild walks due_at.
    db.execute(
      'CREATE INDEX IF NOT EXISTS idx_notes_sync_state ON notes(sync_state);',
    );
    db.execute('CREATE INDEX IF NOT EXISTS idx_notes_due_at ON notes(due_at);');
    db.execute('''
CREATE INDEX IF NOT EXISTS idx_notes_plan_repeat ON notes(due_at)
WHERE deleted_at IS NULL AND scheduled_until IS NULL
  AND due_repeat IN ('daily', 'weekly');
''');
    db.execute('''
CREATE INDEX IF NOT EXISTS idx_notes_archive_return ON notes(set_aside_until)
WHERE deleted_at IS NULL AND set_aside_at IS NOT NULL
  AND set_aside_until IS NOT NULL;
''');
    db.execute('''
CREATE INDEX IF NOT EXISTS idx_notes_set_aside
ON notes(set_aside_until, set_aside_at DESC)
WHERE deleted_at IS NULL AND set_aside_at IS NOT NULL;
''');
    db.execute('''
CREATE INDEX IF NOT EXISTS idx_notes_scheduled ON notes(scheduled_until)
WHERE deleted_at IS NULL AND scheduled_until IS NOT NULL;
''');
    // The brief reads both a seven-day range and a bounded newest slice.
    // The timeline index puts pins before time and cannot serve this order.
    db.execute('''
CREATE INDEX IF NOT EXISTS idx_notes_recent ON notes(
  deleted_at, updated_at DESC, (pinned_at IS NOT NULL),
  substr(replace(pinned_at, 'Z', '000000'), 1, 26)
);
''');
    // The timeline's own order (PERF-05): live notes, pinned first, then the
    // most recently changed. Without it every timeline read — after every
    // capture, edit, pin and note close — scanned all live rows and sorted
    // them, which at 50,000 notes is the read the next capture queued behind.
    // `deleted_at` leads so the `IS NULL` filter is the index's own prefix;
    // read backwards, the rest is exactly the ORDER BY, rowid tie-break
    // included, and the LIMIT stops after one page.
    const timelineIndex =
        'CREATE INDEX IF NOT EXISTS idx_notes_timeline ON notes('
        "deleted_at, (pinned_at IS NOT NULL), "
        "substr(replace(pinned_at, 'Z', '000000'), 1, 26), "
        "substr(replace(updated_at, 'Z', '000000'), 1, 26));";
    final previousTimelineIndex = db.select(
      "SELECT sql FROM sqlite_master WHERE name = 'idx_notes_timeline'",
    );
    if (previousTimelineIndex.isNotEmpty &&
        !(previousTimelineIndex.first['sql']! as String).contains(
          'substr(replace(updated_at,',
        )) {
      // Match both padded timestamps without adding a sort to each
      // timeline page. Rebuild the old index once, atomically.
      db.together(() {
        db.execute('DROP INDEX idx_notes_timeline');
        db.execute(timelineIndex);
      });
    } else {
      db.execute(timelineIndex);
    }

    // The tag-usage count and the untagged filter (PERF-08): both join every
    // note_tags row to its note to ask three flag questions — deleted, and
    // the two set-aside columns. The join went through the notes primary
    // key, which reads the whole note row, content and transcripts
    // included, once per tagged note; at 20,000 notes the query the timeline
    // runs after every delivery was 43 ms of full-row reads. This index
    // covers the join by `id` — the entry holds exactly those flags — so
    // the probe is a narrow index seek and the row is never read.
    //
    // Entries change only when a note is written, deleted, restored or set
    // aside — the writes that already maintain this table's other indexes —
    // and an ordinary content edit leaves every indexed value untouched,
    // so the index is not rewritten for one.
    //
    // Re-created (dropped first) rather than merely created-if-missing so the
    // waiting flag joins the flags it already carried: every home query now
    // asks `scheduled_until` too, and a covering index that stops one flag
    // short puts the full-row read it exists to avoid right back. `created_at`
    // joins them for the same reason: a per-membership probe that asks when
    // the note was written (`threads.list()`'s last-activity arm, below) reads
    // it from the entry instead of from the row. An existing library pays one
    // index rebuild on upgrade; a new one builds it this shape from the start.
    // Only when the index is the old shape: this runs at every open, and an
    // unconditional drop rebuilt it on every launch.
    final homeIndex = db.select('PRAGMA index_info(idx_notes_home)');
    if (homeIndex.isNotEmpty &&
        (!homeIndex.any((c) => c['name'] == 'scheduled_until') ||
            !homeIndex.any((c) => c['name'] == 'created_at'))) {
      db.execute('DROP INDEX idx_notes_home;');
    }
    db.execute(
      'CREATE INDEX IF NOT EXISTS idx_notes_home ON notes('
      'id, deleted_at, set_aside_at, set_aside_until, scheduled_until, '
      'created_at);',
    );

    // The shelves of an arranged home are counted over the whole library,
    // after every delivery (2.7.0) — and both of the counting arms walked
    // every live row to read its `type`: the planner served the flags from
    // `idx_notes_timeline`, but the kind itself lives only in the row, so a
    // 50,000-note library spent ~50 ms of row reads on each capture, edit
    // and delete for a home arranged by kind or tag. `created_at` above is
    // what asks for this shape: `threads.list()`'s last-activity arm probes
    // `notes` per membership, and an entry that stops at the flags forces
    // the full-row read this index exists to avoid — see the `last_activity`
    // subquery in `thread_repository.dart` for the measured cost.
    //
    // Here the leading pair is the pair every shelf count filters on, and
    // `type` follows it so the GROUP BY walks the index in kind order rather
    // than sorting; the rest are the flags the count asks, so the scan reads
    // index entries only and no row is touched. Maintained on the same
    // writes as the home index above, and left alone by an ordinary content
    // edit.
    db.execute(
      'CREATE INDEX IF NOT EXISTS idx_notes_shelves ON notes('
      'deleted_at, type, pinned_at, set_aside_at, set_aside_until, '
      'scheduled_until);',
    );

    // Media pointers: a note that carries a file names it twice, `media_hash`
    // for its content and `media_uri` for where the bytes are. Both were
    // unindexed, so every consumer of them walked the whole `notes` table:
    // the sync cycle's proactive upload pass once every fifteen minutes, the
    // per-hash local paths when the server asks for media, and — the worst
    // of them — the purge's "is this file still referenced?" probe, once per
    // purged file, which made emptying a trash of two hundred media notes
    // two hundred whole-library scans on the worker's chain.
    //
    // Partial indexes, holding only the rows that have the pointer at all:
    // a library without media pays nothing for them, and one with media
    // keeps each of the three reads a seek into a few thousand entries
    // instead of a scan over every note. Written with `IF NOT EXISTS`, so an
    // existing library builds each once, on the first open after the upgrade.
    db.execute(
      'CREATE INDEX IF NOT EXISTS idx_notes_media_uri ON notes(media_uri) '
      'WHERE media_uri IS NOT NULL;',
    );
    db.execute(
      'CREATE INDEX IF NOT EXISTS idx_notes_media_hash ON notes(media_hash) '
      'WHERE media_hash IS NOT NULL;',
    );

    // Tags get the outbox notes have always had.
    //
    // Without it the client cannot tell which tags are dirty, so it pushed the
    // whole tag table on every sync — and every one of those upserts minted a
    // new server sequence, which put all of them above every other device's
    // cursor and made each sync broadcast the entire tag table to every peer.
    // Existing rows default to 'pending' so the first sync after this upgrade
    // reconciles them once, and then stops.
    _addColumnIfMissing(
      'tags',
      'sync_state',
      "TEXT NOT NULL DEFAULT 'pending'",
    );

    // Media hashes this library believes the server holds the bytes for
    // (media-store.ts, ADR-019). One row per hash, written after a successful
    // upload or download, so a synced photo is not re-sent on every cycle.
    // New, so a plain IF NOT EXISTS reaches every existing library without a
    // schema-version bump: an older build simply ignores the extra table.
    //
    // It is a cache, not a truth: the server's own push response says which
    // hashes it still lacks, and that outranks whatever is stored here.
    db.execute('''
CREATE TABLE IF NOT EXISTS synced_media (
  media_hash TEXT PRIMARY KEY NOT NULL,
  held_since TEXT NOT NULL
)
''');

    // Capture receipts have no FK to their note (a receipt must survive its
    // note leaving, so a capture's promise cannot be broken by the note's
    // own deletion), which also means nothing cascades for them. The purge
    // paths take the rows explicitly now, and this index is what keeps that
    // delete and `releaseWaiting`'s a lookup rather than a table scan.
    // New index, so a plain IF NOT EXISTS reaches every existing library
    // without a schema-version bump.
    db.execute(
      'CREATE INDEX IF NOT EXISTS idx_capture_receipts_note_id '
      'ON capture_receipts(note_id);',
    );

    db.execute('''
CREATE TABLE IF NOT EXISTS note_embeddings (
  note_id TEXT PRIMARY KEY NOT NULL REFERENCES notes(id) ON DELETE CASCADE,
  dims INTEGER NOT NULL,
  values_json TEXT NOT NULL,
  updated_at TEXT NOT NULL
);
''');
    // W2.1: the vectors as BLOBs — unit-length float32 and an int8 copy with
    // its scale; see `VectorCodec`. `values_json` stays for older databases
    // and is emptied as each row is re-encoded.
    _addColumnIfMissing('note_embeddings', 'vec', 'BLOB');
    _addColumnIfMissing('note_embeddings', 'q8', 'BLOB');
    _addColumnIfMissing('note_embeddings', 'scale', 'REAL NOT NULL DEFAULT 0');
    // What tells the in-memory index that another connection changed the
    // vectors: a count and the newest write, which this makes a lookup.
    db.execute(
      'CREATE INDEX IF NOT EXISTS idx_note_embeddings_updated '
      'ON note_embeddings(updated_at);',
    );
    _reencodeEmbeddings();

    // The recurring obligations — the insurance, the rent, the tablet every
    // eight hours. Deliberately a table of their own rather than notes with a
    // repeating reminder: see `NexCommitment` in packages/core for the three
    // reasons, of which the load-bearing one is that they do not belong on
    // the timeline.
    //
    // In the database rather than in preferences, and the deciding fact is
    // the backup: `NexBackupArchive` copies `nex.sqlite` and the media, and
    // nothing else. Somebody's list of standing obligations is their data,
    // not a setting, and losing it on a restore would be losing data.
    //
    // Shaped like `notes` where it can be (id, timestamps, soft-delete,
    // device_id, rev) so it can ride the same sync machinery later without a
    // schema redesign — the same reasoning `memory_records` below follows.
    db.execute('''
CREATE TABLE IF NOT EXISTS commitments (
  id TEXT PRIMARY KEY NOT NULL,
  title TEXT NOT NULL,
  cadence TEXT NOT NULL,
  every INTEGER NOT NULL,
  due_at TEXT NOT NULL,
  lead_seconds INTEGER,
  window_start INTEGER,
  window_end INTEGER,
  last_met_at TEXT,
  met_today INTEGER NOT NULL DEFAULT 0,
  met_today_on TEXT,
  paused INTEGER NOT NULL DEFAULT 0,
  notify INTEGER NOT NULL DEFAULT 1,
  created_at TEXT NOT NULL,
  updated_at TEXT NOT NULL,
  deleted_at TEXT,
  device_id TEXT NOT NULL DEFAULT '',
  rev INTEGER NOT NULL DEFAULT 1
);
''');
    // The one query this table is ever asked: what is live, soonest first.
    db.execute(
      'CREATE INDEX IF NOT EXISTS idx_commitments_due '
      'ON commitments(deleted_at, due_at);',
    );

    // Whether a standing obligation rings when it falls due. Added after the
    // table shipped, so the `IF NOT EXISTS` above will not put it on a
    // database that already has one — every commitment created in 1.11.0
    // lives in exactly such a database. Defaulting to 1 means those start
    // notifying, which is what somebody who set up a recurring reminder was
    // expecting in the first place. After the CREATE, not before it: on a
    // fresh database there would otherwise be no table to alter.
    _addColumnIfMissing('commitments', 'notify', 'INTEGER NOT NULL DEFAULT 1');
    _addColumnIfMissing(
      'commitments',
      'details_json',
      "TEXT NOT NULL DEFAULT '{}'",
    );

    // Threads (W5.3): named views over notes about the same thing. The
    // membership table points at notes, and a note that is purged takes its
    // memberships with it; a thread that is deleted is only marked, like a
    // commitment, so the rows keep the shape the sync machinery expects.
    // Nothing about a note changes when it joins or leaves a thread.
    db.execute('''
CREATE TABLE IF NOT EXISTS threads (
  id TEXT PRIMARY KEY NOT NULL,
  name TEXT NOT NULL,
  created_at TEXT NOT NULL,
  updated_at TEXT NOT NULL,
  deleted_at TEXT,
  device_id TEXT NOT NULL DEFAULT '',
  rev INTEGER NOT NULL DEFAULT 1
);
''');
    db.execute('''
CREATE TABLE IF NOT EXISTS note_threads (
  note_id TEXT NOT NULL REFERENCES notes(id) ON DELETE CASCADE,
  thread_id TEXT NOT NULL REFERENCES threads(id) ON DELETE CASCADE,
  added_at TEXT NOT NULL,
  PRIMARY KEY (note_id, thread_id)
);
''');
    db.execute(
      'CREATE INDEX IF NOT EXISTS idx_note_threads_thread '
      'ON note_threads(thread_id);',
    );

    // Notes written now and delivered later ("schedule" on the capture
    // sheet's send button). Kept out of `notes` on purpose: a row there is
    // seen by the timeline, search, widgets, the assistant, summaries and
    // every count — forty-odd queries, each of which would have to learn to
    // skip it, and the one that forgot would show the note early. Here it is
    // invisible by construction until [ScheduledNoteRepository.releaseDue]
    // moves it across. Part of the database file, so backups carry it.
    db.execute('''
CREATE TABLE IF NOT EXISTS scheduled_notes (
  id TEXT PRIMARY KEY NOT NULL,
  content TEXT NOT NULL,
  release_at TEXT NOT NULL,
  written_at TEXT NOT NULL,
  -- Everything about the note except its words and its reminder: a title,
  -- derived text, urgency, and the tags it was filed under. They used to be
  -- dropped when the note was taken out of the library, so it came back as
  -- a bare body with no sign that anything else had ever been set.
  metadata TEXT NOT NULL DEFAULT '{}',
  tag_ids TEXT NOT NULL DEFAULT '[]'
);
''');
    // Databases created before the two columns above: added in place, with
    // defaults, so a note already waiting keeps waiting and arrives as it
    // did before.
    _addColumnIfMissing(
      'scheduled_notes',
      'metadata',
      "TEXT NOT NULL DEFAULT '{}'",
    );
    _addColumnIfMissing(
      'scheduled_notes',
      'tag_ids',
      "TEXT NOT NULL DEFAULT '[]'",
    );
    db.execute(
      'CREATE INDEX IF NOT EXISTS idx_scheduled_notes_release '
      'ON scheduled_notes(release_at);',
    );

    // «Cycle», the menstrual cycle assistant. Its own tables, joined to
    // nothing: no note, search entry, embedding or widget ever reads them,
    // and the assistant only does if the person turns that on. Days are
    // `yyyy-MM-dd` calendar dates, not instants (see CycleDate).
    db.execute('''
CREATE TABLE IF NOT EXISTS cycle_periods (
  id TEXT PRIMARY KEY NOT NULL,
  start_day TEXT NOT NULL,
  end_day TEXT
);
''');
    db.execute(
      'CREATE INDEX IF NOT EXISTS idx_cycle_periods_start '
      'ON cycle_periods(start_day);',
    );
    db.execute('''
CREATE TABLE IF NOT EXISTS cycle_days (
  day TEXT PRIMARY KEY NOT NULL,
  flow TEXT,
  symptoms TEXT,
  mood TEXT,
  energy INTEGER,
  pain_relief INTEGER NOT NULL DEFAULT 0,
  intimacy INTEGER NOT NULL DEFAULT 0,
  pill INTEGER NOT NULL DEFAULT 0,
  note TEXT
);
''');
    // Fertility signs, added with «Cycle»'s trying-to-conceive mode.
    _addColumnIfMissing('cycle_days', 'temperature', 'REAL');
    _addColumnIfMissing('cycle_days', 'ovulation_test', 'TEXT');
    _addColumnIfMissing('cycle_days', 'mucus', 'TEXT');

    // Attachments (docs/14-attachments.md): the files a note carries after
    // its own. Created empty — no existing row is rewritten and no file
    // moves, so an older build reading this library still sees each note's
    // own file exactly where it was. Position 0 is the note's own file, on
    // the note; this table starts at 1. Shaped for sync like threads and
    // commitments, for when files join sync.
    db.execute('''
CREATE TABLE IF NOT EXISTS note_attachments (
  id TEXT PRIMARY KEY NOT NULL,
  note_id TEXT NOT NULL REFERENCES notes(id) ON DELETE CASCADE,
  position INTEGER NOT NULL,
  kind TEXT NOT NULL,
  media_uri TEXT NOT NULL,
  media_hash TEXT NOT NULL,
  name TEXT,
  mime_type TEXT,
  duration_ms INTEGER,
  caption TEXT,
  ocr_text TEXT,
  transcript_text TEXT,
  created_at TEXT NOT NULL,
  updated_at TEXT NOT NULL,
  deleted_at TEXT,
  device_id TEXT NOT NULL,
  rev INTEGER NOT NULL,
  sync_state TEXT NOT NULL DEFAULT 'pending'
);
''');
    db.execute(
      'CREATE INDEX IF NOT EXISTS idx_attachments_note '
      'ON note_attachments(note_id, position);',
    );
    db.execute(
      'CREATE INDEX IF NOT EXISTS idx_attachments_media '
      'ON note_attachments(media_uri);',
    );

    // Modules (ADR-040, docs/17-modules.md): one table every module after
    // «Cycle» keeps its records in, as JSON, so a new module never needs a
    // migration. Like Cycle's, joined to nothing — no search, embedding,
    // widget or assistant reads it — and carried by backups with the rest of
    // the file.
    db.execute('''
CREATE TABLE IF NOT EXISTS module_records (
  module TEXT NOT NULL,
  kind TEXT NOT NULL,
  id TEXT NOT NULL,
  body TEXT NOT NULL,
  updated_at TEXT NOT NULL,
  PRIMARY KEY (module, kind, id)
);
''');
    db.execute(
      'CREATE INDEX IF NOT EXISTS idx_module_records_recent '
      'ON module_records(module, kind, updated_at);',
    );

    // Records one-off data migrations, so a seed that the user has since
    // edited or deleted is never quietly put back.
    db.execute('''
CREATE TABLE IF NOT EXISTS nex_meta (
  key TEXT PRIMARY KEY NOT NULL,
  value TEXT NOT NULL
);
''');

    // Local memory/profile store (09-ai.md — Phase 2, ADR-029). Shaped like
    // `notes` (id, timestamps, device_id, rev, soft-delete — ADR-006) so it
    // can ride the same sync machinery later without a schema redesign.
    db.execute('''
CREATE TABLE IF NOT EXISTS memory_records (
  id TEXT PRIMARY KEY NOT NULL,
  kind TEXT NOT NULL,
  key TEXT,
  value_text TEXT NOT NULL,
  source TEXT NOT NULL,
  confidence REAL,
  created_at TEXT NOT NULL,
  updated_at TEXT NOT NULL,
  deleted_at TEXT,
  device_id TEXT NOT NULL,
  rev INTEGER NOT NULL
);
''');
    db.execute(
      'CREATE INDEX IF NOT EXISTS idx_memory_records_kind ON memory_records(kind);',
    );

    _seedStarterTags();
    _foldSearchIndex();
    _alignFtsRowids();
    if (stamped < 4) _migrateVideoNotes();
  }

  void _migrateVideoNotes() {
    db.beginImmediate();
    try {
      for (final row in db.select(
        "SELECT id, content, media_uri, mime_type FROM notes WHERE type = 'file'",
      )) {
        final type = NoteType.forFile(
          path: row['media_uri'] as String?,
          originalFilename: row['content'] as String?,
          mimeType: row['mime_type'] as String?,
        );
        if (type == NoteType.video) {
          db.execute("UPDATE notes SET type = 'video' WHERE id = ?", [
            row['id'],
          ]);
        }
      }
      db.execute('PRAGMA user_version = 4');
      db.execute('COMMIT');
    } catch (_) {
      db.rollbackQuietly();
      rethrow;
    }
  }

  /// Rewrites the search index in folded form, once (1.92.2).
  ///
  /// Writers index [nexSearchIndexText] from 1.92.2 on, and queries are
  /// folded to match it. A library indexed before that still holds rows in
  /// their original spelling, which a folded query would no longer match, so
  /// those rows are folded in place, in one transaction, with the fold
  /// registered as an SQL function for the one statement.
  void _foldSearchIndex() {
    final done = db.select(
      "SELECT value FROM nex_meta WHERE key = 'search_index_folded'",
    );
    if (done.isNotEmpty) return;
    db.createFunction(
      functionName: 'nex_search_fold',
      argumentCount: const AllowedArgumentCount(1),
      deterministic: true,
      function: (args) {
        final value = args[0];
        return value is String ? nexSearchIndexText(value) : value;
      },
    );
    db.beginImmediate();
    try {
      db.execute('UPDATE notes_fts SET content = nex_search_fold(content)');
      db.execute(
        "INSERT OR REPLACE INTO nex_meta (key, value) "
        "VALUES ('search_index_folded', ?)",
        [DateTime.now().toUtc().toIso8601String()],
      );
      db.execute('COMMIT');
    } catch (_) {
      db.rollbackQuietly();
      rethrow;
    }
  }

  /// For a single search during a bulk rebuild. Same tokenization and
  /// BM25 statistics, with no stored bodies or auxiliary prefix indexes.
  static String get queryIndexSql =>
      _ftsTable('temp.notes_fts', '\u200C', temporary: true);

  /// The FTS5 shape every `notes_fts` in this app takes — same options for
  /// the original table and for the rebuilt copies the migrations below
  /// swap in under it.
  static String _ftsTable(String name, String zwnj, {bool temporary = false}) =>
      '''
CREATE VIRTUAL TABLE IF NOT EXISTS $name USING fts5(
  note_id UNINDEXED,
  content,
  tokenize = "unicode61 remove_diacritics 2 separators ' $zwnj'",
  ${temporary ? "content = ''" : "prefix = '1 2 3'"}
);
''';

  /// Re-keys the search index onto the notes table's own rowids, once
  /// (2.6.19).
  ///
  /// `note_id` is UNINDEXED in `notes_fts`, so three things that name a
  /// note's row — removing it before writing another one, and the startup
  /// repair's two membership questions — had to scan the whole index and
  /// read each row to find the one they meant. That is linear in the
  /// library on every capture, edit, reindex and delete (4.4 ms at 20,000
  /// notes on a desktop-class core; proportionally more on a phone, and
  /// 10 ms+ at 50,000), and again at every open.
  ///
  /// An FTS5 table's own rowid is its *docid*, which the index keeps a
  /// B-tree on. From here on a note's search row carries the note's
  /// `notes.rowid`: writers delete by it in one lookup, and the repair's
  /// membership questions are answered in docids without reading the
  /// indexed words at all.
  ///
  /// Re-keyed from the index's own content, never recomputed from the
  /// notes — the words are already folded and correct; only the key
  /// changes, so a 50,000-row index re-keys in one pass rather than the
  /// ~100 seconds re-deriving every note's text would take. A search row
  /// whose note is gone is dropped here (the repair pass below would drop
  /// it anyway); a note without a search row keeps having none.
  ///
  /// `notes.rowid` is stable for the life of this schema: assigned at
  /// INSERT, rewritten by nothing. No in-place VACUUM — backups copy out
  /// with `VACUUM INTO`, restores replace the file whole — and the one
  /// table rebuild ([_dropLegacyTypeCheck]) happens earlier in this same
  /// migration, before the index is re-derived by the repository's repair
  /// pass. A mid-migration crash leaves the old table untouched: the swap
  /// below is one transaction, and the marker is written inside it.
  void _alignFtsRowids() {
    final done = db.select(
      "SELECT value FROM nex_meta WHERE key = 'fts_rowid_aligned'",
    );
    if (done.isNotEmpty) return;
    final zwnj = String.fromCharCode(0x200C);
    db.beginImmediate();
    try {
      db.execute('DROP TABLE IF EXISTS notes_fts_realigned');
      db.execute(_ftsTable('notes_fts_realigned', zwnj));
      db.execute('''
INSERT INTO notes_fts_realigned (rowid, note_id, content)
SELECT n.rowid, f.note_id, f.content
FROM notes_fts f INNER JOIN notes n ON n.id = f.note_id
''');
      db.execute('DROP TABLE notes_fts');
      db.execute('ALTER TABLE notes_fts_realigned RENAME TO notes_fts');
      db.execute(
        "INSERT OR REPLACE INTO nex_meta (key, value) "
        "VALUES ('fts_rowid_aligned', ?)",
        [DateTime.now().toUtc().toIso8601String()],
      );
      // Stamp inside the same transaction as the re-key. If the app is
      // interrupted, an older APK must never see a re-keyed FTS index
      // still labelled schema 2.
      final stamped =
          db.select('PRAGMA user_version').first.values.first as int;
      if (stamped < 3) db.execute('PRAGMA user_version = 3');
      db.execute('COMMIT');
    } catch (_) {
      db.rollbackQuietly();
      rethrow;
    }
  }

  /// Puts the starter tags in the tag table, once.
  ///
  /// They used to be a hardcoded list the add-tag dialog offered and nothing
  /// else knew about: they could not be renamed, recoloured or deleted, and
  /// they were not the user's own tags. As real rows they are ordinary tags
  /// from the first launch onwards.
  void _seedStarterTags() {
    final done = db.select(
      "SELECT value FROM nex_meta WHERE key = 'starter_tags_seeded'",
    );
    if (done.isNotEmpty) return;
    final now = DateTime.now().toUtc().toIso8601String();
    for (final name in suggestedStarterTags) {
      db.execute(
        'INSERT OR IGNORE INTO tags (id, name, color, created_at) '
        'VALUES (?, ?, NULL, ?)',
        // A name-derived id, so two devices seeding the same starters agree on
        // one row rather than syncing into a duplicate.
        [stableUuidV5(name), name, now],
      );
    }
    db.execute(
      "INSERT OR REPLACE INTO nex_meta (key, value) VALUES ('starter_tags_seeded', ?)",
      [now],
    );
  }

  /// Rebuilds `notes` once, to shed the `CHECK (type IN (...))` that v1's
  /// schema pinned to the four types it happened to ship with.
  ///
  /// SQLite cannot drop a constraint in place, and `CREATE TABLE IF NOT
  /// EXISTS` does not touch a table that already exists — so on every database
  /// created before this, inserting a checklist or a link would fail the
  /// constraint no matter what the Dart side believed. This is the documented
  /// twelve-step table rebuild, narrowed to what actually applies here.
  ///
  /// It runs at most once: the marker is the constraint itself, so a database
  /// that has already been through it (or was created after) is left alone.
  void _dropLegacyTypeCheck() {
    final schema = db.select(
      "SELECT sql FROM sqlite_master WHERE type = 'table' AND name = 'notes'",
    );
    if (schema.isEmpty) return;
    final sql = schema.first['sql'] as String? ?? '';
    if (!sql.contains('CHECK (type IN')) return;

    // Every column the table has right now, in its own order — including the
    // ones added by _addColumnIfMissing above, which is why this runs last.
    final columns = [
      for (final row in db.select('PRAGMA table_info(notes)'))
        row['name']! as String,
    ];
    final columnList = columns.join(', ');

    // Foreign keys off for the swap: note_tags points at notes(id), and the
    // rows have to survive the table being dropped out from under them.
    db.execute('PRAGMA foreign_keys = OFF;');
    db.beginImmediate();
    try {
      db.execute('''
CREATE TABLE notes_rebuilt (
  id TEXT PRIMARY KEY NOT NULL,
  type TEXT NOT NULL,
  content TEXT,
  media_uri TEXT,
  media_hash TEXT,
  duration_ms INTEGER,
  created_at TEXT NOT NULL,
  updated_at TEXT NOT NULL,
  deleted_at TEXT,
  device_id TEXT NOT NULL,
  rev INTEGER NOT NULL,
  sync_state TEXT NOT NULL CHECK (sync_state IN ('pending', 'synced', 'conflict')),
  transcript_text TEXT,
  ocr_text TEXT,
  summary_text TEXT,
  caption TEXT,
  mime_type TEXT,
  -- Every column `_addColumnIfMissing` adds above has to appear here too:
  -- the copy below is generated from the *live* table's columns, so a column
  -- added to notes and forgotten here makes the rebuild fail on exactly the
  -- databases it exists to migrate.
  due_at TEXT,
  due_repeat TEXT,
  reminder_acked_at TEXT,
  due_clears INTEGER,
  pinned_at TEXT,
  emoji TEXT,
  card_cover TEXT,
  is_urgent INTEGER NOT NULL DEFAULT 0,
  set_aside_at TEXT,
  set_aside_until TEXT,
  scheduled_until TEXT,
  sort_order INTEGER,
  title TEXT,
  link_excerpt TEXT
);
''');
      db.execute(
        'INSERT INTO notes_rebuilt ($columnList) SELECT $columnList FROM notes',
      );
      db.execute('DROP TABLE notes;');
      db.execute('ALTER TABLE notes_rebuilt RENAME TO notes;');
      db.execute(
        'CREATE INDEX IF NOT EXISTS idx_notes_created_at ON notes(created_at DESC);',
      );
      db.execute(
        'CREATE INDEX IF NOT EXISTS idx_notes_deleted_at ON notes(deleted_at);',
      );
      db.execute('COMMIT;');
    } catch (_) {
      db.rollbackQuietly();
      rethrow;
    } finally {
      db.execute('PRAGMA foreign_keys = ON;');
    }
  }

  /// Moves vectors stored as JSON text into the BLOB columns, a batch per
  /// transaction so a large library never holds the write lock for long, and
  /// resumable: a run cut short leaves the rest for the next open.
  void _reencodeEmbeddings() {
    while (true) {
      final rows = db.select(
        "SELECT note_id, values_json FROM note_embeddings "
        "WHERE vec IS NULL AND values_json != '' LIMIT 200",
      );
      if (rows.isEmpty) return;
      db.beginImmediate();
      try {
        for (final row in rows) {
          final values = _parseJsonVector(row['values_json']! as String);
          final encoded = VectorCodec.encode(values);
          db.execute(
            "UPDATE note_embeddings SET vec = ?, q8 = ?, scale = ?, "
            "values_json = '' WHERE note_id = ?",
            [
              encoded?.vec ?? Uint8List(0),
              encoded?.q8 ?? Uint8List(0),
              encoded?.scale ?? 0.0,
              row['note_id'],
            ],
          );
        }
        db.execute('COMMIT');
      } catch (_) {
        db.rollbackQuietly();
        rethrow;
      }
    }
  }

  static List<double> _parseJsonVector(String json) {
    final trimmed = json.trim();
    if (!trimmed.startsWith('[') || !trimmed.endsWith(']')) return const [];
    final inner = trimmed.substring(1, trimmed.length - 1).trim();
    if (inner.isEmpty) return const [];
    return [for (final part in inner.split(',')) ?double.tryParse(part.trim())];
  }

  void _addColumnIfMissing(String table, String column, String type) {
    final rows = db.select('PRAGMA table_info($table)');
    final exists = rows.any((r) => r['name'] == column);
    if (!exists) {
      db.execute('ALTER TABLE $table ADD COLUMN $column $type');
    }
  }

  /* ---------------------------------------------------- prepared statements */

  /// Prepared statements, kept by their SQL text.
  ///
  /// `db.select` and `db.execute` prepare, run and finalise on every call:
  /// correct, and it throws away the parse-and-plan work a hot query does
  /// identically every time. The timeline read, its tag and attachment
  /// joins, the FTS upsert behind every note write, and the tag list are
  /// each one of a small fixed set of statements, run over and over. They
  /// go through [selectCached] and [executeCached] instead; everything else
  /// keeps the one-shot path — including the queries this library builds
  /// with a varying `IN (…)` arity, which would make an unbounded set of
  /// distinct SQL texts if cached blindly. The bound below is the guard:
  /// past it the cache is emptied rather than grown, so even a misuse
  /// cannot turn it into a leak.
  ///
  /// Statements are tied to this connection's handle: they are disposed
  /// with it in [close], and SQLite re-prepares a surviving statement on
  /// its own when the schema changes under it (`sqlite3_prepare_v2`
  /// semantics), which is why a migration is not a cache flush.
  final _statements = <String, PreparedStatement>{};
  static const _statementCacheLimit = 128;

  /// The statement for [sql], prepared once and reset between runs.
  PreparedStatement _statement(String sql) {
    final cached = _statements[sql];
    if (cached != null) return cached;
    if (_statements.length >= _statementCacheLimit) {
      // Closed, not just dropped: a prepared statement holds a native
      // handle until the finalizer runs, and the cache's own contract
      // ([close] disposes "the statements") said so of the survivors only.
      // Evicted unclosed, they waited on GC to let go of their native
      // memory, and a misuse that churned the cache could outpace the
      // collector's willingness to free them.
      for (final statement in _statements.values) {
        try {
          statement.close();
        } catch (_) {
          // A statement SQLite already gave up on is not worth refusing
          // the new one over.
        }
      }
      _statements.clear();
    }
    return _statements[sql] = db.prepare(sql, persistent: true);
  }

  /// [select], through the statement cache — for SQL that is fixed text and
  /// run often. Parameters are bound per run; the rows a run returns are
  /// this run's alone (values are copied out before the statement resets),
  /// so two cached runs' results do not alias each other.
  ResultSet selectCached(String sql, [List<Object?> parameters = const []]) =>
      _statement(sql).select(parameters);

  /// [execute], through the statement cache — the write-side twin of
  /// [selectCached], for the fixed upserts and deletes behind note writes.
  void executeCached(String sql, [List<Object?> parameters = const []]) =>
      _statement(sql).execute(parameters);

  /// How many statements the cache holds — for tests of the bound itself.
  /// Nothing outside this package's own suite should read it.
  int get debugStatementCacheSize => _statements.length;

  void close() {
    for (final statement in _statements.values) {
      statement.close();
    }
    _statements.clear();
    db.close();
  }

  /// Copies this database file into [backupDir], keeping [backupRetention] newest.
  File createBackup(String backupDir) {
    if (path == ':memory:') {
      throw StateError('Cannot back up an in-memory database');
    }
    final dir = Directory(backupDir)..createSync(recursive: true);
    final stamp = DateTime.now().toUtc().toIso8601String().replaceAll(':', '-');
    final target = File(p.join(dir.path, 'nex-$stamp.sqlite'));
    // A checkpoint followed by a filesystem copy races another connection's
    // writes. SQLite produces one consistent snapshot, including WAL data.
    db.execute('VACUUM INTO ?', [target.path]);

    final existing =
        dir
            .listSync()
            .whereType<File>()
            .where((f) => f.path.endsWith('.sqlite'))
            .toList()
          ..sort((a, b) => b.path.compareTo(a.path));
    // The copy just written is always one of the kept ones. Without that, a
    // clock that moved backwards made it sort oldest and it was the first
    // thing its own retention pass deleted.
    final kept = {p.normalize(target.absolute.path)};
    for (final file in existing) {
      if (kept.length >= backupRetention) break;
      kept.add(p.normalize(file.absolute.path));
    }
    for (final stale in existing) {
      if (!kept.contains(p.normalize(stale.absolute.path))) {
        stale.deleteSync();
      }
    }
    return target;
  }

  /// Replaces this database file with [backupFile]. Caller must reopen afterward.
  ///
  /// ADR-026: validate the backup **before** touching the live database. A
  /// corrupt or missing backup must leave the live files untouched.
  static void restoreFromBackup({
    required String liveDbPath,
    required String backupFile,
  }) {
    final backup = File(backupFile);
    if (!backup.existsSync()) {
      throw StateError('Backup file does not exist: $backupFile');
    }
    if (backup.lengthSync() == 0) {
      throw StateError('Backup file is empty: $backupFile');
    }

    final live = File(liveDbPath);
    live.parent.createSync(recursive: true);

    // Copy to a sibling temp path first — never overwrite live until validated.
    final restoringPath = '$liveDbPath.restoring';
    final restoring = File(restoringPath);
    if (restoring.existsSync()) restoring.deleteSync();
    backup.copySync(restoringPath);

    try {
      prepareForRestore(restoringPath);
    } on NewerLibraryException {
      if (restoring.existsSync()) restoring.deleteSync();
      rethrow;
    } catch (e) {
      if (restoring.existsSync()) restoring.deleteSync();
      throw StateError(
        'Backup failed integrity check; live database left untouched: $e',
      );
    }

    // Validation passed — swap into place, as a transaction. The live file
    // and every sidecar that can carry state (`-journal` included: SQLite
    // would treat a stale one as hot for the file swapped in and roll old
    // pages back over it) are set aside rather than deleted, so that a
    // failure here — or the process dying — puts them back instead of
    // leaving no database at all. See [RestoreTransaction].
    final transaction = RestoreTransaction.begin(liveDbPath: liveDbPath);
    try {
      transaction.installDatabase(restoring);
      transaction.commit();
    } catch (_) {
      try {
        transaction.rollBack();
      } on Object {
        // The journal survives; the next [open] finishes the rollback.
      }
      rethrow;
    }
  }

  /// Throws unless [dbPath] is a database worth restoring.
  ///
  /// Exposed for [NexBackupArchive], which validates the copy it unpacked
  /// from a zip before letting it near the live files — the same check this
  /// class already made for a bare `.sqlite` backup, and there is no reason
  /// the newer format should get a weaker one.
  static void assertRestorable(String dbPath) {
    final file = File(dbPath);
    if (!file.existsSync()) throw StateError('Missing database: $dbPath');
    if (file.lengthSync() == 0) throw StateError('Empty database: $dbPath');
    try {
      _assertSqliteIntegrity(dbPath);
    } on NewerLibraryException {
      rethrow;
    } catch (e) {
      // One corruption failure type; a valid newer library stays typed. Opening a
      // file that is not a database at all throws SqliteException from deep
      // inside the driver, and a caller deciding whether to abort a restore
      // should not have to know that.
      throw StateError('Backup failed integrity check: $e');
    }
  }

  /// Upgrade only a staged copy and prove that this build can open it before
  /// replacing the current library. The original backup stays byte-for-byte intact.
  static void prepareForRestore(String stagedPath) {
    assertRestorable(stagedPath);
    NexDatabase? staged;
    try {
      staged = open(stagedPath);
      staged.db.execute('PRAGMA wal_checkpoint(TRUNCATE)');
    } on NewerLibraryException {
      rethrow;
    } catch (error) {
      throw StateError('Backup cannot be opened by this build: $error');
    } finally {
      staged?.close();
    }
  }

  /// Requires integrity and a supported schema on a read-only probe.
  static void _assertSqliteIntegrity(String dbPath) {
    Database? probe;
    try {
      probe = sqlite3.open(dbPath, mode: OpenMode.readOnly);
      final rows = probe.select('PRAGMA integrity_check;');
      if (rows.isEmpty) {
        throw StateError('integrity_check returned no rows');
      }
      final result = rows.first.values.first?.toString() ?? '';
      if (result != 'ok') {
        throw StateError('integrity_check: $result');
      }
      final version =
          probe.select('PRAGMA user_version').first.values.first as int;
      if (version > schemaVersion) {
        throw NewerLibraryException(version, schemaVersion);
      }
      // A healthy SQLite file is not necessarily a Nex library. These columns
      // have existed since v1; missing later columns are supplied by migrations.
      final columns = probe
          .select('PRAGMA table_info(notes)')
          .map((row) => row['name'])
          .toSet();
      if (!columns.containsAll(const {
        'id',
        'type',
        'content',
        'media_uri',
        'media_hash',
        'duration_ms',
        'created_at',
        'updated_at',
        'deleted_at',
        'device_id',
        'rev',
        'sync_state',
      })) {
        throw const FormatException('Not a supported Nex library');
      }
      for (final row in probe.select(
        'SELECT type, created_at, updated_at, deleted_at FROM notes',
      )) {
        NoteType.fromWire(row['type'] as String);
        for (final key in ['created_at', 'updated_at', 'deleted_at']) {
          if (row[key] != null) DateTime.parse(row[key] as String);
        }
      }
    } finally {
      probe?.close();
    }
  }
}

/// The library on disk was written by a newer Nex than this one.
///
/// The name is matched by the app's "could not open" screen, which then says
/// to install the newer version and does not offer to restore a backup over
/// a library that is fine.
class NewerLibraryException implements Exception {
  const NewerLibraryException(this.found, this.supported);

  final int found;
  final int supported;

  @override
  String toString() =>
      'NewerLibraryException: library layout $found, this build reads up to '
      '$supported';
}
