import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nex_client/platform/nex_services.dart';
import 'package:nex_client/platform/smoothness_measurement.dart';
import 'package:nex_client/screens/library_screen.dart';
import 'package:nex_client/screens/settings_sheet.dart';
import 'package:nex_client/screens/smoothness_lab_screen.dart';
import 'package:nex_client/widgets/commitments_sheet.dart';
import 'package:nex_client/widgets/landscape/landscape.dart';

import 'support/hidden_lab.dart';
import 'support/home_menu_flows.dart';
import 'support/nex_harness.dart';

Finder _report(String type) => find.byWidgetPredicate(
  (widget) =>
      widget is SelectableText &&
      (widget.data?.contains('$type frame diagnostic') ?? false),
);

Future<void> _launch(WidgetTester tester, String key) async {
  await tapHomeSettings(tester);
  await tester.pumpAndSettle();
  await openHiddenSmoothnessLab(tester);
  final lab = find.byType(SmoothnessLabScreen);
  final button = find.byKey(ValueKey(key));
  await tester.scrollUntilVisible(
    button,
    260,
    scrollable: find
        .descendant(of: lab, matching: find.byType(Scrollable))
        .first,
  );
  await tester.pumpAndSettle();
  expect(button, findsOneWidget);
  await tester.tap(button);
}

void main() {
  test('common travel range is identical and rejects non-scrollable Home', () {
    expect(nexCommonScrollDistance([1800, 1000], 500), 1000);
    expect(nexCommonScrollDistance([2200, 3000], 500), 1000);
    expect(nexCommonScrollDistance([500, 300], 500), 300);
    expect(nexCommonScrollDistance([0, 500], 500), isNull);
    expect(nexCommonScrollDistance([80, 500], 500), isNull);
    expect(nexCommonScrollDistance([double.infinity, 500], 500), isNull);
  });

  for (final (kind, key) in [
    ('scroll', 'smoothness-measure-scroll'),
    ('page transition', 'smoothness-measure-pages'),
  ]) {
    testWidgets('real $kind diagnostic restores settings and Home position', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(412, 880);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      if (kind == 'scroll') {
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
      }
      final h = await NexTestHarness.create();
      addTearDown(h.dispose);
      await h.preferences.setShowDamavand(false);
      await h.preferences.setTimelineGrid(false);
      for (var i = 0; i < 24; i++) {
        await h.services.captureText('Diagnostic test note $i');
      }
      await h.services.refreshTimeline();
      await tester.pumpWidget(h.app());
      await tester.pumpAndSettle();
      final persisted = h.preferences.backupSettings();
      final home = tester.widget<CustomScrollView>(
        find.byType(CustomScrollView).first,
      );
      final position = home.controller!;
      position.jumpTo(180);
      await tester.pumpAndSettle();
      final before = position.offset;
      await _launch(tester, key);
      final seen = <String>{};
      final report = _report(kind);
      for (var i = 0; i < 600 && report.evaluate().isEmpty; i++) {
        await tester.pump(const Duration(milliseconds: 100));
        if (find.byType(Damavand).evaluate().isNotEmpty) seen.add('Landscape');
        if (find.byType(SettingsSheet).evaluate().isNotEmpty) {
          seen.add('Settings');
        }
        if (find.byType(LibraryScreen).evaluate().isNotEmpty) {
          seen.add('Library');
        }
        if (find.byType(RecurringScreen).evaluate().isNotEmpty) {
          seen.add('Plan');
        }
      }
      expect(report, findsOneWidget);
      final text = tester.widget<SelectableText>(report).data!;
      expect(text, contains('Landscape OFF'));
      expect(text, contains('Landscape ON'));
      expect(text, contains('4 repeats'));
      expect(seen, contains('Landscape'));
      if (kind == 'scroll') {
        expect(text, contains('Display reported: 120.0 Hz'));
        expect(
          text,
          contains(
            'Budget refresh rate: 60.0 Hz (16.67 ms; source: native active)',
          ),
        );
        expect(text, contains('Landscape ON / DOWN'));
        expect(text, contains('Landscape OFF / UP'));
        expect(text, contains('Programmatic linear scroll'));
      } else {
        expect(text, contains('source: Flutter fallback'));
        for (final page in ['Settings', 'Library', 'Plan']) {
          expect(seen, contains(page));
          expect(text, contains('Landscape ON / $page OPEN'));
          expect(text, contains('Landscape OFF / $page BACK'));
        }
      }
      expect(h.preferences.showDamavand, isFalse);
      expect(h.preferences.backupSettings(), persisted);
      expect(position.offset, closeTo(before, 1));
      expect((await h.services.timeline(limit: 100)).length, 24);
      await tester.tap(find.text('Close').last);
      await tester.pumpAndSettle();
      expect(find.byType(SmoothnessLabScreen), findsNothing);
      expect(find.byType(Damavand), findsNothing);
    });
  }

  testWidgets('a touch interrupts the scroll diagnostic and restores Home', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(412, 880);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final h = await NexTestHarness.create();
    addTearDown(h.dispose);
    await h.preferences.setShowDamavand(false);
    for (var i = 0; i < 16; i++) {
      await h.services.captureText('Note $i');
    }
    await h.services.refreshTimeline();
    await tester.pumpWidget(h.app());
    await tester.pumpAndSettle();
    final controller = tester
        .widget<CustomScrollView>(find.byType(CustomScrollView).first)
        .controller!;
    controller.jumpTo(150);
    await tester.pumpAndSettle();
    final before = controller.offset;
    await _launch(tester, 'smoothness-measure-scroll');
    for (var i = 0; i < 80 && find.byType(Damavand).evaluate().isEmpty; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(find.byType(Damavand), findsOneWidget);
    await tester.tapAt(const Offset(2, 180));
    for (var i = 0; i < 30; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(find.byType(Damavand), findsNothing);
    expect(h.preferences.showDamavand, isFalse);
    expect(controller.offset, closeTo(before, 1));
    expect(_report('scroll'), findsNothing);
  });
}
