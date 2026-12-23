import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:nex_client/platform/smoothness_lab.dart';
import 'package:nex_client/platform/smoothness_measurement.dart';

FrameTiming frame(int time, {int build = 3000, int raster = 4000}) =>
    FrameTiming(
      vsyncStart: time,
      buildStart: time + 100,
      buildFinish: time + 100 + build,
      rasterStart: time + 100 + build,
      rasterFinish: time + 100 + build + raster,
      rasterFinishWallTime: time + 100 + build + raster,
    );

void main() {
  test('four cases independently vary depth / blur and preserve base', () {
    const base = NexSmoothnessLabConfig(
      depthEnabled: false,
      openDurationMs: 250,
      closeDurationMs: 180,
      curve: NexSmoothnessCurve.softerEnd,
      loadMode: NexDetailLoadMode.deferredHeavy,
    );
    final cases = nexMeasurementCases(base);
    expect(cases.map((c) => (c.depthEnabled, c.effectiveDepthBlur)), [
      (false, false),
      (true, false),
      (false, true),
      (true, true),
    ]);
    for (final config in cases) {
      expect(config.openDurationMs, 250);
      expect(config.closeDurationMs, 180);
      expect(config.curve, base.curve);
      expect(config.loadMode, base.loadMode);
    }
    expect(base.depthEnabled, isFalse);
    expect(base.depthBlurEnabled, isTrue);
  });

  test('timestamps exclude warm-up and idle, even with unordered batches', () {
    final stats = NexFrameStats.from(
      [
        frame(200000),
        frame(100000),
        frame(116000, build: 18000),
        frame(149000),
        frame(1000, build: 99999),
      ],
      [(start: 99000, end: 150000)],
      60,
    );
    expect(stats.frames, 3);
    expect(stats.validSamples, 1);
    expect(stats.buildP95, 18);
    expect(stats.rasterP95, 4);
    expect(stats.slowFrames, 1);
    expect(stats.longGaps, 1);
    expect(stats.maxGapMs, 33);
    expect(stats.meanElapsedMs, 51);
  });

  test('does not infer jank rate from missing samples or unknown refresh', () {
    final empty = NexFrameStats.from(
      [frame(100000)],
      [(start: 99000, end: 150000)],
      0,
    );
    expect(empty.validSamples, 0);
    expect(empty.slowFrames, isNull);
    expect(empty.longGaps, isNull);
    expect(empty.summary, contains('insufficient timing data'));
  });
}
