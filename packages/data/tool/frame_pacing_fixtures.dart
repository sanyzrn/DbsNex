// Generate isolated test backups. Never open the developer's library.
// dart run tool/frame_pacing_fixtures.dart /path/to/new/output
import 'dart:io';

import 'package:nex_data/nex_data.dart';
import 'package:path/path.dart' as p;

const _size = 20000;

void main(List<String> args) {
  if (args.length != 1) {
    throw ArgumentError('Provide a new directory for the three test backups.');
  }
  final output = Directory(args.single).absolute;
  if (output.existsSync()) throw ArgumentError('Directory already exists.');
  output.createSync(recursive: true);
  final tmp = Directory.systemTemp.createTempSync('nex-profile-fixtures-');
  try {
    final library = NexDatabase.open(p.join(tmp.path, 'seed.sqlite'));
    try {
      final db = library.db;
      final repo = SqliteNoteRepository(library);
      final start = DateTime.utc(2025);
      db.execute('BEGIN IMMEDIATE');
      for (var t = 0; t < 12; t++) {
        db.execute('INSERT INTO tags(id,name,created_at) VALUES(?,?,?)', [
          'tag-$t',
          'Test $t',
          start.toIso8601String(),
        ]);
      }
      for (var i = 0; i < _size; i++) {
        final time = start.add(Duration(minutes: i * 5)).toIso8601String();
        final checklist = i % 7 == 0;
        final content = checklist
            ? '- [x] Bread\n- [ ] Milk $i\n- [ ] Eggs'
            : i % 23 == 1
            ? '# Journal $i\n\n${"lorem ipsum *emphasis* یادداشت " * 2048}'
            : 'Journal $i — یادداشت ${"review " * (1 + i % 32)}';
        db.execute(
          '''
INSERT INTO notes(id,type,content,title,created_at,updated_at,device_id,rev,sync_state)
VALUES(?,?,?,?,?,?,'profile',1,'synced')
''',
          [
            'sample-$i',
            checklist ? 'checklist' : 'text',
            content,
            i >= _size - 2 ? 'tailneedle $i' : null,
            time,
            time,
          ],
        );
        if (i % 3 == 0) {
          db.execute('INSERT INTO note_tags(note_id,tag_id) VALUES(?,?)', [
            'sample-$i',
            'tag-${(i ~/ 3) % 12}',
          ]);
        }
      }
      db.execute('COMMIT');
      repo.repairSearchIndex();

      void save(String variant) {
        final backup = NexBackupArchive.create(
          database: library,
          mediaDir: p.join(tmp.path, 'media'),
          backupDir: tmp.path,
        );
        final file = backup.copySync(p.join(output.path, '$variant.nexbak'));
        NexBackupArchive.validate(file.path);
        final dir = Directory(p.join(tmp.path, variant))..createSync();
        final restored = p.join(dir.path, 'restored.sqlite');
        NexBackupArchive.restore(
          liveDbPath: restored,
          mediaDir: p.join(dir.path, 'media'),
          backupFile: file.path,
        );
        final check = NexDatabase.open(restored);
        try {
          final count = check.db
              .select('SELECT count(*) FROM notes_fts')
              .single
              .values
              .first;
          final expected = switch (variant) {
            'healthy' => _size,
            'upgrade' => _size - 1,
            _ => 0,
          };
          if (count != expected) {
            throw StateError('Unexpected index size $count');
          }
          final reader = SqliteNoteRepository(check)..repairSearchIndex();
          final matches = reader.search(
            const SearchFilters(query: 'tailneedle'),
          );
          if (matches.length != 2 ||
              !matches.map((n) => n.id).toSet().containsAll({
                'sample-19998',
                'sample-19999',
              })) {
            throw StateError('Unexpected matches in $variant');
          }
          print(
            '$variant: $count postings on restore, two matches after repair',
          );
        } finally {
          check.close();
        }
      }

      save('healthy');
      db.execute("DELETE FROM nex_meta WHERE key = 'search_text_version'");
      db.execute("UPDATE notes_fts SET content = 'legacy' WHERE rowid = ?", [
        _size - 1,
      ]);
      db.execute('DELETE FROM notes_fts WHERE rowid = ?', [_size]);
      save('upgrade');
      db.execute('DELETE FROM notes_fts');
      save('empty-index');
    } finally {
      library.close();
    }
  } finally {
    tmp.deleteSync(recursive: true);
  }
}
