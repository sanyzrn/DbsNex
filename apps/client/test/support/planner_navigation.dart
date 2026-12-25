import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nex_client/l10n/app_localizations.dart';
import 'package:nex_client/widgets/planner/plan_hub.dart';
import 'package:nex_core/nex_core.dart';

void expectPlannerToday(WidgetTester tester, {required bool solar}) {
  final hub = find.byType(PlanHub);
  expect(tester.widget<PlanHub>(hub).services.solarCalendar, solar);
  final l = AppLocalizations.of(tester.element(hub));
  final today = DateTime.now();
  final day = solar ? nexPersianDate(today).day : today.day;
  final digits = nexDigits('$day', persian: l.localeName.startsWith('fa'));
  final selected = find.descendant(
    of: find.byKey(const ValueKey('plan-week-ribbon')),
    matching: find.byWidgetPredicate(
      (w) => w is Semantics && w.properties.selected == true,
    ),
  );
  expect(
    tester.widget<Semantics>(selected).properties.label,
    startsWith('$digits, '),
  );
  // Today is now a permanently reachable, idempotent header action.
  final jumpToday = find.byKey(const ValueKey('plan-jump-today'));
  expect(jumpToday, findsOneWidget);
  expect(tester.getSize(jumpToday).height, greaterThanOrEqualTo(48));
}
