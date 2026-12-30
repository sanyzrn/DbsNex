part of 'note_repository.dart';

/// The substring fallback for a rare query can read every document. Keep
/// it off the writer even after the initial repair. The worker serializes
/// these reads so a burst of keystrokes cannot spawn unbounded isolates.
extension NexSearchSnapshot on SqliteNoteRepository {
  /// A bulk repair can take seconds of writes. A private contentless
  /// index needs neither the persistent prefix tables nor a second copy of
  /// each note body. It is scoped to one query and one read transaction.
  Future<List<Note>> searchDuringRepair(SearchFilters filters) async =>
      (await _readSnapshot(_db.path, filters, temporary: true)).notes;

  Future<List<Note>> searchSnapshot(SearchFilters filters) async {
    final key = _keywordKey(filters, SqliteNoteRepository.rankedLimit);
    final version = db.homeVersion;
    final last = _lastKeyword;
    if (last != null && last.key == key && last.changes == version) {
      return rankedSearch(filters, keyword: last.ids);
    }
    final result = await _readSnapshot(_db.path, filters);
    // Fused search can reuse the keyword ranking only if neither this
    // connection nor the share window has changed the library in between.
    if (version == db.homeVersion) {
      _lastKeyword = (key: key, changes: version, ids: result.ids);
    }
    return result.notes;
  }
}

// Keep the closure outside the repository so it cannot retain an FFI handle.
Future<({List<String> ids, List<Note> notes})> _readSnapshot(
  String path,
  SearchFilters filters, {
  bool temporary = false,
}) => Isolate.run(() {
  final library = NexDatabase.openReadOnly(path);
  try {
    library.db.execute('PRAGMA busy_timeout = 5000');
    if (temporary) {
      library.db.execute('PRAGMA temp_store = MEMORY');
      library.db.execute('PRAGMA temp.page_size = 4096');
      library.db.execute('PRAGMA temp.max_page_count = 8192');
    }
    library.db.execute('BEGIN');
    final reader = SqliteNoteRepository(library);
    if (temporary) reader._buildQueryIndex(filters.query);
    final ids = reader._keywordRanked(
      filters,
      SqliteNoteRepository.rankedLimit,
      temporary: temporary,
    );
    return (ids: ids, notes: reader.rankedSearch(filters, keyword: ids));
  } finally {
    library.close();
  }
}, debugName: 'nex-keyword');

// SQLite resolves the private TEMP table before main.notes_fts. Preserve
// every token position, document length, rowid and even nonmatching rows
// for BM25. Compute substring membership while the canonical text is live,
// retaining only rowids. Filters, tie breaks and fusion use the normal path.
extension on SqliteNoteRepository {
  void _buildQueryIndex(String query) {
    db.execute(NexDatabase.queryIndexSql);
    db.execute('CREATE TEMP TABLE fragments (rowid INTEGER PRIMARY KEY)');
    final needle = nexSearchFold(query.trim()).toLowerCase();
    final content = SqliteNoteRepository._asciiCased.hasMatch(needle)
        ? 'lower(?)'
        : '?';
    int? cursor;
    while (true) {
      final rows = _db.selectCached(
        '''
SELECT ${SqliteNoteRepository._searchColumns} FROM notes n INDEXED BY idx_notes_deleted_at
WHERE n.deleted_at IS NULL ${cursor == null ? '' : 'AND n.rowid > ?'}
ORDER BY n.rowid LIMIT 48
''',
        [?cursor],
      );
      if (rows.isEmpty) return;
      for (final row in rows) {
        final folded = _foldedPosting(row);
        if (folded.isEmpty) continue;
        _db.executeCached(
          'INSERT INTO temp.notes_fts(rowid,content) VALUES (?,?)',
          [row['rowid'], folded],
        );
        _db.executeCached(
          'INSERT INTO fragments SELECT ? WHERE instr($content, ?) > 0',
          [row['rowid'], folded, needle],
        );
      }
      cursor = rows.last['rowid']! as int;
    }
  }
}
