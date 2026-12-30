import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;

import 'package:nex_core/nex_core.dart';
import 'package:path/path.dart' as p;
import 'package:sqlite3/sqlite3.dart' show Database;

import '../schema/write_lock.dart';
import 'note_repository.dart';
import 'home_snapshot.dart';

typedef LibraryShelfCounts = ({
  int tags,
  int threads,
  int deleted,
  int aside,
  int scheduled,
});

/// Library maintenance: the trash view, the tag manager and the storage
/// breakdown.
///
/// This lived in apps/client as `PolishService` and reached straight into
/// `repo.db` to run raw SQL — on the UI isolate, which is what the database
/// worker exists to prevent. It is storage code, so it belongs in the storage
/// layer, and it is constructed inside the worker isolate alongside the
/// repository it drives.
///
/// Typed against [SqliteNoteRepository] rather than the [NoteRepository] port:
/// it needs the raw handle, which the port deliberately does not expose.
class LibraryMaintenance {
  LibraryMaintenance(this.repo, {this.mediaRoot});
  final SqliteNoteRepository repo;

  /// The directory attachment files live in. When set, purges unlink the
  /// files a purged note pointed at — a "delete forever" that left the
  /// recording on disk forever was neither a delete nor forever, and it was
  /// also a privacy hole: the row was gone, the bytes were not.
  ///
  /// Null (tests of the SQL behaviour only) keeps the old behaviour of rows
  /// without files.
  final String? mediaRoot;

  /// Shelf badges need counts, not hydrated note, tag or thread objects.
  LibraryShelfCounts shelfCounts() {
    final row = repo.db.select('''
SELECT (SELECT COUNT(*) FROM tags) AS tags,
       (SELECT COUNT(*) FROM threads WHERE deleted_at IS NULL) AS threads,
       (SELECT COUNT(*) FROM (SELECT 1 FROM notes WHERE deleted_at IS NOT NULL LIMIT 200)) AS deleted,
       (SELECT COUNT(*) FROM scheduled_notes) +
       (SELECT COUNT(*) FROM notes WHERE scheduled_until IS NOT NULL AND deleted_at IS NULL) AS scheduled
''').single;
    return (
      tags: row['tags'] as int,
      threads: row['threads'] as int,
      deleted: row['deleted'] as int,
      aside: repo.setAsideCount(),
      scheduled: row['scheduled'] as int,
    );
  }

  List<Note> deletedNotes({int limit = 200}) {
    final rows = repo.db.select(
      'SELECT notes.*, (SELECT COUNT(*) FROM note_attachments '
      'WHERE note_id = notes.id) AS attachment_count '
      'FROM notes WHERE deleted_at IS NOT NULL ORDER BY deleted_at DESC LIMIT ?',
      [limit],
    );
    final tags = repo.tagsForNotes([
      for (final row in rows) row['id'] as String,
    ]);
    return [
      for (final row in rows)
        Note.fromRow(row, tags: tags[row['id']] ?? const []),
    ];
  }

  int purgeDeletedBefore(
    DateTime cutoff, {
    bool syncConfigured = false,
    bool textOnly = false,
  }) {
    final iso = cutoff.toUtc().toIso8601String();
    final hasExpired = db.select(
      'SELECT 1 FROM notes WHERE deleted_at IS NOT NULL AND deleted_at < ? LIMIT 1',
      [iso],
    ).isNotEmpty;
    if (!hasExpired) return 0;
    final before =
        db.select(
              'SELECT COUNT(*) AS c FROM notes WHERE deleted_at IS NOT NULL AND deleted_at < ?',
              [iso],
            ).first['c']!
            as int;
    _purge(
      'n.deleted_at < ?',
      [iso],
      syncConfigured: syncConfigured,
      textOnly: textOnly,
    );
    return before;
  }

  /// Permanently removes one trashed note. Returns false when the note was
  /// already restored or still has a deletion to sync.
  bool purgeNote(
    String id, {
    bool syncConfigured = false,
    bool textOnly = false,
  }) =>
      _purge(
        'n.id = ?',
        [id],
        syncConfigured: syncConfigured,
        textOnly: textOnly,
      ) !=
      0;

  /// Empties the trash of notes eligible for permanent deletion.
  void purgeAllDeleted({bool syncConfigured = false, bool textOnly = false}) {
    _purge('1', const [], syncConfigured: syncConfigured, textOnly: textOnly);
  }

  // Keep unacknowledged deletions while a server is configured. A pull
  // could otherwise reinsert the server's copy after we lose the tombstone.
  int _purge(
    String predicate,
    List<Object?> args, {
    required bool syncConfigured,
    required bool textOnly,
  }) {
    final retainPending = textOnly
        ? " AND (n.sync_state = 'synced' OR NOT EXISTS (SELECT 1 FROM notes "
              'WHERE notes.id = n.id AND ${SqliteNoteRepository.plainSyncPredicate}))'
        : syncConfigured
        ? " AND n.sync_state = 'synced'"
        : '';
    final where = 'n.deleted_at IS NOT NULL AND ($predicate)$retainPending';
    final (count, uris) = db.together(() {
      final uris = _mediaUris(
        'SELECT n.media_uri FROM notes n WHERE $where '
        'UNION ALL SELECT a.media_uri FROM note_attachments a '
        'JOIN notes n ON n.id = a.note_id WHERE $where',
        [...args, ...args],
      );
      db.execute(
        'DELETE FROM notes_fts WHERE rowid IN '
        '(SELECT n.rowid FROM notes n WHERE $where)',
        args,
      );
      db.execute(
        'DELETE FROM capture_receipts WHERE note_id IN '
        '(SELECT n.id FROM notes n WHERE $where)',
        args,
      );
      // A soft delete (including a sync tombstone) keeps its folder. Only
      // remove links for rows this exact retention policy will really purge.
      for (final table in ['home_members', 'home_member_edits']) {
        if (db.select(
          "SELECT 1 FROM sqlite_master WHERE type='table' AND name=?",
          [table],
        ).isNotEmpty) {
          db.execute(
            'DELETE FROM $table WHERE note_id IN (SELECT n.id FROM notes n WHERE $where)',
            args,
          );
        }
      }
      db.execute('DELETE FROM notes AS n WHERE $where', args);
      return (db.updatedRows, uris);
    });
    _unlinkMedia(uris);
    return count;
  }

  List<String> _mediaUris(String sql, List<Object?> args) => db
      .select(sql, args)
      .map((row) => row['media_uri'] as String?)
      .whereType<String>()
      .toList();

  Database get db => repo.db;

  /// Deletes attachment files a purge just orphaned. Best-effort: a file
  /// that cannot be removed (a stuck handle, a transient EACCES) must not
  /// turn a finished purge into a thrown one — the row is already gone, and
  /// [sweepOrphanMedia] picks unreferenced strays up later.
  void _unlinkMedia(List<String> uris) {
    for (final uri in uris) {
      try {
        // Not if something else is still pointing at it. Two notes can share
        // one file — an import writes every attachment to `<root>/<basename>`,
        // so two archived notes whose photos were both called `photo.jpg`
        // land on one path — and deleting the purged note's copy took the
        // surviving note's picture with it. The row stayed, the bytes did
        // not.
        if (_stillReferenced(uri)) continue;
        final file = File(uri);
        if (_isInsideMediaRoot(uri) && file.existsSync()) file.deleteSync();
      } catch (_) {
        // Left for the sweep.
      }
    }
  }

  /// Whether any surviving note, or any live attachment, still points at
  /// [uri].
  ///
  /// Asked after the purge has deleted its own rows, so anything this finds
  /// belongs to a note that is still there.
  bool _stillReferenced(String uri) => repo.db.select(
    'SELECT 1 FROM notes WHERE media_uri = ? '
    'UNION ALL SELECT 1 FROM note_attachments '
    'WHERE media_uri = ? AND deleted_at IS NULL LIMIT 1',
    [uri, uri],
  ).isNotEmpty;

  /// A file is only ever deleted when it is inside [mediaRoot]. The path in
  /// a note row was written by this app, but purging is destructive enough
  /// that a corrupted or hand-edited row pointing somewhere else (a shared
  /// download, a camera directory) must fail to delete rather than succeed.
  bool _isInsideMediaRoot(String path) {
    final root = mediaRoot;
    if (root == null) return false;
    final canonical = p.normalize(path);
    final rootCanonical = p.normalize(root);
    return canonical == rootCanonical ||
        canonical.startsWith('$rootCanonical${p.separator}');
  }

  /// Removes media files no note references anymore.
  ///
  /// The safety net under the purge paths: a file whose unlink failed, one
  /// left behind by a capture whose insert failed, a pre-fix leftover from a
  /// purge that only deleted rows. Files younger than an hour are left alone
  /// so a capture mid-flight (file written first, row inserted second) can
  /// never be swept out from under its own note.
  ///
  /// The root and the explicitly owned recurring/ receipt folder only. All
  /// other subdirectories remain protected. This is the whole of the
  /// safety here rather than a detail of it. Every note's media is written
  /// flat into this directory — `photo-…`, `voice-…`, `media-…`, `keep-…` —
  /// so a file in a subdirectory was put there by something that is not a
  /// note, and this has no business forming an opinion about it.
  ///
  /// It swept recursively once, and the app keeps the user's profile picture
  /// in `profile/` under this root. No note references it, it was more than an
  /// hour old, and so it was deleted — silently, a day after the release that
  /// gave this method a caller. Whoever changes this back owes the next
  /// person an answer about that.
  ///
  /// Returns how many files were removed.
  int sweepOrphanMedia({
    String? mediaDir,
    Duration minAge = const Duration(hours: 1),
  }) {
    final root = mediaDir ?? mediaRoot;
    if (root == null) return 0;
    final dir = Directory(root);
    if (!dir.existsSync()) return 0;

    // A removed attachment's tombstone does not keep its file: the file is
    // what removing it asked to be rid of.
    final referenced = {
      for (final row in repo.db.select(
        'SELECT media_uri FROM notes WHERE media_uri IS NOT NULL '
        'UNION SELECT media_uri FROM note_attachments WHERE deleted_at IS NULL',
      ))
        p.normalize(row['media_uri']! as String),
    };

    // A notebook edit only unlinks the reference. Collect persisted owners
    // across every module and record kind before the aged-file sweep, including
    // archives, nested rows, drafts and older plain filename references.
    final rootEntities = dir.listSync(followLinks: false);
    final flatFiles = {
      for (final entity in rootEntities)
        if (entity is File) p.basename(entity.path),
    };
    final moduleFilename = RegExp(r'module-[A-Za-z0-9._-]+');
    void keepModuleMedia(Object? value) {
      if (value is String) {
        final filename = value.trim();
        if (flatFiles.contains(filename)) {
          referenced.add(p.normalize(p.join(root, filename)));
        }
        for (final match in moduleFilename.allMatches(value)) {
          final name = match[0]!;
          if (flatFiles.contains(name)) {
            referenced.add(p.normalize(p.join(root, name)));
          }
        }
      } else if (value is List) {
        value.forEach(keepModuleMedia);
      } else if (value is Map) {
        value.values.forEach(keepModuleMedia);
      }
    }

    for (final row in repo.db.select('SELECT body FROM module_records')) {
      final body = row['body'];
      if (body is! String) return 0;
      try {
        keepModuleMedia(jsonDecode(body));
      } on FormatException {
        // An unreadable owner is ambiguous. Keep the media for this pass.
        return 0;
      }
    }

    final cutoff = DateTime.now().subtract(minAge);
    var removed = 0;
    // Only the app-owned receipts folder is added; profile/ and every
    // other subdirectory retain the existing protection.
    final receipts = Directory(p.join(root, 'recurring'));
    final receiptReferences = <String>{};
    if (FileSystemEntity.typeSync(receipts.path, followLinks: false) ==
        FileSystemEntityType.directory) {
      for (final row in repo.db.select(
        'SELECT details_json FROM commitments WHERE deleted_at IS NULL',
      )) {
        try {
          final details =
              jsonDecode(row['details_json'] as String? ?? '{}') as Map;
          final paths = details['receipts'];
          if (paths != null &&
              (paths is! List || paths.any((path) => path is! String))) {
            throw const FormatException('Invalid receipt references');
          }
          if (paths is List) {
            for (final path in paths.whereType<String>()) {
              final absolute = p.normalize(p.join(root, path));
              if (p.isWithin(receipts.path, absolute)) {
                receiptReferences.add(absolute);
              }
            }
          }
        } catch (_) {
          // Unreadable references are ambiguous: never delete their files.
          return 0;
        }
      }
    }
    referenced.addAll(receiptReferences);
    final entities = [
      ...rootEntities,
      if (FileSystemEntity.typeSync(receipts.path, followLinks: false) ==
          FileSystemEntityType.directory)
        ...receipts.listSync(followLinks: false),
    ];
    for (final entity in entities) {
      if (entity is! File) continue;
      final normalized = p.normalize(entity.path);
      if (referenced.contains(normalized)) continue;
      // A voice memo the app died in the middle of: the next launch turns
      // it into a note, and until one manages to it is not a stray (DATA-04).
      if (normalized.endsWith('.recording')) continue;
      try {
        if (entity.statSync().modified.isAfter(cutoff)) continue;
        entity.deleteSync();
        removed++;
      } catch (_) {
        // Unreadable or undeletable: leave it for the next pass.
      }
    }
    return removed;
  }

  final _homeTags = HomeSnapshot<List<TagUsage>>();

  // Deleted notes never count, even before the trash is purged. The tag
  // manager needs the counts for *all* live notes, including those set aside,
  // while the Home filter row must count only notes actually visible on Home.
  // Match SqliteNoteRepository.listTimeline's set-aside rule, including notes
  // whose scheduled return time has already passed.
  List<TagUsage> tagUsage({bool timelineOnly = false}) {
    if (!timelineOnly) return _readTags(null);
    final at = DateTime.now().toUtc();
    return _homeTags
        .read(repo.db, at, () => _readTags(at.toIso8601String()))
        .toList();
  }

  List<TagUsage> _readTags(String? now) {
    final homeConstraint = now != null
        ? 'AND (n.set_aside_at IS NULL OR '
              '(n.set_aside_until IS NOT NULL AND n.set_aside_until <= ?)) '
              // Nor a note still waiting for its time: it is not on Home.
              'AND (n.scheduled_until IS NULL OR n.scheduled_until <= ?)'
        : '';
    return repo.db
        .select(
          '''
    SELECT t.*, COUNT(n.id) AS usage_count
    FROM tags t
    LEFT JOIN note_tags nt ON nt.tag_id = t.id
    LEFT JOIN notes n ON n.id = nt.note_id AND n.deleted_at IS NULL
      $homeConstraint
    GROUP BY t.id ORDER BY usage_count DESC, t.name COLLATE NOCASE
  ''',
          [
            if (now != null) ...[now, now],
          ],
        )
        .map((row) => TagUsage(Tag.fromRow(row), row['usage_count'] as int))
        .toList();
  }

  /// Renames a tag, and says so to the server.
  ///
  /// The `sync_state` is the half this was missing. A rename used to change
  /// only the name, leaving the row `'synced'` — so the rename itself never
  /// travelled. It reached the server anyway, embedded in the next note push
  /// that happened to carry the tag: this tag's own id, under a name the
  /// server had never seen. The server found no conflict on the natural key,
  /// hit its primary key on the id it already held, and answered 500. The
  /// whole push rolled back, taking every note in it, and every retry failed
  /// the same way — that device never synced again.
  ///
  /// The server handles that case properly now. Marking it pending is the
  /// other half: a rename is a change the user made, and a change the user
  /// made belongs in the outbox rather than hitching a ride on the next note
  /// that happens to be tagged.
  void renameTag(String id, String name) {
    final value = name.trim();
    if (value.isEmpty) throw ArgumentError('Tag name cannot be empty');
    repo.db.execute(
      "UPDATE tags SET name = ?, sync_state = 'pending' WHERE id = ?",
      [value, id],
    );
  }

  /// Folds every note carrying [sourceId] into [targetId], and deletes the
  /// source tag.
  ///
  /// The merge has to travel. Before the notes were marked pending this
  /// changed only local rows — the links moved, the source tag went — and
  /// nothing entered the outbox: the notes kept their `sync_state`, so the
  /// very change that moved them never reached any peer, and the next pull
  /// of any of those notes re-linked the tag this device had just folded
  /// away. The tag rows themselves have no tombstone in the sync wire, but
  /// the *link* a note carries is part of its payload, and a pending note is
  /// the one channel a merge can ride.
  void mergeTag({required String sourceId, required String targetId}) {
    repo.db.beginImmediate();
    try {
      // Read first: the cascade below takes the joins with it, so the notes
      // that need marking have to be carried across by hand. Only the notes
      // that actually gain the target are marked — one already carrying it
      // keeps its links as they were.
      final moved = [
        for (final row in repo.db.select(
          'SELECT note_id FROM note_tags WHERE tag_id = ? '
          'AND note_id NOT IN (SELECT note_id FROM note_tags WHERE tag_id = ?)',
          [sourceId, targetId],
        ))
          row['note_id']! as String,
      ];
      repo.db.execute(
        '''
        INSERT OR IGNORE INTO note_tags (note_id, tag_id)
        SELECT note_id, ? FROM note_tags WHERE tag_id = ?
      ''',
        [targetId, sourceId],
      );
      repo.db.execute('DELETE FROM tags WHERE id = ?', [sourceId]);
      for (final noteId in moved) {
        repo.markPending(noteId);
      }
      repo.db.execute('COMMIT');
    } catch (_) {
      repo.db.rollbackQuietly();
      rethrow;
    }
  }

  /// Deletes a tag and every link to it.
  ///
  /// Same reasoning as [mergeTag]: the links' removal has to travel or the
  /// next pull of any affected note puts them right back. The tag row itself
  /// cannot travel — the wire has no tombstone for tags, so the row stays on
  /// the server and on peers until a protocol change says otherwise; the
  /// notes arrive without it, which is the half a person notices.
  ///
  /// One transaction, which the DELETE and the pending marks used not to
  /// share: the cascade took the joins at once while each `markPending` ran
  /// on its own in autocommit, so a crash between them — or the share
  /// window's writer committing in the gap — left notes whose tag-links were
  /// already gone but whose `sync_state` still read `'synced'`. The deletion
  /// never entered the outbox, and the next pull of any of those notes put
  /// the tag right back, which is exactly the failure `mergeTag`'s own
  /// comment describes and the reason that one takes the transaction this
  /// now shares.
  void deleteTag(String id) {
    repo.db.beginImmediate();
    try {
      // Read first: the cascade below takes the joins with it, so the notes
      // that need marking have to be carried across by hand.
      final carried = [
        for (final row in repo.db.select(
          'SELECT note_id FROM note_tags WHERE tag_id = ?',
          [id],
        ))
          row['note_id']! as String,
      ];
      repo.db.execute('DELETE FROM tags WHERE id = ?', [id]);
      for (final noteId in carried) {
        repo.markPending(noteId);
      }
      repo.db.execute('COMMIT');
    } catch (_) {
      repo.db.rollbackQuietly();
      rethrow;
    }
  }

  /// The closest thing to a query that found nothing, offered as "the
  /// closest thing you actually wrote" — or null when nothing is close.
  ///
  /// Scored word against word, not query against whole note: the old
  /// whole-string dice was diluted by every word the note had beyond the
  /// query's (a five-letter query buried in a two-hundred-letter note scored
  /// 0.04 however well it matched), so the offer only ever appeared for
  /// very short notes. Persian is folded the way search folds it
  /// ([nexSearchFold]) — Arabic yeh and kaf, the half-space, harakat and the
  /// three digit sets — so a spelling variant of a word that is there reads
  /// as one.
  Note? nearestMiss(String query) {
    final needle = _searchWords(nexSearchFold(query).toLowerCase()).toList();
    if (needle.isEmpty) return null;
    String? bestId;
    var score = 0.0;
    // A word's score against the query is the same on every note. Share
    // those comparisons across this lookup, with bounded memory for imports
    // that contain many distinct words.
    final wordScores = <(String, String), double>{};
    // `INDEXED BY idx_notes_created_at` pins the walk to the newest-first
    // index so the `LIMIT 500` is an early exit, not a sort: the planner on
    // its own served the `deleted_at` prefix from `idx_notes_timeline` and
    // sorted every live note to keep the newest 500 — which at 50,000 notes
    // read the whole table (measured ~92 ms) for what a 500-row walk answers
    // in ~1 ms. The index is this package's own, created at every open, so
    // the pin cannot go stale.
    for (final row in repo.db.select(
      '''SELECT * FROM notes INDEXED BY idx_notes_created_at
            WHERE deleted_at IS NULL
              AND scheduled_until IS NULL
              AND (content IS NOT NULL OR title IS NOT NULL OR caption IS NOT NULL
                   OR transcript_text IS NOT NULL OR ocr_text IS NOT NULL)
          ORDER BY created_at DESC LIMIT 500''',
    )) {
      final note = Note.fromRow(row, tags: const []);
      final candidate = _closeness(
        needle,
        _candidateWords(note.searchableDerivedText ?? ''),
        wordScores,
      );
      if (candidate > score) {
        score = candidate;
        bestId = note.id;
        if (score == 1) break;
      }
    }
    return score >= _minCloseness && bestId != null
        ? repo.getById(bestId)
        : null;
  }

  /// How close a query that matched nothing has to be before it is offered
  /// as "the closest thing". An exact word scores 1; an affix or spelling
  /// variant around 0.5-0.8; one shared letter-pair between otherwise
  /// unrelated words around 0.25-0.4 — under the line, which is the point.
  static const _minCloseness = 0.45;

  static final _word = RegExp(r'[\p{L}\p{N}]+', unicode: true);
  static final _asciiWhitespace = RegExp(r'[ \t\r\n]+');

  static Iterable<String> _searchWords(String folded) =>
      _word.allMatches(folded).map((match) => match[0]!);

  static Set<String> _candidateWords(String text) {
    // Folding never changes ASCII whitespace boundaries. Deduplicate the raw
    // chunks first so repeated Persian words need only one normalization and
    // Unicode word scan, even in a long pasted document.
    final chunks = text.split(_asciiWhitespace).toSet();
    return {
      for (final chunk in chunks)
        ..._searchWords(nexSearchFold(chunk).toLowerCase()),
    };
  }

  /// The best word of [haystack] for each word of [needle], blended half and
  /// half with their average: a note that shares most of the query's words
  /// scores above one that merely has one word close to one of them, while a
  /// single very close word still clears the bar on its own.
  static double _closeness(
    List<String> needle,
    Set<String> haystack,
    Map<(String, String), double> wordScores,
  ) {
    if (needle.isEmpty || haystack.isEmpty) return 0;
    var total = 0.0;
    var best = 0.0;
    for (final word in needle) {
      var wordBest = haystack.contains(word) ? 1.0 : 0.0;
      if (wordBest == 0) {
        for (final candidate in haystack) {
          if (word.length < 2 || candidate.length < 2) continue;
          // Skip comparisons whose maximum Dice score is below the threshold.
          final shorter = math.min(word.length, candidate.length);
          final ceiling =
              2 * (shorter - 1) / (word.length + candidate.length - 2);
          if (ceiling < _minCloseness) continue;
          final key = (word, candidate);
          var dice = wordScores[key];
          if (dice == null) {
            dice = _dice(word, candidate);
            if (wordScores.length < 4096) wordScores[key] = dice;
          }
          if (dice > wordBest) wordBest = dice;
          if (wordBest == 1) break;
        }
      }
      total += wordBest;
      if (wordBest > best) best = wordBest;
    }
    return (best + total / needle.length) / 2;
  }

  static double _dice(String a, String b) {
    if (a.length < 2 || b.length < 2) return a == b ? 1 : 0;
    final pairs = <String, int>{};
    for (var i = 0; i < a.length - 1; i++) {
      final pair = a.substring(i, i + 2);
      pairs[pair] = (pairs[pair] ?? 0) + 1;
    }
    var overlap = 0;
    for (var i = 0; i < b.length - 1; i++) {
      final pair = b.substring(i, i + 2);
      final count = pairs[pair] ?? 0;
      if (count > 0) {
        overlap++;
        pairs[pair] = count - 1;
      }
    }
    return (2 * overlap) / math.max(1, a.length + b.length - 2);
  }

  Future<StorageSnapshot> storage(
    String dbPath,
    String mediaDir,
    String backupDir,
  ) async {
    Future<int> bytes(String path) async {
      final dir = Directory(path);
      if (!dir.existsSync()) return 0;
      var total = 0;
      await for (final entity in dir.list(
        recursive: true,
        followLinks: false,
      )) {
        if (entity is File) total += await entity.length();
      }
      return total;
    }

    /// The media directory, split the way a person thinks about it.
    ///
    /// One "Media" figure answered "what is taking the space" with "your
    /// stuff", which is not an answer — a library that is 300 MB of voice
    /// notes and one that is 300 MB of photos want different things done
    /// about them. Split by extension because that is what the capture paths
    /// write: there is no per-file record in the database to join against.
    Future<(int images, int audio, int other)> media(String path) async {
      final dir = Directory(path);
      if (!dir.existsSync()) return (0, 0, 0);
      var images = 0;
      var audio = 0;
      var other = 0;
      await for (final entity in dir.list(
        recursive: true,
        followLinks: false,
      )) {
        if (entity is! File) continue;
        final size = await entity.length();
        final extension = p.extension(entity.path).toLowerCase();
        if (const {
          '.jpg',
          '.jpeg',
          '.png',
          '.webp',
          '.heic',
          '.gif',
        }.contains(extension)) {
          images += size;
        } else if (const {
          '.m4a',
          '.aac',
          '.mp3',
          '.wav',
          '.ogg',
          '.opus',
        }.contains(extension)) {
          audio += size;
        } else {
          other += size;
        }
      }
      return (images, audio, other);
    }

    final notes =
        repo.db
                .select(
                  'SELECT COUNT(*) AS count FROM notes WHERE deleted_at IS NULL',
                )
                .first['count']
            as int;
    final (images, audio, otherMedia) = await media(mediaDir);
    return StorageSnapshot(
      notes: notes,
      database: File(dbPath).existsSync() ? await File(dbPath).length() : 0,
      images: images,
      audio: audio,
      otherMedia: otherMedia,
      backups: await bytes(backupDir),
    );
  }
}

class TagUsage {
  const TagUsage(this.tag, this.count);
  final Tag tag;
  final int count;
}

/// What the library is made of, in bytes, by the thing that made it.
///
/// [models] is filled in by the caller rather than measured here: an
/// offline model lives in the app's support directory, which this repository
/// has no business knowing about, and it is also the single largest thing
/// most installations will ever hold — a storage figure that leaves out two
/// gigabytes is worse than no figure.
class StorageSnapshot {
  const StorageSnapshot({
    required this.notes,
    required this.database,
    required this.images,
    required this.audio,
    required this.otherMedia,
    required this.backups,
    this.models = 0,
  });

  /// How many notes there are — a count, not a size.
  final int notes;

  final int database;
  final int images;
  final int audio;

  /// Anything in the media directory that is neither a picture nor a
  /// recording: an imported document, a file from a share sheet.
  final int otherMedia;

  final int backups;

  /// The offline model, when one is installed.
  final int models;

  int get media => images + audio + otherMedia;

  int get total => database + media + backups + models;

  StorageSnapshot withModels(int bytes) => StorageSnapshot(
    notes: notes,
    database: database,
    images: images,
    audio: audio,
    otherMedia: otherMedia,
    backups: backups,
    models: bytes,
  );
}
