import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nex_client/l10n/app_localizations.dart';
import 'package:nex_client/platform/display_diagnostics.dart';
import 'package:nex_client/screens/smoothness_lab_display.dart';
import 'package:nex_client/screens/smoothness_lab_screen.dart';
import 'package:nex_ui/nex_ui.dart';

import 'support/nex_harness.dart';

NexDisplaySnapshot _fakeSnapshot({double activeHz = 60.0}) =>
    NexDisplaySnapshot(
      refreshRate: activeHz,
      activeModeId: activeHz == 60.0 ? 1 : 2,
      activeModeRefreshRate: activeHz,
      activeModeWidth: 1080,
      activeModeHeight: 2400,
      alternativeRefreshRates: const [90.0, 120.0],
      supportedModes: const [
        NexDisplayModeInfo(id: 1, width: 1080, height: 2400, refreshRate: 60.0),
        NexDisplayModeInfo(
          id: 2,
          width: 1080,
          height: 2400,
          refreshRate: 120.0,
        ),
        NexDisplayModeInfo(id: 3, width: 1080, height: 2400, refreshRate: 90.0),
      ],
      windowPreferredDisplayModeId: 0,
      windowPreferredRefreshRate: 0.0,
      frameRateBoostOnTouch: true,
      frameRatePowerSavingsBalanced: false,
      renderMode: 'surface',
      sdkInt: 35,
      manufacturer: 'Nothing',
      model: 'A063',
    );

NexChoreographerProbeResult _fakeProbe({
  int durationMs = 1500,
  double hz = 60.0,
}) => NexChoreographerProbeResult(
  requestedDurationMs: durationMs,
  callbacks: 91,
  intervals: 90,
  spanMs: 1500.0,
  effectiveHz: hz,
  intervalMinMs: 16.4,
  intervalP50Ms: 16.67,
  intervalP95Ms: 17.1,
  intervalMaxMs: 17.8,
  bucket120Hz: 0,
  bucket90Hz: 0,
  bucket60Hz: 90,
  bucketSlow: 0,
  startRefreshRate: 60.0,
  endRefreshRate: 60.0,
  startActiveModeRefreshRate: 60.0,
  endActiveModeRefreshRate: 60.0,
);

void main() {
  tearDown(() {
    NexDisplayDiagnostics.debugSnapshotOverride = null;
    NexDisplayDiagnostics.debugProbeOverride = null;
  });

  test('parses native display snapshot and Choreographer probe maps', () {
    final snap = NexDisplaySnapshot.fromMap({
      'refreshRate': 60.0,
      'activeModeId': 1,
      'activeModeRefreshRate': 60.0,
      'activeModeWidth': 1080,
      'activeModeHeight': 2400,
      'alternativeRefreshRates': [90.0, 120.0],
      'supportedModes': [
        {'id': 1, 'width': 1080, 'height': 2400, 'refreshRate': 60.0},
        {'id': 2, 'width': 1080, 'height': 2400, 'refreshRate': 120.0},
      ],
      'windowPreferredDisplayModeId': 0,
      'windowPreferredRefreshRate': 0.0,
      'frameRateBoostOnTouch': true,
      'frameRatePowerSavingsBalanced': false,
      'renderMode': 'surface',
      'sdkInt': 35,
      'manufacturer': 'Nothing',
      'model': 'A063',
    });
    final summary = snap.formatSummary(flutterRefreshRate: 120.0);
    expect(summary, contains('Flutter View.display: 120.0 Hz'));
    expect(summary, contains('Native Display.refreshRate: 60.0 Hz'));
    expect(summary, contains('active mode: #1 1080x2400 @ 60.0 Hz'));
    expect(summary, contains('renderMode=surface'));
    expect(snap.compactLine, contains('modes 60/120 Hz'));

    final probe = NexChoreographerProbeResult.fromMap({
      'requestedDurationMs': 1500,
      'callbacks': 91,
      'intervals': 90,
      'spanMs': 1500.0,
      'effectiveHz': 60.0,
      'intervalMinMs': 16.5,
      'intervalP50Ms': 16.67,
      'intervalP95Ms': 16.9,
      'intervalMaxMs': 17.2,
      'bucket120Hz': 0,
      'bucket90Hz': 0,
      'bucket60Hz': 90,
      'bucketSlow': 0,
      'startRefreshRate': 60.0,
      'endRefreshRate': 60.0,
      'startActiveModeRefreshRate': 60.0,
      'endActiveModeRefreshRate': 60.0,
    });
    final probeText = probe.formatSummary(label: 'Idle Choreographer');
    expect(probeText, contains('Idle Choreographer (1500 ms): 60.00 Hz'));
    expect(probeText, contains('~120Hz:0 ~90Hz:0 ~60Hz:90 slow:0'));
  });

  for (final (locale, brightness) in [
    (const Locale('en'), Brightness.light),
    (const Locale('fa'), Brightness.dark),
  ]) {
    testWidgets(
      'Developer Lab shows live display readings, runs Choreographer probe, and runs minimal benchmark (${locale.languageCode}/${brightness.name})',
      (tester) async {
        var snapshotCalls = 0;
        var probeCalls = 0;
        NexDisplayDiagnostics.debugSnapshotOverride = () async {
          snapshotCalls++;
          return _fakeSnapshot(activeHz: snapshotCalls == 1 ? 60.0 : 120.0);
        };
        NexDisplayDiagnostics.debugProbeOverride = (ms) async {
          probeCalls++;
          return _fakeProbe(durationMs: ms);
        };

        final harness = await NexTestHarness.create(
          name: 'display_lab_${locale.languageCode}_',
        );
        addTearDown(harness.dispose);

        await tester.pumpWidget(
          MaterialApp(
            locale: locale,
            theme: brightness == Brightness.dark
                ? nexDarkTheme()
                : nexLightTheme(),
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: SmoothnessLabScreen(preferences: harness.preferences),
          ),
        );
        await tester.pumpAndSettle();

        final labScroll = find
            .descendant(
              of: find.byType(SmoothnessLabScreen),
              matching: find.byType(Scrollable),
            )
            .first;
        final reading = find.byKey(
          const ValueKey('display-diagnostics-reading'),
        );
        await tester.scrollUntilVisible(reading, 300, scrollable: labScroll);
        await tester.pumpAndSettle();

        expect(snapshotCalls, greaterThanOrEqualTo(1));
        expect(reading, findsOneWidget);
        expect(tester.widget<Text>(reading).data, contains('60.0 Hz'));
        expect(
          tester.widget<Text>(reading).data,
          contains('renderMode=surface'),
        );

        // Refresh picks up live change.
        final refreshButton = find.byKey(
          const ValueKey('display-diagnostics-refresh'),
        );
        await tester.scrollUntilVisible(
          refreshButton,
          120,
          scrollable: labScroll,
        );
        await tester.pumpAndSettle();
        await tester.tap(refreshButton);
        await tester.pumpAndSettle();
        expect(tester.widget<Text>(reading).data, contains('120.0 Hz'));

        // Choreographer probe opens copyable report and updates inline summary.
        final probeButton = find.byKey(
          const ValueKey('smoothness-choreographer-probe'),
        );
        await tester.scrollUntilVisible(
          probeButton,
          200,
          scrollable: labScroll,
        );
        await tester.pumpAndSettle();
        await tester.tap(probeButton);
        await tester.pumpAndSettle();
        expect(probeCalls, 1);
        expect(find.textContaining('Idle Choreographer'), findsOneWidget);
        await tester.tap(find.byType(TextButton).first);
        await tester.pumpAndSettle();
        expect(
          find.byKey(const ValueKey('display-diagnostics-last-probe')),
          findsOneWidget,
        );

        // Minimal animation benchmark opens via NexPageRoute and runs cleanly.
        final minimalButton = find.byKey(
          const ValueKey('smoothness-minimal-benchmark'),
        );
        await tester.scrollUntilVisible(
          minimalButton,
          200,
          scrollable: labScroll,
        );
        await tester.pumpAndSettle();
        await tester.tap(minimalButton);
        await tester.pumpAndSettle();
        expect(find.byType(NexMinimalMotionBenchmarkScreen), findsOneWidget);

        await tester.tap(find.byKey(const ValueKey('minimal-bench-run')));
        await tester.pumpAndSettle();
        final report = find.byKey(const ValueKey('minimal-bench-report'));
        expect(report, findsOneWidget);
        final reportText = tester.widget<SelectableText>(report).data!;
        expect(reportText, contains('minimal animation benchmark'));
        expect(reportText, contains('Idle Choreographer'));
        expect(reportText, contains('Active Choreographer'));
        expect(reportText, contains('Minimal rect (2.0 s)'));
        expect(probeCalls, 3);
      },
    );
  }

  testWidgets('minimal benchmark respects reduced motion without animating', (
    tester,
  ) async {
    NexDisplayDiagnostics.debugSnapshotOverride = () async => _fakeSnapshot();
    NexDisplayDiagnostics.debugProbeOverride = (ms) async => _fakeProbe();

    await tester.pumpWidget(
      MediaQuery(
        data: const MediaQueryData(disableAnimations: true),
        child: MaterialApp(
          theme: nexLightTheme(),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: const NexMinimalMotionBenchmarkScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('minimal-bench-run')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('minimal-bench-report')), findsNothing);
  });
}
