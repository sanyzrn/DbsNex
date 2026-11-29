// ignore_for_file: avoid_relative_lib_imports

import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';

import '../lib/platform/vault_files.dart';
import '../lib/platform/vault_store.dart';

class _StagedSecureStorage extends Fake implements FlutterSecureStorage {
  final Map<String, String> values = {};
  int _keyReadCount = 0;
  Completer<void>? holdSecondKeyRead;

  @override
  Future<String?> read({
    required String key,
    IOSOptions? iOptions,
    AndroidOptions? aOptions,
    LinuxOptions? lOptions,
    WebOptions? webOptions,
    MacOsOptions? mOptions,
    WindowsOptions? wOptions,
  }) async {
    final current = values[key];
    if (key == VaultFiles.keyName && current == null) {
      _keyReadCount++;
      if (_keyReadCount == 2 && holdSecondKeyRead != null) {
        // Return the stale null only after the first caller has finished
        // generating and persisting the initial key and cleared _keyFlight.
        await holdSecondKeyRead!.future;
        return null;
      }
    }
    return current;
  }

  @override
  Future<void> write({
    required String key,
    required String? value,
    IOSOptions? iOptions,
    AndroidOptions? aOptions,
    LinuxOptions? lOptions,
    WebOptions? webOptions,
    MacOsOptions? mOptions,
    WindowsOptions? wOptions,
  }) async {
    if (value == null) {
      values.remove(key);
    } else {
      values[key] = value;
    }
  }

  @override
  Future<void> delete({
    required String key,
    IOSOptions? iOptions,
    AndroidOptions? aOptions,
    LinuxOptions? lOptions,
    WebOptions? webOptions,
    MacOsOptions? mOptions,
    WindowsOptions? wOptions,
  }) async {
    values.remove(key);
  }
}

void main() {
  test(
    'VaultFiles._key does not overwrite a persisted key after a stale concurrent read',
    () async {
      final storage = _StagedSecureStorage()
        ..holdSecondKeyRead = Completer<void>();
      final root = await Directory.systemTemp.createTemp('nex-vault-files-');
      addTearDown(() async {
        if (await root.exists()) await root.delete(recursive: true);
      });

      final files = VaultFiles(storage: storage, root: () async => root);
      final payloadA = Uint8List.fromList([1, 2, 3, 4, 5]);
      final payloadB = Uint8List.fromList([6, 7, 8, 9, 10]);

      final firstPut = files.put(payloadA);
      final secondPut = files.put(payloadB);

      final idA = await firstPut;
      final firstKey = storage.values[VaultFiles.keyName];
      expect(firstKey, isNotNull);

      // Release the second caller's stale null read after the first flight finished.
      storage.holdSecondKeyRead!.complete();
      final idB = await secondPut;

      expect(storage.values[VaultFiles.keyName], equals(firstKey));
      expect(await files.get(idA), equals(payloadA));
      expect(await files.get(idB), equals(payloadB));
    },
  );

  test(
    'VaultStore.restore recovers when live vault and draft storage are corrupted',
    () async {
      final storage = _StagedSecureStorage();
      storage.values[VaultStore.storageKey] = '{corrupted-main-json';
      storage.values[VaultStore.draftKey] = '{corrupted-draft-json';

      final store = VaultStore(storage: storage);
      final restoredEntry = VaultEntry(
        id: 'entry-1',
        kind: VaultKind.password,
        fields: {'title': 'Bank', 'password': 'secret'},
        updatedAt: DateTime.utc(2026, 1, 1),
      );
      final backupPayload = VaultSnapshot([restoredEntry], null).toJson();

      await store.restore(backupPayload);

      final snapshot = await store.read();
      expect(snapshot.entries, hasLength(1));
      expect(snapshot.entries.single.id, equals('entry-1'));
      expect(snapshot.entries.single.value('password'), equals('secret'));
      expect(snapshot.draft, isNull);
      expect(storage.values.containsKey(VaultStore.draftKey), isFalse);
    },
  );
}
