part of 'home_folders.dart';

/// Receipts live only in the UI. A normal Trash restore never has enough
/// information to recreate a folder. All checks and writes share one lock.
class _Change {
  _Change(this.store, this.edit);
  final SqliteHomeFolders store;
  final FolderChange edit;
  Database get db => store.db;
  SqliteNoteRepository get notes => store.notes;
  HomeFolder get folder => edit.folder;
  String get id => folder.id;
  late final now = DateTime.now().toUtc().toIso8601String();
  late final index = store.index();

  void insert(HomeFolder f, {bool restore = false}) {
    final created = restore ? f.createdAt?.toIso8601String() : null;
    final updated = restore ? f.updatedAt?.toIso8601String() : null;
    db.execute(
      '''INSERT INTO home_folders(id,name,pinned,by_type,cover,revision,created_at,updated_at,pinned_at)
     VALUES(?,?,?,?,?,?,?,?,?)''',
      [
        f.id,
        f.name.trim(),
        f.pinned ? 1 : 0,
        f.byType ? 1 : 0,
        f.cover?.encode(),
        f.revision + 1,
        created ?? now,
        updated ?? now,
        f.pinned ? f.pinnedAt?.toIso8601String() ?? now : null,
      ],
    );
  }

  void touch(String key) {
    db.execute(
      'UPDATE home_folders SET updated_at=?,revision=revision+1 WHERE id=?',
      [now, key],
    );
  }

  // A move out of a folder has no home_members row. Keep the last edit
  // separately so even a return to Home invalidates a prior receipt.
  String stamp(Iterable<String> ids) {
    final token = newUuidV7();
    final keys = ids.toList();
    for (var i = 0; i < keys.length; i += 400) {
      final part = keys.skip(i).take(400).toList();
      final values = List.filled(part.length, '(?1,?)').join(',');
      // Bind the token once, followed by one note ID per row.
      db.execute(
        'INSERT OR REPLACE INTO home_member_edits(token,note_id) VALUES $values',
        [token, ...part],
      );
    }
    return token;
  }

  FolderChange? apply() {
    db.execute('''CREATE TABLE IF NOT EXISTS home_member_edits(
      note_id TEXT PRIMARY KEY, token TEXT NOT NULL) WITHOUT ROWID''');
    if (id.isEmpty || folder.name.trim().isEmpty) return null;
    switch (edit.action) {
      case FolderAction.undo:
        return undoDelete();
      case FolderAction.revert:
        return undoMove();
      case FolderAction.trash:
      case FolderAction.dissolve:
        return removeFolders();
      case FolderAction.update:
        final old = index.find(id);
        if (old == null || old.revision != folder.revision) return null;
        final modified =
            old.name != folder.name.trim() ||
            old.cover?.encode() != folder.cover?.encode();
        db.execute(
          '''UPDATE home_folders SET name=?,pinned=?,by_type=?,cover=?,revision=revision+1,
        updated_at=?, pinned_at=? WHERE id=?''',
          [
            folder.name.trim(),
            folder.pinned ? 1 : 0,
            folder.byType ? 1 : 0,
            folder.cover?.encode(),
            modified ? now : old.updatedAt!.toIso8601String(),
            folder.pinned ? old.pinnedAt?.toIso8601String() ?? now : null,
            id,
          ],
        );
        return edit;
      case FolderAction.create:
      case FolderAction.assign:
      case FolderAction.remove:
        return move();
    }
  }

  FolderChange? move() {
    final create = edit.action == FolderAction.create;
    final remove = edit.action == FolderAction.remove;
    final old = index.find(id);
    if (create ? old != null : old?.revision != folder.revision) return null;
    final keys = edit.selection.keys.toList();
    if (notes.existingNoteIds(keys).length != keys.length) return null;
    final changed = <String, String?>{};
    final affected = <String>{id};
    for (final key in keys) {
      final owner = index.owner[key];
      if (edit.selection[key] != owner || (remove && owner != id)) return null;
      if (!remove && owner == id) continue;
      changed[key] = owner;
      if (owner != null) affected.add(owner);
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
    if (create) insert(folder);
    if (changed.isEmpty && !create) return null;
    for (final key in changed.keys) {
      if (remove) {
        db.execute('DELETE FROM home_members WHERE note_id=? AND folder_id=?', [
          key,
          id,
        ]);
      } else {
        db.execute(
          'INSERT OR REPLACE INTO home_members(note_id,folder_id) VALUES(?,?)',
          [key, id],
        );
      }
    }
    final revisions = <String, int>{};
    for (final key in affected) {
      touch(key);
      revisions[key] =
          db.select('SELECT revision FROM home_folders WHERE id=?', [
                key,
              ]).single['revision']!
              as int;
    }
    return FolderChange(
      FolderAction.revert,
      folder,
      selection: changed,
      membershipToken: stamp(changed.keys),
      revisions: revisions,
      loose: remove ? keys : const [],
      created: create,
      priorTimes: {
        for (final key in affected) key: ?index.find(key)?.updatedAt,
      },
    );
  }

  FolderChange? undoMove() {
    if (edit.revisions.isEmpty) return null;
    final remove = edit.loose.isNotEmpty;
    final changed = <String>{};
    var skipped = 0;
    for (final e in edit.selection.entries) {
      final key = e.key, previous = e.value;
      final row = db.select(
        '''SELECT m.folder_id FROM notes n LEFT JOIN home_members m ON m.note_id=n.id
        JOIN home_member_edits e ON e.note_id=n.id AND e.token=?
        WHERE n.id=? AND n.deleted_at IS NULL AND n.scheduled_until IS NULL''',
        [edit.membershipToken, key],
      );
      if (row.isEmpty ||
          row.single['folder_id'] != (remove ? null : id) ||
          (previous != null && index.find(previous) == null)) {
        skipped++;
        continue;
      }
      if (previous == null) {
        db.execute('DELETE FROM home_members WHERE note_id=?', [key]);
      } else {
        db.execute(
          'INSERT OR REPLACE INTO home_members(note_id,folder_id) VALUES(?,?)',
          [key, previous],
        );
        changed.add(previous);
      }
      db.execute('DELETE FROM home_member_edits WHERE note_id=?', [key]);
      changed.add(id);
    }
    final dropNew =
        edit.created &&
        index.find(id)?.revision == edit.revisions[id] &&
        db.select('SELECT 1 FROM home_members WHERE folder_id=? LIMIT 1', [
          id,
        ]).isEmpty;
    if (dropNew) {
      db.execute('DELETE FROM home_folders WHERE id=?', [id]);
      changed.remove(id);
    }
    for (final key in changed) {
      final prior = edit.priorTimes[key];
      if (skipped == 0 &&
          prior != null &&
          index.find(key)?.revision == edit.revisions[key]) {
        db.execute(
          "UPDATE home_folders SET updated_at=?,revision=revision+1 WHERE id=?",
          [prior.toUtc().toIso8601String(), key],
        );
      } else {
        touch(key);
      }
    }
    return FolderChange(FolderAction.revert, folder, skipped: skipped);
  }

  FolderChange? removeFolders() {
    final trash = edit.action == FolderAction.trash;
    final all = <String, String?>{};
    final delete = <String>{};
    final alreadyTrashed = <String, FolderStamp>{};
    final targets = <HomeFolder>[];
    for (final f in edit.targets) {
      final cur = index.find(f.id);
      if (cur == null ||
          cur.revision != f.revision ||
          cur.members.length != f.members.length ||
          !cur.members.toSet().containsAll(f.members) ||
          cur.scheduled != f.scheduled ||
          cur.archived != f.archived) {
        return null;
      }
      targets.add(cur);
      // Retain links to already trashed members in the receipt only.
      for (final r in db.select(
        '''SELECT m.note_id,n.rev,n.deleted_at FROM home_members m
           JOIN notes n ON n.id=m.note_id WHERE m.folder_id=?''',
        [f.id],
      )) {
        final key = r['note_id']! as String;
        all[key] = f.id;
        if (r['deleted_at'] case final String deletedAt) {
          alreadyTrashed[key] = (rev: r['rev']! as int, deleted: deletedAt);
        }
      }
      if (trash) delete.addAll(cur.members);
    }
    for (final key in edit.loose) {
      if (all.containsKey(key) ||
          index.owner.containsKey(key) ||
          db.select(
            'SELECT 1 FROM notes WHERE id=? AND deleted_at IS NULL AND scheduled_until IS NULL',
            [key],
          ).isEmpty) {
        return null;
      }
      delete.add(key);
      all[key] = null;
    }
    final deleted = <String, FolderStamp>{}, arrivals = <String, String>{};
    for (final key in delete) {
      final pending =
          db.select('SELECT scheduled_until FROM notes WHERE id=?', [
                key,
              ]).single['scheduled_until']
              as String?;
      if (pending != null) arrivals[key] = pending;
      notes.softDelete(key);
      if (pending != null) {
        // Same pending-row handling as SqliteScheduledNoteRepository.discard.
        db.execute('UPDATE notes SET scheduled_until=NULL WHERE id=?', [key]);
      }
      final row = db.select('SELECT rev,deleted_at FROM notes WHERE id=?', [
        key,
      ]).single;
      deleted[key] = (
        rev: row['rev']! as int,
        deleted: row['deleted_at']! as String,
      );
    }
    for (final f in targets) {
      db.execute('DELETE FROM home_members WHERE folder_id=?', [f.id]);
      db.execute('DELETE FROM home_folders WHERE id=?', [f.id]);
    }
    return FolderChange(
      FolderAction.undo,
      targets.first,
      others: targets.skip(1).toList(),
      selection: all,
      membershipToken: stamp(all.keys),
      deleted: deleted,
      alreadyTrashed: alreadyTrashed,
      arrivals: arrivals,
      loose: edit.loose,
    );
  }

  FolderChange? undoDelete() {
    for (final f in edit.targets) {
      if (index.find(f.id) != null) return null;
    }
    for (final f in edit.targets) {
      insert(f, restore: true);
    }
    final restored = <String, FolderStamp>{}, arrivals = <String, String>{};
    var skipped = 0;
    for (final e in edit.selection.entries) {
      final key = e.key;
      final stamp = edit.deleted[key] ?? edit.alreadyTrashed[key];
      final rows = db.select(
        '''SELECT n.rev,n.deleted_at,m.folder_id FROM notes n
        LEFT JOIN home_members m ON m.note_id=n.id
        JOIN home_member_edits e ON e.note_id=n.id AND e.token=? WHERE n.id=?''',
        [edit.membershipToken, key],
      );
      if (rows.isEmpty ||
          rows.single['folder_id'] != null ||
          (stamp != null &&
              (rows.single['rev'] != stamp.rev ||
                  rows.single['deleted_at'] != stamp.deleted))) {
        skipped++;
        continue;
      }
      if (edit.deleted[key] case final removed?) {
        notes.undelete(key);
        if (edit.arrivals[key] case final due?) {
          db.execute('UPDATE notes SET scheduled_until=? WHERE id=?', [
            due,
            key,
          ]);
          notes.deleteSearchRow(key);
          arrivals[key] = due;
        }
        restored[key] = removed;
      }
      db.execute('DELETE FROM home_member_edits WHERE note_id=?', [key]);
      if (e.value != null) {
        db.execute('INSERT INTO home_members(note_id,folder_id) VALUES(?,?)', [
          key,
          e.value,
        ]);
      }
    }
    return FolderChange(
      FolderAction.undo,
      folder,
      selection: edit.selection,
      deleted: restored,
      arrivals: arrivals,
      skipped: skipped,
    );
  }
}
