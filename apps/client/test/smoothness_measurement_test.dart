import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nex_client/app_version.dart';
import 'package:nex_client/platform/nex_services.dart';
import 'package:nex_client/platform/smoothness_lab.dart';
import 'package:nex_client/platform/smoothness_measurement.dart';
import 'package:nex_client/screens/about_screen.dart';
import 'package:nex_client/screens/note_detail_sheet.dart';
import 'package:nex_client/screens/timeline_screen.dart';
import 'package:nex_client/screens/settings_sheet.dart';
import 'package:nex_client/screens/smoothness_lab_screen.dart';
import 'package:nex_ui/nex_ui.dart';

import 'support/hidden_lab.dart';
import 'support/nex_harness.dart';

const _wallEpoch = 1700000000000000;

FrameTiming frame(
  int monotonicVsyncUs, {
  int vsyncOverhead = 100,
  int build = 3000,
  int rasterQueue = 0,
  int raster = 4000,
  int? wallOffset,
  int? rasterFinishWallTime,
}) {
  final buildStart = monotonicVsyncUs + vsyncOverhead;
  final buildFinish = buildStart + build;
  final rasterStart = buildFinish + rasterQueue;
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
      (false, true),
      (false, false),
      (true, false),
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

  test('only the chosen case can be cold, and only before any requests', () {
    for (final base in nexMeasurementCases(const NexSmoothnessLabConfig())) {
      final cases = nexMeasurementCases(base);
      expect(cases.first, base);
      expect(cases.toSet(), hasLength(4));
    }
    final windows = [
      for (var i = 0; i < 5; i++)
        (
          startWallUs: _wallEpoch + i * 100000,
          endWallUs: _wallEpoch + i * 100000 + 50000,
          elapsedUs: 50000,
        ),
    ];
    String report(int prior, int index, {bool missing = false}) =>
        nexDetailSampleReport(
          priorRequests: prior,
          caseIndex: index,
          opening: windows,
          closing: windows,
          stats: (samples) => NexFrameStats.from(
            [
              if (!missing) frame(0, raster: 71000),
              for (var i = 1; i < 5; i++) frame(i * 100000),
            ],
            samples,
            120,
          ),
        );
    final lines = report(0, 0).split('\n');
    expect(lines.first, startsWith('COLD'));
    expect(lines.first, contains('71.00'));
    expect(lines[2], startsWith('WARM OPEN: 4 frames'));
    expect(lines[2], isNot(contains('71.00')));
    expect(report(0, 1), isNot(contains('COLD')));
    expect(report(1, 0), isNot(contains('COLD')));
    expect(
      report(0, 0, missing: true).split('\n').first,
      contains('insufficient timing data'),
    );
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

  test('separates scheduling wait, UI, raster queue wait, and raster for Frame 1 and Frame 2', () {
    // Window 1: request at 90000us.
    // F1 vsync=100000 (+10ms wait), overhead=2000 (+2ms -> schedWait=12ms),
    //    UI=15ms, rasterQueue=3ms, raster=10ms -> total=40ms.
    // F2 vsync=116700 (gap=16.7ms), overhead=1300 (schedWait=1.3ms),
    //    UI=5ms, rasterQueue=1.5ms, raster=8ms -> totalSpan=15.8ms.
    // Window 2: request at 300000us.
    // F1 vsync=316000, overhead=500 (schedWait=16.5ms),
    //    UI=20ms, rasterQueue=4ms, raster=12ms -> total=52.5ms.
    // F2 vsync=349400 (gap=33.4ms), overhead=2000 (schedWait=2ms),
    //    UI=7ms, rasterQueue=2ms, raster=9ms -> totalSpan=20ms.
    final stats = NexFrameStats.from(
      [
        frame(
          100000,
          vsyncOverhead: 2000,
          build: 15000,
          rasterQueue: 3000,
          raster: 10000,
        ),
        frame(
          116700,
          vsyncOverhead: 1300,
          build: 5000,
          rasterQueue: 1500,
          raster: 8000,
        ),
        frame(
          316000,
          vsyncOverhead: 500,
          build: 20000,
          rasterQueue: 4000,
          raster: 12000,
        ),
        frame(
          349400,
          vsyncOverhead: 2000,
          build: 7000,
          rasterQueue: 2000,
          raster: 9000,
        ),
      ],
      [
        (
          startWallUs: _wallEpoch + 90000,
          endWallUs: _wallEpoch + 150000,
          elapsedUs: 60000,
        ),
        (
          startWallUs: _wallEpoch + 300000,
          endWallUs: _wallEpoch + 380000,
          elapsedUs: 80000,
        ),
      ],
      60,
    );

    expect(stats.firstFrame.samples, 2);
    expect(stats.firstFrame.schedWaitP50Ms, closeTo(12.0, 0.001));
    expect(stats.firstFrame.schedWaitMaxMs, closeTo(16.5, 0.001));
    expect(stats.firstFrame.uiP50Ms, closeTo(15.0, 0.001));
    expect(stats.firstFrame.uiMaxMs, closeTo(20.0, 0.001));
    expect(stats.firstFrame.rasterQueueP50Ms, closeTo(3.0, 0.001));
    expect(stats.firstFrame.rasterQueueMaxMs, closeTo(4.0, 0.001));
    expect(stats.firstFrame.rasterP50Ms, closeTo(10.0, 0.001));
    expect(stats.firstFrame.rasterMaxMs, closeTo(12.0, 0.001));
    expect(stats.firstFrame.totalP50Ms, closeTo(40.0, 0.001));
    expect(stats.firstFrame.totalMaxMs, closeTo(52.5, 0.001));

    expect(stats.secondFrame.samples, 2);
    expect(stats.secondFrame.schedWaitP50Ms, closeTo(1.3, 0.001));
    expect(stats.secondFrame.schedWaitMaxMs, closeTo(2.0, 0.001));
    expect(stats.secondFrame.uiP50Ms, closeTo(5.0, 0.001));
    expect(stats.secondFrame.uiMaxMs, closeTo(7.0, 0.001));
    expect(stats.secondFrame.rasterQueueP50Ms, closeTo(1.5, 0.001));
    expect(stats.secondFrame.rasterQueueMaxMs, closeTo(2.0, 0.001));
    expect(stats.secondFrame.rasterP50Ms, closeTo(8.0, 0.001));
    expect(stats.secondFrame.rasterMaxMs, closeTo(9.0, 0.001));
    expect(stats.secondFrame.totalP50Ms, closeTo(15.8, 0.001));
    expect(stats.secondFrame.totalMaxMs, closeTo(20.0, 0.001));
    expect(stats.secondFrame.vsyncGapP50Ms, closeTo(16.7, 0.001));
    expect(stats.secondFrame.vsyncGapMaxMs, closeTo(33.4, 0.001));

    expect(
      stats.summary,
      contains(
        'F1 sched/UI/queue/raster p50 12.00/15.00/3.00/10.00 max 16.50/20.00/4.00/12.00 ms',
      ),
    );
    expect(
      stats.summary,
      contains(
        'F2 sched/UI/queue/raster p50 1.30/5.00/1.50/8.00 max 2.00/7.00/2.00/9.00 ms',
      ),
    );
    expect(stats.summary, contains('vsync +16.70/33.40 ms'));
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

      tester.view.display.refreshRate = 120.0;
      addTearDown(tester.view.display.reset);
      NexDisplayDiagnostics.debugSnapshotOverride = () async =>
          const NexDisplaySnapshot(
            refreshRate: 60.0,
            activeModeId: 1,
            activeModeRefreshRate: 60.0,
            renderMode: 'surface',
          );
      addTearDown(() => NexDisplayDiagnostics.debugSnapshotOverride = null);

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
      await harness.preferences.setLiquidGlass(true);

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

      // Open Settings -> About -> tap DbsStudio five times.
      await tester.tap(find.byIcon(Icons.settings_outlined));
      await tester.pumpAndSettle();
      expect(find.byType(SettingsSheet), findsOneWidget);
      await openHiddenSmoothnessLab(tester);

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
      expect(find.byType(AboutScreen), findsNothing);
      expect(find.byType(SettingsSheet), findsNothing);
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
      expect(report.toLowerCase(), isNot(contains('glass')));
      expect(report, contains('Display reported: 120.0 Hz'));
      expect(
        report,
        contains(
          'Budget refresh rate: 60.0 Hz (16.67 ms; source: native active)',
        ),
      );
      expect(report, contains('Depth OFF, blur OFF'));
      expect(report, contains('Depth ON, blur OFF'));
      expect(report, contains('Depth OFF, blur ON'));
      expect(report, contains('Depth ON, blur ON'));
      expect(
        report.indexOf('Depth OFF, blur ON'),
        lessThan(report.indexOf('Depth OFF, blur OFF')),
      );
      expect(
        'COLD (first sheet request) OPEN'.allMatches(report),
        hasLength(1),
      );
      expect('FIRST IN CASE'.allMatches(report), hasLength(3));
      expect('WARM OPEN:'.allMatches(report), hasLength(4));
      expect('WARM CLOSE:'.allMatches(report), hasLength(4));
      expect(report, contains('CLOSE:'));
      expect(report, contains('Open 240 ms / close 170 ms'));
      expect(report, contains('curve faster_start'));
      // Privacy: note body text must never appear in the diagnostic report.
      expect(report, isNot(contains(secretNoteText)));

      // Preferences must be untouched.
      expect(harness.preferences.smoothnessLab, beforeLab);
      expect(harness.preferences.liquidGlass, isTrue);
      expect(harness.preferences.effectiveLiquidGlass, isFalse);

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
    await openHiddenSmoothnessLab(tester);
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
