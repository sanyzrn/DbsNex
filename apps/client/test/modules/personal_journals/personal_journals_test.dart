import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nex_client/l10n/app_localizations.dart';
import 'package:nex_client/modules/module_api.dart';
import 'package:nex_client/modules/personal_journals/journal_model.dart';
import 'package:nex_client/modules/personal_journals/journals_review.dart';
import 'package:nex_client/modules/personal_journals/journals_search.dart';
import 'package:nex_client/modules/personal_journals/module.dart';
import 'package:nex_client/modules/personal_journals/templates.dart';

import '../../support/nex_harness.dart';
import '../../support/notebook_test_flows.dart';
import '../../support/text_input.dart';

void main() {
  testNotebookModule(const PersonalJournalsModule(), [21, 29, 30, 31, 35]);

  testWidgets('first save keeps both reflection halves after switching', (
    tester,
  ) async {
    const module = PersonalJournalsModule();
    final harness = await NexTestHarness.create(name: 'journal_phases_');
    addTearDown(harness.dispose);
    await harness.preferences.setModuleOn(module.id, true);
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: module.open(
          services: harness.services,
          preferences: harness.preferences,
        ),
      ),
    );
    await settleNotebook(tester);
    final template = find.byKey(
      const ValueKey('notebook-template-five_minutes'),
    );
    await tester.ensureVisible(template);
    await tester.pumpAndSettle();
    await tester.tap(template);
    await settleNotebook(tester);
    await tester.tap(find.byKey(const ValueKey('notebook-new')));
    await settleNotebook(tester);

    Future<void> choosePhase(String label) async {
      final phase = find.byKey(const ValueKey('notebook-field-phase'));
      await scrollNotebook(tester, phase);
      await tester.tap(phase);
      await tester.pumpAndSettle();
      await tester.tap(find.text(label).last);
      await tester.pumpAndSettle();
    }

    await choosePhase('Morning');
    await enterNotebook(tester, 'intention', 'Call Maryam');
    await choosePhase('Evening');
    await enterNotebook(tester, 'important', 'A quiet lunch');
    final save = find.byKey(const ValueKey('notebook-save'));
    await scrollNotebook(tester, save);
    await tester.tap(save);
    await settleNotebook(tester);

    final store = NexModuleStore(harness.services, module.id);
    final records = await tester.runAsync(() => store.list('page'));
    expect(records, hasLength(1));
    final saved = records!.single;
    expect(saved.body['phase'], 'evening');
    expect(saved.body['important'], 'A quiet lunch');
    expect(saved.body['intention'], 'Call Maryam');

    await tester.tap(find.byKey(ValueKey('notebook-page-${saved.id}')));
    await settleNotebook(tester);
    await choosePhase('Morning');
    final morning = find.byKey(const ValueKey('notebook-field-intention'));
    await scrollNotebook(tester, morning);
    final input = find.descendant(of: morning, matching: nexInputs()).first;
    expect(nexInputController(tester, input).text, 'Call Maryam');
  });

  group('Five Minutes with Myself keeps the half that is out of sight', () {
    final template = personalJournalsTemplates.firstWhere(
      (template) => template.key == 'five_minutes',
    );
    final morning = <String, Object?>{
      'template': 'five_minutes',
      'date': '2026-03-01T00:00:00.000',
      'phase': 'morning',
      'intention': 'Walk before work',
      'smallAction': 'Call Maryam',
      'future': 7,
    };

    test(
      'switching a saved morning page to evening keeps the morning text',
      () {
        final raw = {
          'date': '2026-03-01',
          'phase': 'evening',
          'important': 'A quiet lunch',
          'feelings': 'Calm',
        };
        expect(template.validate(raw), isEmpty);
        final saved = template.encode(morning, raw);
        expect(saved['phase'], 'evening');
        expect(saved['important'], 'A quiet lunch');
        expect(saved['intention'], 'Walk before work');
        expect(saved['smallAction'], 'Call Maryam');
        expect(saved['future'], 7, reason: 'unknown fields are kept');
      },
    );

    test('switching back shows and edits the kept text', () {
      final evening = template.encode(morning, {
        'date': '2026-03-01',
        'phase': 'evening',
        'important': 'A quiet lunch',
      });
      final back = template.encode(evening, {
        'date': '2026-03-01',
        'phase': 'morning',
        'intention': 'Walk after work',
        'smallAction': 'Call Maryam',
      });
      expect(back['intention'], 'Walk after work');
      expect(back['important'], 'A quiet lunch');
    });

    test('clearing a visible field still removes it', () {
      final saved = template.encode(morning, {
        'date': '2026-03-01',
        'phase': 'morning',
        'intention': '',
        'smallAction': 'Call Maryam',
      });
      expect(saved.containsKey('intention'), isFalse);
      expect(saved['smallAction'], 'Call Maryam');
    });

    test('clearing a field before switching still removes the text', () {
      final saved = template.encode(morning, {
        'date': '2026-03-01',
        'phase': 'evening',
        'intention': '',
        'important': 'A quiet lunch',
      });
      expect(saved.containsKey('intention'), isFalse);
      expect(saved['smallAction'], 'Call Maryam');
    });

    test('a new page with no input does not invent the hidden half', () {
      final saved = template.encode(const {}, {
        'date': '2026-03-01',
        'phase': 'evening',
        'important': 'A quiet lunch',
      });
      expect(saved.containsKey('intention'), isFalse);
      expect(saved['important'], 'A quiet lunch');
    });
  });

  group('the journals\' own readings', () {
    test('tags parse from every comma a person writes', () {
      expect(journalTagsOf({'tags': 'family, work'}), ['family', 'work']);
      expect(journalTagsOf({'tags': 'خانواده، کار'}), ['خانواده', 'کار']);
      expect(journalTagsOf({'tags': 'a;b\n c , ,'}), ['a', 'b', 'c']);
      expect(journalTagsOf({'tags': ''}), isEmpty);
      expect(journalTagsOf({}), isEmpty);
      expect(journalHasTag({'tags': 'Family, WORK'}, 'work'), isTrue);
      expect(journalHasTag({'tags': 'work'}, 'family'), isFalse);
      expect(journalHasTag({'tags': ' خانواده '}, 'خانواده'), isTrue);
    });

    test('tag counts fold spellings and skip the archive', () {
      final counts = journalTagCounts([
        _entry('a', {'tags': 'family, work'}),
        _entry('b', {'tags': 'Family'}),
        _entry('c', {'tags': 'خانواده، کار'}),
        _entry('x', {'tags': 'work'}, archived: true),
      ]);
      expect(counts.first.tag, 'family');
      expect(counts.first.count, 2);
      expect(counts.any((count) => count.tag == 'خانواده'), isTrue);
      expect(counts.where((c) => c.tag == 'work'), hasLength(1));
    });

    test('mood and energy read their five words each', () {
      expect(journalMoodLevel({'mood': 'very_low'}), 1);
      expect(journalMoodLevel({'mood': 'ok'}), 3);
      expect(journalMoodLevel({'mood': 'great'}), 5);
      expect(journalMoodLevel({}), isNull);
      expect(journalMoodLevel({'mood': 'not-a-mood'}), isNull);
      expect(journalEnergyLevel({'energy': 'drained'}), 1);
      expect(journalEnergyLevel({'energy': 'buzzing'}), 5);
      expect(journalEnergyLevel({'mood': 'great'}), isNull);
    });

    test('weeks begin on the calendar being read', () {
      // A Thursday, whichever calendar reads it.
      final thursday = DateTime(2026, 12, 10);
      expect(
        journalWeekStart(thursday, solar: true).weekday,
        DateTime.saturday,
      );
      expect(journalWeekStart(thursday, solar: false).weekday, DateTime.monday);
    });

    test('a streak counts days written, alive on yesterday alone', () {
      final templates = personalJournalsTemplates;
      final today = DateTime(2026, 6, 10);
      expect(
        journalStreak(
          [
            _entry('a', {'date': '2026-06-10'}),
          ],
          templates,
          today,
        ),
        1,
      );
      expect(
        journalStreak(
          [
            _entry('a', {'date': '2026-06-09'}),
          ],
          templates,
          today,
        ),
        1,
        reason: 'yesterday keeps a streak alive',
      );
      expect(
        journalStreak(
          [
            _entry('a', {'date': '2026-06-08'}),
          ],
          templates,
          today,
        ),
        0,
      );
      expect(
        journalStreak(
          [
            _entry('a', {'date': '2026-06-10'}),
            _entry('b', {'date': '2026-06-10', 'phase': 'morning'}),
            _entry('c', {'date': '2026-06-09'}),
            _entry('d', {'date': '2026-06-08'}),
          ],
          templates,
          today,
        ),
        3,
        reason: 'two pages of one day are one day of the streak',
      );
    });

    test('the days of a range hold their marks', () {
      final templates = personalJournalsTemplates;
      final marks = journalRangeMarks(
        [
          _entry('a', {
            'date': '2026-06-05',
            'mood': 'great',
            'energy': 'high',
          }, at: DateTime(2026, 6, 5, 9)),
          _entry('b', {
            'date': '2026-06-05',
            'mood': 'low',
          }, at: DateTime(2026, 6, 5, 21)),
          _entry('c', {'date': '2026-06-06'}),
          _entry('d', {'date': '2026-05-20'}),
        ],
        templates,
        DateTime(2026, 6, 1),
        DateTime(2026, 6, 30),
      );
      expect(marks['2026-06-05']!.entries, 2);
      // The page that says a mood first, of the day's own order, is the
      // day's mood; the day's energy is the first page that says one.
      expect(marks['2026-06-05']!.mood, 2);
      expect(marks['2026-06-05']!.energy, 4);
      expect(marks['2026-06-06']!.mood, isNull, reason: 'written, not said');
      expect(marks.containsKey('2026-06-04'), isFalse);
    });

    test('a review states its pages, days, averages, tags and highlights', () {
      final templates = personalJournalsTemplates;
      final review = journalReview(
        [
          _entry('a', {
            'date': '2026-06-05',
            'mood': 'great',
            'tags': 'family',
            'first': 'A long, written line about the day that goes on and on',
          }),
          _entry('b', {
            'date': '2026-06-06',
            'mood': 'ok',
            'energy': 'low',
            'tags': 'work, family',
          }),
          _entry('c', {'date': '2026-05-20'}),
        ],
        templates,
        DateTime(2026, 6, 1),
        DateTime(2026, 6, 30),
      );
      expect(review.entries, 2);
      expect(review.days, 2);
      expect(review.mood, closeTo(4, 0.01));
      expect(review.energy, 2);
      expect(review.tags.first.tag, 'family');
      expect(review.tags.first.count, 2);
      expect(review.highlights, hasLength(2));
      expect(review.highlights.first.id, 'a');
    });

    test('an echo falls back on shared keys for unknown notebooks', () {
      expect(journalEcho(null, {'first': 'Grateful for quiet'}), isNotEmpty);
      expect(
        journalEcho(personalJournalsTemplates.first, {
          'first': 'Grateful for quiet',
        }),
        isNotEmpty,
      );
      expect(journalEcho(null, {'tags': 'work'}), '');
    });

    test('the prompt is the day\'s own and comes back around', () {
      final a = journalPromptOf(DateTime(2026, 6, 1));
      expect(a.en, isNotEmpty);
      expect(a.fa, isNotEmpty);
      expect(journalPromptOf(DateTime(2026, 6, 1)).en, a.en);
      expect(journalPromptOf(DateTime(2026, 6, 2)).en, isNot(a.en));
    });
  });

  group('the journals\' own pages', () {
    late NexTestHarness harness;
    late NexModuleStore store;
    late String today;

    setUp(() async {
      harness = await NexTestHarness.create(name: 'journals_home_');
      await harness.preferences.setModuleOn('personal_journals', true);
      store = NexModuleStore(harness.services, 'personal_journals');
      today = notebookDateText(DateTime.now());
      await store.put('page', 'g1', {
        'template': 'gratitude',
        'date': today,
        'mood': 'great',
        'energy': 'high',
        'first': 'A quiet morning',
        'tags': 'family, morning',
      });
      await store.put('page', 'f1', {
        'template': 'five_minutes',
        'date': today,
        'phase': 'evening',
        'mood': 'ok',
        'important': 'A quiet lunch with Maryam',
        'tags': 'work',
      });
    });
    tearDown(() => harness.dispose());

    Future<void> pump(WidgetTester tester, Widget page) async {
      await tester.pumpWidget(
        MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: page,
        ),
      );
      await settleNotebook(tester);
    }

    testWidgets('the home lays the month out and says the streak', (
      tester,
    ) async {
      await pump(tester, const PersonalJournalsModule().screen(store));
      final cell = find.byKey(ValueKey('journals-day-$today'));
      await tester.scrollUntilVisible(cell, 200);
      expect(find.byKey(const ValueKey('journals-mood-mood')), findsOneWidget);
      expect(cell, findsOneWidget);
      expect(
        find.text('A quiet lunch with Maryam'),
        findsNothing,
        reason: 'the home gathers, the pages write',
      );
      expect(
        find.byKey(const ValueKey('journals-stat-streakStat')),
        findsOneWidget,
      );
    });

    testWidgets('the month count follows the calendar arrows', (tester) async {
      await pump(tester, const PersonalJournalsModule().screen(store));
      final tile = find.byKey(const ValueKey('journals-stat-monthStat'));
      final month = NexModuleMonth.of(
        DateTime.now(),
        solar: store.solarCalendar,
      );
      final previous = month.shift(-1).title(tester.element(tile));
      expect(
        find.descendant(of: tile, matching: find.text('2')),
        findsOneWidget,
      );
      final arrow = find.byKey(const ValueKey('journals-month-prev'));
      await tester.scrollUntilVisible(arrow, 180);
      await tester.tap(arrow);
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(tile, -180);
      expect(
        find.descendant(of: tile, matching: find.text(previous)),
        findsOneWidget,
      );
      expect(
        find.descendant(of: tile, matching: find.text('0')),
        findsOneWidget,
      );
      expect(find.textContaining('this month'), findsNothing);
    });

    testWidgets('a marked day opens its pages, and a page its editor', (
      tester,
    ) async {
      await pump(tester, const PersonalJournalsModule().screen(store));
      final cell = find.byKey(ValueKey('journals-day-$today'));
      // The list builds the cell before it is on screen; the scroll brings
      // it on, and the settle finishes that scroll before the tap.
      await tester.scrollUntilVisible(cell, 200);
      await tester.ensureVisible(cell);
      await tester.pumpAndSettle();
      await tester.tap(cell);
      await settleNotebook(tester);
      expect(
        find.byKey(const ValueKey('journals-day-entry-g1')),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey('journals-day-entry-f1')),
        findsOneWidget,
      );
      await tester.tap(find.byKey(const ValueKey('journals-day-entry-f1')));
      await settleNotebook(tester);
      expect(
        find.byKey(const ValueKey('notebook-field-important')),
        findsOneWidget,
      );
    });

    testWidgets('the prompt offers itself to a blank five minutes', (
      tester,
    ) async {
      await pump(tester, const PersonalJournalsModule().screen(store));
      final write = find.byKey(const ValueKey('journals-prompt-write'));
      await tester.scrollUntilVisible(write, 200);
      expect(find.byKey(const ValueKey('journals-prompt')), findsOneWidget);
      await tester.tap(write);
      await settleNotebook(tester);
      expect(find.byKey(const ValueKey('notebook-field-mood')), findsOneWidget);
    });

    testWidgets('search narrows by word and by tag', (tester) async {
      await pump(
        tester,
        JournalsSearchPage(
          module: const PersonalJournalsModule(),
          store: store,
        ),
      );
      // Every page of every journal, before anything is asked.
      expect(find.byKey(const ValueKey('journals-search-g1')), findsOneWidget);
      await enterNexText(
        tester,
        nexInputs(hintText: 'Search all journals'),
        'Maryam',
      );
      await settleNotebook(tester);
      expect(find.byKey(const ValueKey('journals-search-g1')), findsNothing);
      expect(find.byKey(const ValueKey('journals-search-f1')), findsOneWidget);
      // The tag row narrows the same way, whichever way it was spelled.
      await enterNexText(
        tester,
        nexInputs(hintText: 'Search all journals'),
        '',
      );
      await settleNotebook(tester);
      final tag = find.byKey(const ValueKey('journals-search-tag-family'));
      await tester.ensureVisible(tag);
      await tester.tap(tag);
      await settleNotebook(tester);
      expect(find.byKey(const ValueKey('journals-search-f1')), findsNothing);
      expect(find.byKey(const ValueKey('journals-search-g1')), findsOneWidget);
      // A found page opens the shared editor at itself.
      await tester.tap(find.byKey(const ValueKey('journals-search-g1')));
      await settleNotebook(tester);
      expect(
        find.byKey(const ValueKey('notebook-field-first')),
        findsOneWidget,
      );
    });

    testWidgets('the review states the week and its way', (tester) async {
      await pump(
        tester,
        JournalsReviewPage(
          module: const PersonalJournalsModule(),
          store: store,
        ),
      );
      expect(
        find.byKey(const ValueKey('journals-review-entries')),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey('journals-review-mood')),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey('journals-review-week-strip')),
        findsOneWidget,
      );
      // The month reads the same marks, on its own calendar.
      await tester.tap(find.text('Month'));
      await settleNotebook(tester);
      expect(
        find.byWidgetPredicate(
          (widget) =>
              widget.key is ValueKey<String> &&
              (widget.key as ValueKey<String>).value.toString().startsWith(
                'journals-mood-grid-',
              ),
        ),
        findsOneWidget,
      );
    });

    testWidgets('a month without pages says its quiet honestly', (
      tester,
    ) async {
      final quietHarness = await NexTestHarness.create(
        name: 'journals_quiet_',
        preferences: {'appearance.locale': 'en'},
      );
      addTearDown(quietHarness.dispose);
      final quiet = NexModuleStore(quietHarness.services, 'personal_journals');
      await quiet.put('page', 'old', {
        'template': 'gratitude',
        'date': '2020-01-01',
        'first': 'Long ago',
      });
      await pump(
        tester,
        JournalsReviewPage(
          module: const PersonalJournalsModule(),
          store: quiet,
        ),
      );
      // The review opens on this week; the old page is in none of it.
      expect(
        find.byKey(const ValueKey('journals-review-empty')),
        findsOneWidget,
      );
    });
  });

  test('the glance states the streak the days keep', () async {
    final harness = await NexTestHarness.create(name: 'journals_glance_');
    addTearDown(harness.dispose);
    await harness.preferences.setModuleOn('personal_journals', true);
    final store = NexModuleStore(harness.services, 'personal_journals');
    final today = DateTime.now();
    await store.put('page', 'a', {
      'template': 'gratitude',
      'date': notebookDateText(today),
      'first': 'Today',
    });
    await store.put('page', 'b', {
      'template': 'gratitude',
      'date': notebookDateText(today.subtract(const Duration(days: 1))),
      'first': 'Yesterday',
    });
    final l10n = lookupAppLocalizations(const Locale('en'));
    final glance = await const PersonalJournalsModule().glance(
      store,
      l10n,
      today,
    );
    expect(glance.headline, '2-day streak');
    expect(glance.facts, hasLength(2));
    expect(glance.facts.last.label, 'This month');
  });
}

ModuleRecord _entry(
  String id,
  Map<String, Object?> body, {
  bool archived = false,
  DateTime? at,
}) {
  if (archived) body['archived'] = true;
  return ModuleRecord(
    module: 'personal_journals',
    kind: 'page',
    id: id,
    body: {'template': 'gratitude', ...body},
    updatedAt: at ?? DateTime(2026, 6, 10, 12),
  );
}
