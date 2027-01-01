part of '../nex_preferences.dart';

const _kSmoothnessPrefix = 'lab.smoothness.';
const _kSmoothnessDepthEnabled = '${_kSmoothnessPrefix}depth_enabled';
const _kSmoothnessDepthBlurEnabled = '${_kSmoothnessPrefix}depth_blur_enabled';
const _kSmoothnessLiveBlur = '${_kSmoothnessPrefix}live_blur';
const _kSmoothnessGradualBlur = '${_kSmoothnessPrefix}gradual_blur';
const _kSmoothnessBlurSigma = '${_kSmoothnessPrefix}blur_sigma';
const _kSmoothnessScrimPercent = '${_kSmoothnessPrefix}scrim_percent';
const _kSmoothnessOpenDurationMs = '${_kSmoothnessPrefix}open_duration_ms';
const _kSmoothnessCloseDurationMs = '${_kSmoothnessPrefix}close_duration_ms';
const _kSmoothnessCurve = '${_kSmoothnessPrefix}curve';
const _kSmoothnessLoadMode = '${_kSmoothnessPrefix}load_mode';

/// Temporary diagnostic controls for note-detail smoothness.
/// Excluded from portable backups in [NexPreferences._portablePreference].
mixin _SmoothnessLabPreferences on _PreferencesStore {
  NexSmoothnessLabConfig get smoothnessLab => NexSmoothnessLabConfig(
    depthEnabled:
        _prefs.getBool(_kSmoothnessDepthEnabled) ??
        NexSmoothnessLabConfig.defaultDepthEnabled,
    depthBlurEnabled: _prefs.getBool(_kSmoothnessDepthBlurEnabled) ?? true,
    liveDepthBlur:
        _prefs.getBool(_kSmoothnessLiveBlur) ??
        NexSmoothnessLabConfig.defaultLiveBlur,
    gradualDepthBlur: _prefs.getBool(_kSmoothnessGradualBlur) ?? true,
    depthBlurSigma: NexSmoothnessLabConfig.normalizeBlurSigma(
      _prefs.getDouble(_kSmoothnessBlurSigma) ??
          NexSmoothnessLabConfig.defaultBlurSigma,
    ),
    scrimPercent:
        (_prefs.getInt(_kSmoothnessScrimPercent) ??
                NexSmoothnessLabConfig.defaultScrimPercent)
            .clamp(0, NexSmoothnessLabConfig.maxScrimPercent),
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

  Future<void> setSmoothnessLiveDepthBlur(bool value) =>
      _setBool(_kSmoothnessLiveBlur, value);

  Future<void> setSmoothnessGradualDepthBlur(bool value) =>
      _setBool(_kSmoothnessGradualBlur, value);

  Future<void> setSmoothnessDepthBlurSigma(double value) async {
    final clamped = NexSmoothnessLabConfig.normalizeBlurSigma(value);
    if (_prefs.getDouble(_kSmoothnessBlurSigma) == clamped) return;
    await _prefs.setDouble(_kSmoothnessBlurSigma, clamped);
    _notifyNow();
  }

  Future<void> resetSmoothnessDepthBlurSigma() async {
    await _prefs.remove(_kSmoothnessBlurSigma);
    _notifyNow();
  }

  Future<void> setSmoothnessScrimPercent(int value) async {
    final clamped = value.clamp(0, NexSmoothnessLabConfig.maxScrimPercent);
    if (_prefs.getInt(_kSmoothnessScrimPercent) == clamped) return;
    await _prefs.setInt(_kSmoothnessScrimPercent, clamped);
    _notifyNow();
  }

  Future<void> resetSmoothnessScrimPercent() async {
    await _prefs.remove(_kSmoothnessScrimPercent);
    _notifyNow();
  }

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

  // Card appearance is now in Settings. Keep the original local keys so
  // choices made in the Developer Lab survive the move unchanged.
  static const _cardBorder = 'lab.smoothness.card_border';
  static const _cardGradient = 'lab.smoothness.card_gradient';
  static const _cardTint = 'lab.smoothness.card_tint_percent';
  static const _cardRadius = 'lab.smoothness.card_corner_radius';

  NexCardAppearance get cardAppearance => NexCardAppearance(
    border: _prefs.getBool(_cardBorder) ?? true,
    gradient: _prefs.getBool(_cardGradient) ?? true,
    tintPercent: _prefs
        .getInt(_cardTint)
        ?.clamp(0, NexCardAppearance.maxTintPercent),
    cornerRadius: _prefs
        .getInt(_cardRadius)
        ?.clamp(0, NexCardAppearance.maxCornerRadius),
  );

  Future<void> setCardAppearanceBorder(bool value) =>
      _setBool(_cardBorder, value);
  Future<void> setCardAppearanceGradient(bool value) =>
      _setBool(_cardGradient, value);

  Future<void> setCardAppearanceTint(int value) async {
    final clamped = value.clamp(0, NexCardAppearance.maxTintPercent);
    if (_prefs.getInt(_cardTint) == clamped) return;
    await _prefs.setInt(_cardTint, clamped);
    _notifyNow();
  }

  Future<void> setCardAppearanceRadius(int value) async {
    final clamped = value.clamp(0, NexCardAppearance.maxCornerRadius);
    if (_prefs.getInt(_cardRadius) == clamped) return;
    await _prefs.setInt(_cardRadius, clamped);
    _notifyNow();
  }

  /// Restores the theme's own wash without affecting the other card controls.
  Future<void> resetCardAppearanceTint() async {
    if (!_prefs.containsKey(_cardTint)) return;
    await _prefs.remove(_cardTint);
    _notifyNow();
  }

  /// Restores each view's native radius, rather than storing one common size.
  Future<void> resetCardAppearanceRadius() async {
    if (!_prefs.containsKey(_cardRadius)) return;
    await _prefs.remove(_cardRadius);
    _notifyNow();
  }

  Future<void> resetCardAppearance() async {
    await Future.wait([
      _prefs.remove(_cardBorder),
      _prefs.remove(_cardGradient),
      _prefs.remove(_cardTint),
      _prefs.remove(_cardRadius),
    ]);
    _notifyNow();
  }

  Future<void> resetMotionAppearance() async {
    await Future.wait([
      _prefs.remove(_kSmoothnessDepthEnabled),
      _prefs.remove(_kSmoothnessDepthBlurEnabled),
      _prefs.remove(_kSmoothnessLiveBlur),
      _prefs.remove(_kSmoothnessGradualBlur),
      _prefs.remove(_kSmoothnessBlurSigma),
      _prefs.remove(_kSmoothnessScrimPercent),
      _prefs.remove(_kSmoothnessOpenDurationMs),
      _prefs.remove(_kSmoothnessCloseDurationMs),
      _prefs.remove(_kSmoothnessCurve),
    ]);
    _notifyNow();
  }

  Future<void> resetSmoothnessLab() async {
    await _prefs.remove(_kSmoothnessLoadMode);
    await resetMotionAppearance();
  }
}
