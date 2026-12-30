import 'package:sqlite3/sqlite3.dart' show Database;

extension HomeSnapshotVersion on Database {
  // The worker keeps one snapshot. total_changes covers this connection;
  // data_version covers commits from the share window or another connection.
  // Never publish a snapshot from inside a write (it might roll back).
  (int, int) get homeVersion => (
    select('SELECT total_changes()').single.values.first! as int,
    select('PRAGMA data_version').single.values.first! as int,
  );

  // A scheduled arrival or archive return can change visibility without a
  // write. Both MIN lookups use the library's partial deadline indexes.
  DateTime? nextHomeChange(DateTime at) {
    const sql = '''
      SELECT min(deadline) FROM (
        SELECT min(scheduled_until) AS deadline FROM notes
          WHERE deleted_at IS NULL AND scheduled_until > ?1
        UNION ALL
        SELECT min(set_aside_until) FROM notes
          WHERE deleted_at IS NULL AND set_aside_at IS NOT NULL AND set_aside_until > ?1
      )''';
    final row = select(sql, [at.toIso8601String()]).single;
    final next = row.values.first as String?;
    return next == null ? null : DateTime.tryParse(next) ?? at;
  }
}

/// A single result per projection. Never share values from uncommitted
/// transactions or across scheduled arrivals, archive returns or clock resets.
class HomeSnapshot<T> {
  ({T value, (int, int) version, DateTime at, DateTime? expires})? _last;

  T read(Database db, DateTime at, T Function() load) {
    if (!db.autocommit) return load();
    final version = db.homeVersion;
    final last = _last;
    if (last != null &&
        last.version == version &&
        !at.isBefore(last.at) &&
        (last.expires == null || at.isBefore(last.expires!))) {
      return last.value;
    }
    final expires = db.nextHomeChange(at);
    final value = load();
    _last = (value: value, version: version, at: at, expires: expires);
    return value;
  }
}
