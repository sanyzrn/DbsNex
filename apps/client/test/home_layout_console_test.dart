import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nex_client/l10n/app_localizations.dart';
import 'package:nex_client/platform/nex_preferences.dart';
import 'package:nex_client/platform/nex_services.dart';
import 'package:nex_client/platform/timeline_shelves.dart';
import 'package:nex_client/screens/home_layout_sheet.dart';
import 'package:nex_ui/nex_ui.dart';

import 'support/home_menu_flows.dart';
import 'support/nex_harness.dart';

Finder _key(String group) => find.byKey(ValueKey('layout-console-$group'));
Finder _option(String value) => find.byKey(ValueKey('layout-$value'));

void _expectNoTouchInk(WidgetTester tester, Finder control) {
  final ink = tester.widget<InkWell>(
    find.descendant(of: control, matching: find.byType(InkWell)),
  );
  expect(ink.splashFactory, NoSplash.splashFactory);
  expect(ink.highlightColor, Colors.transparent);
}

Future<void> _tap(WidgetTester tester, Finder finder) async {
  expect(finder.hitTestable(), findsOneWidget);
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

void main() {
  for (final locale in ['fa', 'en']) {
    testWidgets('Profile layout shortcuts stay open and live in $locale', (
      tester,
    ) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(320, 640);
      addTearDown(tester.view.reset);
      final reduced = locale == 'fa';
      tester.platformDispatcher.accessibilityFeaturesTestValue =
          FakeAccessibilityFeatures(disableAnimations: reduced);
      addTearDown(
        tester.platformDispatcher.clearAccessibilityFeaturesTestValue,
      );
      final harness = await pumpNexApp(
        tester,
        preferences: {'appearance.locale': locale},
      );
      final prefs = harness.preferences;
      final note = (await harness.services.captureText('Quick layout'))!;
      await harness.services.refreshTimeline();
      await tester.pumpAndSettle();
      await _tap(tester, homeProfileMenu(tester));

      Finder quick(String name) => find.byKey(ValueKey('quick-$name'));
      final shortcuts = find.byType(HomeLayoutShortcuts);
      final panel = find.byType(NexMenuPanel);
      final original = tester.getRect(panel);
      expect(
        find.descendant(of: shortcuts, matching: find.byType(Text)),
        findsNothing,
      );
      final intrinsic = tester
          .renderObject<RenderBox>(shortcuts)
          .getMaxIntrinsicWidth(double.infinity);
      expect(intrinsic, lessThanOrEqualTo(nexMenuConstraints.minWidth));
      for (final name in [
        'view-list',
        'view-grid',
        'arrange-time',
        'arrange-type',
        'arrange-tag',
        'density-compact',
        'density-standard',
        'density-readable',
      ]) {
        final button = quick(name);
        expect(button.hitTestable(), findsOneWidget);
        expect(
          tester.getSize(button).shortestSide,
          greaterThanOrEqualTo(nexMinTapTarget),
        );
      }
      final first = tester.getCenter(quick('view-list')).dx;
      final last = tester.getCenter(quick('view-grid')).dx;
      expect(first, locale == 'fa' ? greaterThan(last) : lessThan(last));
      final tracks = find.descendant(
        of: shortcuts,
        matching: find.byType(TweenAnimationBuilder<Rect>),
      );
      expect(tracks, findsNWidgets(3));
      final highlight = find.descendant(
        of: tracks.first,
        matching: find.byType(CustomPaint),
      );
      CustomPainter marker() => tester.widget<CustomPaint>(highlight).painter!;
      final start = marker();
      await tester.tap(quick('view-grid'));
      await tester.pump();
      await tester.pump(NexMotion.pop ~/ 2);
      final middle = marker();
      expect(middle.shouldRepaint(start), isTrue);
      await tester.pumpAndSettle();
      expect(marker().shouldRepaint(middle), !reduced);
      expect(prefs.timelineGrid, isTrue);
      expect(find.byKey(ValueKey('grid-${note.id}')), findsOneWidget);

      await tester.tap(quick('arrange-tag'));
      await tester.pump();
      await tester.pump(NexMotion.pop ~/ 2);
      expect(prefs.timelineArrangement, NexTimelineArrangement.tag);
      await _tap(tester, quick('arrange-type'));
      expect(prefs.timelineArrangement, NexTimelineArrangement.type);
      await _tap(tester, quick('arrange-time'));
      expect(prefs.timelineArrangement, NexTimelineArrangement.time);
      for (final density in NexCardDensity.values) {
        await _tap(tester, quick('density-${density.name}'));
        expect(prefs.cardDensity, density);
      }
      await _tap(tester, quick('view-list'));
      expect(prefs.timelineGrid, isFalse);
      expect(tester.getRect(panel), original);
      await tester.tap(find.byIcon(Icons.dashboard_customize_outlined));
      await tester.pumpAndSettle();
      expect(shortcuts, findsNothing);
      expect(find.byType(HomeLayoutSheet), findsOneWidget);
      expect(_key('density'), findsNothing);
      final readout = tester.widget<Tooltip>(
        find.descendant(of: _key('view'), matching: find.byType(Tooltip)),
      );
      expect(
        readout.message,
        contains(
          AppLocalizations.of(tester.element(_key('view'))).cardDensityReadable,
        ),
      );
      await _tap(tester, _key('view'));
      expect(_option('density-readable').hitTestable(), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('Home Layout console is compact and live in $locale', (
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
          // A single outstanding choice makes this UI flow deterministic.
          // The independent shuffle test covers real randomized full cycles.
          'appearance.random_theme_bag': ['paper:night:#1976D2'],
        },
      );
      final p = harness.preferences;
      final wasGreeting = p.showGreeting;
      final note = (await harness.services.captureText('Console sample'))!;
      await harness.services.refreshTimeline();
      await tester.pumpAndSettle();
      final gridTile = find.byKey(ValueKey('grid-${note.id}'));
      expect(gridTile, findsNothing);
      await openFullHomeLayout(tester);
      final sheet = find.byType(HomeLayoutSheet);
      final context = tester.element(sheet);
      // The live preview must stay undimmed but the transparent barrier
      // still dismisses the sheet (the end of this flow tests that).
      expect(ModalRoute.of(context)!.barrierColor, Colors.transparent);
      final l = AppLocalizations.of(context);
      expect(l.localeName, locale);
      expect(find.text(l.layoutConsoleSections), findsOneWidget);
      final compact = tester.getSize(sheet).height;
      expect(compact, lessThan(844 * 0.30));
      expect(_option('greeting'), findsNothing);
      expect(_option('view-grid'), findsNothing);
      expect(_key('density'), findsNothing);
      expect(_key('scale'), findsNothing);
      for (final name in ['sections', 'view', 'arrange', 'randomTheme']) {
        final key = _key(name);
        expect(key.hitTestable(), findsOneWidget);
        _expectNoTouchInk(tester, key);
        expect(
          tester.getSize(key).height,
          greaterThanOrEqualTo(nexMinTapTarget),
        );
      }
      final x = tester.getCenter(_key('sections')).dx;
      final last = tester.getCenter(_key('randomTheme')).dx;
      expect(x, locale == 'fa' ? greaterThan(last) : lessThan(last));

      final y = tester.getCenter(_key('sections')).dy;
      await _tap(tester, _key('sections'));
      final opened = tester.getSize(sheet).height;
      expect(opened, greaterThan(compact));
      expect(opened, lessThan(844 * 0.46));
      expect(tester.getCenter(_key('sections')).dy, closeTo(y, 1));
      for (final key in [
        'greeting',
        'summary',
        'search',
        'tags',
        'tips',
        'tool_dates',
      ]) {
        expect(_option(key).hitTestable(), findsOneWidget);
        _expectNoTouchInk(tester, _option(key));
        expect(
          tester.getBottomLeft(_option(key)).dy,
          lessThan(tester.getTopLeft(_key('sections')).dy),
        );
      }
      expect(_option('damavand'), findsNothing);
      await _tap(tester, _option('greeting'));
      expect(p.showGreeting, !wasGreeting);

      await _tap(tester, _key('view'));
      expect(_option('greeting'), findsNothing);
      expect(find.text(l.timelineViewList), findsOneWidget);
      expect(find.text(l.timelineViewGrid), findsOneWidget);
      expect(
        find.descendant(
          of: _option('view-grid'),
          matching: find.byIcon(Icons.grid_view_outlined),
        ),
        findsOneWidget,
      );
      final highlight = find
          .descendant(
            of: sheet,
            matching: find.byType(AnimatedPositionedDirectional),
          )
          .first;
      final from = tester.getCenter(highlight).dx;
      final to = tester.getCenter(_option('view-grid')).dx;
      await tester.tap(_option('view-grid'));
      await tester.pump();
      await tester.pump(NexMotion.standard ~/ 2);
      final middle = tester.getCenter(highlight).dx;
      expect(
        middle,
        inExclusiveRange(from < to ? from : to, from < to ? to : from),
      );
      await tester.pumpAndSettle();
      expect(tester.getCenter(highlight).dx, closeTo(to, 0.1));
      expect(p.timelineGrid, isTrue);
      expect(gridTile, findsOneWidget);
      expect(
        find.descendant(
          of: _key('view'),
          matching: find.byIcon(Icons.grid_view_outlined),
        ),
        findsOneWidget,
      );
      expect(find.text(l.cardDensity), findsOneWidget);
      await _tap(tester, _option('density-compact'));
      expect(p.cardDensity, NexCardDensity.compact);
      await _tap(tester, _key('arrange'));
      expect(_option('view-grid'), findsNothing);
      expect(_option('density-compact'), findsNothing);
      await _tap(tester, _option('arrange-tag'));
      expect(p.timelineArrangement, NexTimelineArrangement.tag);
      final scale = p.uiScale;
      final before = (p.themePreset, p.appearanceMode);
      final accent = p.accentSeed;
      await _tap(tester, _key('randomTheme'));
      expect((p.themePreset, p.appearanceMode), isNot(before));
      expect(p.themePreset, 'paper');
      expect(p.appearanceMode, NexAppearanceMode.night);
      expect(Theme.of(tester.element(sheet)).brightness, Brightness.dark);
      expect(
        ModalRoute.of(tester.element(sheet))!.barrierColor,
        Colors.transparent,
      );
      final outline = find.byKey(const ValueKey('nex-picked-sheet-outline'));
      expect(outline, findsOneWidget);
      final edge =
          (tester.widget<DecoratedBox>(outline).decoration as ShapeDecoration)
                  .shape
              as RoundedRectangleBorder;
      final outlineContext = tester.element(outline);
      final scheme = Theme.of(outlineContext).colorScheme;
      expect(
        edge.side,
        nexNoteCardEdge(
          scheme,
          scheme.primary,
          NexCardAppearance.of(outlineContext),
          picked: true,
          highContrast: MediaQuery.highContrastOf(outlineContext),
          ground: scheme.surfaceContainerLowest,
        ),
      );
      expect(p.accentSeed, '#1976D2');
      expect(p.accentSeed, isNot(accent));
      expect(p.uiScale, scale);
      expect(_option('scale-3'), findsNothing);
      expect(_key('randomTheme').hitTestable(), findsOneWidget);
      expect(
        find.descendant(of: sheet, matching: find.byIcon(Icons.close_rounded)),
        findsNothing,
      );
      if (locale == 'fa') {
        await tester.tapAt(const Offset(20, 200));
      } else {
        await tester.binding.handlePopRoute();
      }
      await tester.pumpAndSettle();
      expect(sheet, findsNothing);

      final saved = await NexPreferences.load();
      expect(saved.showGreeting, !wasGreeting);
      expect(saved.timelineGrid, p.timelineGrid);
      expect(saved.timelineArrangement, NexTimelineArrangement.tag);
      expect(saved.cardDensity, NexCardDensity.compact);
      expect(saved.uiScale, scale);
      expect(saved.themePreset, p.themePreset);
      expect(saved.appearanceMode, p.appearanceMode);
      expect(saved.accentSeed, p.accentSeed);
      await openFullHomeLayout(tester);
      expect(
        find.descendant(
          of: _key('view'),
          matching: find.byIcon(
            p.timelineGrid
                ? Icons.grid_view_outlined
                : Icons.view_agenda_outlined,
          ),
        ),
        findsOneWidget,
      );
      expect(_option('scale-3'), findsNothing);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('Expanded controls fit a short phone with large text', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(320, 530);
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    tester.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
    final harness = await pumpNexApp(
      tester,
      preferences: {'appearance.locale': 'fa', 'appearance.theme': 'dark'},
    );
    await harness.services.captureText('Console sample');
    await harness.services.refreshTimeline();
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    await tester.pumpAndSettle();
    await openFullHomeLayout(tester);
    await _tap(tester, _key('sections'));
    final first = _option('greeting');
    expect(
      tester.getTopLeft(first).dy,
      greaterThan(tester.getBottomLeft(_key('sections')).dy),
    );
    expect(tester.getSize(first).width, greaterThan(250));
    final last = _option('tool_dates');
    await tester.ensureVisible(last);
    await tester.pumpAndSettle();
    expect(last.hitTestable(), findsOneWidget);
    await tester.ensureVisible(_key('view'));
    await tester.pumpAndSettle();
    await _tap(tester, _key('view'));
    await tester.ensureVisible(_option('view-grid'));
    await tester.pumpAndSettle();
    expect(_option('view-grid').hitTestable(), findsOneWidget);
    await tester.ensureVisible(_option('density-compact'));
    await tester.pumpAndSettle();
    await _tap(tester, _option('density-compact'));
    expect(harness.preferences.cardDensity, NexCardDensity.compact);
    expect(tester.takeException(), isNull);
  });

  testWidgets('custom text size is preserved outside Home Layout', (
    tester,
  ) async {
    final harness = await pumpNexApp(
      tester,
      preferences: {'appearance.locale': 'en', 'appearance.ui_scale': 1.2},
    );
    await openFullHomeLayout(tester);
    expect(_key('scale'), findsNothing);
    expect(_option('scale-1'), findsNothing);
    expect(harness.preferences.uiScale, 1.2);
    await _tap(tester, _key('view'));
    await _tap(tester, _option('view-grid'));
    await _tap(tester, _option('density-standard'));
    expect(harness.preferences.uiScale, 1.2);
  });
}
