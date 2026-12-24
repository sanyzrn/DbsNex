import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nex_client/screens/about_screen.dart';
import 'package:nex_client/screens/smoothness_lab_screen.dart';

final madeByCredit = find.byKey(const ValueKey('about-made-by'));

/// Navigates through the real Settings and About pages, stopping on the
/// existing DbsStudio credit so tests can exercise its hidden gesture.
Future<void> openAboutCredit(WidgetTester tester) async {
  final about = find.byKey(const ValueKey('settings-category-about'));
  await tester.scrollUntilVisible(
    about,
    220,
    scrollable: find
        .descendant(
          of: find.byKey(const ValueKey('settings-home')),
          matching: find.byType(Scrollable),
        )
        .first,
  );
  await tester.pumpAndSettle();
  await tester.tap(about);
  await tester.pumpAndSettle();
  final details = find.byKey(const ValueKey('settings-about-details'));
  await tester.ensureVisible(details);
  await tester.pumpAndSettle();
  await tester.tap(details);
  await tester.pumpAndSettle();
  expect(find.byType(AboutScreen), findsOneWidget);
  await tester.scrollUntilVisible(
    madeByCredit,
    160,
    scrollable: find
        .descendant(
          of: find.byType(AboutScreen),
          matching: find.byType(Scrollable),
        )
        .first,
  );
  await tester.pumpAndSettle();
}

Future<void> tapMadeBy(WidgetTester tester, int count) async {
  for (var i = 0; i < count; i++) {
    await tester.tap(madeByCredit);
    await tester.pump(const Duration(milliseconds: 100));
  }
}

Future<void> openHiddenSmoothnessLab(WidgetTester tester) async {
  await openAboutCredit(tester);
  await tapMadeBy(tester, 5);
  await tester.pumpAndSettle();
  expect(find.byType(SmoothnessLabScreen), findsOneWidget);
}
