import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nex_client/l10n/app_localizations.dart';
import 'package:nex_client/screens/about_screen.dart';
import 'package:nex_client/screens/settings_sheet.dart';
import 'package:nex_client/screens/smoothness_lab_screen.dart';

import 'support/hidden_lab.dart';
import 'support/nex_harness.dart';

void main() {
  for (final locale in ['en', 'fa']) {
    testWidgets('personalization order and hidden lab in $locale', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(400, 1800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final harness = await NexTestHarness.create(
        name: 'nex_hidden_lab_${locale}_',
      );
      addTearDown(harness.dispose);
      var measured = 0;

      await tester.pumpWidget(
        MaterialApp(
          locale: Locale(locale),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: SettingsSheet(
            services: harness.services,
            preferences: harness.preferences,
            onMeasureSmoothness: () => measured++,
          ),
        ),
      );
      await tester.pumpAndSettle();

      var y = 0.0;
      for (final id in ['appearance', 'language', 'widgets', 'landscape']) {
        final row = find.byKey(ValueKey('settings-category-$id'));
        expect(row, findsOneWidget);
        final actual = tester.getCenter(row).dy;
        expect(actual, greaterThan(y));
        y = actual;
      }
      expect(
        find.byKey(const ValueKey('settings-category-smoothness_lab')),
        findsNothing,
      );
      final l10n = AppLocalizations.of(
        tester.element(find.byType(SettingsSheet)),
      );
      expect(find.text(l10n.smoothnessLabTitle), findsNothing);
      final search = find.byType(TextField).first;
      await tester.enterText(search, l10n.smoothnessLabTitle);
      await tester.pumpAndSettle();
      expect(
        find.widgetWithText(ListTile, l10n.smoothnessLabTitle),
        findsNothing,
      );
      expect(find.byType(SmoothnessLabScreen), findsNothing);
      await tester.enterText(search, '');
      FocusManager.instance.primaryFocus?.unfocus();
      await tester.pumpAndSettle();

      tester.view.physicalSize = const Size(320, 760);
      await tester.pumpAndSettle();
      await openAboutCredit(tester);
      await tapMadeBy(tester, 4);
      expect(find.byType(SmoothnessLabScreen), findsNothing);
      await tester.pump(const Duration(seconds: 3));
      await tapMadeBy(tester, 1);
      expect(find.byType(SmoothnessLabScreen), findsNothing);
      await tapMadeBy(tester, 4);
      await tester.pumpAndSettle();
      expect(find.byType(SmoothnessLabScreen), findsOneWidget);
      final lab = tester.widget<SmoothnessLabScreen>(
        find.byType(SmoothnessLabScreen),
      );
      expect(lab.preferences, same(harness.preferences));
      lab.onMeasure!();
      expect(measured, 1);

      Navigator.of(tester.element(find.byType(SmoothnessLabScreen))).pop();
      await tester.pumpAndSettle();
      expect(find.byType(AboutScreen), findsOneWidget);
      await tester.ensureVisible(madeByCredit);
      await tapMadeBy(tester, 4);
      expect(find.byType(SmoothnessLabScreen), findsNothing);
      await tapMadeBy(tester, 1);
      await tester.pumpAndSettle();
      expect(find.byType(SmoothnessLabScreen), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }
}
