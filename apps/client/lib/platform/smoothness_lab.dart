import 'package:flutter/material.dart';
import 'package:nex_ui/nex_ui.dart';
import 'package:nex_ui/widgets/nex_note_depth.dart';

import 'nex_preferences.dart';

/// Additional on-device measurements, never persistent preferences.
enum NexMotionDiagnostic { scroll, pages }

/// Animation curves exposed by the hidden Developer Lab.
enum NexSmoothnessCurve {
  current,
  fasterStart,
  softerEnd;

  String get wireName => switch (this) {
    NexSmoothnessCurve.current => 'current',
    NexSmoothnessCurve.fasterStart => 'faster_start',
    NexSmoothnessCurve.softerEnd => 'softer_end',
  };

  static NexSmoothnessCurve fromWire(String? value) => switch (value) {
    'faster_start' => NexSmoothnessCurve.fasterStart,
    'softer_end' => NexSmoothnessCurve.softerEnd,
    _ => NexSmoothnessCurve.current,
  };
}

/// How the note detail panel builds its body while opening.
enum NexDetailLoadMode {
  immediate,
  deferredHeavy;

  String get wireName => switch (this) {
    NexDetailLoadMode.immediate => 'immediate',
    NexDetailLoadMode.deferredHeavy => 'deferred_heavy',
  };

  static NexDetailLoadMode fromWire(String? value) => switch (value) {
    'deferred_heavy' => NexDetailLoadMode.deferredHeavy,
    _ => NexDetailLoadMode.immediate,
  };
}

/// Note-detail motion preferences and developer-only loading diagnostics.
///
/// Defaults match production behavior exactly.
@immutable
class NexSmoothnessLabConfig {
  const NexSmoothnessLabConfig({
    this.depthEnabled = defaultDepthEnabled,
    this.depthBlurEnabled = true,
    this.liveDepthBlur = defaultLiveBlur,
    this.gradualDepthBlur = true,
    this.depthBlurSigma = defaultBlurSigma,
    this.scrimPercent = defaultScrimPercent,
    this.openDurationMs = defaultOpenDurationMs,
    this.closeDurationMs = defaultCloseDurationMs,
    this.curve = NexSmoothnessCurve.current,
    this.loadMode = NexDetailLoadMode.immediate,
  });

  static const defaultDepthEnabled = false;
  static const defaultLiveBlur = true;
  static const defaultScrimPercent = 45;
  static const maxScrimPercent = 60;
  static const int defaultOpenDurationMs = 260;
  static const int defaultCloseDurationMs = 180;
  static const int minDurationMs = 150;
  static const int maxDurationMs = 450;
  static const int durationStepMs = 10;

  final bool depthEnabled;
  final bool depthBlurEnabled;
  final bool liveDepthBlur;
  final bool gradualDepthBlur;
  final double depthBlurSigma;
  final int scrimPercent;
  final int openDurationMs;
  final int closeDurationMs;
  final NexSmoothnessCurve curve;
  final NexDetailLoadMode loadMode;

  bool get isDefault =>
      isMotionAppearanceDefault && loadMode == NexDetailLoadMode.immediate;

  bool get isMotionAppearanceDefault =>
      depthEnabled == defaultDepthEnabled &&
      depthBlurEnabled &&
      liveDepthBlur == defaultLiveBlur &&
      gradualDepthBlur &&
      depthBlurSigma == defaultBlurSigma &&
      scrimPercent == defaultScrimPercent &&
      openDurationMs == defaultOpenDurationMs &&
      closeDurationMs == defaultCloseDurationMs &&
      curve == NexSmoothnessCurve.current;

  bool get effectiveDepthBlur => depthBlurEnabled;

  static const defaultBlurSigma = 3.5;
  static const minBlurSigma = nexMinDepthBlurSigma;
  static const maxBlurSigma = nexMaxDepthBlurSigma;

  static double normalizeBlurSigma(double value) =>
      value.isFinite ? nexNormalizeDepthBlurSigma(value) : defaultBlurSigma;

  Curve get openCurve => switch (curve) {
    NexSmoothnessCurve.current => NexMotion.curve,
    NexSmoothnessCurve.fasterStart => Easing.emphasizedDecelerate,
    NexSmoothnessCurve.softerEnd => Curves.easeOutQuint,
  };

  Curve? get reverseCurve => switch (curve) {
    NexSmoothnessCurve.current => NexMotion.sheet.reverseCurve,
    NexSmoothnessCurve.fasterStart => Easing.emphasizedDecelerate,
    NexSmoothnessCurve.softerEnd => Curves.easeOutQuint,
  };

  // Note details use their own quicker timing, while other sheets retain
  // NexMotion.sheet. Respect saved diagnostic overrides and the shared curve.
  AnimationStyle get sheetAnimationStyle => AnimationStyle(
    duration: Duration(milliseconds: openDurationMs),
    reverseDuration: Duration(milliseconds: closeDurationMs),
    curve: openCurve,
    reverseCurve: reverseCurve,
  );

  NexSmoothnessLabConfig copyWith({
    bool? depthEnabled,
    bool? depthBlurEnabled,
    bool? liveDepthBlur,
    bool? gradualDepthBlur,
    double? depthBlurSigma,
    int? scrimPercent,
    int? openDurationMs,
    int? closeDurationMs,
    NexSmoothnessCurve? curve,
    NexDetailLoadMode? loadMode,
  }) => NexSmoothnessLabConfig(
    depthEnabled: depthEnabled ?? this.depthEnabled,
    depthBlurEnabled: depthBlurEnabled ?? this.depthBlurEnabled,
    liveDepthBlur: liveDepthBlur ?? this.liveDepthBlur,
    gradualDepthBlur: gradualDepthBlur ?? this.gradualDepthBlur,
    depthBlurSigma: depthBlurSigma ?? this.depthBlurSigma,
    scrimPercent: scrimPercent ?? this.scrimPercent,
    openDurationMs: openDurationMs ?? this.openDurationMs,
    closeDurationMs: closeDurationMs ?? this.closeDurationMs,
    curve: curve ?? this.curve,
    loadMode: loadMode ?? this.loadMode,
  );

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is NexSmoothnessLabConfig &&
          other.depthEnabled == depthEnabled &&
          other.depthBlurEnabled == depthBlurEnabled &&
          other.liveDepthBlur == liveDepthBlur &&
          other.gradualDepthBlur == gradualDepthBlur &&
          other.depthBlurSigma == depthBlurSigma &&
          other.scrimPercent == scrimPercent &&
          other.openDurationMs == openDurationMs &&
          other.closeDurationMs == closeDurationMs &&
          other.curve == curve &&
          other.loadMode == loadMode;

  @override
  int get hashCode => Object.hash(
    depthEnabled,
    depthBlurEnabled,
    liveDepthBlur,
    gradualDepthBlur,
    depthBlurSigma,
    scrimPercent,
    openDurationMs,
    closeDurationMs,
    curve,
    loadMode,
  );
}

/// Provides live [NexSmoothnessLabConfig] without registering rebuild
/// dependencies on callers such as `TimelineScreen` or `NexApp`.
class NexSmoothnessLabScope extends InheritedWidget {
  const NexSmoothnessLabScope({
    super.key,
    required this.preferences,
    required super.child,
  }) : config = null;

  const NexSmoothnessLabScope.value({
    super.key,
    required this.config,
    required super.child,
  }) : preferences = null;

  final NexPreferences? preferences;
  final NexSmoothnessLabConfig? config;

  static NexSmoothnessLabConfig? maybeOf(BuildContext context) {
    final scope = context
        .getInheritedWidgetOfExactType<NexSmoothnessLabScope>();
    return scope?.config ?? scope?.preferences?.smoothnessLab;
  }

  static NexSmoothnessLabConfig of(BuildContext context) =>
      maybeOf(context) ?? const NexSmoothnessLabConfig();

  @override
  bool updateShouldNotify(NexSmoothnessLabScope oldWidget) =>
      preferences != oldWidget.preferences || config != oldWidget.config;
}
