import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// One physical display mode reported by Android's `Display.getSupportedModes`.
@immutable
class NexDisplayModeInfo {
  const NexDisplayModeInfo({
    required this.id,
    required this.width,
    required this.height,
    required this.refreshRate,
  });

  factory NexDisplayModeInfo.fromMap(Map<Object?, Object?> raw) =>
      NexDisplayModeInfo(
        id: (raw['id'] as num?)?.toInt() ?? 0,
        width: (raw['width'] as num?)?.toInt() ?? 0,
        height: (raw['height'] as num?)?.toInt() ?? 0,
        refreshRate: (raw['refreshRate'] as num?)?.toDouble() ?? 0,
      );

  final int id;
  final int width;
  final int height;
  final double refreshRate;

  String get label =>
      '#$id ${width}x$height @ ${refreshRate.toStringAsFixed(1)} Hz';
}

/// Live read-only snapshot of Android native display mode and window refresh
/// parameters, used by the hidden Developer Lab to distinguish panel capability
/// from the active mode and Flutter's reported refresh rate.
@immutable
class NexDisplaySnapshot {
  const NexDisplaySnapshot({
    this.refreshRate,
    this.activeModeId,
    this.activeModeRefreshRate,
    this.activeModeWidth,
    this.activeModeHeight,
    this.alternativeRefreshRates = const [],
    this.supportedModes = const [],
    this.windowPreferredDisplayModeId,
    this.windowPreferredRefreshRate,
    this.frameRateBoostOnTouch,
    this.frameRatePowerSavingsBalanced,
    this.renderMode,
    this.sdkInt,
    this.manufacturer,
    this.model,
  });

  factory NexDisplaySnapshot.fromMap(Map<Object?, Object?> raw) {
    final modes = <NexDisplayModeInfo>[];
    final rawModes = raw['supportedModes'];
    if (rawModes is List) {
      for (final item in rawModes) {
        if (item is Map<Object?, Object?>) {
          modes.add(NexDisplayModeInfo.fromMap(item));
        }
      }
    }
    final altRates = <double>[];
    final rawAlt = raw['alternativeRefreshRates'];
    if (rawAlt is List) {
      for (final item in rawAlt) {
        if (item is num) altRates.add(item.toDouble());
      }
    }
    return NexDisplaySnapshot(
      refreshRate: (raw['refreshRate'] as num?)?.toDouble(),
      activeModeId: (raw['activeModeId'] as num?)?.toInt(),
      activeModeRefreshRate: (raw['activeModeRefreshRate'] as num?)?.toDouble(),
      activeModeWidth: (raw['activeModeWidth'] as num?)?.toInt(),
      activeModeHeight: (raw['activeModeHeight'] as num?)?.toInt(),
      alternativeRefreshRates: altRates,
      supportedModes: modes,
      windowPreferredDisplayModeId:
          (raw['windowPreferredDisplayModeId'] as num?)?.toInt(),
      windowPreferredRefreshRate: (raw['windowPreferredRefreshRate'] as num?)
          ?.toDouble(),
      frameRateBoostOnTouch: raw['frameRateBoostOnTouch'] as bool?,
      frameRatePowerSavingsBalanced:
          raw['frameRatePowerSavingsBalanced'] as bool?,
      renderMode: raw['renderMode'] as String?,
      sdkInt: (raw['sdkInt'] as num?)?.toInt(),
      manufacturer: raw['manufacturer'] as String?,
      model: raw['model'] as String?,
    );
  }

  final double? refreshRate;
  final int? activeModeId;
  final double? activeModeRefreshRate;
  final int? activeModeWidth;
  final int? activeModeHeight;
  final List<double> alternativeRefreshRates;
  final List<NexDisplayModeInfo> supportedModes;
  final int? windowPreferredDisplayModeId;
  final double? windowPreferredRefreshRate;
  final bool? frameRateBoostOnTouch;
  final bool? frameRatePowerSavingsBalanced;
  final String? renderMode;
  final int? sdkInt;
  final String? manufacturer;
  final String? model;

  String formatSummary({required double flutterRefreshRate}) {
    String hz(double? v) => v == null ? 'n/a' : '${v.toStringAsFixed(1)} Hz';
    final buf = StringBuffer()
      ..writeln('Flutter View.display: ${hz(flutterRefreshRate)}')
      ..writeln(
        'Native Display.refreshRate: ${hz(refreshRate)}; '
        'active mode: #${activeModeId ?? 'n/a'} '
        '${activeModeWidth ?? '?'}x${activeModeHeight ?? '?'} '
        '@ ${hz(activeModeRefreshRate)}',
      );
    if (supportedModes.isNotEmpty) {
      buf.writeln(
        'Supported modes: ${supportedModes.map((m) => m.label).join(', ')}',
      );
    }
    if (alternativeRefreshRates.isNotEmpty) {
      buf.writeln(
        'Alternative rates: '
        '${alternativeRefreshRates.map((r) => '${r.toStringAsFixed(1)} Hz').join(', ')}',
      );
    }
    buf.writeln(
      'Window prefs: modeId=${windowPreferredDisplayModeId ?? 'n/a'}, '
      'refreshRate=${windowPreferredRefreshRate?.toStringAsFixed(1) ?? 'n/a'}, '
      'touchBoost=${frameRateBoostOnTouch ?? 'n/a'}, '
      'powerBalanced=${frameRatePowerSavingsBalanced ?? 'n/a'}, '
      'renderMode=${renderMode ?? 'n/a'}',
    );
    if (manufacturer != null || model != null || sdkInt != null) {
      buf.writeln(
        'Device: ${manufacturer ?? '?'} ${model ?? '?'} (API ${sdkInt ?? '?'})',
      );
    }
    return buf.toString().trimRight();
  }

  /// Verified live native refresh rate reported by Android.
  ///
  /// Prefers `Display.getRefreshRate()` (which reflects seamless refresh-rate
  /// switches and Android 12+ per-app frame-rate overrides) and falls back to
  /// `Display.Mode.getRefreshRate()`. Returns `null` when neither is a valid
  /// positive finite rate.
  double? get verifiedRefreshRate {
    final live = refreshRate;
    if (live != null && live.isFinite && live > 0) return live;
    final mode = activeModeRefreshRate;
    if (mode != null && mode.isFinite && mode > 0) return mode;
    return null;
  }

  /// Compact one-line summary embedded in Developer Lab transition reports.
  String get compactLine {
    String hz(double? v) => v == null ? 'n/a' : '${v.toStringAsFixed(1)} Hz';
    final rates = supportedModes
        .map((m) => m.refreshRate.toStringAsFixed(0))
        .toSet()
        .join('/');
    return 'Native display: ${hz(refreshRate)}, '
        'active mode #${activeModeId ?? '?'} ${hz(activeModeRefreshRate)}'
        '${rates.isEmpty ? '' : ' (modes $rates Hz)'}, '
        'renderMode=${renderMode ?? 'n/a'}';
  }
}

/// Selects the refresh rate used to compute diagnostic frame budgets
/// (`over budget` and `long gaps`).
///
/// Prefers verified native Android readings captured during active motion
/// (before idle flush delays, so adaptive/LTPO panels do not read an idle rate)
/// over stale Flutter `View.display.refreshRate` values.
({double refreshRate, String source}) nexDiagnosticBudgetRefreshRate({
  NexDisplaySnapshot? active,
  NexDisplaySnapshot? start,
  NexDisplaySnapshot? end,
  required double fallbackHz,
}) {
  if (active?.verifiedRefreshRate case final hz?) {
    return (refreshRate: hz, source: 'native active');
  }
  if (end?.verifiedRefreshRate case final hz?) {
    return (refreshRate: hz, source: 'native end');
  }
  if (start?.verifiedRefreshRate case final hz?) {
    return (refreshRate: hz, source: 'native start');
  }
  return (refreshRate: fallbackHz, source: 'Flutter fallback');
}

/// Formats the selected budget refresh rate line for Developer Lab reports.
String nexFormatBudgetRefreshLine(
  ({double refreshRate, String source}) budget,
) {
  final hz = budget.refreshRate;
  final valid = hz.isFinite && hz > 0;
  final hzText = valid ? '${hz.toStringAsFixed(1)} Hz' : 'n/a';
  final msText = valid ? '${(1000 / hz).toStringAsFixed(2)} ms' : 'n/a';
  return 'Budget refresh rate: $hzText ($msText; source: ${budget.source})';
}

/// Summary of one native Android `Choreographer.FrameCallback` probe window.
@immutable
class NexChoreographerProbeResult {
  const NexChoreographerProbeResult({
    required this.requestedDurationMs,
    required this.callbacks,
    required this.intervals,
    required this.spanMs,
    required this.effectiveHz,
    required this.intervalMinMs,
    required this.intervalP50Ms,
    required this.intervalP95Ms,
    required this.intervalMaxMs,
    required this.bucket120Hz,
    required this.bucket90Hz,
    required this.bucket60Hz,
    required this.bucketSlow,
    this.startRefreshRate,
    this.endRefreshRate,
    this.startActiveModeRefreshRate,
    this.endActiveModeRefreshRate,
  });

  factory NexChoreographerProbeResult.fromMap(Map<Object?, Object?> raw) =>
      NexChoreographerProbeResult(
        requestedDurationMs: (raw['requestedDurationMs'] as num?)?.toInt() ?? 0,
        callbacks: (raw['callbacks'] as num?)?.toInt() ?? 0,
        intervals: (raw['intervals'] as num?)?.toInt() ?? 0,
        spanMs: (raw['spanMs'] as num?)?.toDouble(),
        effectiveHz: (raw['effectiveHz'] as num?)?.toDouble(),
        intervalMinMs: (raw['intervalMinMs'] as num?)?.toDouble(),
        intervalP50Ms: (raw['intervalP50Ms'] as num?)?.toDouble(),
        intervalP95Ms: (raw['intervalP95Ms'] as num?)?.toDouble(),
        intervalMaxMs: (raw['intervalMaxMs'] as num?)?.toDouble(),
        bucket120Hz: (raw['bucket120Hz'] as num?)?.toInt() ?? 0,
        bucket90Hz: (raw['bucket90Hz'] as num?)?.toInt() ?? 0,
        bucket60Hz: (raw['bucket60Hz'] as num?)?.toInt() ?? 0,
        bucketSlow: (raw['bucketSlow'] as num?)?.toInt() ?? 0,
        startRefreshRate: (raw['startRefreshRate'] as num?)?.toDouble(),
        endRefreshRate: (raw['endRefreshRate'] as num?)?.toDouble(),
        startActiveModeRefreshRate: (raw['startActiveModeRefreshRate'] as num?)
            ?.toDouble(),
        endActiveModeRefreshRate: (raw['endActiveModeRefreshRate'] as num?)
            ?.toDouble(),
      );

  final int requestedDurationMs;
  final int callbacks;
  final int intervals;
  final double? spanMs;
  final double? effectiveHz;
  final double? intervalMinMs;
  final double? intervalP50Ms;
  final double? intervalP95Ms;
  final double? intervalMaxMs;
  final int bucket120Hz;
  final int bucket90Hz;
  final int bucket60Hz;
  final int bucketSlow;
  final double? startRefreshRate;
  final double? endRefreshRate;
  final double? startActiveModeRefreshRate;
  final double? endActiveModeRefreshRate;

  String formatSummary({String label = 'Choreographer'}) {
    String numStr(double? v) => v?.toStringAsFixed(2) ?? 'n/a';
    String hzStr(double? v) => v == null ? 'n/a' : '${v.toStringAsFixed(1)} Hz';
    return '$label ($requestedDurationMs ms): '
        '${numStr(effectiveHz)} Hz ($callbacks callbacks, $intervals intervals, '
        'span ${numStr(spanMs)} ms); '
        'interval min/p50/p95/max '
        '${numStr(intervalMinMs)}/${numStr(intervalP50Ms)}/'
        '${numStr(intervalP95Ms)}/${numStr(intervalMaxMs)} ms; '
        'buckets ~120Hz:$bucket120Hz ~90Hz:$bucket90Hz '
        '~60Hz:$bucket60Hz slow:$bucketSlow; '
        'active mode ${hzStr(startActiveModeRefreshRate)} -> '
        '${hzStr(endActiveModeRefreshRate)} '
        '(display ${hzStr(startRefreshRate)} -> ${hzStr(endRefreshRate)})';
  }
}

/// Platform bridge for live native display-rate readings and the native
/// Android Choreographer callback probe. Returns `null` on platforms without
/// the channel (desktop/web/unmocked tests).
class NexDisplayDiagnostics {
  NexDisplayDiagnostics._();

  static const _channel = MethodChannel('nex/display_diagnostics');

  @visibleForTesting
  static Future<NexDisplaySnapshot?> Function()? debugSnapshotOverride;

  @visibleForTesting
  static Future<NexChoreographerProbeResult?> Function(int durationMs)?
  debugProbeOverride;

  static Future<NexDisplaySnapshot?> snapshot() async {
    if (debugSnapshotOverride != null) return debugSnapshotOverride!();
    if (kIsWeb || !Platform.isAndroid) return null;
    try {
      final raw = await _channel.invokeMapMethod<Object?, Object?>(
        'displaySnapshot',
      );
      return raw == null ? null : NexDisplaySnapshot.fromMap(raw);
    } on MissingPluginException {
      return null;
    } on PlatformException {
      return null;
    }
  }

  static Future<NexChoreographerProbeResult?> runChoreographerProbe({
    int durationMs = 1500,
  }) async {
    if (debugProbeOverride != null) return debugProbeOverride!(durationMs);
    if (kIsWeb || !Platform.isAndroid) return null;
    try {
      final raw = await _channel.invokeMapMethod<Object?, Object?>(
        'choreographerProbe',
        {'durationMs': durationMs},
      );
      return raw == null ? null : NexChoreographerProbeResult.fromMap(raw);
    } on MissingPluginException {
      return null;
    } on PlatformException {
      return null;
    }
  }
}
