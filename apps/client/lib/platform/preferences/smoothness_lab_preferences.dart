part of '../nex_preferences.dart';

const _kSmoothnessPrefix = 'lab.smoothness.';
const _kSmoothnessDepthEnabled = '${_kSmoothnessPrefix}depth_enabled';
const _kSmoothnessDepthBlurEnabled = '${_kSmoothnessPrefix}depth_blur_enabled';
const _kSmoothnessOpenDurationMs = '${_kSmoothnessPrefix}open_duration_ms';
const _kSmoothnessCloseDurationMs = '${_kSmoothnessPrefix}close_duration_ms';
const _kSmoothnessCurve = '${_kSmoothnessPrefix}curve';
const _kSmoothnessLoadMode = '${_kSmoothnessPrefix}load_mode';

/// Temporary diagnostic controls for note-detail smoothness.
/// Excluded from portable backups in [NexPreferences._portablePreference].
mixin _SmoothnessLabPreferences on _PreferencesStore {
  NexSmoothnessLabConfig get smoothnessLab => NexSmoothnessLabConfig(
    depthEnabled: _prefs.getBool(_kSmoothnessDepthEnabled) ?? true,
    depthBlurEnabled: _prefs.getBool(_kSmoothnessDepthBlurEnabled) ?? true,
    openDurationMs:
        (_prefs.getInt(_kSmoothnessOpenDurationMs) ??
                NexSmoothnessLabConfig.defaultOpenDurationMs)
            .clamp(
              NexSmoothnessLabConfig.minDurationMs,
              NexSmoothnessLabConfig.maxDurationMs,
            ),
    closeDurationMs:
        (_prefs.getInt(_kSmoothnessCloseDurationMs) ??
                NexSmoothnessLabConfig.defaultCloseDurationMs)
            .clamp(
              NexSmoothnessLabConfig.minDurationMs,
              NexSmoothnessLabConfig.maxDurationMs,
            ),
    curve: NexSmoothnessCurve.fromWire(_prefs.getString(_kSmoothnessCurve)),
    loadMode: NexDetailLoadMode.fromWire(
      _prefs.getString(_kSmoothnessLoadMode),
    ),
  );

  Future<void> setSmoothnessDepthEnabled(bool value) =>
      _setBool(_kSmoothnessDepthEnabled, value);

  Future<void> setSmoothnessDepthBlurEnabled(bool value) =>
      _setBool(_kSmoothnessDepthBlurEnabled, value);

  Future<void> setSmoothnessOpenDurationMs(int ms) async {
    final clamped = ms.clamp(
      NexSmoothnessLabConfig.minDurationMs,
      NexSmoothnessLabConfig.maxDurationMs,
    );
    if (_prefs.getInt(_kSmoothnessOpenDurationMs) == clamped) return;
    await _prefs.setInt(_kSmoothnessOpenDurationMs, clamped);
    _notifyNow();
  }

  Future<void> setSmoothnessCloseDurationMs(int ms) async {
    final clamped = ms.clamp(
      NexSmoothnessLabConfig.minDurationMs,
      NexSmoothnessLabConfig.maxDurationMs,
    );
    if (_prefs.getInt(_kSmoothnessCloseDurationMs) == clamped) return;
    await _prefs.setInt(_kSmoothnessCloseDurationMs, clamped);
    _notifyNow();
  }

  Future<void> setSmoothnessCurve(NexSmoothnessCurve value) async {
    if (NexSmoothnessCurve.fromWire(_prefs.getString(_kSmoothnessCurve)) ==
        value) {
      return;
    }
    await _prefs.setString(_kSmoothnessCurve, value.wireName);
    _notifyNow();
  }

  Future<void> setSmoothnessLoadMode(NexDetailLoadMode value) async {
    if (NexDetailLoadMode.fromWire(_prefs.getString(_kSmoothnessLoadMode)) ==
        value) {
      return;
    }
    await _prefs.setString(_kSmoothnessLoadMode, value.wireName);
    _notifyNow();
  }

  Future<void> resetSmoothnessLab() async {
    await Future.wait([
      _prefs.remove(_kSmoothnessDepthEnabled),
      _prefs.remove(_kSmoothnessDepthBlurEnabled),
      _prefs.remove(_kSmoothnessOpenDurationMs),
      _prefs.remove(_kSmoothnessCloseDurationMs),
      _prefs.remove(_kSmoothnessCurve),
      _prefs.remove(_kSmoothnessLoadMode),
    ]);
    _notifyNow();
  }
}
