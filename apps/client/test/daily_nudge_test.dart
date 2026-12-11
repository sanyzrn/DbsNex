import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:nex_client/l10n/app_localizations.dart';
import 'package:nex_client/platform/nex_preferences.dart';
import 'package:nex_client/platform/nex_services.dart';
import 'package:nex_client/screens/assistant_screen.dart';
import 'package:nex_client/screens/settings_sheet.dart';
import 'package:nex_ui/nex_ui.dart';

import 'support/nex_harness.dart';

/// The once-a-day notification (its settings, and the recap it carries), and
/// the assistant's context size — the two halves of "read more of my notes,
/// and tell me about them in the morning".
void main() {
  late NexTestHarness harness;
  late NexServices services;
  late NexPreferences preferences;

  setUp(() async {
    harness = await NexTestHarness.create(name: 'nex_nudge_', onboarded: false);
    services = harness.services;
    preferences = harness.preferences;
    preferences = await NexPreferences.load();
  });

  tearDown(() => harness.dispose());

  Future<void> openSettings(WidgetTester tester) async {
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('en'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(
          body: SettingsSheet(services: services, preferences: preferences),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> scrollTo(WidgetTester tester, Finder target) async {
    await tester.scrollUntilVisible(
      target,
      200,
      scrollable: find.descendant(
        of: find.byType(ListView),
        matching: find.byType(Scrollable),
      ),
    );
    await tester.pumpAndSettle();
  }

  group('the daily nudge', () {
    test('the body is the last recap, whatever day it is for', () async {
      final today = NexPreferences.daySummaryDateKey(DateTime.now());
      await preferences.setAiDaySummary(text: 'three notes', dateKey: today);
      expect(preferences.lastRecap, 'three notes');

      // This used to assert the opposite, on the reasoning that yesterday's
      // summary delivered as this morning's describes a day that is over —
      // worse, it said, than the notification admitting it has nothing.
      //
      // The reasoning had one caller and was wrong for it. The notification's
      // text is fixed when the alarm is scheduled, and the app was last open
      // yesterday, so by the time it fires the date has always rolled over.
      // The gate did not catch a stale recap occasionally; it discarded the
      // recap every single morning, and a library of hundreds of notes was
      // greeted with "nothing written down yet today".
      await preferences.setAiDaySummary(
        text: 'three notes',
        dateKey: NexPreferences.daySummaryDateKey(
          DateTime.now().subtract(const Duration(days: 1)),
        ),
      );
      expect(preferences.lastRecap, 'three notes');
    });

    test('an empty recap is no recap, so the greeting stands alone', () async {
      await preferences.setAiDaySummary(
        text: '',
        dateKey: NexPreferences.daySummaryDateKey(DateTime.now()),
      );
      expect(preferences.lastRecap, isNull);
    });

    test('off by default, and nine in the morning when turned on', () {
      expect(preferences.dailyNudge, isFalse);
      expect(preferences.dailyNudgeMinutes, 9 * 60);
    });

    testWidgets('the time row appears only once the nudge is on', (
      tester,
    ) async {
      await openSettings(tester);
      final category = find.byKey(
        const ValueKey('settings-category-notifications'),
      );
      await scrollTo(tester, category);
      await tester.tap(category);
      await tester.pumpAndSettle();
      await scrollTo(tester, find.text('Daily nudge'));
      expect(find.text('Time'), findsNothing);

      await tester.tap(
        find.ancestor(
          of: find.text('Daily nudge'),
          matching: find.byType(NexSwitchTile),
        ),
      );
      await tester.pumpAndSettle();

      expect(preferences.dailyNudge, isTrue);
      await scrollTo(tester, find.text('Time'));
      // The default, shown the way the phone writes it.
      expect(find.text('9:00 AM'), findsOneWidget);
    });

    testWidgets('On this day sits under the nudge, on until switched off', (
      tester,
    ) async {
      expect(preferences.dailyNudgeMemories, isTrue);
      await openSettings(tester);
      final category = find.byKey(
        const ValueKey('settings-category-notifications'),
      );
      await scrollTo(tester, category);
      await tester.tap(category);
      await tester.pumpAndSettle();
      await scrollTo(tester, find.text('Daily nudge'));
      // A switch for a notification that is not being sent has nothing
      // behind it.
      expect(find.text('On this day'), findsNothing);

      await tester.tap(
        find.ancestor(
          of: find.text('Daily nudge'),
          matching: find.byType(NexSwitchTile),
        ),
      );
      await tester.pumpAndSettle();
      await scrollTo(tester, find.text('On this day'));
      await tester.tap(
        find.ancestor(
          of: find.text('On this day'),
          matching: find.byType(NexSwitchTile),
        ),
      );
      await tester.pumpAndSettle();
      expect(preferences.dailyNudgeMemories, isFalse);
    });
  });

  group('how much the assistant reads', () {
    test('a hundred notes and two hundred are offered', () {
      expect(NexPreferences.aiNotesContextChoices, contains(100));
      expect(NexPreferences.aiNotesContextChoices, contains(200));
      expect(NexPreferences.aiNotesContextIsSlow(50), isFalse);
      expect(NexPreferences.aiNotesContextIsSlow(100), isTrue);
    });

    testWidgets('the slow warning waits for a size that is actually slow', (
      tester,
    ) async {
      Future<void> open() async {
        await tester.pumpWidget(
          MaterialApp(
            locale: const Locale('en'),
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: AssistantScreen(preferences: preferences),
          ),
        );
        await tester.pumpAndSettle();
      }

      final warning = find.textContaining('makes every question slower');
      await open();
      expect(warning, findsNothing);

      await preferences.setAiNotesContextCount(200);
      await open();
      await tester.scrollUntilVisible(
        warning,
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();
      expect(warning, findsOneWidget);
    });
  });
}
