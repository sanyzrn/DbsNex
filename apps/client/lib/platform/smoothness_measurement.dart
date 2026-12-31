import 'dart:math' as math;
import 'dart:ui';

import 'package:flutter/scheduler.dart';

import 'smoothness_lab.dart';

export 'display_diagnostics.dart';

/// A wall-clock microsecond window (`DateTime.now().microsecondsSinceEpoch`)
/// paired with monotonic transition duration (`Stopwatch`) for one complete
/// route transition.
///
/// Correlating frames via [FramePhase.rasterFinishWallTime] works in Release
/// builds (unlike `dart:developer` `Timeline.now`), while per-frame durations,
/// ordering, cadence gaps and [elapsedUs] remain strictly monotonic.
typedef NexFrameWindow = ({int startWallUs, int endWallUs, int elapsedUs});

/// Per-phase latency breakdown across measured windows for a specific frame
/// position (Frame 1 or Frame 2 of a transition).
///
/// All values are in milliseconds.
///
/// - For Frame 1, [schedWaitP50Ms]/[schedWaitMaxMs] measure from the transition
///   request (`window.startWallUs`) until UI build begins (`buildStart`),
///   capturing both VSync wait and VSync-to-build overhead so
///   `sched + ui + rasterQueue + raster == total` (`rasterFinishWallTime - startWallUs`).
/// - For Frame 2, [schedWaitP50Ms]/[schedWaitMaxMs] measure VSync-to-build
///   scheduling overhead (`buildStart - vsyncStart`), so
///   `sched + ui + rasterQueue + raster == totalSpan`, while
///   [vsyncGapP50Ms]/[vsyncGapMaxMs] report the VSync interval from Frame 1.
class NexFramePhaseSummary {
  const NexFramePhaseSummary({
    required this.samples,
    required this.schedWaitP50Ms,
    required this.schedWaitMaxMs,
    required this.uiP50Ms,
    required this.uiMaxMs,
    required this.rasterQueueP50Ms,
    required this.rasterQueueMaxMs,
    required this.rasterP50Ms,
    required this.rasterMaxMs,
    required this.totalP50Ms,
    required this.totalMaxMs,
    this.vsyncGapP50Ms,
    this.vsyncGapMaxMs,
  });

  final int samples;
  final double? schedWaitP50Ms;
  final double? schedWaitMaxMs;
  final double? uiP50Ms;
  final double? uiMaxMs;
  final double? rasterQueueP50Ms;
  final double? rasterQueueMaxMs;
  final double? rasterP50Ms;
  final double? rasterMaxMs;
  final double? totalP50Ms;
  final double? totalMaxMs;
  final double? vsyncGapP50Ms;
  final double? vsyncGapMaxMs;

  String format(String label) {
    String ms(double? value) => value?.toStringAsFixed(2) ?? 'n/a';
    if (samples == 0) return '$label n/a';
    final gap = vsyncGapMaxMs == null
        ? ''
        : ', vsync +${ms(vsyncGapP50Ms)}/${ms(vsyncGapMaxMs)} ms';
    return '$label sched/UI/queue/raster '
        'p50 ${ms(schedWaitP50Ms)}/${ms(uiP50Ms)}/${ms(rasterQueueP50Ms)}/${ms(rasterP50Ms)} '
        'max ${ms(schedWaitMaxMs)}/${ms(uiMaxMs)}/${ms(rasterQueueMaxMs)}/${ms(rasterMaxMs)} ms '
        '(total p50/max ${ms(totalP50Ms)}/${ms(totalMaxMs)} ms$gap)';
  }
}

/// Put the chosen pair first so independent launches can test each pair cold.
/// The other pairs share already exercised paths even on their first pass.
List<NexSmoothnessLabConfig> nexMeasurementCases(NexSmoothnessLabConfig base) =>
    [
      base,
      for (final (depth, blur) in [
        (false, false),
        (true, false),
        (false, true),
        (true, true),
      ])
        if (depth != base.depthEnabled || blur != base.depthBlurEnabled)
          base.copyWith(depthEnabled: depth, depthBlurEnabled: blur),
    ];

/// Keep pass zero independent even if no timings arrived for that window.
/// Never substitute a later opening for a missing cold sample.
String nexDetailSampleReport({
  required int priorRequests,
  required int caseIndex,
  required List<NexFrameWindow> opening,
  required List<NexFrameWindow> closing,
  required NexFrameStats Function(List<NexFrameWindow>) stats,
}) {
  final cold = priorRequests == 0 && caseIndex == 0;
  final first = cold
      ? 'COLD (first sheet request)'
      : 'FIRST IN CASE (pre-exposed)';
  return '$first OPEN: ${stats([opening.first]).summary}\n'
      'FIRST CLOSE: ${stats([closing.first]).summary}\n'
      'WARM OPEN: ${stats(opening.sublist(1)).summary}\n'
      'WARM CLOSE: ${stats(closing.sublist(1)).summary}';
}

/// Compare exactly the same distance at both landscape settings. A short
/// list is not a valid smoothness sample; never invent movement or overscroll.
double? nexCommonScrollDistance(Iterable<double> extents, double viewport) {
  if (!viewport.isFinite ||
      viewport <= 0 ||
      extents.isEmpty ||
      extents.any((extent) => !extent.isFinite || extent <= 0)) {
    return null;
  }
  final distance = extents.fold(viewport * 2, math.min);
  return distance >= math.min(160.0, viewport * .5) ? distance : null;
}

/// Flutter reports timings in batches, particularly in release builds. Collect
/// the whole run and classify by engine frame timestamps, not callback arrival.
class NexFrameTrace {
  final List<FrameTiming> _frames = [];
  bool _active = false;

  int get totalFrames => _frames.length;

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
    required this.buildP50,
    required this.buildP95,
    required this.buildMax,
    required this.rasterP50,
    required this.rasterP95,
    required this.rasterMax,
    required this.totalP95,
    required this.totalMax,
    required this.slowFrames,
    required this.longGaps,
    required this.vsyncGapP50Ms,
    required this.maxGapMs,
    required this.meanElapsedMs,
    required this.rasterFramesPerSecond,
    required this.maxRasterGapMs,
    required this.firstBuildMax,
    required this.lastBuildMax,
    required this.interiorBuildP95,
    required this.firstRasterMaxMs,
    required this.firstFrame,
    required this.secondFrame,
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
    var rasterIntervals = 0;
    var rasterSpanUs = 0;
    int? maxRasterGap;
    int? firstRasterMax;
    final vsyncGapsUs = <int>[];
    final first = <FrameTiming>[];
    final last = <FrameTiming>[];
    final interior = <FrameTiming>[];

    final f1SchedUs = <int>[];
    final f1UiUs = <int>[];
    final f1QueueUs = <int>[];
    final f1RasterUs = <int>[];
    final f1TotalUs = <int>[];

    final f2SchedUs = <int>[];
    final f2UiUs = <int>[];
    final f2QueueUs = <int>[];
    final f2RasterUs = <int>[];
    final f2TotalUs = <int>[];
    final f2VsyncGapUs = <int>[];

    int rasterQueueOf(FrameTiming frame) => math.max(
      0,
      frame.timestampInMicroseconds(FramePhase.rasterStart) -
          frame.timestampInMicroseconds(FramePhase.buildFinish),
    );

    for (final window in windows) {
      final match = ordered.where((frame) {
        final rasterWall = frame.timestampInMicroseconds(
          FramePhase.rasterFinishWallTime,
        );
        if (rasterWall <= 0) return false;
        final rasterFinish = frame.timestampInMicroseconds(
          FramePhase.rasterFinish,
        );
        final buildStartWall =
            rasterWall -
            (rasterFinish -
                frame.timestampInMicroseconds(FramePhase.buildStart));
        // A vsync may precede the request, or occur inside the window
        // while a blocked UI thread only starts the next frame after it.
        // Assign by one instant, not an overlapping vsync/build range.
        return buildStartWall >= window.startWallUs &&
            buildStartWall < window.endWallUs;
      }).toList();
      selected.addAll(match);
      if (match.isNotEmpty) {
        final f1 = match.first;
        first.add(f1);
        last.add(match.last);
        final f1RasterWall = f1.timestampInMicroseconds(
          FramePhase.rasterFinishWallTime,
        );
        final f1RasterFinish = f1.timestampInMicroseconds(
          FramePhase.rasterFinish,
        );
        final f1BuildStartWall =
            f1RasterWall -
            (f1RasterFinish -
                f1.timestampInMicroseconds(FramePhase.buildStart));
        final latency = f1RasterWall - window.startWallUs;
        firstRasterMax = math.max(firstRasterMax ?? 0, latency);
        f1SchedUs.add(math.max(0, f1BuildStartWall - window.startWallUs));
        f1UiUs.add(f1.buildDuration.inMicroseconds);
        f1QueueUs.add(rasterQueueOf(f1));
        f1RasterUs.add(f1.rasterDuration.inMicroseconds);
        f1TotalUs.add(math.max(0, latency));

        if (match.length >= 2) {
          final f2 = match[1];
          final f2Sched = math.max(
            0,
            f2.timestampInMicroseconds(FramePhase.buildStart) -
                f2.timestampInMicroseconds(FramePhase.vsyncStart),
          );
          f2SchedUs.add(f2Sched);
          f2UiUs.add(f2.buildDuration.inMicroseconds);
          f2QueueUs.add(rasterQueueOf(f2));
          f2RasterUs.add(f2.rasterDuration.inMicroseconds);
          f2TotalUs.add(f2.totalSpan.inMicroseconds);
          final gap =
              f2.timestampInMicroseconds(FramePhase.vsyncStart) -
              f1.timestampInMicroseconds(FramePhase.vsyncStart);
          if (gap >= 0) f2VsyncGapUs.add(gap);
        }
        if (match.length > 2) {
          interior.addAll(match.getRange(1, match.length - 1));
        }
      }
      // Throughput between completed raster frames, never across idle
      // periods between runs. N frames contain N-1 intervals. Weight by
      // time so a slow run cannot be hidden by averaging per-run rates.
      for (var i = 1; i < match.length; i++) {
        final gap =
            match[i].timestampInMicroseconds(FramePhase.rasterFinish) -
            match[i - 1].timestampInMicroseconds(FramePhase.rasterFinish);
        if (gap <= 0) continue;
        rasterSpanUs += gap;
        rasterIntervals++;
        maxRasterGap = math.max(maxRasterGap ?? 0, gap);
      }
      if (match.length >= 3 && window.elapsedUs > 0) valid++;
      elapsed += window.elapsedUs;
      for (var i = 1; i < match.length; i++) {
        final gap =
            match[i].timestampInMicroseconds(FramePhase.vsyncStart) -
            match[i - 1].timestampInMicroseconds(FramePhase.vsyncStart);
        if (gap > 0) vsyncGapsUs.add(gap);
        maxGap = math.max(maxGap, gap);
        // Long compositor cadence gaps are an indicator, not a counted
        // number of dropped display frames (refresh rates may be adaptive).
        if (budget != null && gap > 1.5 * budget) gaps++;
      }
    }

    double? percentileUs(List<int> source, double q) {
      if (source.isEmpty) return null;
      final values = List<int>.of(source)..sort();
      final index = (values.length * q).ceil().clamp(1, values.length) - 1;
      return values[index] / 1000;
    }

    double? percentile(
      Duration Function(FrameTiming) duration,
      double q, [
      List<FrameTiming>? subset,
    ]) {
      final source = subset ?? selected;
      if (source.isEmpty) return null;
      return percentileUs([
        for (final f in source) duration(f).inMicroseconds,
      ], q);
    }

    final firstSummary = NexFramePhaseSummary(
      samples: f1TotalUs.length,
      schedWaitP50Ms: percentileUs(f1SchedUs, .5),
      schedWaitMaxMs: percentileUs(f1SchedUs, 1),
      uiP50Ms: percentileUs(f1UiUs, .5),
      uiMaxMs: percentileUs(f1UiUs, 1),
      rasterQueueP50Ms: percentileUs(f1QueueUs, .5),
      rasterQueueMaxMs: percentileUs(f1QueueUs, 1),
      rasterP50Ms: percentileUs(f1RasterUs, .5),
      rasterMaxMs: percentileUs(f1RasterUs, 1),
      totalP50Ms: percentileUs(f1TotalUs, .5),
      totalMaxMs: percentileUs(f1TotalUs, 1),
    );

    final secondSummary = NexFramePhaseSummary(
      samples: f2TotalUs.length,
      schedWaitP50Ms: percentileUs(f2SchedUs, .5),
      schedWaitMaxMs: percentileUs(f2SchedUs, 1),
      uiP50Ms: percentileUs(f2UiUs, .5),
      uiMaxMs: percentileUs(f2UiUs, 1),
      rasterQueueP50Ms: percentileUs(f2QueueUs, .5),
      rasterQueueMaxMs: percentileUs(f2QueueUs, 1),
      rasterP50Ms: percentileUs(f2RasterUs, .5),
      rasterMaxMs: percentileUs(f2RasterUs, 1),
      totalP50Ms: percentileUs(f2TotalUs, .5),
      totalMaxMs: percentileUs(f2TotalUs, 1),
      vsyncGapP50Ms: percentileUs(f2VsyncGapUs, .5),
      vsyncGapMaxMs: percentileUs(f2VsyncGapUs, 1),
    );

    return NexFrameStats(
      rasterFramesPerSecond: rasterSpanUs == 0
          ? null
          : rasterIntervals * 1000000 / rasterSpanUs,
      maxRasterGapMs: maxRasterGap == null ? null : maxRasterGap / 1000,
      firstRasterMaxMs: firstRasterMax == null ? null : firstRasterMax / 1000,
      firstBuildMax: percentile((f) => f.buildDuration, 1, first),
      lastBuildMax: percentile((f) => f.buildDuration, 1, last),
      interiorBuildP95: percentile((f) => f.buildDuration, .95, interior),
      frames: selected.length,
      samples: windows.length,
      validSamples: valid,
      buildP50: percentile((f) => f.buildDuration, .5),
      buildP95: percentile((f) => f.buildDuration, .95),
      buildMax: percentile((f) => f.buildDuration, 1),
      rasterP50: percentile((f) => f.rasterDuration, .5),
      rasterP95: percentile((f) => f.rasterDuration, .95),
      rasterMax: percentile((f) => f.rasterDuration, 1),
      totalP95: percentile((f) => f.totalSpan, .95),
      totalMax: percentile((f) => f.totalSpan, 1),
      slowFrames: budget == null
          ? null
          : selected.where((f) {
              return f.buildDuration.inMicroseconds > budget ||
                  f.rasterDuration.inMicroseconds > budget;
            }).length,
      longGaps: budget == null ? null : gaps,
      vsyncGapP50Ms: percentileUs(vsyncGapsUs, .5),
      maxGapMs: maxGap / 1000,
      meanElapsedMs: windows.isEmpty ? 0 : elapsed / windows.length / 1000,
      firstFrame: firstSummary,
      secondFrame: secondSummary,
    );
  }

  final int frames;
  final int samples;
  final int validSamples;
  final double? buildP50;
  final double? buildP95;
  final double? buildMax;
  final double? rasterP50;
  final double? rasterP95;
  final double? rasterMax;
  final double? totalP95;
  final double? totalMax;
  final int? slowFrames;
  final int? longGaps;
  final double? vsyncGapP50Ms;
  final double maxGapMs;
  final double meanElapsedMs;
  final double? rasterFramesPerSecond;
  final double? maxRasterGapMs;
  final double? firstRasterMaxMs;
  final double? firstBuildMax;
  final double? lastBuildMax;
  final double? interiorBuildP95;
  final NexFramePhaseSummary firstFrame;
  final NexFramePhaseSummary secondFrame;

  String get summary {
    String ms(double? value) => value?.toStringAsFixed(2) ?? 'n/a';
    final prefix = '$frames frames, $validSamples/$samples valid';
    if (samples == 0 || frames == 0) {
      return '$prefix — insufficient timing data';
    }
    final warning = validSamples < samples ? ' (low frame count)' : '';
    return '$prefix$warning; '
        'UI p50/p95/max ${ms(buildP50)}/${ms(buildP95)}/${ms(buildMax)} ms; '
        'raster p50/p95/max ${ms(rasterP50)}/${ms(rasterP95)}/${ms(rasterMax)} ms; '
        'span p95/max ${ms(totalP95)}/${ms(totalMax)} ms; '
        'over budget ${slowFrames ?? 'n/a'}; '
        'long gaps ${longGaps ?? 'n/a'} (vsync p50/max ${ms(vsyncGapP50Ms)}/${ms(maxGapMs)} ms); '
        'elapsed ${ms(meanElapsedMs)} ms; '
        'UI first max/interior p95/last max ${ms(firstBuildMax)}/${ms(interiorBuildP95)}/${ms(lastBuildMax)} ms; '
        'first raster max ${ms(firstRasterMaxMs)} ms; '
        '${firstFrame.format('F1')}; '
        '${secondFrame.format('F2')}; '
        'raster output ${ms(rasterFramesPerSecond)} frames/s '
        '(max completion gap ${ms(maxRasterGapMs)} ms)';
  }
}
