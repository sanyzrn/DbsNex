import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nex_client/l10n/app_localizations.dart';
import 'package:nex_client/screens/home_layout_menu.dart';
import 'package:nex_client/screens/timeline_screen.dart';

Finder homeProfileMenu(WidgetTester tester) => find.byTooltip(
  AppLocalizations.of(
    tester.element(find.byType(TimelineScreen)),
  ).homeProfileMenu,
);

Future<void> tapHomeSettings(WidgetTester tester) async {
  // Desktop keeps its Settings destination in the rail.
  final menu = homeProfileMenu(tester).hitTestable();
  if (menu.evaluate().isNotEmpty) {
    await _tapHomeMenuItem(tester, Icons.settings_outlined);
  } else {
    final l10n = AppLocalizations.of(
      tester.element(find.byType(TimelineScreen)),
    );
    await tester.tap(find.byTooltip(l10n.settings).hitTestable());
  }
}

Future<void> openHomeSettings(WidgetTester tester) async {
  await tapHomeSettings(tester);
  await tester.pumpAndSettle();
}

Future<void> openFullHomeLayout(WidgetTester tester) =>
    _openHomeMenuItem(tester, Icons.dashboard_customize_outlined);

Future<void> _openHomeMenuItem(WidgetTester tester, IconData icon) async {
  await _tapHomeMenuItem(tester, icon);
  await tester.pumpAndSettle();
}

Future<void> _tapHomeMenuItem(WidgetTester tester, IconData icon) async {
  await tester.tap(homeProfileMenu(tester));
  await tester.pumpAndSettle();
  await tester.tap(
    find.descendant(
      of: find.byType(PopupMenuItem<HomeMenuAction>),
      matching: find.byIcon(icon),
    ),
  );
}
