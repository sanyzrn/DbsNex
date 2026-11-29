part of '../nex_preferences.dart';

/// The encrypted undo journal used while restoring a full backup.
mixin _RestoreRecoveryPreferences on _PreferencesStore {
  Map<String, dynamic> backupSettings();
  Future<void> restoreSettings(Map<String, dynamic> value);

  static const _restoreRecoveryKey = 'nex.full_restore.recovery';
  Future<void> beginRestoreRecovery(
    String library, {
    bool includeVault = false,
    String? modelId,
  }) async {
    final value = jsonEncode({
      'library': library,
      'settings': backupSettings(),
      if (includeVault)
        'vaultStorage': await VaultStore().snapshotForRecovery(),
      'modelId': ?modelId,
    });
    await _secureStorage.write(key: _restoreRecoveryKey, value: value);
    if (await _secureStorage.read(key: _restoreRecoveryKey) != value) {
      throw StateError('Cannot protect current settings');
    }
    if (!await _prefs.setBool('restore.in_progress', true)) {
      throw StateError('Cannot protect restore state');
    }
  }

  Future<Map<String, dynamic>?> pendingRestoreRecovery() async {
    if (_prefs.getBool('restore.in_progress') != true) return null;
    final value = await _secureStorage.read(key: _restoreRecoveryKey);
    return value == null ? null : jsonDecode(value) as Map<String, dynamic>;
  }

  Future<void> restoreRecoverySettings(Map<String, dynamic> journal) async {
    final vaultStorage = journal['vaultStorage'];
    if (vaultStorage != null) {
      await VaultStore().restoreRecoverySnapshot(
        Map<String, String?>.from(vaultStorage as Map),
      );
    }
    // Older journals can hold a decoded vault inside the settings payload.
    await restoreSettings(
      Map<String, dynamic>.from(journal['settings'] as Map),
    );
  }

  Future<void> finishRestoreRecovery() async {
    // Clearing the durable marker is the commit point. Deleting the undo
    // value first could leave an active marker with no recovery information.
    if (!await _prefs.remove('restore.in_progress')) {
      throw StateError('Cannot commit restored settings');
    }
    try {
      await _secureStorage.delete(key: _restoreRecoveryKey);
    } catch (_) {
      // An encrypted stale undo value must not turn a committed restore into
      // a reported failure. It is overwritten by the next recovery journal.
    }
  }
}
