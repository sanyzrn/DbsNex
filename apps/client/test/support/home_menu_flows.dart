import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nex_client/l10n/app_localizations.dart';
import 'package:nex_client/screens/home_layout_menu.dart';
import 'package:nex_client/screens/timeline_screen.dart';

Finder homeProfileMenu(WidgetTester tester) => find.byTooltip(
  AppLocalizations.of(tester.element(find.byType(TimelineScreen)))
      .homeProfileMenu,
);

Future<void> openHomeSettings(WidgetTester tester) =>
    _openHomeMenuItem(tester, Icons.settings_outlined);

Future<void> openFullHomeLayout(WidgetTester tester) =>
    _openHomeMenuItem(tester, Icons.dashboard_customize_outlined);

Future<void> _openHomeMenuItem(WidgetTester tester, IconData icon) async {
  await tester.tap(homeProfileMenu(tester));
  await tester.pumpAndSettle();
  await tester.tap(
    find.descendant(
      of: find.byType(PopupMenuItem<HomeMenuAction>),
      matching: find.byIcon(icon),
    ),
  );
  await tester.pumpAndSettle();
}
