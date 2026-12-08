import 'dart:io';

import 'package:nex_data/nex_data.dart';
import 'package:path/path.dart' as p;
import 'package:test/test.dart';

/// A module's records keep their photos as bare filenames under the media
/// root, and the sweep that tidies unreferenced strays has to respect
/// that: a file a module record still names is not a stray, whatever the
/// note tables say.
void main() {
  late NexDatabase db;
  late LibraryMaintenance maintenance;
  late Directory tmp;
  late String mediaDir;

  setUp(() {
    tmp = Directory.systemTemp.createTempSync('nex_module_photo_');
    mediaDir = p.join(tmp.path, 'media');
    Directory(mediaDir).createSync(recursive: true);
    db = NexDatabase.open(p.join(tmp.path, 'nex.sqlite'));
    maintenance = LibraryMaintenance(
      SqliteNoteRepository(db, localDeviceId: 'test'),
      mediaRoot: mediaDir,
    );
  });

  tearDown(() {
    db.close();
    tmp.deleteSync(recursive: true);
  });

  // A file older than the sweep's grace period.
  void writeStaleModulePhoto(String name) {
    final file = File(p.join(mediaDir, name))..writeAsStringSync('photo');
    final past = DateTime.now().subtract(const Duration(hours: 2));
    file.setLastModifiedSync(past);
  }

  SqliteModuleRecordRepository moduleRecords() =>
      SqliteModuleRecordRepository(db);

  test('a file a module record still names survives the sweep', () {
    writeStaleModulePhoto('module-1.png');
    moduleRecords().put('beauty_services', 'page', 'p1', {
      'template': 'nails',
      'photo': 'module-1.png',
      'person': {'id': 'sara', 'name': 'Sara'},
    });
    expect(maintenance.sweepOrphanMedia(), 0);
    expect(File(p.join(mediaDir, 'module-1.png')).existsSync(), isTrue);
  });

  test('a module photo nothing references is swept like any other stray', () {
    writeStaleModulePhoto('module-2.png');
    moduleRecords().put('beauty_services', 'page', 'p1', {
      'template': 'nails',
      'person': {'id': 'sara', 'name': 'Sara'},
    });
    expect(maintenance.sweepOrphanMedia(), 1);
    expect(File(p.join(mediaDir, 'module-2.png')).existsSync(), isFalse);
  });

  test('a name that merely appears in a record still protects its file', () {
    writeStaleModulePhoto('module-3.png');
    // Not a photo field at all — a note a person typed about the file. The
    // only cost of protecting it is a file that outlives its usefulness.
    moduleRecords().put('beauty_services', 'page', 'p1', {
      'template': 'nails',
      'design': 'ask about module-3.png next time',
    });
    expect(maintenance.sweepOrphanMedia(), 0);
  });

  test('a shared photo survives until the last archived or draft reference is gone', () {
    const photo =
        'module-beauty_services-01234567-89ab-7cde-8123-456789abcdef.png';
    writeStaleModulePhoto(photo);
    final records = moduleRecords();
    records.put('beauty_services', 'page', 'one', {'photo': photo});
    records.put('beauty_services', 'page', 'two', {
      'template': 'tattoo',
      'reference': photo,
      'archived': true,
    });
    records.put('personal_journals', 'draft', 'three', {
      'fields': {
        'rows': [
          {'unknownPhotoField': photo},
        ],
      },
    });
    records.delete('beauty_services', 'page', 'one');
    expect(maintenance.sweepOrphanMedia(), 0);
    records.delete('beauty_services', 'page', 'two');
    expect(maintenance.sweepOrphanMedia(), 0);
    records.delete('personal_journals', 'draft', 'three');
    expect(maintenance.sweepOrphanMedia(), 1);
    expect(File(p.join(mediaDir, photo)).existsSync(), isFalse);
  });

  test('plain legacy filename references protect existing bytes', () {
    const photo = 'old gallery photo.jpg';
    writeStaleModulePhoto(photo);
    moduleRecords().put('beauty_services', 'page', 'p1', {
      'template': 'nails',
      'photo': photo,
    });
    expect(maintenance.sweepOrphanMedia(), 0);
    expect(File(p.join(mediaDir, photo)).readAsStringSync(), 'photo');
  });

  test('a fresh module photo is left alone, like any capture mid-flight', () {
    final file = File(p.join(mediaDir, 'module-4.png'))
      ..writeAsStringSync('photo');
    expect(maintenance.sweepOrphanMedia(), 0);
    expect(file.existsSync(), isTrue);
  });
}
