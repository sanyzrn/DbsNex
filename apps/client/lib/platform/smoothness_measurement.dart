import 'dart:math' as math;
import 'dart:ui';

import 'package:flutter/scheduler.dart';

import 'smoothness_lab.dart';

/// An engine-timestamp window for one complete route transition.
typedef NexFrameWindow = ({int start, int end});

/// Four independent effects, measured at identical durations and curve.
List<NexSmoothnessLabConfig> nexMeasurementCases(NexSmoothnessLabConfig base) =>
    [
      for (final (depth, blur) in [
        (false, false),
        (true, false),
        (false, true),
        (true, true),
      ])
        base.copyWith(depthEnabled: depth, depthBlurEnabled: blur),
    ];

/// Flutter reports timings in batches, particularly in release builds. Collect
/// the whole run and classify by engine vsync timestamps, not callback arrival.
class NexFrameTrace {
  final List<FrameTiming> _frames = [];
  bool _active = false;

  void _collect(List<FrameTiming> frames) => _frames.addAll(frames);

  void start() {
    if (_active) return;
    _active = true;
    SchedulerBinding.instance.addTimingsCallback(_collect);
  }

  void stop() {
    if (!_active) return;
    _active = false;
    SchedulerBinding.instance.removeTimingsCallback(_collect);
  }

  NexFrameStats stats(List<NexFrameWindow> windows, double refreshRate) =>
      NexFrameStats.from(_frames, windows, refreshRate);
}

class NexFrameStats {
  const NexFrameStats({
    required this.frames,
    required this.samples,
    required this.validSamples,
    required this.buildP95,
    required this.rasterP95,
    required this.totalP95,
    required this.slowFrames,
    required this.longGaps,
    required this.maxGapMs,
    required this.meanElapsedMs,
  });

  factory NexFrameStats.from(
    Iterable<FrameTiming> frames,
    List<NexFrameWindow> windows,
    double refreshRate,
  ) {
    final ordered = frames.toList()
      ..sort(
        (a, b) => a
            .timestampInMicroseconds(FramePhase.vsyncStart)
            .compareTo(b.timestampInMicroseconds(FramePhase.vsyncStart)),
      );
    final selected = <FrameTiming>[];
    final budget = refreshRate.isFinite && refreshRate > 0
        ? 1000000 / refreshRate
        : null;
    var valid = 0;
    var gaps = 0;
    var maxGap = 0;
    var elapsed = 0;
    for (final window in windows) {
      final match = ordered.where((frame) {
        final time = frame.timestampInMicroseconds(FramePhase.vsyncStart);
        return time >= window.start && time <= window.end;
      }).toList();
      selected.addAll(match);
      if (match.length >= 3 && window.end > window.start) valid++;
      elapsed += window.end - window.start;
      for (var i = 1; i < match.length; i++) {
        final gap =
            match[i].timestampInMicroseconds(FramePhase.vsyncStart) -
            match[i - 1].timestampInMicroseconds(FramePhase.vsyncStart);
        maxGap = math.max(maxGap, gap);
        // Long compositor cadence gaps are an indicator, not a counted
        // number of dropped display frames (refresh rates may be adaptive).
        if (budget != null && gap > 1.5 * budget) gaps++;
      }
    }

    double? p95(Duration Function(FrameTiming) duration) {
      if (selected.isEmpty) return null;
      final values = selected.map((f) => duration(f).inMicroseconds).toList()
        ..sort();
      return values[(values.length * .95).ceil() - 1] / 1000;
    }

    return NexFrameStats(
      frames: selected.length,
      samples: windows.length,
      validSamples: valid,
      buildP95: p95((f) => f.buildDuration),
      rasterP95: p95((f) => f.rasterDuration),
      totalP95: p95((f) => f.totalSpan),
      slowFrames: budget == null
          ? null
          : selected.where((f) {
              return f.buildDuration.inMicroseconds > budget ||
                  f.rasterDuration.inMicroseconds > budget;
            }).length,
      longGaps: budget == null ? null : gaps,
      maxGapMs: maxGap / 1000,
      meanElapsedMs: windows.isEmpty ? 0 : elapsed / windows.length / 1000,
    );
  }

  final int frames;
  final int samples;
  final int validSamples;
  final double? buildP95;
  final double? rasterP95;
  final double? totalP95;
  final int? slowFrames;
  final int? longGaps;
  final double maxGapMs;
  final double meanElapsedMs;

  String get summary {
    String ms(double? value) => value?.toStringAsFixed(2) ?? 'n/a';
    final prefix = '$frames frames, $validSamples/$samples valid';
    if (validSamples != samples || samples == 0) {
      return '$prefix — insufficient timing data';
    }
    return '$prefix; UI p95 ${ms(buildP95)} ms; '
        'raster p95 ${ms(rasterP95)} ms; span p95 ${ms(totalP95)} ms; '
        'over budget ${slowFrames ?? 'n/a'}; long gaps ${longGaps ?? 'n/a'}; '
        'max gap ${ms(maxGapMs)} ms; elapsed ${ms(meanElapsedMs)} ms';
  }
}
