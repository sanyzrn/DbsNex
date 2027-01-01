import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nex_client/l10n/app_localizations.dart';
import 'package:nex_client/platform/nex_preferences.dart';
import 'package:nex_client/platform/nex_services.dart';
import 'package:nex_client/platform/timeline_shelves.dart';
import 'package:nex_client/screens/home_control_center_settings.dart';
import 'package:nex_client/screens/home_layout_sheet.dart';
import 'package:nex_client/widgets/nex_sheet_outline.dart';
import 'package:nex_ui/nex_ui.dart';

import 'support/home_menu_flows.dart';
import 'support/nex_harness.dart';

Finder _group(String name) => find.byKey(ValueKey('layout-console-$name'));
Finder _option(String name) => find.byKey(ValueKey('layout-$name'));

Future<void> _tap(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  expect(finder.hitTestable(), findsOneWidget);
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('Control Center outline paints only top and rounded corners', (
    tester,
  ) async {
    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder);
    const painter = NexSheetTopOutlinePainter(
      side: BorderSide(color: Color(0x59FF0000)),
      radius: 20,
    );
    painter.paint(canvas, const Size(100, 80));
    final picture = recorder.endRecording();
    try {
      final pixels = await tester.runAsync(() async {
        final image = await picture.toImage(100, 80);
        try {
          return (await image.toByteData(format: ui.ImageByteFormat.rawRgba))!;
        } finally {
          image.dispose();
        }
      });
      int alpha(int x, int y) => pixels!.getUint8((y * 100 + x) * 4 + 3);
      expect(alpha(50, 0), greaterThan(0));
      expect(alpha(6, 6), greaterThan(0));
      expect(alpha(93, 6), greaterThan(0));
      expect(alpha(0, 40), 0);
      expect(alpha(99, 40), 0);
      expect(alpha(50, 79), 0);
      expect(alpha(50, 2), 0);
    } finally {
      picture.dispose();
    }
  });

  for (final locale in ['fa', 'en']) {
    testWidgets('Control Center changes Home and appearance live in $locale', (
      tester,
    ) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(390, 844);
      addTearDown(tester.view.reset);
      final harness = await pumpNexApp(
        tester,
        preferences: {
          'appearance.locale': locale,
          'appearance.theme': 'light',
          'appearance.accent_seed': '#B61615',
          'appearance.random_theme_bag': ['paper:night:#1976D2'],
        },
      );
      final prefs = harness.preferences;
      final wasGreeting = prefs.showGreeting;
      final note = (await harness.services.captureText('Console sample'))!;
      await harness.services.refreshTimeline();
      await tester.pumpAndSettle();
      final gridTile = find.byKey(ValueKey('grid-${note.id}'));
      expect(gridTile, findsNothing);
      await openFullHomeLayout(tester);
      final sheet = find.byType(HomeLayoutSheet);
      final context = tester.element(sheet);
      expect(ModalRoute.of(context)!.barrierColor, Colors.transparent);
      for (final control in NexHomeControl.values) {
        expect(_group(control.name), findsOneWidget);
      }
      expect(_group('density'), findsNothing);
      expect(_option('scale-3'), findsNothing);
      expect(_option('damavand'), findsNothing);
      expect(_option('theme-system'), findsNothing);
      for (final key in [
        'greeting',
        'summary',
        'search',
        'tags',
        'tips',
        'tool_dates',
      ]) {
        expect(_option(key), findsOneWidget);
        final ink = tester.widget<InkWell>(
          find.descendant(of: _option(key), matching: find.byType(InkWell)),
        );
        expect(ink.splashFactory, NoSplash.splashFactory);
        expect(ink.highlightColor, Colors.transparent);
      }
      // A single display group contains both related choices.
      for (final name in ['view-grid', 'density-compact']) {
        expect(
          find.descendant(of: _group('view'), matching: _option(name)),
          findsOneWidget,
        );
      }
      final viewFrame = tester.getRect(
        find.byKey(const ValueKey('layout-view-frame')),
      );
      final densityFrame = tester.getRect(
        find.byKey(const ValueKey('layout-density-frame')),
      );
      final gap = locale == 'fa'
          ? viewFrame.left - densityFrame.right
          : densityFrame.left - viewFrame.right;
      expect(gap, closeTo(NexSpacing.sm, 0.1));
      final gridChoice = _option('view-grid');
      await tester.ensureVisible(gridChoice);
      await tester.pumpAndSettle();
      final highlight = find
          .descendant(
            of: _group('view'),
            matching: find.byType(AnimatedPositionedDirectional),
          )
          .first;
      final from = tester.getCenter(highlight).dx;
      final to = tester.getCenter(gridChoice).dx;
      await tester.tap(gridChoice);
      await tester.pump();
      await tester.pump(NexMotion.standard ~/ 2);
      final middle = tester.getCenter(highlight).dx;
      expect(
        middle,
        inExclusiveRange(from < to ? from : to, from < to ? to : from),
      );
      await tester.pumpAndSettle();
      expect(tester.getCenter(highlight).dx, closeTo(to, 0.1));
      expect(prefs.timelineGrid, isTrue);
      expect(gridTile, findsOneWidget);
      await _tap(tester, _option('density-compact'));
      expect(prefs.cardDensity, NexCardDensity.compact);
      await _tap(tester, _option('arrange-tag'));
      expect(prefs.timelineArrangement, NexTimelineArrangement.tag);
      await _tap(tester, _option('greeting'));
      expect(prefs.showGreeting, !wasGreeting);
      for (final mode in [
        NexAppearanceMode.dark,
        NexAppearanceMode.night,
        NexAppearanceMode.light,
      ]) {
        await _tap(tester, _option('theme-${mode.wireName}'));
        expect(prefs.appearanceMode, mode);
        expect(
          Theme.of(tester.element(sheet)).brightness,
          mode == NexAppearanceMode.light ? Brightness.light : Brightness.dark,
        );
        expect(sheet, findsOneWidget);
      }
      final scale = prefs.uiScale;
      final accent = prefs.accentSeed;
      await _tap(tester, _group('randomTheme'));
      expect(prefs.themePreset, 'paper');
      expect(prefs.appearanceMode, NexAppearanceMode.night);
      expect(prefs.accentSeed, '#1976D2');
      expect(prefs.accentSeed, isNot(accent));
      expect(prefs.uiScale, scale);
      expect(
        ModalRoute.of(tester.element(sheet))!.barrierColor,
        Colors.transparent,
      );
      final outline = find.byKey(const ValueKey('nex-picked-sheet-outline'));
      expect(outline, findsOneWidget);
      final edge =
          tester.widget<CustomPaint>(outline).foregroundPainter!
              as NexSheetTopOutlinePainter;
      final outlineContext = tester.element(outline);
      final scheme = Theme.of(outlineContext).colorScheme;
      expect(edge.side, nexLastViewedEdge(scheme));
      expect(edge.side.width, 1);
      expect(edge.side.color.a, closeTo(.35, .001));
      expect(edge.radius, NexRadius.xl);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(sheet, findsNothing);
      final saved = await NexPreferences.load();
      expect(saved.showGreeting, !wasGreeting);
      expect(saved.timelineGrid, prefs.timelineGrid);
      expect(saved.timelineArrangement, NexTimelineArrangement.tag);
      expect(saved.cardDensity, NexCardDensity.compact);
      expect(saved.uiScale, scale);
      expect(saved.appearanceMode, NexAppearanceMode.night);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets(
    'Settings reorders and hides complete controls without changing preferences',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(390, 844);
      addTearDown(tester.view.reset);
      final harness = await pumpNexApp(
        tester,
        preferences: {
          'appearance.locale': 'en',
          'appearance.timeline_grid': true,
          'appearance.card_density': 'readable',
        },
      );
      final p = harness.preferences;
      await openHomeSettings(tester);
      final category = find.byKey(
        const ValueKey('settings-category-appearance'),
      );
      await _tap(tester, category);
      final settings = find.byKey(const ValueKey('appearance-control-center'));
      await tester.scrollUntilVisible(
        settings,
        250,
        scrollable: find.byType(Scrollable).last,
      );
      await _tap(tester, settings);
      expect(find.byType(HomeControlCenterSettings), findsOneWidget);
      expect(p.homeControlCenter.length, 5);
      final grip = find.byKey(
        const ValueKey('control-center-drag-randomTheme'),
      );
      final first = find.byKey(const ValueKey('control-center-row-theme'));
      await tester.ensureVisible(grip);
      await tester.pumpAndSettle();
      final offset = tester.getCenter(first) - tester.getCenter(grip);
      // ReorderableListView needs intermediate frames to move the gap as a
      // real finger drags across the rows, rather than one unpainted jump.
      final drag = await tester.startGesture(tester.getCenter(grip));
      for (var i = 0; i < 10; i++) {
        await drag.moveBy(Offset(0, (offset.dy - 20) / 10));
        await tester.pump(const Duration(milliseconds: 32));
      }
      await drag.up();
      await tester.pumpAndSettle();
      expect(p.homeControlCenter.first.control, NexHomeControl.randomTheme);
      await _tap(
        tester,
        find.byKey(const ValueKey('control-center-visible-view')),
      );
      expect(
        p.homeControlCenter
            .firstWhere((e) => e.control == NexHomeControl.view)
            .visible,
        isFalse,
      );
      expect(p.timelineGrid, isTrue);
      expect(p.cardDensity, NexCardDensity.readable);
      final persisted = await NexPreferences.load();
      expect(persisted.homeControlCenter, p.homeControlCenter);

      for (var i = 0; i < 3; i++) {
        await tester.binding.handlePopRoute();
        await tester.pumpAndSettle();
      }
      await openFullHomeLayout(tester);
      expect(_group('view'), findsNothing);
      expect(_option('view-grid'), findsNothing);
      expect(_option('density-readable'), findsNothing);
      expect(
        tester.getTopLeft(_group('randomTheme')).dy,
        lessThan(tester.getTopLeft(_group('theme')).dy),
      );
      await _tap(tester, find.byKey(const ValueKey('layout-manage-controls')));
      expect(find.byType(HomeControlCenterSettings), findsOneWidget);
      await _tap(tester, find.byKey(const ValueKey('control-center-reset')));
      expect(
        p.homeControlCenter.map((entry) => entry.control),
        NexHomeControl.values,
      );
      expect(p.homeControlCenter.every((entry) => entry.visible), isTrue);
      expect(p.timelineGrid, isTrue);
      expect(p.cardDensity, NexCardDensity.readable);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.byType(HomeLayoutSheet), findsOneWidget);
      expect(_group('view'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('Control Center scrolls at large text on a short RTL phone', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(320, 530);
    addTearDown(tester.view.reset);
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    tester.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
    final harness = await pumpNexApp(
      tester,
      preferences: {'appearance.locale': 'fa', 'appearance.theme': 'dark'},
    );
    await openFullHomeLayout(tester);
    await _tap(tester, _option('tool_dates'));
    await _tap(tester, _option('view-grid'));
    await _tap(tester, _option('density-compact'));
    expect(harness.preferences.cardDensity, NexCardDensity.compact);
    expect(harness.preferences.timelineGrid, isTrue);
    expect(tester.takeException(), isNull);
  });

  testWidgets('all controls may be hidden, and corrupt entries recover', (
    tester,
  ) async {
    final h = await pumpNexApp(
      tester,
      preferences: {
        'appearance.locale': 'en',
        'appearance.home_control_center.v1':
            'randomTheme,randomTheme,-view,unknown',
      },
    );
    final p = h.preferences;
    expect(p.homeControlCenter.map((e) => e.control).toSet().length, 5);
    expect(p.homeControlCenter.first.control, NexHomeControl.randomTheme);
    expect(p.homeControlCenter[1].visible, isFalse);
    await p.setHomeControlCenter([
      for (final control in NexHomeControl.values)
        (control: control, visible: false),
    ]);
    await tester.pumpAndSettle();
    await openFullHomeLayout(tester);
    final l = AppLocalizations.of(tester.element(find.byType(HomeLayoutSheet)));
    expect(find.text(l.controlCenterEmpty), findsOneWidget);
    expect(_group('theme'), findsNothing);
    expect(tester.takeException(), isNull);
  });
}
