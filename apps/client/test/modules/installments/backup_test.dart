import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:nex_client/modules/installments/dues.dart';
import 'package:nex_client/modules/installments/model.dart';
import 'package:nex_client/modules/installments/totals.dart';
import 'package:nex_data/nex_data.dart';
import 'package:path/path.dart' as p;

import '../../support/nex_harness.dart';
import 'fixtures.dart';

void main() {
  test('a full backup brings back rows, payments and reminders', () async {
    final h = await NexTestHarness.create(name: 'installments_backup_');
    addTearDown(h.dispose);
    final body = {
      ...purchaseBody(
        rows: [
          rowBody('r1', 300000, due: '2026-02-01'),
          rowBody('r2', 300000, due: '2026-03-01'),
        ],
        events: [
          eventBody('e1', 'r1', 'payment', '2026-01-20', amount: 100000),
        ],
        remind: true,
      ),
      'receiptRef': 'note:receipt-1',
    };
    await h.services.worker.modulePut('installments', 'purchase', 'p1', body);
    await h.services.worker.modulePut(
      'installments',
      '__reminder',
      'instalment:r1:due:0',
      {
        'sourceKind': 'purchase',
        'sourceId': 'p1',
        'at': DateTime.utc(2026, 1, 30).toIso8601String(),
        'title': 'My Installments',
        'body': 'An instalment is due.',
      },
    );

    final backupDir = Directory.systemTemp.createTempSync('installments_bk_');
    addTearDown(() => backupDir.deleteSync(recursive: true));
    final source = NexDatabase.open(h.dbPath);
    final backup = NexBackupArchive.create(
      database: source,
      mediaDir: h.mediaDir,
      backupDir: backupDir.path,
    );
    source.close();

    final restoreDir = Directory.systemTemp.createTempSync('installments_rs_');
    addTearDown(() => restoreDir.deleteSync(recursive: true));
    final restoredPath = p.join(restoreDir.path, 'restored.sqlite');
    NexBackupArchive.restore(
      liveDbPath: restoredPath,
      mediaDir: p.join(restoreDir.path, 'media'),
      backupFile: backup.path,
    );

    final restored = NexDatabase.open(restoredPath);
    try {
      final repo = SqliteModuleRecordRepository(restored);
      final record = InstalmentRecord.fromRecord(
        repo.get('installments', 'purchase', 'p1')!,
      );
      expect(record.valid, isTrue);
      expect(record.rows, hasLength(2));
      expect(record.events.single.kind, 'payment');
      expect(
        record.standing('r1', DateTime(2026, 2, 2)).remaining,
        BigInt.from(200000),
      );
      expect(record.remind, isTrue);
      expect(record.raw['receiptRef'], 'note:receipt-1');
      final reminders = repo.list('installments', '__reminder');
      expect(reminders, hasLength(1));
      expect(reminders.single.id, 'instalment:r1:due:0');

      final lines = InstallmentDues([
        record,
      ], today: DateTime(2026, 1, 15)).lines();
      final totals = InstallmentTotals.of(
        lines,
        today: DateTime(2026, 1, 15),
        solar: true,
      );
      expect(totals.total, BigInt.from(500000));
    } finally {
      restored.close();
    }
  });
}
