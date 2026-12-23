import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nex_client/app_version.dart';
import 'package:nex_client/platform/nex_services.dart';
import 'package:nex_client/platform/smoothness_lab.dart';
import 'package:nex_client/platform/smoothness_measurement.dart';
import 'package:nex_client/screens/note_detail_sheet.dart';
import 'package:nex_client/screens/timeline_screen.dart';
import 'package:nex_client/screens/settings_sheet.dart';
import 'package:nex_client/screens/smoothness_lab_screen.dart';
import 'package:nex_ui/nex_ui.dart';

import 'support/nex_harness.dart';

const _wallEpoch = 1700000000000000;

FrameTiming frame(
  int monotonicVsyncUs, {
  int vsyncOverhead = 100,
  int build = 3000,
  int raster = 4000,
  int? wallOffset,
  int? rasterFinishWallTime,
}) {
  final buildStart = monotonicVsyncUs + vsyncOverhead;
  final buildFinish = buildStart + build;
  final rasterStart = buildFinish;
  final rasterFinish = rasterStart + raster;
  return FrameTiming(
    vsyncStart: monotonicVsyncUs,
    buildStart: buildStart,
    buildFinish: buildFinish,
    rasterStart: rasterStart,
    rasterFinish: rasterFinish,
    rasterFinishWallTime:
        rasterFinishWallTime ?? (wallOffset ?? _wallEpoch) + rasterFinish,
  );
}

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

  test('correlates frames via wall time across different monotonic epochs and computes p50/p95/max', () {
    // Monotonic engine timestamps sit near 100ms while wall-clock timestamps
    // sit in Unix epoch (~1.7e15 us), as in Android Release builds.
    final stats = NexFrameStats.from(
      [
        frame(200000), // after window (excluded)
        frame(100000, build: 2000, raster: 5000),
        frame(116000, build: 18000, raster: 6000),
        frame(149000, build: 4000, raster: 12000),
        frame(1000, build: 99999, raster: 99999), // warm-up (excluded)
      ],
      [
        (
          startWallUs: _wallEpoch + 99000,
          endWallUs: _wallEpoch + 150000,
          elapsedUs: 51000,
        ),
      ],
      60,
    );
    expect(stats.frames, 3);
    expect(stats.validSamples, 1);
    expect(stats.buildP50, 4);
    expect(stats.buildP95, 18);
    expect(stats.buildMax, 18);
    expect(stats.rasterP50, 6);
    expect(stats.rasterP95, 12);
    expect(stats.rasterMax, 12);
    expect(stats.totalP95, 24.1);
    expect(stats.totalMax, 24.1);
    expect(stats.slowFrames, 1);
    expect(stats.longGaps, 1);
    expect(stats.maxGapMs, 33);
    expect(stats.meanElapsedMs, 51);
    expect(stats.summary, contains('UI p50/p95/max 4.00/18.00/18.00 ms'));
    expect(stats.summary, contains('raster p50/p95/max 6.00/12.00/12.00 ms'));
    expect(stats.summary, isNot(contains('low frame count')));
  });

  test('captures boundary frames and keeps open and close windows strictly separate', () {
    // Frame 1: vsync fired 2ms before openStart, but build started after openStart.
    final firstOpen = frame(
      98000,
      vsyncOverhead: 2500,
      build: 3000,
      raster: 4000,
    );
    final midOpen = frame(116000, build: 3000, raster: 5000);
    // Last open frame: vsync started before openEnd, raster finished 15ms after openEnd.
    final lastOpen = frame(148000, build: 2000, raster: 15000);
    final idle = frame(250000, build: 1000, raster: 1000);
    final close1 = frame(400000, build: 2000, raster: 19000);
    final close2 = frame(424000, build: 2000, raster: 21000);
    final close3 = frame(450000, build: 2000, raster: 8000);

    final all = [idle, close3, lastOpen, close1, firstOpen, close2, midOpen];
    final openStats = NexFrameStats.from(all, [
      (
        startWallUs: _wallEpoch + 100000,
        endWallUs: _wallEpoch + 150000,
        elapsedUs: 50000,
      ),
    ], 60);
    final closeStats = NexFrameStats.from(all, [
      (
        startWallUs: _wallEpoch + 399000,
        endWallUs: _wallEpoch + 452000,
        elapsedUs: 53000,
      ),
    ], 60);

    expect(openStats.frames, 3);
    expect(openStats.rasterMax, 15);
    expect(closeStats.frames, 3);
    expect(closeStats.rasterMax, 21);
    expect(closeStats.slowFrames, 2);
  });

  test(
    'measures completed output within runs, excluding startup and idle gaps',
    () {
      final stats = NexFrameStats.from(
        [
          frame(100000, build: 4000, raster: 6000), // completes at 110100
          frame(110000, build: 2000, raster: 8000), // 120100
          frame(120000, build: 3000, raster: 17000), // 140100
          // A vsync within the window but UI work after it must be excluded.
          frame(129000, vsyncOverhead: 2000, build: 95000),
          frame(900000, build: 1000, raster: 9000), // 910100
          frame(920000, build: 8000, raster: 12000), // 940100
        ].reversed,
        [
          (
            startWallUs: _wallEpoch + 99000,
            endWallUs: _wallEpoch + 130000,
            elapsedUs: 31000,
          ),
          (
            startWallUs: _wallEpoch + 899000,
            endWallUs: _wallEpoch + 931000,
            elapsedUs: 32000,
          ),
        ],
        120,
      );
      expect(stats.frames, 5);
      // Three intervals totalling 60ms, including the slow two-frame run.
      expect(stats.rasterFramesPerSecond, 50);
      expect(stats.maxRasterGapMs, 30);
      expect(stats.maxGapMs, 20);
      expect(stats.firstRasterMaxMs, 11.1);
      expect(stats.firstBuildMax, 4);
      expect(stats.interiorBuildP95, 2);
      expect(stats.lastBuildMax, 8);
      expect(stats.summary, contains('raster output 50.00 frames/s'));
    },
  );

  test('single-frame runs never turn idle time into throughput', () {
    final stats = NexFrameStats.from(
      [frame(0), frame(1000000)],
      [
        for (final start in [0, 1000000])
          (
            startWallUs: _wallEpoch + start,
            endWallUs: _wallEpoch + start + 10000,
            elapsedUs: 10000,
          ),
      ],
      120,
    );
    expect(stats.frames, 2);
    expect(stats.rasterFramesPerSecond, isNull);
    expect(stats.maxRasterGapMs, isNull);
    expect(stats.interiorBuildP95, isNull);
  });

  test('preserves severe-lag low-frame-count metrics and flags zero/invalid frames', () {
    final severeLag = NexFrameStats.from(
      [
        frame(100000, build: 5000, raster: 80000),
        frame(190000, build: 4000, raster: 65000),
      ],
      [
        (
          startWallUs: _wallEpoch + 99000,
          endWallUs: _wallEpoch + 220000,
          elapsedUs: 121000,
        ),
      ],
      60,
    );
    expect(severeLag.frames, 2);
    expect(severeLag.validSamples, 0);
    expect(severeLag.rasterMax, 80);
    expect(severeLag.summary, contains('(low frame count)'));
    expect(severeLag.summary, contains('80.00 ms'));

    final empty = NexFrameStats.from(
      [frame(100000, rasterFinishWallTime: 0)],
      [
        (
          startWallUs: _wallEpoch + 99000,
          endWallUs: _wallEpoch + 150000,
          elapsedUs: 51000,
        ),
      ],
      0,
    );
    expect(empty.frames, 0);
    expect(empty.validSamples, 0);
    expect(empty.slowFrames, isNull);
    expect(empty.longGaps, isNull);
    expect(empty.summary, contains('insufficient timing data'));
  });

  testWidgets(
    'runs all four cases from Smoothness lab without mutating preferences or reminders',
    (tester) async {
      tester.view.physicalSize = const Size(412, 880);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);

      String? copiedText;
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        (call) async {
          if (call.method == 'Clipboard.setData') {
            copiedText = (call.arguments as Map?)?['text'] as String?;
          }
          return null;
        },
      );
      addTearDown(
        () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
          SystemChannels.platform,
          null,
        ),
      );

      final harness = await NexTestHarness.create(name: 'nex_smooth_meas_');
      addTearDown(harness.dispose);

      // Seed non-default lab settings to verify measurement never overwrites them.
      await harness.preferences.setSmoothnessDepthEnabled(false);
      await harness.preferences.setSmoothnessDepthBlurEnabled(true);
      await harness.preferences.setSmoothnessOpenDurationMs(240);
      await harness.preferences.setSmoothnessCloseDurationMs(170);
      await harness.preferences.setSmoothnessCurve(
        NexSmoothnessCurve.fasterStart,
      );
      final beforeLab = harness.preferences.smoothnessLab;

      const secretNoteText = 'Private note text that must never leak';
      for (var index = 0; index < 7; index++) {
        await harness.services.captureText('Note $index');
      }
      await harness.services.captureText(secretNoteText);
      await harness.services.refreshTimeline();

      await tester.pumpWidget(harness.app());
      for (var i = 0; i < 15; i++) {
        await tester.pump(const Duration(milliseconds: 40));
      }

      // Open Settings -> Smoothness lab -> tap Measure lag.
      await tester.tap(find.byIcon(Icons.settings_outlined));
      await tester.pumpAndSettle();
      expect(find.byType(SettingsSheet), findsOneWidget);

      await tester.scrollUntilVisible(
        find.text('Smoothness lab'),
        300,
        scrollable: find
            .descendant(
              of: find.byType(SettingsSheet),
              matching: find.byWidgetPredicate(
                (w) => w is Scrollable && w.axisDirection == AxisDirection.down,
              ),
            )
            .first,
      );
      await tester.tap(find.text('Smoothness lab'));
      await tester.pumpAndSettle();
      expect(find.byType(SmoothnessLabScreen), findsOneWidget);

      // Seed a spent reminder right before measurement starts so we verify
      // the 20 test open/close passes do not retire it via didPushNext().
      final pastDue = DateTime.now().subtract(const Duration(hours: 2));
      final reminder = (await harness.services.captureText(
        'Spent reminder stays intact',
      ))!;
      await harness.services.setDueAt(reminder.id, pastDue);
      await harness.services.refreshTimeline();

      final measureButton = find.byKey(const ValueKey('smoothness-measure'));
      await tester.scrollUntilVisible(
        measureButton,
        300,
        scrollable: find
            .descendant(
              of: find.byType(SmoothnessLabScreen),
              matching: find.byType(Scrollable),
            )
            .first,
      );
      await tester.ensureVisible(measureButton);
      await tester.pumpAndSettle();
      await tester.tap(measureButton);
      // A lookup on the Home context during Settings or measurement
      // used to subscribe the entire timeline to each push and pop.
      var details = 0;
      var homeBuilds = 0;
      debugOnRebuildDirtyWidget = (element, _) {
        if (element.widget is NoteDetailSheet) details++;
        if (details > 0 && element.widget is TimelineScreen) homeBuilds++;
      };
      addTearDown(() => debugOnRebuildDirtyWidget = null);

      // Advance fake clock until the diagnostic NexAlertDialog appears.
      for (var step = 0; step < 440; step++) {
        await tester.pump(const Duration(milliseconds: 100));
        if (find.byType(NexAlertDialog).evaluate().isNotEmpty) break;
      }

      debugOnRebuildDirtyWidget = null;
      expect(
        details,
        20,
        reason: 'one immediate build for each unchanged note',
      );
      expect(homeBuilds, 0, reason: 'route transitions must not rebuild Home');
      expect(find.byType(SmoothnessLabScreen), findsNothing);
      expect(find.byType(NexAlertDialog), findsOneWidget);
      final report = tester
          .widget<SelectableText>(
            find.descendant(
              of: find.byType(NexAlertDialog),
              matching: find.byType(SelectableText),
            ),
          )
          .data!;

      expect(report, contains('Nex $nexAppVersion detail frame diagnostic'));
      expect(report, contains('Depth OFF, blur OFF'));
      expect(report, contains('Depth ON, blur OFF'));
      expect(report, contains('Depth OFF, blur ON'));
      expect(report, contains('Depth ON, blur ON'));
      expect(report, contains('OPEN:'));
      expect(report, contains('CLOSE:'));
      expect(report, contains('Open 240 ms / close 170 ms'));
      expect(report, contains('curve faster_start'));
      // Privacy: note body text must never appear in the diagnostic report.
      expect(report, isNot(contains(secretNoteText)));

      // Preferences must be untouched.
      expect(harness.preferences.smoothnessLab, beforeLab);

      // Spent reminder must not have been retired/mutated during measurement.
      final reminderAfter = await harness.services.getById(reminder.id);
      expect(reminderAfter?.dueAt, isNotNull);

      // Copy action copies the full report and closes the dialog cleanly.
      await tester.tap(
        find.descendant(
          of: find.byType(NexAlertDialog),
          matching: find.byType(FilledButton),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byType(NexAlertDialog), findsNothing);
      expect(copiedText, report);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('reports unavailable when Home has no plain text note', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(412, 880);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    final harness = await NexTestHarness.create(name: 'nex_smooth_unavail_');
    addTearDown(harness.dispose);
    final reminder = (await harness.services.captureText('Reminder only'))!;
    await harness.services.setDueAt(
      reminder.id,
      DateTime.now().add(const Duration(hours: 4)),
    );
    await harness.services.refreshTimeline();

    await tester.pumpWidget(harness.app());
    for (var i = 0; i < 15; i++) {
      await tester.pump(const Duration(milliseconds: 40));
    }

    await tester.tap(find.byIcon(Icons.settings_outlined));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.text('Smoothness lab'),
      300,
      scrollable: find
          .descendant(
            of: find.byType(SettingsSheet),
            matching: find.byWidgetPredicate(
              (w) => w is Scrollable && w.axisDirection == AxisDirection.down,
            ),
          )
          .first,
    );
    await tester.tap(find.text('Smoothness lab'));
    await tester.pumpAndSettle();
    final measureButton = find.byKey(const ValueKey('smoothness-measure'));
    await tester.scrollUntilVisible(
      measureButton,
      300,
      scrollable: find
          .descendant(
            of: find.byType(SmoothnessLabScreen),
            matching: find.byType(Scrollable),
          )
          .first,
    );
    await tester.ensureVisible(measureButton);
    await tester.pumpAndSettle();
    await tester.tap(measureButton);
    await tester.pumpAndSettle();

    expect(find.byType(SmoothnessLabScreen), findsNothing);
    expect(find.byType(NexAlertDialog), findsNothing);
    expect(find.textContaining('text note'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
