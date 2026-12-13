import 'dart:io';
import 'dart:typed_data';

import 'package:nex_ai/cloud.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:path_provider_platform_interface/path_provider_platform_interface.dart';
import 'package:nex_data/nex_data.dart';
import 'package:nex_client/platform/article_document.dart';
import 'package:nex_client/platform/backup_policy.dart';
import 'package:nex_client/platform/feed_reader.dart';
import 'package:nex_client/platform/following_store.dart';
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
      final store = services.articles;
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

  test(
    'restore distinguishes older backups without RSS data from explicitly empty subscriptions',
    () async {
      final root = Directory.systemTemp.createTempSync('nex-rss-restore-');
      final oldPaths = PathProviderPlatform.instance;
      PathProviderPlatform.instance = _Paths(root.path);
      addTearDown(() {
        PathProviderPlatform.instance = oldPaths;
        root.deleteSync(recursive: true);
      });
      SharedPreferences.setMockInitialValues({});
      FlutterSecureStorage.setMockInitialValues({});
      NexServices.debugFeedFetcher = (url) async => (
        title: url.contains('alpha') ? 'Alpha Feed' : 'Beta Feed',
        items: [NexFeedItem(url: '$url/story', title: 'Story')],
      );
      addTearDown(() => NexServices.debugFeedFetcher = null);

      Future<({NexServices services, NexPreferences preferences})>
      openServices() async {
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
        return (services: services, preferences: preferences);
      }

      final key = FullBackup.newKey();

      // 1. Export a Complete Backup with explicitly empty subscriptions (`[]`).
      final s1 = await openServices();
      await s1.services.captureText('Baseline note');
      final emptyFeedBackup = await s1.services.exportFullBackup(
        key,
        includeModel: false,
      );
      final unpackedEmpty = FullBackup.unpack(
        emptyFeedBackup,
        '${root.path}/check-empty',
        key,
        modelHash: 'unused',
        modelBytes: 0,
      );
      expect(unpackedEmpty.containsKey('following'), isTrue);
      expect(unpackedEmpty['following'], isEmpty);

      // 2. Subscribe to Alpha and export a backup carrying Alpha, plus a
      //    legacy Complete Backup with no `following` key at all, and a `.nexbak`.
      expect(
        await s1.services.following.add('https://alpha.example/feed.xml'),
        isNotNull,
      );
      final alphaBackup = await s1.services.exportFullBackup(
        key,
        includeModel: false,
      );
      final libOnlyDir = Directory('${root.path}/lib-only')..createSync();
      await s1.services.worker.backup(
        libOnlyDir.path,
        mediaDir: '${root.path}/media',
      );
      final libraryOnlyFile = libOnlyDir
          .listSync()
          .whereType<File>()
          .singleWhere((f) => f.path.endsWith('.nexbak'));
      final legacyPath = '${root.path}/legacy.nexfull';
      final legacySettings = Map<String, dynamic>.from(
        s1.preferences.backupSettings(),
      )..remove('following');
      FullBackup.create(
        library: libraryOnlyFile.path,
        output: legacyPath,
        settings: legacySettings,
        key: key,
      );

      // Switch current subscriptions to Beta before testing restores.
      await s1.services.following.clear();
      expect(
        await s1.services.following.add('https://beta.example/feed.xml'),
        isNotNull,
      );
      expect(s1.services.following.sources.map((f) => f.title), ['Beta Feed']);

      // 3. Restoring an older Complete Backup (no `following` key) preserves Beta.
      final legacyResult = await s1.services.restoreFullBackup(
        File(legacyPath),
        key,
      );
      expect(legacyResult.error, isNull);
      await s1.services.dispose();
      s1.preferences.dispose();
      final afterLegacy = NexFollowingStore(root.path);
      await afterLegacy.open();
      expect(afterLegacy.sources.map((f) => f.title), ['Beta Feed']);

      // 4. Restoring a library-only `.nexbak` also preserves Beta.
      final s2 = await openServices();
      final libResult = await s2.services.restoreBackup(libraryOnlyFile);
      expect(libResult.error, isNull);
      await s2.services.dispose();
      s2.preferences.dispose();
      final afterLib = NexFollowingStore(root.path);
      await afterLib.open();
      expect(afterLib.sources.map((f) => f.title), ['Beta Feed']);

      // 5. Restoring the backup with `'following': []` clears current feeds.
      final s3 = await openServices();
      final emptyResult = await s3.services.restoreFullBackup(
        File(emptyFeedBackup),
        key,
      );
      expect(emptyResult.error, isNull);
      await s3.services.dispose();
      s3.preferences.dispose();
      final afterEmpty = NexFollowingStore(root.path);
      await afterEmpty.open();
      expect(afterEmpty.sources, isEmpty);

      // 6. Restoring the backup with Alpha restores Alpha cleanly.
      final s4 = await openServices();
      final alphaResult = await s4.services.restoreFullBackup(
        File(alphaBackup),
        key,
      );
      expect(alphaResult.error, isNull);
      await s4.services.dispose();
      s4.preferences.dispose();
      final afterAlpha = NexFollowingStore(root.path);
      await afterAlpha.open();
      expect(afterAlpha.sources.map((f) => f.title), ['Alpha Feed']);
    },
  );
}
