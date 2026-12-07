import 'dart:io';

import 'package:nex_data/nex_data.dart';
import 'package:path/path.dart' as p;
import 'package:test/test.dart';

/// A module photo on a real journey off one phone and onto another: the
/// record's reference is a bare filename, the file rides in the backup,
/// and the restored library opens the same bytes under its own media root.
void main() {
  late Directory first;
  late Directory second;

  setUp(() {
    first = Directory.systemTemp.createTempSync('nex_photo_backup_from_');
    second = Directory.systemTemp.createTempSync('nex_photo_backup_to_');
  });

  tearDown(() {
    for (final dir in [first, second]) {
      if (dir.existsSync()) dir.deleteSync(recursive: true);
    }
  });

  for (final photo in [
    'module-1796660000000000.png',
    'module-beauty_services-01234567-89ab-7cde-8123-456789abcdef.png',
  ]) {
    test('backup restores $photo to another library', () {
      // A library on the first phone, with a notebook page and its photo.
      final media = Directory(p.join(first.path, 'media'))
        ..createSync(recursive: true);
      final db = NexDatabase.open(p.join(first.path, 'nex.sqlite'));
      addTearDown(db.close);
      final png = List<int>.filled(64, 7);
      File(p.join(media.path, photo)).writeAsBytesSync(png);
      final records = SqliteModuleRecordRepository(db);
      records.put('beauty_services', 'page', 'p1', {
        'template': 'nails',
        'photo': photo,
        'person': {'id': 'sara', 'name': 'Sara'},
        'visitDate': '2026-12-05',
      });

      final backups = Directory(p.join(first.path, 'backups'))
        ..createSync(recursive: true);
      final backup = NexBackupArchive.create(
        database: db,
        mediaDir: media.path,
        backupDir: backups.path,
      );
      expect(backup.existsSync(), isTrue);

      // Another installation: its own database and media root, nothing else.
      // The restore happens against a closed database, the way the app
      // closes its library before restoring onto it.
      final freshMedia = Directory(p.join(second.path, 'media'))
        ..createSync(recursive: true);
      final freshPath = p.join(second.path, 'nex.sqlite');
      NexBackupArchive.restore(
        liveDbPath: freshPath,
        mediaDir: freshMedia.path,
        backupFile: backup.path,
      );
      final fresh = NexDatabase.open(freshPath);
      addTearDown(fresh.close);

      // The photo itself is there — not a surviving string or a thumbnail.
      final restored = File(p.join(freshMedia.path, photo));
      expect(restored.existsSync(), isTrue);
      expect(restored.readAsBytesSync(), png);

      // And the record still names it, by the same relative reference, so
      // the restored library resolves it under its own sandbox paths.
      final restoredRecords = SqliteModuleRecordRepository(fresh);
      final page = restoredRecords.get('beauty_services', 'page', 'p1');
      expect(page!.body['photo'], photo);
      expect(
        p.canonicalize(p.join(freshMedia.path, page.body['photo'] as String)),
        p.canonicalize(restored.path),
      );
    });
  }
}
