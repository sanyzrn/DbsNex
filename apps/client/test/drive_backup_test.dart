import 'dart:io';

import 'package:archive/archive_io.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nex_client/l10n/app_localizations.dart';
import 'package:nex_client/platform/article_document.dart';
import 'package:nex_client/platform/full_backup.dart';
import 'package:nex_client/platform/nex_services.dart';
import 'package:nex_client/restart_scope.dart';
import 'package:nex_client/screens/backup_screen.dart';
import 'package:nex_client/widgets/recovery_code.dart';
import 'package:nex_data/nex_data.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider_platform_interface/path_provider_platform_interface.dart';

import 'modules/installments/fixtures.dart';
import 'support/nex_harness.dart';

class _Paths extends PathProviderPlatform {
  _Paths(this.path);

  String path;

  @override
  Future<String?> getTemporaryPath() async => path;

  @override
  Future<String?> getApplicationSupportPath() async => path;
}

void main() {
  testWidgets('Backup settings save and restore a protected Android file', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(800, 1400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    final sender = await NexTestHarness.create(name: 'nex_drive_sender_');
    addTearDown(sender.dispose);
    final cache = _Paths(sender.root.path);
    final oldPaths = PathProviderPlatform.instance;
    PathProviderPlatform.instance = cache;
    addTearDown(() => PathProviderPlatform.instance = oldPaths);

    final note = (await sender.services.captureText('Note with attachment'))!;
    final due = DateTime.utc(2035, 1, 10, 12);
    await sender.db.setDueAt(note.id, due);
    final data = Uint8List.fromList([1, 2, 3, 4]);
    final attachment = File(p.join(sender.mediaDir, 'test.pdf'))
      ..writeAsBytesSync(data);
    expect(
      await sender.db.attachmentAdd(
        note.id,
        kind: AttachmentKind.file,
        mediaUri: attachment.path,
        mediaHash: sha256OfBytes(data),
      ),
      isNotNull,
    );
    const photoName =
        'module-beauty_services-01234567-89ab-7cde-8123-456789abcdef.png';
    File(p.join(sender.mediaDir, photoName)).writeAsBytesSync(data);
    await sender.db.modulePut('beauty_services', 'page', 'page-1', {
      'template': 'nails',
      'photo': photoName,
    });
    final purchase = purchaseBody(
      rows: [rowBody('r1', 300000, due: '2035-01-10')],
      events: [eventBody('p1', 'r1', 'payment', '2035-01-01', amount: 100000)],
      remind: true,
    );
    await sender.db.modulePut(
      'installments',
      'purchase',
      'purchase-1',
      purchase,
    );
    await sender.db.modulePut('installments', '__reminder', 'due-1', {
      'sourceKind': 'purchase',
      'sourceId': 'purchase-1',
      'at': due.toIso8601String(),
      'title': 'Installment due',
      'body': 'Test reminder',
    });

    const channel = MethodChannel('nex/os_capture');
    final messenger = tester.binding.defaultBinaryMessenger;
    addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
    final selected = File(p.join(sender.root.path, 'drive-copy.bin'));
    String? outgoing;
    String? pickedCopy;
    messenger.setMockMethodCallHandler(channel, (call) async {
      switch (call.method) {
        case 'saveToDevice':
          outgoing = call.arguments['path'] as String;
          expect(call.arguments['name'], endsWith('.nexfull'));
          File(outgoing!).copySync(selected.path);
          return 'saved';
        case 'pickFile':
          expect(call.arguments, {'backup': true});
          final staging = Directory(
            p.join(cache.path, '00000000-0000-4000-8000-000000000000'),
          )..createSync();
          pickedCopy = selected.copySync(p.join(staging.path, 'file.bin')).path;
          return {'path': pickedCopy, 'filename': 'drive-copy.bin'};
        default:
          throw MissingPluginException(call.method);
      }
    });

    var restarted = false;
    Future<void> openBackup(NexTestHarness device) async {
      await tester.pumpWidget(
        MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: NexRestartScope(
            restart: () => restarted = true,
            child: BackupScreen(
              key: ValueKey(device.root.path),
              services: device.services,
              preferences: device.preferences,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
    }

    Future<void> waitUntil(bool Function() done) async {
      for (var i = 0; !done() && i < 150; i++) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 20)),
        );
        await tester.pump(const Duration(milliseconds: 20));
      }
      expect(done(), isTrue);
    }

    await openBackup(sender);
    await tester.tap(find.text('Complete device backup'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    final code = tester
        .widget<NexRecoveryCode>(find.byType(NexRecoveryCode))
        .code;
    final chooseLocation = find.widgetWithText(
      FilledButton,
      'Choose where to save',
    );
    expect(tester.widget<FilledButton>(chooseLocation).onPressed, isNull);
    await tester.tap(find.text('I saved the recovery code somewhere safe'));
    await tester.pump();
    await tester.tap(chooseLocation);
    await tester.pump();
    await waitUntil(() => outgoing != null && !File(outgoing!).existsSync());
    expect(FullBackup.isFullBackup(selected.path), isTrue);
    final input = InputFileStream(selected.path);
    try {
      final zip = ZipDecoder().decodeStream(input, verify: true);
      expect(zip.files.map((entry) => entry.name), ['sealed.nexfull']);
    } finally {
      input.closeSync();
    }

    FlutterSecureStorage.setMockInitialValues({});
    final receiver = await NexTestHarness.create(name: 'nex_drive_receiver_');
    addTearDown(receiver.dispose);
    cache.path = receiver.root.path;
    final current = (await receiver.services.captureText('On this phone'))!;
    await openBackup(receiver);
    await tester.tap(find.text('Restore or import from a file'));
    await tester.pump();
    final confirmation = find.textContaining(
      'Replace the current library and settings',
    );
    await waitUntil(() => confirmation.evaluate().isNotEmpty);
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.textContaining('drive-copy.bin'), findsOneWidget);
    expect(restarted, isFalse);
    await tester.tap(find.widgetWithText(FilledButton, 'Restore'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    await tester.enterText(find.byType(TextField), code);
    await tester.tap(find.widgetWithText(FilledButton, 'Restore'));
    await tester.pump();
    await waitUntil(() => restarted && !File(pickedCopy!).existsSync());
    expect(selected.existsSync(), isTrue);

    final restored = NexDatabase.open(receiver.dbPath);
    try {
      final notes = SqliteNoteRepository(restored);
      expect(notes.getById(current.id), isNull);
      expect(notes.getById(note.id)?.content, 'Note with attachment');
      expect(notes.getById(note.id)?.dueAt, due);
      final files = SqliteAttachmentRepository(notes, localDeviceId: 'test');
      final restoredAttachment = files.forNote(note.id).single;
      expect(
        p.isWithin(receiver.mediaDir, restoredAttachment.mediaUri),
        isTrue,
      );
      expect(File(restoredAttachment.mediaUri).readAsBytesSync(), data);
      final records = SqliteModuleRecordRepository(restored);
      expect(
        records.get('beauty_services', 'page', 'page-1')?.body['photo'],
        photoName,
      );
      expect(
        File(p.join(receiver.mediaDir, photoName)).readAsBytesSync(),
        data,
      );
      expect(
        records.get('installments', 'purchase', 'purchase-1')?.body,
        purchase,
      );
      expect(
        records.get('installments', '__reminder', 'due-1')?.body['at'],
        due.toIso8601String(),
      );
    } finally {
      restored.close();
    }
    final safety = Directory(p.join(receiver.backupDir, 'before-restore'));
    expect(safety.listSync().whereType<File>(), hasLength(1));
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('Wrong recovery code retries without re-picking the Drive file', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(800, 1400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    final sender = await NexTestHarness.create(name: 'nex_drive_retry_s_');
    addTearDown(sender.dispose);
    final cache = _Paths(sender.root.path);
    final oldPaths = PathProviderPlatform.instance;
    PathProviderPlatform.instance = cache;
    addTearDown(() => PathProviderPlatform.instance = oldPaths);

    final sourceNote = (await sender.services.captureText(
      'Encrypted Drive note',
    ))!;
    final code = FullBackup.newKey();
    final exported = (await tester.runAsync(
      () => sender.services.exportFullBackup(
        code,
        includeModel: false,
        encryptLibrary: true,
      ),
    ))!;
    final driveFile = File(p.join(sender.root.path, 'drive-backup.bin'));
    File(exported).copySync(driveFile.path);
    File(exported).deleteSync();

    FlutterSecureStorage.setMockInitialValues({});
    final receiver = await NexTestHarness.create(name: 'nex_drive_retry_r_');
    addTearDown(receiver.dispose);
    cache.path = receiver.root.path;
    final existingNote = (await receiver.services.captureText(
      'Existing phone note',
    ))!;
    const article = NexArticleDocument(
      url: 'https://example.com/device-only',
      title: 'Device-only article',
      blocks: [
        NexArticleBlock(
          kind: NexArticleBlockKind.paragraph,
          text: 'Offline text',
        ),
      ],
    );
    final savedLink = (await receiver.services.captureLink(article.url))!;
    expect(
      await receiver.services.articles.save(savedLink.id, article),
      isNotNull,
    );
    final offline = File(
      p.join(receiver.root.path, 'saved_articles', '${savedLink.id}.json'),
    );

    const channel = MethodChannel('nex/os_capture');
    final messenger = tester.binding.defaultBinaryMessenger;
    addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
    var pickCalls = 0;
    String? pickedCopy;
    messenger.setMockMethodCallHandler(channel, (call) async {
      if (call.method != 'pickFile') throw MissingPluginException(call.method);
      pickCalls++;
      final staging = Directory(
        p.join(cache.path, '00000000-0000-4000-8000-000000000001'),
      )..createSync();
      pickedCopy = driveFile.copySync(p.join(staging.path, 'file.bin')).path;
      return {'path': pickedCopy, 'filename': 'drive-backup.bin'};
    });

    var restarted = false;
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: NexRestartScope(
          restart: () => restarted = true,
          child: BackupScreen(
            services: receiver.services,
            preferences: receiver.preferences,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    Future<void> waitUntil(bool Function() done) async {
      for (var i = 0; !done() && i < 150; i++) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 20)),
        );
        await tester.pump(const Duration(milliseconds: 20));
      }
      expect(done(), isTrue);
    }

    await tester.tap(find.text('Restore or import from a file'));
    await tester.pump();
    await waitUntil(
      () => find
          .textContaining('Replace the current library and settings')
          .evaluate()
          .isNotEmpty,
    );
    await tester.pump(const Duration(milliseconds: 400));
    await tester.tap(find.widgetWithText(FilledButton, 'Restore'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    // Enter the wrong recovery code first.
    await tester.enterText(find.byType(TextField), FullBackup.newKey());
    await tester.pump();
    await tester.tap(find.widgetWithText(FilledButton, 'Restore'));
    await tester.pump();
    await waitUntil(
      () => find.textContaining('Wrong recovery code').evaluate().isNotEmpty,
    );
    await tester.pump(const Duration(milliseconds: 400));
    expect(pickCalls, 1);
    expect(restarted, isFalse);
    expect(File(pickedCopy!).existsSync(), isTrue);
    expect(offline.existsSync(), isTrue);
    expect(
      (await receiver.services.getById(existingNote.id))?.content,
      'Existing phone note',
    );

    // Now fix the code in place without re-picking from Drive.
    await tester.enterText(find.byType(TextField), code);
    await tester.pump();
    await tester.tap(find.widgetWithText(FilledButton, 'Restore'));
    await tester.pump();
    await waitUntil(() => restarted && !File(pickedCopy!).existsSync());
    expect(pickCalls, 1);
    expect(offline.existsSync(), isFalse);

    final restored = NexDatabase.open(receiver.dbPath);
    try {
      final notes = SqliteNoteRepository(restored);
      expect(notes.getById(existingNote.id), isNull);
      expect(notes.getById(sourceNote.id)?.content, 'Encrypted Drive note');
    } finally {
      restored.close();
    }
    await tester.pumpWidget(const SizedBox.shrink());
  });
}
