import 'dart:async';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nex_client/platform/vault_files.dart';
import 'package:nex_client/platform/vault_store.dart';

class _StagedSecureStorage extends Fake implements FlutterSecureStorage {
  final values = <String, String>{};
  Completer<void>? holdKeyRead;
  final keyReadStarted = Completer<void>();
  int keyReads = 0;
  int keyWrites = 0;
  bool failVaultWrite = false;
  bool failDraftCleanup = false;

  @override
  Future<String?> read({
    required String key,
    AppleOptions? iOptions,
    AndroidOptions? aOptions,
    LinuxOptions? lOptions,
    WebOptions? webOptions,
    AppleOptions? mOptions,
    WindowsOptions? wOptions,
  }) async {
    if (key == VaultFiles.keyName && ++keyReads == 1) {
      keyReadStarted.complete();
      await holdKeyRead?.future;
    }
    return values[key];
  }

  @override
  Future<void> write({
    required String key,
    required String? value,
    AppleOptions? iOptions,
    AndroidOptions? aOptions,
    LinuxOptions? lOptions,
    WebOptions? webOptions,
    AppleOptions? mOptions,
    WindowsOptions? wOptions,
  }) async {
    if (key == VaultStore.storageKey && failVaultWrite) {
      throw StateError('Vault write failed');
    }
    if (key == VaultFiles.keyName) keyWrites++;
    if (value == null) {
      values.remove(key);
    } else {
      values[key] = value;
    }
  }

  @override
  Future<void> delete({
    required String key,
    AppleOptions? iOptions,
    AndroidOptions? aOptions,
    LinuxOptions? lOptions,
    WebOptions? webOptions,
    AppleOptions? mOptions,
    WindowsOptions? wOptions,
  }) async {
    if (key == VaultStore.draftKey && failDraftCleanup) {
      throw PlatformException(code: 'cleanup_failed');
    }
    values.remove(key);
  }
}

VaultEntry _entry(String id) => VaultEntry(
  id: id,
  kind: VaultKind.message,
  fields: {'text': id},
  updatedAt: DateTime.utc(2026),
);

void main() {
  test(
    'concurrent first attachments share one key read and creation',
    () async {
      final gate = Completer<void>();
      final storage = _StagedSecureStorage()..holdKeyRead = gate;
      final root = await Directory.systemTemp.createTemp('nex-vault-files-');
      addTearDown(() => root.delete(recursive: true));

      final first = VaultFiles(storage: storage, root: () async => root);
      final second = VaultFiles(storage: storage, root: () async => root);
      final payloadA = Uint8List.fromList([1, 2, 3, 4, 5]);
      final payloadB = Uint8List.fromList([6, 7, 8, 9, 10]);

      final firstPut = first.put(payloadA);
      await storage.keyReadStarted.future;
      final secondPut = second.put(payloadB);
      await Future<void>.delayed(Duration.zero);
      final readsDuringCreation = storage.keyReads;
      gate.complete();
      final ids = await Future.wait([firstPut, secondPut]);

      expect(readsDuringCreation, 1);
      expect(storage.keyWrites, 1);
      expect(await first.get(ids[0]), payloadA);
      expect(await second.get(ids[1]), payloadB);
    },
  );

  test('restore replaces an unreadable vault and consumes its draft', () async {
    final storage = _StagedSecureStorage()..failDraftCleanup = true;
    storage.values[VaultStore.storageKey] = '{corrupted-main-json';
    storage.values[VaultStore.draftKey] = '{corrupted-draft-json';
    final store = VaultStore(storage: storage);
    await expectLater(store.read(), throwsFormatException);

    await store.restore(VaultSnapshot([_entry('restored')], null).toJson());
    final reopened = VaultStore(storage: storage);
    expect((await reopened.read()).entries.single.id, 'restored');
    expect((await reopened.read()).draft, isNull);
    expect(storage.values[VaultStore.draftKey], '{corrupted-draft-json');

    // Saving preserves the consumed state. A newly written draft is visible.
    await reopened.save(_entry('after-restore'));
    expect((await reopened.read()).draft, isNull);
    await reopened.saveDraft(_entry('new-draft'));
    expect((await reopened.read()).draft?.id, 'new-draft');
  });

  test(
    'a failed restore leaves the live entries and draft available',
    () async {
      final storage = _StagedSecureStorage();
      final store = VaultStore(storage: storage);
      await store.save(_entry('live'));
      await store.saveDraft(_entry('live-draft'));
      final backup = VaultSnapshot([_entry('backup')], _entry('backup-draft'));

      storage.failVaultWrite = true;
      await expectLater(store.restore(backup.toJson()), throwsStateError);
      expect((await store.read()).entries.single.id, 'live');
      expect((await store.read()).draft?.id, 'live-draft');

      storage.failVaultWrite = false;
      await store.restore(backup.toJson());
      expect((await store.read()).entries.single.id, 'backup');
      expect((await store.read()).draft?.id, 'backup-draft');
      expect(storage.values, isNot(contains(VaultStore.draftKey)));
    },
  );
}
