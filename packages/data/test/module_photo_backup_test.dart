import 'dart:io';

import 'package:archive/archive.dart';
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

  const missing =
      'module-beauty_services-01234567-89ab-7cde-8123-456789abcdef.png';
  const healthy = 'module-1796660000000.jpg';

  test('ordinary backup checks owned photos; rescue preserves the record and inventory', () {
    final media = Directory(p.join(first.path, 'media'))..createSync();
    final db = NexDatabase.open(p.join(first.path, 'nex.sqlite'));
    addTearDown(db.close);
    final records = SqliteModuleRecordRepository(db);
    records.put('beauty_services', 'page', 'missing', {
      'template': 'nails',
      'archived': true,
      'reference': missing,
    });
    records.put('beauty_services', 'draft', 'page:nails:new', {
      'base': '{}',
      'fields': {'photo': 'module-1796660000001.png'},
    });
    records.put('beauty_services', 'page', 'healthy', {
      'template': 'nails',
      'photo': healthy,
    });
    records.put('beauty_services', 'page', 'external', {
      'template': 'nails',
      'photo': 'https://example.org/$missing',
      'reference': 'paper-file.jpg',
    });
    File(p.join(media.path, healthy)).writeAsBytesSync([1, 2, 3]);
    final backupDir = p.join(first.path, 'backups');
    expect(
      () => NexBackupArchive.create(
        database: db,
        mediaDir: media.path,
        backupDir: backupDir,
      ),
      throwsStateError,
    );

    final rescue = NexBackupArchive.create(
      database: db,
      mediaDir: media.path,
      backupDir: backupDir,
      allowMissingMedia: true,
    );
    expect(
      NexBackupArchive.missingMedia(rescue.path),
      unorderedEquals([missing, 'module-1796660000001.png']),
    );
    final target = p.join(second.path, 'nex.sqlite');
    final targetMedia = p.join(second.path, 'media');
    NexBackupArchive.restore(
      liveDbPath: target,
      mediaDir: targetMedia,
      backupFile: rescue.path,
    );
    final restored = NexDatabase.open(target);
    addTearDown(restored.close);
    final pages = SqliteModuleRecordRepository(restored);
    expect(
      pages.get('beauty_services', 'page', 'missing')!.body['reference'],
      missing,
    );
    expect(
      pages.get('beauty_services', 'page', 'external')!.body['reference'],
      'paper-file.jpg',
    );
    expect(pages.get('beauty_services', 'draft', 'page:nails:new'), isNotNull);
    expect(File(p.join(targetMedia, healthy)).readAsBytesSync(), [1, 2, 3]);
    expect(File(p.join(targetMedia, missing)).existsSync(), isFalse);
  });

  test('staged restore rejects an omitted notebook photo before swapping live data', () {
    final sourceMedia = Directory(p.join(first.path, 'media'))..createSync();
    File(p.join(sourceMedia.path, missing)).writeAsBytesSync([1]);
    File(p.join(sourceMedia.path, healthy)).writeAsBytesSync([2]);
    final db = NexDatabase.open(p.join(first.path, 'nex.sqlite'));
    addTearDown(db.close);
    final pages = SqliteModuleRecordRepository(db);
    pages.put('beauty_services', 'page', 'photo', {
      'template': 'nails',
      'photo': missing,
    });
    final ordinary = NexBackupArchive.create(
      database: db,
      mediaDir: sourceMedia.path,
      backupDir: p.join(first.path, 'backups'),
    );
    final archive = ZipDecoder().decodeBytes(ordinary.readAsBytesSync());
    final incomplete = Archive();
    for (final entry in archive.files) {
      if (entry.name != 'media/$missing') incomplete.addFile(entry);
    }
    final backup = File(p.join(first.path, 'incomplete.nexbak'))
      ..writeAsBytesSync(ZipEncoder().encode(incomplete));
    final target = p.join(second.path, 'nex.sqlite');
    final live = NexDatabase.open(target);
    SqliteModuleRecordRepository(live)
        .put('beauty_services', 'page', 'keep', {'template': 'nails'});
    live.close();
    final targetMedia = Directory(p.join(second.path, 'media'))..createSync();
    final liveFile = File(p.join(targetMedia.path, missing))
      ..writeAsBytesSync([9]);
    expect(
      () => NexBackupArchive.restore(
        liveDbPath: target,
        mediaDir: targetMedia.path,
        backupFile: backup.path,
      ),
      throwsFormatException,
    );
    final restored = NexDatabase.open(target);
    addTearDown(restored.close);
    final records = SqliteModuleRecordRepository(restored);
    expect(records.list('beauty_services', 'page').single.id, 'keep');
    expect(liveFile.readAsBytesSync(), [9]);
  });
}
