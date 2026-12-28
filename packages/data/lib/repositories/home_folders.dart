import 'package:nex_core/nex_core.dart';

import '../schema/write_lock.dart';
import 'note_repository.dart';

import 'package:sqlite3/sqlite3.dart' show Database;

part 'folder_changes.dart';

typedef FolderPreview = ({
  String id,
  NoteType type,
  String label,
  String? emoji,
  String? media,
});
typedef FolderStamp = ({int rev, String deleted});

class HomeFolder {
  const HomeFolder(
    this.id,
    this.name, {
    this.createdAt,
    this.updatedAt,
    this.pinnedAt,
    this.scheduled = 0,
    this.archived = 0,
    this.kinds = 0,
    this.contentVersion = 0,
    this.pinned = false,
    this.byType = false,
    this.cover,
    this.revision = 0,
    this.visible = const [],
    this.members = const [],
    this.preview = const [],
  });
  final String id, name;
  final DateTime? createdAt, updatedAt, pinnedAt;
  final int revision, scheduled, archived, kinds, contentVersion;
  final bool pinned, byType;
  final NoteCardCover? cover;
  final List<String> visible, members;
  final List<FolderPreview> preview;

  HomeFolder edit({
    String? name,
    bool? pinned,
    bool? byType,
    NoteCardCover? cover,
    bool clearCover = false,
  }) => HomeFolder(
    id,
    name ?? this.name,
    pinned: pinned ?? this.pinned,
    byType: byType ?? this.byType,
    cover: clearCover ? null : cover ?? this.cover,
    createdAt: createdAt,
    updatedAt: updatedAt,
    pinnedAt: pinnedAt,
    scheduled: scheduled,
    archived: archived,
    kinds: kinds,
    contentVersion: contentVersion,
    revision: revision,
    visible: visible,
    members: members,
    preview: preview,
  );
}

/// Local presentation data, like note covers. The SQLite backup carries this
/// index. Sync and portable exports still exchange the original notes.
class FolderIndex {
  const FolderIndex(this.folders, this.owner, [this.outside = const []]);
  final List<Note> outside;
  static const empty = FolderIndex([], {});
  final List<HomeFolder> folders;
  final Map<String, String> owner;
  HomeFolder? find(String id) => folders.where((f) => f.id == id).firstOrNull;
  Map<String, String?> selection(Iterable<String> ids) => {
    for (final id in ids) id: owner[id],
  };
  bool matches(FolderIndex other) {
    if (outside.length != other.outside.length) return false;
    for (var i = 0; i < outside.length; i++) {
      if (!nexSameNote(outside[i], other.outside[i])) return false;
    }
    if (folders.length != other.folders.length) return false;
    for (var i = 0; i < folders.length; i++) {
      final a = folders[i], b = other.folders[i];
      if (a.id != b.id ||
          a.revision != b.revision ||
          a.name != b.name ||
          a.updatedAt != b.updatedAt ||
          a.pinned != b.pinned ||
          a.byType != b.byType ||
          a.cover != b.cover ||
          a.scheduled != b.scheduled ||
          a.archived != b.archived ||
          a.contentVersion != b.contentVersion ||
          !_same(a.visible, b.visible) ||
          !_same(a.members, b.members) ||
          !_same(a.preview, b.preview)) {
        return false;
      }
    }
    return true;
  }
}

bool _same<T>(List<T> a, List<T> b) {
  if (a.length != b.length) return false;
  for (var i = 0; i < a.length; i++) {
    if (a[i] != b[i]) return false;
  }
  return true;
}

enum FolderAction {
  create,
  assign,
  remove,
  update,
  dissolve,
  trash,
  undo,
  revert,
}

class FolderChange {
  const FolderChange(
    this.action,
    this.folder, {
    this.selection = const {},
    this.deleted = const {},
    this.arrivals = const {},
    this.skipped = 0,
    this.revisions = const {},
    this.created = false,
    this.priorTimes = const {},
    this.others = const [],
    this.loose = const [],
  });
  final FolderAction action;
  final HomeFolder folder;
  final Map<String, String?> selection;
  final Map<String, FolderStamp> deleted;
  final Map<String, String> arrivals;
  final int skipped;
  final Map<String, int> revisions;
  final bool created;
  final Map<String, DateTime> priorTimes;
  final List<HomeFolder> others;
  final List<String> loose;
  List<HomeFolder> get targets => [folder, ...others];
}

/// Local metadata is installed lazily. Sync may replace a note row, so
/// membership is removed only at actual purge, never by ON DELETE CASCADE.
class SqliteHomeFolders {
  SqliteHomeFolders(this.notes);
  final SqliteNoteRepository notes;
  Database get db => notes.db;
  bool _ready({bool create = false}) {
    final columns = db.select('PRAGMA table_info(home_folders)');
    if (columns.isEmpty && !create) return false;
    if (columns.any((r) => r['name'] == 'created_at')) return true;
    db.together(() {
      db.execute('''
      CREATE TABLE IF NOT EXISTS home_folders(
        id TEXT PRIMARY KEY, name TEXT NOT NULL, pinned INTEGER NOT NULL,
        by_type INTEGER NOT NULL, cover TEXT, revision INTEGER NOT NULL, removed INTEGER NOT NULL DEFAULT 0);
      CREATE TABLE IF NOT EXISTS home_members(note_id TEXT PRIMARY KEY, folder_id TEXT NOT NULL);
      CREATE INDEX IF NOT EXISTS home_members_folder ON home_members(folder_id);
      ''');
      if (db
          .select('PRAGMA table_info(home_folders)')
          .any((r) => r['name'] == 'created_at')) {
        return;
      }
      db.execute('''
        ALTER TABLE home_folders ADD COLUMN created_at TEXT;
        ALTER TABLE home_folders ADD COLUMN updated_at TEXT;
        ALTER TABLE home_folders ADD COLUMN pinned_at TEXT;
        DELETE FROM home_folders WHERE removed=1;
        DELETE FROM home_members WHERE folder_id NOT IN (SELECT id FROM home_folders)
          OR note_id NOT IN (SELECT id FROM notes);
      ''');
      // Keys issued by the picker are UUIDv7. For imported legacy keys,
      // use one stable migration date, preserving row order as the tie break.
      final now = DateTime.now().toUtc();
      for (final row in db.select('SELECT id FROM home_folders')) {
        final id = row['id']! as String;
        final millis = RegExp(r'^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-7').hasMatch(id)
            ? int.tryParse(id.substring(0, 13).replaceAll('-', ''), radix: 16)
            : null;
        final stamp =
            (millis == null
                    ? now
                    : DateTime.fromMillisecondsSinceEpoch(millis, isUtc: true))
                .toIso8601String();
        db.execute(
          'UPDATE home_folders SET created_at=?,updated_at=?,pinned_at=CASE WHEN pinned=1 THEN ? END WHERE id=?',
          [stamp, stamp, stamp, id],
        );
      }
    });
    return true;
  }

  static const _active = '''n.deleted_at IS NULL AND (n.scheduled_until IS NULL OR n.scheduled_until<=?1)
    AND (n.set_aside_at IS NULL OR n.set_aside_until<=?1)''';

  FolderIndex index({int homeLimit = 0}) {
    if (!_ready()) return FolderIndex.empty;
    final rows = db.select(
      'SELECT * FROM home_folders ORDER BY pinned DESC,pinned_at DESC,updated_at DESC,rowid DESC',
    );
    if (rows.isEmpty) return FolderIndex.empty;
    final now = DateTime.now().toUtc().toIso8601String();
    final live = <String, List<String>>{}, visible = <String, List<String>>{};
    final kinds = <String, Set<String>>{},
        waiting = <String, int>{},
        versions = <String, int>{};
    final owners = <String, String>{};
    // Keep only identifiers and display state here. Full text and files are
    // never read for the entire folder during a timeline refresh.
    for (final row in db.select(
      '''
      SELECT m.folder_id,n.id,n.type,n.rev,n.updated_at,n.pinned_at,n.due_at,n.due_repeat,n.reminder_acked_at,n.emoji,n.card_cover,
        (n.scheduled_until>?1) AS waiting, ($_active) AS active
      FROM home_members m JOIN notes n ON n.id=m.note_id
      JOIN home_folders f ON f.id=m.folder_id
      WHERE n.deleted_at IS NULL ORDER BY n.updated_at DESC,n.rowid DESC''',
      [now],
    )) {
      final id = row['id']! as String, f = row['folder_id']! as String;
      (live[f] ??= []).add(id);
      if (row['waiting'] == 1) {
        waiting[f] = (waiting[f] ?? 0) + 1;
        continue;
      }
      owners[id] = f;
      if (row['active'] != 1) continue;
      (visible[f] ??= []).add(id);
      (kinds[f] ??= {}).add(row['type']! as String);
      versions[f] = Object.hash(
        versions[f],
        id,
        row['rev'],
        row['updated_at'],
        row['pinned_at'],
        row['due_at'],
        row['due_repeat'],
        row['reminder_acked_at'],
        row['emoji'],
        row['card_cover'],
      );
    }
    final sampleIds = [for (final ids in visible.values) ...ids.take(4)];
    final samples = <String, FolderPreview>{};
    for (var i = 0; i < sampleIds.length; i += 400) {
      final part = sampleIds.skip(i).take(400).toList();
      final marks = List.filled(part.length, '?').join(',');
      for (final row in db.select(
        '''
        SELECT n.id,n.type,n.emoji,n.card_cover,n.media_uri,
          substr(coalesce(nullif(n.title,''),n.content,n.caption,''),1,60) AS sample
        FROM notes n WHERE n.id IN ($marks) AND $_activeFix''',
        [...part, now, now],
      )) {
        final cover = NoteCardCover.decode(row['card_cover']);
        samples[row['id']! as String] = (
          id: row["id"]! as String,
          type: NoteType.fromWire(row['type']! as String),
          label: cover?.text ?? (row['sample']! as String).trim(),
          emoji: row['emoji'] as String?,
          media: row['media_uri'] as String?,
        );
      }
    }
    final folders = <HomeFolder>[];
    for (final row in rows) {
      final id = row['id']! as String;
      final shown = visible[id] ?? const <String>[],
          members = live[id] ?? const <String>[];
      final scheduled = waiting[id] ?? 0;
      folders.add(
        HomeFolder(
          id,
          row['name']! as String,
          revision: row['revision']! as int,
          createdAt: DateTime.parse(row['created_at']! as String),
          updatedAt: DateTime.parse(row['updated_at']! as String),
          pinnedAt: DateTime.tryParse(row['pinned_at'] as String? ?? ''),
          pinned: row['pinned'] == 1,
          byType: row['by_type'] == 1,
          cover: NoteCardCover.decode(row['cover']),
          visible: shown,
          members: members,
          kinds: kinds[id]?.length ?? 0,
          contentVersion: versions[id] ?? 0,
          scheduled: scheduled,
          archived: members.length - shown.length - scheduled,
          preview: [for (final key in shown.take(4)) ?samples[key]],
        ),
      );
    }
    return FolderIndex(
      folders,
      owners,
      homeLimit == 0 ? const [] : outside(homeLimit),
    );
  }

  static const _activeFix = '''n.deleted_at IS NULL AND (n.scheduled_until IS NULL OR n.scheduled_until<=?)
    AND (n.set_aside_at IS NULL OR n.set_aside_until<=?)''';

  List<Note> outside(int limit, {int offset = 0}) {
    final now = DateTime.now().toUtc().toIso8601String();
    return _read(
      '''SELECT n.* FROM notes n WHERE $_active
       AND NOT EXISTS (SELECT 1 FROM home_members m JOIN home_folders f ON f.id=m.folder_id WHERE m.note_id=n.id)
       ORDER BY (n.pinned_at IS NOT NULL) DESC,
       substr(replace(n.pinned_at,'Z','000000'),1,26) DESC,
       substr(replace(n.updated_at,'Z','000000'),1,26) DESC,n.rowid DESC LIMIT ? OFFSET ?''',
      [now, limit, offset],
    );
  }

  List<Note> contents(
    String folderId, {
    int limit = -1,
    int offset = 0,
    bool byType = false,
    String? first,
  }) {
    if (!_ready()) return [];
    final now = DateTime.now().toUtc().toIso8601String();
    final kind = byType ? 'n.type,' : '';
    return _read(
      '''SELECT full_note.* FROM (
       SELECT n.rowid AS rid, (n.id=?3) AS priority, n.type, n.updated_at
       FROM home_members m JOIN notes n ON n.id=m.note_id
       WHERE $_active AND m.folder_id=?2 ORDER BY priority DESC, $kind
       n.updated_at DESC,n.rowid DESC LIMIT ? OFFSET ?
     ) page JOIN notes full_note ON full_note.rowid=page.rid
     ORDER BY page.priority DESC, ${byType ? 'page.type,' : ''} page.updated_at DESC,page.rid DESC''',
      [now, folderId, first ?? '', limit, offset],
    );
  }

  List<Note> _read(String sql, List<Object?> args) {
    final rows = db.select(sql, args);
    final ids = [for (final r in rows) r['id']! as String];
    final tags = notes.tagsForNotes(ids), counts = notes.attachmentCounts(ids);
    return [
      for (final r in rows)
        Note.fromRow(
          r,
          tags: tags[r['id']] ?? const [],
          attachmentCount: counts[r['id']] ?? 0,
        ),
    ];
  }

  FolderChange? change(FolderChange edit) => db.together(() {
    _ready(create: true);
    return _Change(this, edit).apply();
  });
}
