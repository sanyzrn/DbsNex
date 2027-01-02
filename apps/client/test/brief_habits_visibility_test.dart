import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nex_ai/cloud.dart';
import 'package:nex_client/l10n/app_localizations.dart';
import 'package:nex_client/screens/brief_screen.dart';

import 'support/nex_harness.dart';

void main() {
  for (final locale in ['en', 'fa']) {
    testWidgets(
      '$locale: habits consent is offered only while the module is active',
      (tester) async {
        final h = await NexTestHarness.create();
        addTearDown(h.dispose);
        tester.view.physicalSize = const Size(600, 3600);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);
        await h.preferences.setBriefUseHabits(true);
        await tester.pumpWidget(
          MaterialApp(
            locale: Locale(locale),
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: BriefScreen(preferences: h.preferences),
          ),
        );
        await tester.pumpAndSettle();
        final option = find.byKey(const ValueKey('brief-use-habits'));
        expect(option, findsNothing);
        await h.preferences.setModuleOn('habits', true);
        await tester.pumpAndSettle();
        expect(option, findsOneWidget);
        await h.preferences.setModuleOn('habits', false);
        await tester.pumpAndSettle();
        expect(option, findsNothing);
        expect(h.preferences.briefHabitsAllowed, isFalse);
        expect(h.preferences.briefUseHabits, isTrue);
      },
    );
  }
  testWidgets('compact Recap controls preserve report style and length', (
    tester,
  ) async {
    final h = await NexTestHarness.create();
    addTearDown(h.dispose);
    tester.view.physicalSize = const Size(390, 1800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await h.preferences.setShowDaySummary(true);
    await h.preferences.setBriefStyle(NexBriefStyle.assistant);
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('en'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: BriefScreen(preferences: h.preferences),
      ),
    );
    await tester.pumpAndSettle();
    final l10n = AppLocalizations.of(tester.element(find.byType(BriefScreen)));
    final report = find.widgetWithText(ChoiceChip, l10n.briefStyleReport);
    expect(report, findsOneWidget);
    expect(find.text(l10n.briefStyleAssistantAbout), findsOneWidget);
    await tester.tap(report);
    await tester.pumpAndSettle();
    expect(h.preferences.briefStyle, NexBriefStyle.report);
    expect(tester.widget<ChoiceChip>(report).selected, isTrue);
    expect(find.text(l10n.briefStyleReportAbout), findsOneWidget);
    expect(find.text(l10n.briefOffline), findsOneWidget);
    expect(find.byKey(const ValueKey('brief-unlimited-tokens')), findsNothing);
    await tester.tap(find.text(l10n.assistantLengthFull));
    await tester.pumpAndSettle();
    expect(h.preferences.briefLength, NexBriefLength.long);
    expect(tester.takeException(), isNull);
  });
}
