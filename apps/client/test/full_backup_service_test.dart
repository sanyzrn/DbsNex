import 'dart:io';
import 'dart:typed_data';

import 'package:nex_ai/cloud.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:path_provider_platform_interface/path_provider_platform_interface.dart';
import 'package:nex_data/nex_data.dart';
import 'package:nex_client/platform/article_document.dart';
import 'package:nex_client/platform/article_store.dart';
import 'package:nex_client/platform/backup_policy.dart';
import 'package:nex_client/platform/nex_preferences.dart';
import 'package:nex_client/platform/nex_services.dart';
import 'package:nex_client/platform/full_backup.dart';
import 'package:nex_client/platform/vault_store.dart';
import 'package:nex_client/platform/vault_files.dart';

import 'support/in_process_db.dart';

class _Paths extends PathProviderPlatform {
  _Paths(this.root);
  final String root;
  @override
  Future<String?> getTemporaryPath() async => root;
  @override
  Future<String?> getApplicationSupportPath() async => root;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test(
    // Exercise authenticated recovery through the same service the UI uses.
    'complete backup restores library and settings together and clears recovery journal',
    () async {
      final root = Directory.systemTemp.createTempSync('nex-full-service-');
      final oldPaths = PathProviderPlatform.instance;
      PathProviderPlatform.instance = _Paths(root.path);
      addTearDown(() {
        PathProviderPlatform.instance = oldPaths;
        root.deleteSync(recursive: true);
      });
      SharedPreferences.setMockInitialValues({});
      FlutterSecureStorage.setMockInitialValues({});
      final preferences = await NexPreferences.load();
      final media = Directory('${root.path}/media')..createSync();
      final backups = Directory('${root.path}/backups')..createSync();
      final db = '${root.path}/nex.sqlite';
      final services = NexServices.forTest(
        worker: InProcessDb(dbPath: db, deviceId: 'test'),
        deviceId: 'test',
        preferences: preferences,
        backupPolicy: BackupPolicy(await SharedPreferences.getInstance()),
        dbPath: db,
        mediaDir: media.path,
        backupDir: backups.path,
      );
      addTearDown(services.dispose);
      await preferences.attachProfileMirror(media.path);
      await preferences.setDisplayName('Original profile');
      await preferences.setAiProvider(
        const AiProviderConfig(
          provider: AiProvider.custom,
          apiKey: 'backup-secret',
          baseUrl: 'https://gateway.example/v1',
          model: 'tested-model',
        ),
      );
      final note = (await services.captureText('Original text'))!;
      const article = NexArticleDocument(
        url: 'https://example.com/article',
        title: 'Article',
        blocks: [
          NexArticleBlock(
            kind: NexArticleBlockKind.paragraph,
            text: 'Saved only on this device',
          ),
        ],
      );
      final link = (await services.captureLink(article.url))!;
      final articleDir = Directory('${root.path}/saved_articles')..createSync();
      final store = NexArticleStore.instance..debugUse(articleDir);
      final offlineFile = File('${articleDir.path}/${link.id}.json');
      expect(await store.save(link.id, article), isNotNull);
      final key = FullBackup.newKey();
      VaultEntry secret(String value) => VaultEntry(
        id: 'vault-one',
        kind: VaultKind.password,
        fields: {'title': 'Private account', 'password': value},
        updatedAt: DateTime.utc(2026),
      );
      final vault = VaultStore();
      await vault.save(secret('original-vault-secret'));
      final files = VaultFiles();
      final attachment = Uint8List.fromList('private receipt'.codeUnits);
      final attachmentId = await files.put(attachment);
      await vault.save(
        VaultEntry(
          id: 'private-message',
          kind: VaultKind.message,
          fields: {'text': 'receipt', 'file': attachmentId, 'fileKind': 'file'},
          updatedAt: DateTime.utc(2026),
        ),
      );

      final ordinary = await services.exportFullBackup(
        key,
        includeModel: false,
      );
      expect(FullBackup.isFullBackup(ordinary), isTrue);
      final renamed = File(ordinary).copySync('${root.path}/picked.zip');
      expect(FullBackup.isFullBackup(renamed.path), isTrue);
      expect(await FullBackup.detect(renamed.path), isTrue);
      final ordinarySettings = FullBackup.unpack(
        ordinary,
        '${root.path}/ordinary',
        key,
        modelHash: 'unused',
        modelBytes: 0,
      );
      expect(ordinarySettings.containsKey('vault'), isFalse);
      final backup = await services.exportFullBackup(
        key,
        includeModel: false,
        includeVault: true,
      );
      await vault.save(secret('changed-vault-secret'));
      await services.updateNote(note.id, 'Changed text');
      await preferences.setDisplayName('Changed profile');
      await preferences.setAiProvider(
        const AiProviderConfig(
          provider: AiProvider.custom,
          apiKey: 'changed-secret',
          baseUrl: 'https://different.example/v1',
          model: 'different-model',
        ),
      );
      await expectLater(
        services.restoreFullBackup(File(backup), key),
        throwsA(isA<VaultAuthenticationRequired>()),
      );
      expect(offlineFile.existsSync(), isTrue);
      expect(preferences.displayName, 'Changed profile');
      expect(
        (await vault.read()).entries
            .singleWhere((e) => e.kind == VaultKind.password)
            .value('password'),
        'changed-vault-secret',
      );
      const storage = FlutterSecureStorage();
      await storage.write(key: VaultStore.storageKey, value: '{broken-main');
      await storage.write(key: VaultStore.draftKey, value: '{broken-draft');
      await expectLater(vault.read(), throwsFormatException);

      final result = await services.restoreFullBackup(
        File(backup),
        key,
        allowVaultRestore: true,
      );
      expect(result.error, isNull);
      expect(offlineFile.existsSync(), isFalse);
      expect(store.has(link.id), isFalse);
      expect(
        (await vault.read()).entries
            .singleWhere((e) => e.kind == VaultKind.password)
            .value('password'),
        'original-vault-secret',
      );
      final restoredId = (await vault.read()).entries
          .singleWhere((e) => e.kind == VaultKind.message)
          .value('file');
      expect(restoredId, isNot(attachmentId));
      expect(await files.get(restoredId), attachment);
      expect(
        await files.get(attachmentId),
        attachment,
        reason: 'undo journal can still restore the original references',
      );

      final reloaded = await NexPreferences.load();
      addTearDown(reloaded.dispose);
      expect(reloaded.aiProvider.apiKey, 'backup-secret');
      expect(reloaded.aiProvider.baseUrl, 'https://gateway.example/v1');
      expect(reloaded.aiProvider.model, 'tested-model');
      await reloaded.setAiProvider(
        reloaded.aiProvider.copyWith(apiKey: 'new-tested-secret'),
      );
      final afterSave = await NexPreferences.load();
      addTearDown(afterSave.dispose);
      expect(afterSave.aiProvider.apiKey, 'new-tested-secret');
      expect(preferences.displayName, 'Original profile');
      expect(await preferences.pendingRestoreRecovery(), isNull);
      final restored = NexDatabase.open(db);
      try {
        expect(
          SqliteNoteRepository(restored).getById(link.id)?.linkUrl,
          article.url,
        );
        expect(
          SqliteNoteRepository(restored).getById(note.id)?.content,
          'Original text',
        );
      } finally {
        restored.close();
      }
    },
  );
}
