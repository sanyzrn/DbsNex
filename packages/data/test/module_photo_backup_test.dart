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

  for (final (module, kind, photo) in [
    ('beauty_services', 'page', 'module-1796660000000000.png'),
    (
      'beauty_services',
      'page',
      'module-beauty_services-01234567-89ab-7cde-8123-456789abcdef.png',
    ),
    (
      'habits',
      'dayNote',
      'module-habits-01234567-89ab-7cde-8123-456789abcdef.png',
    ),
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
      final id = module == 'habits' ? 'h1:2026-12-05' : 'p1';
      final body = <String, Object?>{
        'photo': photo,
        if (module == 'habits') ...{
          'habit': 'h1',
          'date': '2026-12-05',
          'note': 'یادداشت روزانه',
        } else ...{
          'template': 'nails',
          'person': {'id': 'sara', 'name': 'Sara'},
          'visitDate': '2026-12-05',
        },
      };
      records.put(module, kind, id, body);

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
      final page = restoredRecords.get(module, kind, id);
      expect(page!.body, body);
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
    const missingCover =
        'module-my_library-01960000-0000-7000-8000-000000000099.jpg';
    records.put('my_library', 'page', 'missing-cover', {
      'template': 'books',
      'photo': missingCover,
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
      unorderedEquals([missing, 'module-1796660000001.png', missingCover]),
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
      pages.get('my_library', 'page', 'missing-cover')!.body['photo'],
      missingCover,
    );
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

  test('backup and restore cover owned photos across modules, before/after, covers, custom fields, rows, and drafts while ignoring external/arbitrary paths', () {
    const beforePhoto =
        'module-beauty_services-01960000-0000-7000-8000-000000000001.jpg';
    const resultPhoto =
        'module-beauty_services-01960000-0000-7000-8000-000000000002.jpg';
    const orderBefore =
        'module-orders_projects-01960000-0000-7000-8000-000000000003.png';
    const orderAfter =
        'module-orders_projects-01960000-0000-7000-8000-000000000004.png';
    const draftPhoto =
        'module-orders_projects-01960000-0000-7000-8000-000000000005.png';
    const bookCover =
        'module-my_library-01960000-0000-7000-8000-000000000006.webp';
    const customFieldPhoto =
        'module-home_care-01960000-0000-7000-8000-000000000007.jpg';
    const rowPhoto =
        'module-home_care-01960000-0000-7000-8000-000000000008.jpg';
    const discardedDraftPhoto =
        'module-my_library-01960000-0000-7000-8000-000000000009.jpg';

    final media = Directory(p.join(first.path, 'media'))
      ..createSync(recursive: true);
    final ownedBytes = <String, List<int>>{
      beforePhoto: [10, 11, 12],
      resultPhoto: [20, 21, 22],
      orderBefore: [30, 31, 32],
      orderAfter: [40, 41, 42],
      draftPhoto: [50, 51, 52],
      bookCover: [60, 61, 62],
      customFieldPhoto: [70, 71, 72],
      rowPhoto: [80, 81, 82],
    };
    for (final entry in ownedBytes.entries) {
      File(p.join(media.path, entry.key)).writeAsBytesSync(entry.value);
    }

    final db = NexDatabase.open(p.join(first.path, 'nex.sqlite'));
    addTearDown(db.close);
    final records = SqliteModuleRecordRepository(db);
    records.put('beauty_services', 'page', 'b1', {
      'template': 'skin',
      'beforePhoto': beforePhoto,
      'resultPhoto': resultPhoto,
    });
    records.put('orders_projects', 'page', 'o1', {
      'template': 'project_log',
      'before': orderBefore,
      'after': orderAfter,
    });
    records.put('orders_projects', 'draft', 'page:project_log:new', {
      'base': '{}',
      'fields': {'before': draftPhoto},
    });
    records.put('my_library', 'page', 'book1', {
      'template': 'books',
      'photo': bookCover,
      // Cross-module filename, URL, arbitrary path, and plain name are NOT
      // owned by my_library and must not be treated as backup photos.
      'notes': 'https://example.org/cover.jpg',
      'externalPath': '/tmp/local-photo.jpg',
      'plainName': 'cover.jpg',
      'legacyLookingText': 'module-123456789.jpg',
      'wrongModule': beforePhoto,
    });
    records.put('my_library', 'draft', 'page:books:discarded', {
      'discarded': true,
      'fields': {'photo': discardedDraftPhoto},
    });
    records.put('home_care', 'page', 'hc1', {
      'template': 'appliance_care',
      'custom_photo_1': customFieldPhoto,
      'items': [
        {'label': 'Filter', 'snap': rowPhoto},
      ],
    });

    final backups = Directory(p.join(first.path, 'backups'))
      ..createSync(recursive: true);
    final backup = NexBackupArchive.create(
      database: db,
      mediaDir: media.path,
      backupDir: backups.path,
    );

    final freshMedia = Directory(p.join(second.path, 'media'))
      ..createSync(recursive: true);
    final freshPath = p.join(second.path, 'nex.sqlite');
    NexBackupArchive.restore(
      liveDbPath: freshPath,
      mediaDir: freshMedia.path,
      backupFile: backup.path,
    );

    // Every owned photo across all modules/fields/rows/drafts opens with exact bytes.
    for (final entry in ownedBytes.entries) {
      final restoredFile = File(p.join(freshMedia.path, entry.key));
      expect(restoredFile.existsSync(), isTrue, reason: entry.key);
      expect(restoredFile.readAsBytesSync(), entry.value, reason: entry.key);
    }

    // Omitting a non-beauty photo (e.g. bookCover) from an archive must fail staged restore.
    final archive = ZipDecoder().decodeBytes(backup.readAsBytesSync());
    final incomplete = Archive();
    for (final entry in archive.files) {
      if (entry.name != 'media/$bookCover') incomplete.addFile(entry);
    }
    final broken = File(p.join(first.path, 'broken_book.nexbak'))
      ..writeAsBytesSync(ZipEncoder().encode(incomplete));
    expect(
      () => NexBackupArchive.restore(
        liveDbPath: p.join(second.path, 'reject.sqlite'),
        mediaDir: p.join(second.path, 'reject_media'),
        backupFile: broken.path,
      ),
      throwsFormatException,
    );
  });

  test('book-scoped notebook pages and active drafts back up and restore isolated photos', () {
    final media = Directory(p.join(first.path, 'media'))
      ..createSync(recursive: true);
    final db = NexDatabase.open(p.join(first.path, 'nex.sqlite'));
    addTearDown(db.close);
    final records = SqliteModuleRecordRepository(db);

    const book1Photo =
        'module-notebooks-01960000-0000-7000-8000-000000000101.png';
    const book2Photo =
        'module-notebooks-01960000-0000-7000-8000-000000000102.png';
    const book1DraftPhoto =
        'module-notebooks-01960000-0000-7000-8000-000000000103.jpg';
    const discardedDraftPhoto =
        'module-notebooks-01960000-0000-7000-8000-000000000104.jpg';

    File(p.join(media.path, book1Photo)).writeAsBytesSync([11, 12, 13]);
    File(p.join(media.path, book2Photo)).writeAsBytesSync([21, 22, 23]);
    File(p.join(media.path, book1DraftPhoto)).writeAsBytesSync([31, 32, 33]);

    records.put('notebooks', 'b:book-1:page', 'p1', {
      'template': 'tailoring',
      'photo': book1Photo,
    });
    records.put('notebooks', 'b:book-2:page', 'p1', {
      'template': 'tailoring',
      'photo': book2Photo,
    });
    records.put('notebooks', 'b:book-1:draft', 'page:tailoring:new', {
      'base': '{}',
      'fields': {'photo': book1DraftPhoto},
    });
    records.put('notebooks', 'b:book-2:draft', 'page:tailoring:old', {
      'base': '{}',
      'discarded': true,
      'fields': {'photo': discardedDraftPhoto},
    });

    final backup = NexBackupArchive.create(
      database: db,
      mediaDir: media.path,
      backupDir: p.join(first.path, 'backups'),
    );

    final freshMedia = Directory(p.join(second.path, 'media'))
      ..createSync(recursive: true);
    final freshPath = p.join(second.path, 'nex.sqlite');
    NexBackupArchive.restore(
      liveDbPath: freshPath,
      mediaDir: freshMedia.path,
      backupFile: backup.path,
    );

    expect(File(p.join(freshMedia.path, book1Photo)).readAsBytesSync(), [
      11,
      12,
      13,
    ]);
    expect(File(p.join(freshMedia.path, book2Photo)).readAsBytesSync(), [
      21,
      22,
      23,
    ]);
    expect(File(p.join(freshMedia.path, book1DraftPhoto)).readAsBytesSync(), [
      31,
      32,
      33,
    ]);
    expect(
      File(p.join(freshMedia.path, discardedDraftPhoto)).existsSync(),
      isFalse,
    );
  });
}
