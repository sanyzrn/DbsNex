part of '../nex_preferences.dart';

mixin _TextSyncPreferences on _PreferencesStore {
  static const _textSyncKey = 'nex.text_sync_pairing';
  static const _textSyncSuccessKey = 'sync.beta.last_success';
  TextSyncPairing? _textSyncPairing;
  bool _textSyncPairingUnavailable = false;
  bool get textSyncPairingUnavailable => _textSyncPairingUnavailable;
  TextSyncPairing? get textSyncPairing => _textSyncPairing;
  DateTime? get textSyncLastSuccess =>
      DateTime.tryParse(_prefs.getString(_textSyncSuccessKey) ?? '');

  Future<void> _loadTextSyncPairing() async {
    try {
      final value = await _secureStorage.read(key: _textSyncKey);
      if (value != null) {
        _textSyncPairing = TextSyncPairing.fromJson(
          jsonDecode(value) as Map<String, dynamic>,
        );
      }
    } catch (_) {
      _textSyncPairing = null;
      _textSyncPairingUnavailable = true;
    }
  }

  Future<void> saveTextSyncPairing(TextSyncPairing pairing) async {
    final value = jsonEncode(pairing.toJson());
    await _secureStorage.write(key: _textSyncKey, value: value);
    if (await _secureStorage.read(key: _textSyncKey) != value) {
      throw StateError('Could not save pairing');
    }
    _textSyncPairing = pairing;
    await _prefs.remove(_textSyncSuccessKey);
    _notifyNow();
  }

  Future<void> markTextSyncSuccess() async {
    await _prefs.setString(
      _textSyncSuccessKey,
      DateTime.now().toUtc().toIso8601String(),
    );
    _notifyNow();
  }

  Future<void> clearTextSyncPairing() async {
    await _secureStorage.delete(key: _textSyncKey);
    await _prefs.remove(_textSyncSuccessKey);
    _textSyncPairing = null;
    _textSyncPairingUnavailable = false;
    _notifyNow();
  }
}
