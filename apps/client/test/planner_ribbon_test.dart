import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nex_client/l10n/app_localizations.dart';
import 'package:nex_client/widgets/planner/plan_hub.dart';
import 'package:nex_ui/nex_ui.dart';

import 'support/nex_harness.dart';

final _ribbon = find.byKey(const ValueKey('plan-week-ribbon'));
final _today = find.byKey(const ValueKey('plan-jump-today'));
Finder _cell(DateTime day) =>
    find.byKey(ValueKey('plan-ribbon-day-${day.toIso8601String()}'));

void _expectSelected(WidgetTester tester, DateTime day) {
  expect(tester.widget<Semantics>(_cell(day)).properties.selected, isTrue);
  expect(
    tester.getRect(_ribbon).contains(tester.getCenter(_cell(day))),
    isTrue,
  );
}

Future<void> _openPlanner(
  WidgetTester tester, {
  required DateTime fixed,
  bool solar = false,
  Locale locale = const Locale('en'),
}) async {
  final harness = await NexTestHarness.create(
    preferences: {'appearance.solar_calendar': solar},
  );
  addTearDown(harness.dispose);
  await tester.pumpWidget(
    MaterialApp(
      locale: locale,
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: PlanHub(services: harness.services, clock: () => fixed),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('today starts centered even when the week starts on today', (
    tester,
  ) async {
    await _openPlanner(tester, fixed: DateTime(2026, 12, 28, 10));
    final before = DateTime(2026, 12, 28);
    _expectSelected(tester, before);
    final center = tester.getCenter(_ribbon).dx;
    expect(tester.getCenter(_cell(before)).dx, closeTo(center, 1));
    await tester.tap(_cell(DateTime(2026, 12, 30)));
    await tester.pumpAndSettle();
    await tester.tap(_today);
    await tester.pumpAndSettle();
    _expectSelected(tester, before);
    expect(tester.getCenter(_cell(before)).dx, closeTo(center, 1));
  });

  testWidgets('a slow LTR swipe slides and selects one day across a year', (
    tester,
  ) async {
    await _openPlanner(tester, fixed: DateTime(2026, 12, 31, 10));
    final before = DateTime(2026, 12, 31);
    final after = DateTime(2027, 1, 1);
    final oldFirst = DateTime(2026, 12, 28);
    final newFirst = DateTime(2026, 12, 29);
    _expectSelected(tester, before);
    final startX = tester.getCenter(_cell(before)).dx;
    expect(
      tester.getRect(_ribbon).contains(tester.getCenter(_cell(oldFirst))),
      isTrue,
    );
    final gesture = await tester.startGesture(tester.getCenter(_ribbon));
    await gesture.moveBy(const Offset(-25, 0));
    await tester.pump(const Duration(milliseconds: 150));
    await gesture.moveBy(const Offset(-75, 0));
    await tester.pump(const Duration(milliseconds: 500));
    // While held, the actual seven-day strip visibly follows the touch.
    expect(tester.getCenter(_cell(before)).dx, lessThan(startX - 20));
    await gesture.up();
    await tester.pumpAndSettle();
    _expectSelected(tester, after);
    final newBounds = tester.getRect(_ribbon);
    expect(newBounds.contains(tester.getCenter(_cell(oldFirst))), isFalse);
    expect(newBounds.contains(tester.getCenter(_cell(newFirst))), isTrue);
    expect(tester.getCenter(_cell(after)).dx, closeTo(startX, 1));

    // Selecting a displayed date does not reset a manually shifted window.
    await tester.tap(_cell(newFirst));
    await tester.pumpAndSettle();
    _expectSelected(tester, newFirst);
    expect(newBounds.contains(tester.getCenter(_cell(oldFirst))), isFalse);

    // One tap jumps straight back to today and the centered seven-day window.
    expect(
      tester.getSize(_today).height,
      greaterThanOrEqualTo(nexMinTapTarget),
    );
    await tester.tap(_today);
    await tester.pumpAndSettle();
    _expectSelected(tester, before);
    expect(newBounds.contains(tester.getCenter(_cell(oldFirst))), isTrue);
  });

  testWidgets('strong RTL Jalali flings still move only one day each', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await _openPlanner(
      tester,
      fixed: DateTime(2026, 12, 24, 10),
      solar: true,
      locale: const Locale('fa'),
    );
    final before = DateTime(2026, 12, 24);
    final after = DateTime(2026, 12, 25);
    _expectSelected(tester, before);
    expect(find.byTooltip('امروز'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.fling(_ribbon, const Offset(140, 0), 1800);
    await tester.pumpAndSettle();
    _expectSelected(tester, after);
    expect(tester.takeException(), isNull);
    await tester.fling(_ribbon, const Offset(-140, 0), 1800);
    await tester.pumpAndSettle();
    _expectSelected(tester, before);
  });

  testWidgets('reduced motion moves in place on release', (tester) async {
    tester.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
    await _openPlanner(tester, fixed: DateTime(2026, 12, 31, 10));
    final before = DateTime(2026, 12, 31);
    final after = DateTime(2027, 1, 1);
    final original = tester.getCenter(_cell(before));
    final gesture = await tester.startGesture(tester.getCenter(_ribbon));
    await gesture.moveBy(const Offset(-130, 0));
    await tester.pump();
    expect(tester.getCenter(_cell(before)), original);
    await gesture.up();
    await tester.pump();
    _expectSelected(tester, after);
    expect(tester.getCenter(_cell(after)).dx, closeTo(original.dx, 1));
    await tester.pumpAndSettle();
  });

  testWidgets('month calendar still jumps past the rolling week', (
    tester,
  ) async {
    await _openPlanner(tester, fixed: DateTime(2026, 12, 31, 10));
    final before = DateTime(2026, 12, 31);
    await tester.fling(_ribbon, const Offset(-160, 0), 1200);
    await tester.pumpAndSettle();
    _expectSelected(tester, DateTime(2027, 1, 1));
    await tester.tap(find.byKey(const ValueKey('plan-month-button')));
    await tester.pumpAndSettle();
    expect(find.text('Next week'), findsNothing);
    await tester.tap(
      find.byKey(
        ValueKey('plan-month-day-${DateTime(2027, 1, 7).toIso8601String()}'),
      ),
    );
    await tester.pumpAndSettle();
    _expectSelected(tester, DateTime(2027, 1, 1));
    await tester.tap(find.byKey(const ValueKey('plan-month-open-day')));
    await tester.pumpAndSettle();
    _expectSelected(tester, DateTime(2027, 1, 7));
    await tester.tap(_today);
    await tester.pumpAndSettle();
    _expectSelected(tester, before);
  });

  testWidgets('a cancelled swipe restores the original ribbon and day', (
    tester,
  ) async {
    await _openPlanner(tester, fixed: DateTime(2026, 12, 31, 10));
    final before = DateTime(2026, 12, 31);
    final original = tester.getCenter(_cell(before));
    final gesture = await tester.startGesture(tester.getCenter(_ribbon));
    await gesture.moveBy(const Offset(-130, 0));
    await tester.pump();
    await gesture.cancel();
    await tester.pumpAndSettle();
    _expectSelected(tester, before);
    expect(tester.getCenter(_cell(before)), original);
  });
}
