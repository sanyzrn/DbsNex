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
    testWidgets('Home Layout console is compact and live in $locale', (
      tester,
    ) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(390, 844);
      addTearDown(tester.view.reset);
      final harness = await pumpNexApp(
        tester,
        preferences: {'appearance.locale': locale},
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
      final l = AppLocalizations.of(context);
      expect(l.localeName, locale);
      expect(find.text(l.layoutConsoleSections), findsOneWidget);
      final compact = tester.getSize(sheet).height;
      expect(compact, lessThan(844 * 0.30));
      expect(_option('greeting'), findsNothing);
      expect(_option('view-grid'), findsNothing);
      for (final name in ['sections', 'view', 'arrange', 'density', 'scale']) {
        final key = _key(name);
        expect(key.hitTestable(), findsOneWidget);
        _expectNoTouchInk(tester, key);
        expect(
          tester.getSize(key).height,
          greaterThanOrEqualTo(nexMinTapTarget),
        );
      }
      final x = tester.getCenter(_key('sections')).dx;
      final last = tester.getCenter(_key('scale')).dx;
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
      final highlight = find.descendant(
        of: sheet,
        matching: find.byType(AnimatedPositionedDirectional),
      );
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
      await _tap(tester, _key('arrange'));
      expect(_option('view-grid'), findsNothing);
      await _tap(tester, _option('arrange-tag'));
      expect(p.timelineArrangement, NexTimelineArrangement.tag);
      await _tap(tester, _key('density'));
      await _tap(tester, _option('density-compact'));
      expect(p.cardDensity, NexCardDensity.compact);
      await _tap(tester, _key('scale'));
      await _tap(tester, _option('scale-3'));
      expect(p.uiScale, 1.3);
      await _tap(tester, _key('scale'));
      expect(_option('scale-3'), findsNothing);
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
      expect(saved.timelineGrid, isTrue);
      expect(saved.timelineArrangement, NexTimelineArrangement.tag);
      expect(saved.cardDensity, NexCardDensity.compact);
      expect(saved.uiScale, 1.3);
      await openFullHomeLayout(tester);
      expect(
        find.descendant(
          of: _key('view'),
          matching: find.byIcon(Icons.grid_view_outlined),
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
    expect(tester.takeException(), isNull);
  });

  testWidgets('a restored text size is shown without selecting a preset', (
    tester,
  ) async {
    final harness = await pumpNexApp(
      tester,
      preferences: {'appearance.locale': 'en', 'appearance.ui_scale': 1.2},
    );
    await openFullHomeLayout(tester);
    final size = _key('scale');
    final label = find.descendant(of: size, matching: find.text('120%'));
    expect(label, findsOneWidget);
    await _tap(tester, size);
    expect(label, findsOneWidget);
    expect(harness.preferences.uiScale, 1.2);
    await _tap(tester, _option('scale-1'));
    expect(label, findsNothing);
    expect(harness.preferences.uiScale, 1.0);
  });
}
