part of 'db_worker.dart';

bool _usesWords(_DbRequest message) {
  if (message.command != _DbCommand.search &&
      message.command != _DbCommand.fusedSearch) {
    return false;
  }
  final filters = message.args['filters']! as SearchFilters;
  return nexSearchTokens(filters.query).isNotEmpty;
}

extension on _Worker {
  Future<List<Note>> readNotes(SearchFilters filters) async {
    if (nexSearchTokens(filters.query).isEmpty) return search.search(filters);
    if (db.path == ':memory:') {
      await repair;
      return search.search(filters);
    }
    if (!repaired) {
      await bulk.future;
      if (!repaired) {
        try {
          return await repo.searchDuringRepair(filters);
        } on Exception {
          // A bounded temporary index can fill up on a very large library.
          // Never display a truncated set. Use the durable index once ready.
          await repair;
        }
      }
    }
    return repo.searchSnapshot(filters);
  }

  Future<List<Note>?> fusedSearch(SearchFilters filters) async {
    if (filters.query.trim().isEmpty) return repo.search(filters);
    final hits = await enrichment.semanticSearch(filters.query, limit: 100);
    if (hits.isEmpty) return null;
    return repo.rankedSearch(
      filters,
      semantic: [for (final hit in hits) hit.noteId],
    );
  }
}
