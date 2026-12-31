import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:nex_ai/cloud.dart';
import 'package:nex_client/l10n/app_localizations.dart';
import 'package:nex_client/modules/habits/habit_brief.dart';
import 'package:nex_client/platform/brief_refresh.dart';
import 'package:nex_client/platform/brief_report.dart';
import 'package:nex_client/platform/daily_nudge_content.dart';
import 'package:nex_client/platform/nex_preferences.dart';
import 'package:nex_client/platform/widget_recap_refresh.dart';
import 'package:nex_client/screens/brief_screen.dart';
import 'package:nex_client/screens/settings_sheet.dart';
import 'package:nex_core/nex_core.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/nex_harness.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late AppLocalizations en;
  final now = DateTime(2026, 11, 3, 9);

  setUpAll(() async {
    en = await AppLocalizations.delegate.load(const Locale('en'));
    await initializeDateFormatting('en');
  });

  Note note(
    String id, {
    String? title,
    String body = 'note',
    NoteType type = NoteType.text,
    DateTime? due,
    NoteRepeat repeat = NoteRepeat.once,
    DateTime? acked,
    DateTime? updated,
    List<ChecklistItem>? items,
    List<Tag> tags = const [],
  }) => Note(
    id: id,
    type: type,
    title: title,
    content: items == null
        ? body
        : items.map((i) => '- [${i.done ? 'x' : ' '}] ${i.text}').join('\n'),
    createdAt: DateTime(2026, 10, 1, 9),
    updatedAt: updated ?? now.subtract(const Duration(hours: 1)),
    dueAt: due,
    dueRepeat: repeat,
    reminderAckedAt: acked,
    tags: tags,
    deviceId: 'test',
    rev: 1,
    syncState: SyncState.pending,
  );

  group('NexBriefRefresh.silence', () {
    test(
      'records silence with cooldown and clears stale text without failing',
      () async {
        SharedPreferences.setMockInitialValues({});
        final prefs = await NexPreferences.load();
        addTearDown(prefs.dispose);
        var clock = DateTime.utc(2026, 11, 3, 9);
        final refresh = NexBriefRefresh(prefs, clock: () => clock);

        await refresh.refresh(
          fingerprint: 'fp1',
          dateKey: '2026-11-03',
          request: () async => 'Old brief',
        );
        expect(prefs.lastRecap, 'Old brief');

        clock = clock.add(const Duration(hours: 1));
        final silent = await refresh.refresh(
          fingerprint: 'fp2',
          dateKey: '2026-11-03',
          request: () async => NexBriefRefresh.silence,
        );
        expect(silent.failed, isFalse);
        expect(silent.silent, isTrue);
        expect(silent.updated, isTrue);
        expect(prefs.lastRecap, isNull);
        expect(refresh.needs('fp2'), isFalse);

        clock = clock.add(const Duration(minutes: 60));
        expect(refresh.needs('fp2'), isTrue);

        final failed = await refresh.refresh(
          fingerprint: 'fp3',
          dateKey: '2026-11-03',
          request: () async => throw StateError('offline'),
        );
        expect(failed.failed, isTrue);
        expect(failed.silent, isFalse);
      },
    );
  });

  group('nexBriefReport', () {
    test('caps fact titles, uses calendar-day spans, and prevents stale overdue from hiding today', () {
      final longText = List.generate(30, (i) => 'word$i').join(' ');
      final notes = [
        note(
          'stale',
          body: 'very old bill',
          due: now.subtract(const Duration(days: 15)),
        ),
        note(
          'long',
          body: longText,
          due: now.subtract(const Duration(days: 2)),
        ),
        note('today', body: 'dentist visit', due: DateTime(2026, 11, 3, 14)),
      ];
      final lines = nexBriefReportLines(
        nexBriefFacts(notes, now: now),
        en,
        notes: notes,
        now: now,
        maxLines: 2,
        maxWords: 5,
      );
      expect(lines, hasLength(2));
      expect(lines[0].text, contains('word4…'));
      expect(lines[0].text, isNot(contains('word5')));
      expect(lines[0].text, contains('2 days overdue'));
      expect(lines[1].text, contains('dentist visit'));
    });

    test('widget recap keeps written facts when model is silent', () async {
      final notes = [
        note('today', body: 'dentist visit', due: DateTime(2026, 11, 3, 14)),
      ];
      final kept = await nexBuildWidgetRecap(
        notes: notes,
        commitments: const [],
        habits: HabitsBrief.empty,
        semanticPairs: const [],
        now: now,
        l10n: en,
        style: NexBriefStyle.blended,
        length: NexBriefLength.medium,
        saidNothing: () => true,
        request: (_) async => '',
      );
      expect(kept, isNotNull);
      expect(kept!.text, contains('dentist visit'));

      final verbalSilence = await nexBuildWidgetRecap(
        notes: notes,
        commitments: const [],
        habits: HabitsBrief.empty,
        semanticPairs: const [],
        now: now,
        l10n: en,
        style: NexBriefStyle.planner,
        length: NexBriefLength.medium,
        request: (_) async => 'Nothing to add.',
      );
      expect(verbalSilence, isNotNull);
      expect(verbalSilence!.text, contains('dentist visit'));
    });
  });

  group('NexDailyNudgeContent upgrades', () {
    test('32-day plan never pre-bakes daily repeats or answered one-offs as overdue', () {
      final pill = note(
        'pill',
        body: 'take vitamin',
        due: DateTime(2026, 10, 20, 7),
        repeat: NoteRepeat.daily,
      );
      final done = note(
        'bank',
        body: 'call bank',
        due: DateTime(2026, 11, 1, 9),
        acked: DateTime(2026, 11, 2, 10),
      );
      final plan = NexDailyNudgeContent.plan(
        source: NexNudgeSnapshot(
          notes: [pill, done],
          commitments: const [],
          hasData: true,
        ),
        now: DateTime(2026, 11, 3, 8),
        minutes: 9 * 60,
        persian: false,
        title: 'Nex',
        aiEnabled: false,
        summaryEnabled: false,
        sourceMatches: false,
        summary: null,
        summaryAt: null,
        secret: false,
      );
      final days = plan['days'] as Map;
      expect(days, isNotEmpty);
      for (final day in days.values) {
        final body = ((day as Map)['localBodies'] as List).join(' ');
        expect(body, isNot(contains('Overdue')));
        expect(body, isNot(contains('call bank')));
      }
    });

    test('unified urgency ranking, timely commitment labels, and headline include coming up', () {
      final rent = NexCommitment(
        id: 'rent',
        title: 'Rent',
        cadence: NexCadence.months,
        every: 1,
        dueAt: DateTime(2026, 11, 3, 14),
        createdAt: now,
        updatedAt: now,
      );
      final tomorrow = note(
        'dentist',
        body: 'call dentist',
        due: DateTime(2026, 11, 4, 10),
      );
      final snapshot = NexNudgeSnapshot(
        notes: [tomorrow],
        commitments: [rent],
        hasData: true,
      );
      final lines = NexDailyNudgeContent.local(
        snapshot,
        now,
        persian: false,
      ).single.split('\n');
      expect(lines[0], contains('Today at 14:00'));
      expect(lines[0], contains('Rent'));
      expect(lines[1], contains('Tomorrow at 10:00'));
      expect(
        NexDailyNudgeContent.headline(snapshot, now, persian: false),
        '1 today · 1 coming up',
      );
    });

    test('idea line skips finished checklists and answered reminders, keeps real thoughts', () {
      final overdue = note(
        'rent',
        body: 'pay rent',
        due: now.subtract(const Duration(days: 1)),
      );
      final finished = note(
        'list',
        type: NoteType.checklist,
        items: const [
          ChecklistItem(text: 'done item one long enough', done: true),
        ],
      );
      final answered = note(
        'bank',
        body: 'call the bank about mortgage rates',
        due: now.subtract(const Duration(days: 1)),
        acked: now.subtract(const Duration(hours: 2)),
      );
      final thought = note(
        'idea',
        body: 'rearrange the study desk beside the bright window',
      );

      final withoutThought = NexDailyNudgeContent.local(
        NexNudgeSnapshot(
          notes: [overdue, finished, answered],
          commitments: const [],
          hasData: true,
        ),
        now,
        persian: false,
      );
      expect(withoutThought.single.split('\n'), hasLength(1));

      final withThought = NexDailyNudgeContent.local(
        NexNudgeSnapshot(
          notes: [overdue, finished, answered, thought],
          commitments: const [],
          hasData: true,
        ),
        now,
        persian: false,
      );
      expect(withThought.single.split('\n').last, startsWith('Idea:'));
    });

    test('drops emoji all-clear and paraphrased lines, shortens useful long recap line', () {
      final tomorrow = note(
        'dentist',
        body: 'call the dentist office',
        due: DateTime(2026, 11, 4, 9),
      );
      final snapshot = NexNudgeSnapshot(
        notes: [tomorrow],
        commitments: const [],
        hasData: true,
      );
      Map<String, Object?> dayWith(String summary, {bool persian = false}) {
        final plan = NexDailyNudgeContent.plan(
          source: snapshot,
          now: now,
          minutes: 10 * 60,
          persian: persian,
          title: 'Nex',
          aiEnabled: true,
          summaryEnabled: true,
          sourceMatches: true,
          summary: summary,
          summaryAt: DateTime(2026, 11, 3, 9, 30),
          secret: false,
        );
        return Map<String, Object?>.from(
          (plan['days'] as Map)['2026-11-03'] as Map,
        );
      }

      expect(dayWith('☀️ Nothing urgent today.')['ai'], isFalse);
      expect(dayWith('☀️ امروز کاری نداری.', persian: true)['ai'], isFalse);
      expect(
        dayWith('Call the dentist office tomorrow morning.')['ai'],
        isFalse,
      );

      final longInsight = dayWith(
        'Bring your previous dental X-rays and insurance card before leaving for the clinic appointment so check-in takes only a minute.',
      );
      expect(longInsight['ai'], isTrue);
      final body = (longInsight['bodies'] as List).single as String;
      expect(body, contains('Recap:'));
      expect(body, contains('…'));
    });
  });

  group('settings and preview UI', () {
    testWidgets(
      'Recap row works when AI is off and BriefScreen shows depth notes',
      (tester) async {
        final harness = await NexTestHarness.create(name: 'nex_recap_ui_');
        addTearDown(harness.dispose);
        await harness.preferences.setAiEnabled(false);
        await harness.preferences.setDailyNudge(true);

        await tester.pumpWidget(
          MaterialApp(
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: SettingsSheet(
              services: harness.services,
              preferences: harness.preferences,
            ),
          ),
        );
        await tester.pumpAndSettle();

        await tester.tap(
          find.byKey(const ValueKey('settings-category-intelligence')),
        );
        await tester.pumpAndSettle();
        final recapRow = find.text('Recap');
        expect(recapRow, findsOneWidget);
        await tester.tap(recapRow);
        await tester.pumpAndSettle();
        expect(find.byType(BriefScreen), findsOneWidget);
        final mediumNote = find.text(
          'Balanced overview: up to 4 lines, 7-day horizon, active topics and one insight.',
        );
        await tester.scrollUntilVisible(
          mediumNote,
          240,
          scrollable: find
              .descendant(
                of: find.byType(BriefScreen),
                matching: find.byType(Scrollable),
              )
              .first,
        );
        await tester.pumpAndSettle();
        expect(mediumNote, findsOneWidget);
        await tester.pageBack();
        await tester.pumpAndSettle();
        await tester.pageBack();
        await tester.pumpAndSettle();

        final remindersCat = find.byKey(
          const ValueKey('settings-category-notifications'),
        );
        await tester.scrollUntilVisible(
          remindersCat,
          240,
          scrollable: find.descendant(
            of: find.byKey(const ValueKey('settings-home')),
            matching: find.byType(Scrollable),
          ),
        );
        await tester.pumpAndSettle();
        await tester.tap(remindersCat);
        await tester.pumpAndSettle();
        final previewRow = find.byKey(const ValueKey('nudge-preview-row'));
        expect(previewRow, findsOneWidget);
        await tester.tap(previewRow);
        await tester.pumpAndSettle();
        expect(find.text('Today’s Daily Nudge'), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );
  });
}
