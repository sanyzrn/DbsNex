import 'package:nex_core/nex_core.dart';

import '../schema/write_lock.dart';
import 'note_repository.dart';

typedef FolderPreview = ({NoteType type, String label, String? emoji});
typedef FolderStamp = ({int rev, String deleted});

class HomeFolder {
  const HomeFolder(
    this.id,
    this.name, {
    this.pinned = false,
    this.byType = false,
    this.cover,
    this.revision = 0,
    this.visible = const [],
    this.members = const [],
    this.preview = const [],
  });
  final String id, name;
  final int revision;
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
    revision: revision,
    visible: visible,
    members: members,
    preview: preview,
  );
}

/// Local presentation data, like note covers. The SQLite backup carries this
/// index. Sync and portable exports still exchange the original notes.
class FolderIndex {
  const FolderIndex(this.folders, this.owner);
  static const empty = FolderIndex([], {});
  final List<HomeFolder> folders;
  final Map<String, String> owner;
  HomeFolder? find(String id) => folders.where((f) => f.id == id).firstOrNull;
  Map<String, String?> selection(Iterable<String> ids) => {
    for (final id in ids) id: owner[id],
  };
  bool matches(FolderIndex other) {
    if (folders.length != other.folders.length) return false;
    for (var i = 0; i < folders.length; i++) {
      final a = folders[i], b = other.folders[i];
      if (a.id != b.id ||
          a.revision != b.revision ||
          a.name != b.name ||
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

enum FolderAction { create, assign, remove, update, dissolve, trash, undo }

class FolderChange {
  const FolderChange(
    this.action,
    this.folder, {
    this.selection = const {},
    this.deleted = const {},
  });
  final FolderAction action;
  final HomeFolder folder;
  final Map<String, String?> selection;
  final Map<String, FolderStamp> deleted;
}

/// New tables are created only on the first write. There is deliberately no
/// FK to notes: replacing a row during sync must not discard its membership.
class SqliteHomeFolders {
  SqliteHomeFolders(this.notes);
  final SqliteNoteRepository notes;
  bool get _installed => notes.db
      .select(
        "SELECT 1 FROM sqlite_master WHERE type='table' AND name='home_folders'",
      )
      .isNotEmpty;
  void _install() {
    notes.db.execute('''
   CREATE TABLE IF NOT EXISTS home_folders(
     id TEXT PRIMARY KEY, name TEXT NOT NULL, pinned INTEGER NOT NULL,
     by_type INTEGER NOT NULL, cover TEXT, revision INTEGER NOT NULL, removed INTEGER NOT NULL DEFAULT 0);
   CREATE TABLE IF NOT EXISTS home_members(
     note_id TEXT PRIMARY KEY, folder_id TEXT NOT NULL);
   CREATE INDEX IF NOT EXISTS home_members_folder ON home_members(folder_id);
  ''');
  }

  static const _active = '''n.deleted_at IS NULL AND n.scheduled_until IS NULL
  AND (n.set_aside_at IS NULL OR n.set_aside_until<=?)''';
  FolderIndex index() {
    if (!_installed) return FolderIndex.empty;
    final rows = notes.db.select(
      'SELECT * FROM home_folders ORDER BY pinned DESC,rowid DESC',
    );
    if (rows.isEmpty) return FolderIndex.empty;
    final now = DateTime.now().toUtc().toIso8601String();
    final live = <String, List<String>>{}, visible = <String, List<String>>{};
    final samples = <String, List<FolderPreview>>{};
    final owners = <String, String>{};
    for (final row in notes.db.select(
      '''
   SELECT m.folder_id,n.id,n.type,n.emoji,n.card_cover,
     substr(coalesce(nullif(n.title,''),n.content,n.caption,''),1,30) AS sample,
     ($_active) AS active
    FROM home_members m JOIN notes n ON n.id=m.note_id
    JOIN home_folders f ON f.id=m.folder_id
    WHERE n.deleted_at IS NULL AND n.scheduled_until IS NULL
    ORDER BY n.updated_at DESC,n.id DESC''',
      [now],
    )) {
      final id = row['id']! as String, f = row['folder_id']! as String;
      (live[f] ??= []).add(id);
      owners[id] = f;
      if (row['active'] != 1) continue;
      (visible[f] ??= []).add(id);
      final preview = samples[f] ??= [];
      if (preview.length < 4) {
        final cover = NoteCardCover.decode(row['card_cover']);
        preview.add((
          type: NoteType.fromWire(row['type']! as String),
          label: cover?.text ?? (row['sample']! as String).trim(),
          emoji: row['emoji'] as String?,
        ));
      }
    }
    final folders = <HomeFolder>[];
    for (final row in rows) {
      final id = row['id']! as String;
      // A member restored from Trash also restores its original container.
      if (row['removed'] == 1 && !live.containsKey(id)) continue;
      folders.add(
        HomeFolder(
          id,
          row['name']! as String,
          revision: row['revision']! as int,
          pinned: row['pinned'] == 1,
          byType: row['by_type'] == 1,
          cover: NoteCardCover.decode(row['cover']),
          visible: visible[id] ?? const [],
          members: live[id] ?? const [],
          preview: samples[id] ?? const [],
        ),
      );
    }
    return FolderIndex(folders, owners);
  }

  List<Note> contents(String folderId) {
    if (!_installed) return [];
    final rows = notes.db.select(
      '''
    SELECT n.* FROM home_members m JOIN notes n ON n.id=m.note_id
    WHERE m.folder_id=? AND $_active ORDER BY n.updated_at DESC,n.id DESC''',
      [folderId, DateTime.now().toUtc().toIso8601String()],
    );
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

  /// Null means the selection or folder changed since it was presented.
  /// Validation precedes all writes, including bulk reassignment.
  FolderChange? change(FolderChange edit) => notes.db.together(() {
    final db = notes.db;
    if (!_installed) _install();
    final f = edit.folder, id = f.id, action = edit.action;
    final indexNow = index(), current = indexNow.find(id);
    if (f.name.trim().isEmpty || id.isEmpty) return null;
    void insert() {
      db.execute(
        'INSERT INTO home_folders(id,name,pinned,by_type,cover,revision) VALUES(?,?,?,?,?,?)',
        [
          id,
          f.name.trim(),
          f.pinned ? 1 : 0,
          f.byType ? 1 : 0,
          f.cover?.encode(),
          f.revision + 1,
        ],
      );
    }

    if (action == FolderAction.undo) {
      if (edit.deleted.isEmpty) {
        if (db.select('SELECT 1 FROM home_folders WHERE id=?', [
          id,
        ]).isNotEmpty) {
          return null;
        }
        insert();
        for (final key in edit.selection.keys) {
          db.execute(
            'INSERT OR IGNORE INTO home_members(note_id,folder_id) SELECT id,? FROM notes WHERE id=? AND deleted_at IS NULL AND scheduled_until IS NULL',
            [id, key],
          );
        }
        return edit;
      }
      final tomb = db.select('SELECT revision FROM home_folders WHERE id=?', [
        id,
      ]);
      if (tomb.isEmpty || tomb.first['revision'] != f.revision + 1) return null;
      final restored = <String, FolderStamp>{};
      for (final item in edit.deleted.entries) {
        final match = db.select(
          '''SELECT 1 FROM notes n JOIN home_members m ON m.note_id=n.id
        WHERE n.id=? AND m.folder_id=? AND n.rev=? AND n.deleted_at=?''',
          [item.key, id, item.value.rev, item.value.deleted],
        );
        if (match.isEmpty) continue;
        notes.undelete(item.key);
        restored[item.key] = item.value;
      }
      if (restored.isEmpty) return null;
      db.execute(
        'UPDATE home_folders SET removed=0,revision=revision+1 WHERE id=?',
        [id],
      );
      return FolderChange(action, f, deleted: restored);
    }
    if (action != FolderAction.create &&
        (current == null || current.revision != f.revision)) {
      return null;
    }
    if (edit.selection.isNotEmpty) {
      final keys = edit.selection.keys.toList();
      if (notes.existingNoteIds(keys).length != keys.length) return null;
      for (final key in keys) {
        if (edit.selection[key] != indexNow.owner[key] ||
            (action == FolderAction.remove && indexNow.owner[key] != id)) {
          return null;
        }
      }
      for (var i = 0; i < keys.length; i += 400) {
        final part = keys.skip(i).take(400).toList();
        final marks = List.filled(part.length, '?').join(',');
        if (db
            .select(
              'SELECT 1 FROM notes WHERE id IN ($marks) AND scheduled_until IS NOT NULL',
              part,
            )
            .isNotEmpty) {
          return null;
        }
      }
    }
    switch (action) {
      case FolderAction.create:
      case FolderAction.assign:
      case FolderAction.remove:
        if (action == FolderAction.create) {
          if (current != null) return null;
          insert();
        }
        final destinations = <String>{id};
        for (final entry in edit.selection.entries) {
          if (entry.value != null) destinations.add(entry.value!);
          if (action == FolderAction.remove) {
            db.execute(
              'DELETE FROM home_members WHERE note_id=? AND folder_id=?',
              [entry.key, id],
            );
          } else {
            db.execute(
              'INSERT OR REPLACE INTO home_members(note_id,folder_id) VALUES(?,?)',
              [entry.key, id],
            );
          }
        }
        for (final key in destinations) {
          db.execute(
            'UPDATE home_folders SET revision=revision+1,removed=0 WHERE id=?',
            [key],
          );
        }
      case FolderAction.update:
        db.execute(
          'UPDATE home_folders SET name=?,pinned=?,by_type=?,cover=?,revision=revision+1,removed=0 WHERE id=?',
          [
            f.name.trim(),
            f.pinned ? 1 : 0,
            f.byType ? 1 : 0,
            f.cover?.encode(),
            id,
          ],
        );
      case FolderAction.trash:
      case FolderAction.dissolve:
        if (!_same(current!.members, f.members)) return null;
        if (action == FolderAction.trash && current.members.isNotEmpty) {
          final deleted = <String, FolderStamp>{};
          for (final key in current.members) {
            notes.softDelete(key);
            final row = db.select(
              'SELECT rev,deleted_at FROM notes WHERE id=?',
              [key],
            ).single;
            deleted[key] = (
              rev: row['rev']! as int,
              deleted: row['deleted_at']! as String,
            );
          }
          db.execute(
            'UPDATE home_folders SET removed=1,revision=revision+1 WHERE id=?',
            [id],
          );
          return FolderChange(FolderAction.undo, current, deleted: deleted);
        }
        db.execute('DELETE FROM home_members WHERE folder_id=?', [id]);
        db.execute('DELETE FROM home_folders WHERE id=?', [id]);
        return FolderChange(
          FolderAction.undo,
          current,
          selection: indexNow.selection(current.members),
        );
      case FolderAction.undo:
        throw StateError('unreachable');
    }
    return edit;
  });
}
