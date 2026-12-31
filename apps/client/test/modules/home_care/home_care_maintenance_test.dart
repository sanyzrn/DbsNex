import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nex_client/modules/home_care/maintenance.dart';
import 'package:nex_client/modules/home_care/module.dart';
import 'package:nex_client/modules/module_api.dart';

import '../../support/nex_harness.dart';
import '../../support/notebook_test_flows.dart';

/// The recurring engine of the maintenance notebook (2.9.19): the day a
/// record's own rhythm books next — every N days, months or years — the
/// completion history that booking logs, the rooms the records gather by,
/// and the one tap that completes a task through the form's own values.
void main() {
  final appliance = const HomeCareModule().templates
      .where((template) => template.key == 'appliance_care')
      .first;
  final now = DateTime(2026, 12, 10, 15);

  testWidgets('shelf and module glance count each overdue page once', (
    tester,
  ) async {
    final h = await NexTestHarness.create();
    addTearDown(h.dispose);
    final store = NexModuleStore(h.services, 'home_care');
    const module = HomeCareModule();
    final today = DateTime.now();
    final yesterday = DateTime(today.year, today.month, today.day - 1);
    final due = notebookDateText(yesterday);
    await store.put('page', 'both', {
      'template': appliance.key,
      'appliance': 'Washer',
      'nextDue': due,
      'warrantyUntil': due,
    });
    await store.put('page', 'only-warranty', {
      'template': appliance.key,
      'appliance': 'Fan',
      'warrantyUntil': due,
    });
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: module.screen(store),
      ),
    );
    await settleNotebook(tester);
    final tile = find.byKey(const ValueKey('notebook-template-appliance_care'));
    final l10n = AppLocalizations.of(tester.element(tile));
    expect(tester.widget<NexShelfTile>(tile).subtitle, endsWith('2 overdue'));
    expect((await module.glance(store, l10n, today)).headline, '2 past due');
    // The calendar still has one item for each named due date.
    expect(await module.dues(store, yesterday, yesterday), hasLength(3));
    await tester.tap(tile);
    await settleNotebook(tester);
    final summary = find.byKey(const ValueKey('notebook-summary'));
    void expectOverdue(int count) {
      expect(
        find.descendant(
          of: summary,
          matching: find.byWidgetPredicate(
            (widget) =>
                widget is Semantics &&
                widget.properties.label == 'Overdue $count',
          ),
        ),
        findsOneWidget,
      );
    }

    expectOverdue(2);
    await tester.pageBack();
    await settleNotebook(tester);

    await putNotebookOverride(store, appliance, [
      for (final field in appliance.fields)
        if (field.key == 'warrantyUntil')
          NotebookField(
            field.key,
            field.en,
            field.fa,
            input: field.input,
            due: field.due,
            hidden: true,
          )
        else
          field,
    ]);
    await settleNotebook(tester);
    expect(tester.widget<NexShelfTile>(tile).subtitle, endsWith('1 overdue'));
    expect((await module.glance(store, l10n, today)).headline, '1 past due');
    expect(await module.dues(store, yesterday, yesterday), hasLength(1));
    expect((await store.get('page', 'only-warranty'))?['warrantyUntil'], due);
    await tester.tap(tile);
    await settleNotebook(tester);
    expectOverdue(1);
  });

  group('a day moved on by a rhythm', () {
    test('days and weeks count the days between', () {
      expect(
        notebookRhythmAdvance(DateTime(2026, 12, 10), 1, 'day'),
        DateTime(2026, 12, 11),
      );
      expect(
        notebookRhythmAdvance(DateTime(2026, 12, 10), 2, 'week'),
        DateTime(2026, 12, 24),
      );
    });

    test('months keep the month-day, and the last day when they cannot', () {
      expect(
        notebookRhythmAdvance(DateTime(2026, 11, 30), 6, 'month'),
        DateTime(2027, 5, 30),
      );
      expect(
        notebookRhythmAdvance(DateTime(2026, 10, 31), 1, 'month'),
        DateTime(2026, 11, 30),
      );
    });

    test('years keep leap days honest', () {
      expect(
        notebookRhythmAdvance(DateTime(2024, 2, 29), 1, 'year'),
        DateTime(2025, 2, 28),
      );
      expect(
        notebookRhythmAdvance(DateTime(2026, 5, 12), 3, 'year'),
        DateTime(2029, 5, 12),
      );
    });

    test(
      'a unit that is not one of the four, or a count of none, books nothing',
      () {
        expect(
          notebookRhythmAdvance(DateTime(2026, 12, 10), 1, 'hour'),
          isNull,
        );
        expect(notebookRhythmAdvance(DateTime(2026, 12, 10), 0, 'day'), isNull);
        expect(
          notebookRhythmAdvance(DateTime(2026, 12, 10), -2, 'month'),
          isNull,
        );
      },
    );
  });

  group('the turn a record’s own rhythm books', () {
    test('a completion books the rhythm’s own next day, in any unit', () {
      expect(
        notebookRhythmBooking(
          appliance,
          {'every': '6', 'unit': 'month', 'lastDone': '2026-12-01'},
          {},
          now,
        ),
        (field: 'nextDue', day: DateTime(2027, 6, 1)),
      );
      expect(
        notebookRhythmBooking(
          appliance,
          {'every': '30', 'unit': 'day', 'lastDone': '2026-11-20'},
          {},
          now,
        ),
        (field: 'nextDue', day: DateTime(2026, 12, 20)),
      );
      expect(
        notebookRhythmBooking(
          appliance,
          {'every': '1', 'unit': 'year', 'lastDone': '2026-06-15'},
          {},
          now,
        ),
        (field: 'nextDue', day: DateTime(2027, 6, 15)),
      );
    });

    test('work that has not happened yet books nothing', () {
      expect(
        notebookRhythmBooking(
          appliance,
          {'every': '1', 'unit': 'month', 'lastDone': '2026-12-11'},
          {},
          now,
        ),
        isNull,
      );
      expect(
        notebookRhythmBooking(
          appliance,
          {'every': '1', 'unit': 'month'},
          {},
          now,
        ),
        isNull,
      );
    });

    test('a turn deliberately pushed back stays pushed back', () {
      expect(
        notebookRhythmBooking(
          appliance,
          {
            'every': '6',
            'unit': 'month',
            'lastDone': '2026-12-01',
            'nextDue': '2027-07-01',
          },
          {},
          now,
        ),
        isNull,
      );
      // The rhythm's own day is a no-op, not a rebooking.
      expect(
        notebookRhythmBooking(
          appliance,
          {
            'every': '6',
            'unit': 'month',
            'lastDone': '2026-12-01',
            'nextDue': '2027-06-01',
          },
          {},
          now,
        ),
        isNull,
      );
    });

    test('a stale due day the rhythm has passed is rebooked', () {
      expect(
        notebookRhythmBooking(
          appliance,
          {
            'every': '6',
            'unit': 'month',
            'lastDone': '2026-12-01',
            'nextDue': '2027-01-15',
          },
          {},
          now,
        ),
        (field: 'nextDue', day: DateTime(2027, 6, 1)),
      );
    });

    test('a due day the person cleared stays cleared — until the work happens again', () {
      expect(
        notebookRhythmBooking(
          appliance,
          {'every': '6', 'unit': 'month', 'lastDone': '2026-12-01'},
          {'nextDue': '2027-06-01', 'lastDone': '2026-12-01'},
          now,
        ),
        isNull,
      );
      expect(
        notebookRhythmBooking(
          appliance,
          {'every': '6', 'unit': 'month', 'lastDone': '2026-12-05'},
          {'nextDue': '2027-06-01', 'lastDone': '2026-12-01'},
          now,
        ),
        (field: 'nextDue', day: DateTime(2027, 6, 5)),
      );
    });

    test('a record without its rhythm set books nothing', () {
      expect(
        notebookRhythmBooking(appliance, {'lastDone': '2026-12-01'}, {}, now),
        isNull,
      );
      expect(
        notebookRhythmBooking(
          appliance,
          {'every': '6', 'unit': 'hour', 'lastDone': '2026-12-01'},
          {},
          now,
        ),
        isNull,
      );
    });

    test('the fixed rhythm of a cycle notebook still books through it', () {
      final keratin = NotebookTemplate(
        1,
        'keratin',
        'Keratin',
        'کراتین',
        titleKey: 'person',
        dateKey: 'visitDate',
        cycle: (field: 'nextVisit', days: 28),
        fields: [
          NotebookField(
            'person',
            'Client',
            'مشتری',
            input: NotebookInput.person,
          ),
          NotebookField(
            'visitDate',
            'Visit date',
            'تاریخ مراجعه',
            input: NotebookInput.date,
            required: true,
          ),
          NotebookField(
            'nextVisit',
            'Next visit',
            'مراجعهٔ بعدی',
            input: NotebookInput.date,
            due: true,
          ),
        ],
      );
      expect(
        notebookRhythmBooking(keratin, {'visitDate': '2026-12-10'}, {}, now),
        (field: 'nextVisit', day: DateTime(2027, 1, 7)),
      );
    });
  });

  group('the completion history', () {
    test('the log gains the day the work was done, once', () {
      final saved = {
        'every': '1',
        'unit': 'month',
        'lastDone': '2026-12-01',
        'history': [
          {'date': '2026-11-01'},
        ],
      };
      notebookRhythmLogCompletion(saved, appliance.rhythm!);
      expect(notebookRows(saved['history']), [
        {'date': '2026-11-01'},
        {'date': '2026-12-01'},
      ]);
      // The same completion twice writes the same history once.
      notebookRhythmLogCompletion(saved, appliance.rhythm!);
      expect(notebookRows(saved['history']), hasLength(2));
    });
  });

  group('the rooms view', () {
    test('records gather under the room they name, read alphabetically', () {
      final rows = [
        ModuleRecord(
          module: 'home_care',
          kind: 'page',
          id: 'a',
          body: {
            'template': 'appliance_care',
            'appliance': 'Hood',
            'room': 'هال',
          },
          updatedAt: DateTime.now(),
        ),
        ModuleRecord(
          module: 'home_care',
          kind: 'page',
          id: 'b',
          body: {
            'template': 'appliance_care',
            'appliance': 'Dishwasher',
            'room': 'آشپزخانه',
          },
          updatedAt: DateTime.now(),
        ),
        ModuleRecord(
          module: 'home_care',
          kind: 'page',
          id: 'c',
          body: {'template': 'appliance_care', 'appliance': 'Boiler'},
          updatedAt: DateTime.now(),
        ),
      ];
      final bands = notebookGroupedRows(homeCareRoomGroup, appliance, rows);
      // «آشپزخانه» leads the Persian alphabet before «هال», and the record
      // without a room keeps its place in the view's own corner.
      expect(bands, hasLength(3));
      expect(bands[0].group!.key, 'room:${notebookNameSortKey('آشپزخانه')}');
      expect(bands[0].rows.map((row) => row.id), ['b']);
      expect(bands[1].group!.key, 'room:${notebookNameSortKey('هال')}');
      expect(bands[1].rows.map((row) => row.id), ['a']);
      expect(bands[2].group, isNull);
      expect(bands[2].rows.map((row) => row.id), ['c']);
    });
  });

  group('the one tap that completes it', () {
    late NexTestHarness harness;
    late NexModuleStore store;

    setUp(() async {
      harness = await NexTestHarness.create(name: 'hc_rhythm_');
      await harness.preferences.setModuleOn('home_care', true);
      store = NexModuleStore(harness.services, 'home_care');
    });
    tearDown(() => harness.dispose());

    Future<void> openRecord(WidgetTester tester) async {
      await tester.pumpWidget(
        MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: const HomeCareModule().screen(store),
        ),
      );
      await settleNotebook(tester);
      await tester.tap(
        find.byKey(const ValueKey('notebook-template-appliance_care')),
      );
      await settleNotebook(tester);
      await tester.tap(find.byKey(const ValueKey('notebook-page-filter')));
      await settleNotebook(tester);
    }

    testWidgets(
      'marking it done logs the history, books the next due day and arms its reminder',
      (tester) async {
        final clock = DateTime.now();
        final today = DateTime(clock.year, clock.month, clock.day);
        // A monthly cadence clamps to the last day of a shorter month.
        final targetMonth = DateTime(today.year, today.month + 6);
        final lastDay = DateUtils.getDaysInMonth(
          targetMonth.year,
          targetMonth.month,
        );
        final due = DateTime(
          targetMonth.year,
          targetMonth.month,
          today.day > lastDay ? lastDay : today.day,
        );
        await tester.runAsync(() async {
          await store.put('page', 'filter', {
            'template': 'appliance_care',
            'appliance': 'Water filter',
            'room': 'Kitchen',
            'task': 'Change the cartridge',
            'every': '6',
            'unit': 'month',
            'lastDone': '2026-05-01',
            'nextDue': '2026-11-01',
            'history': [
              {'date': '2026-05-01'},
            ],
          });
        });
        await openRecord(tester);

        // The rhythm card states the story the record now keeps.
        expect(
          find.byKey(const ValueKey('notebook-rhythm-card')),
          findsOneWidget,
        );
        await tester.tap(find.byKey(const ValueKey('notebook-rhythm-done')));
        await settleNotebook(tester);

        final save = find.byKey(const ValueKey('notebook-save'));
        await scrollNotebook(tester, save);
        await tester.tap(save);
        await settleNotebook(tester);

        final body = await tester.runAsync(() => store.get('page', 'filter'));
        expect(notebookDay(body!['lastDone']), today);
        expect(notebookDay(body['nextDue']), due);
        expect(
          notebookRows(body['history']).map((row) => notebookDay(row['date'])),
          [DateTime(2026, 5, 1), today],
        );
        // The completion asked for its own next turn, and the record now
        // stands for it: the plan the arming follows rings on the due day.
        expect(body['remind'], isTrue);
        expect(body['reminderLead'], 'at');
        expect(notebookReminderPlan(appliance, body, now: DateTime.now()), [
          (
            lead: NotebookReminderLead.at,
            at: DateTime(due.year, due.month, due.day, 9),
          ),
        ]);
      },
    );

    testWidgets('a room is one band read on the rooms view', (tester) async {
      await tester.runAsync(() async {
        await store.put('page', 'hood', {
          'template': 'appliance_care',
          'appliance': 'Hood',
          'room': 'هال',
        });
        await store.put('page', 'dish', {
          'template': 'appliance_care',
          'appliance': 'Dishwasher',
          'room': 'آشپزخانه',
        });
      });
      await tester.pumpWidget(
        MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: const HomeCareModule().screen(store),
        ),
      );
      await settleNotebook(tester);
      await tester.tap(
        find.byKey(const ValueKey('notebook-template-appliance_care')),
      );
      await settleNotebook(tester);
      await tester.tap(find.text('By room'));
      await settleNotebook(tester);
      // The bands read alphabetically, Persian first, and every record is
      // in exactly one of them.
      final bands = find.byKey(const ValueKey('notebook-view-band'));
      expect(bands, findsNWidgets(2));
      final labelA = tester.widget<Text>(
        find.descendant(of: bands.at(0), matching: find.byType(Text)).first,
      );
      expect(labelA.data, 'آشپزخانه');
    });
  });

  group('the glance', () {
    late NexTestHarness harness;

    setUp(() async => harness = await NexTestHarness.create(name: 'hc_gl_'));
    tearDown(() => harness.dispose());

    test('what is overdue is said before what is coming', () async {
      final store = NexModuleStore(harness.services, 'home_care');
      await store.put('page', 'a', {
        'template': 'appliance_care',
        'appliance': 'Water filter',
        'every': '6',
        'unit': 'month',
        'lastDone': '2026-05-01',
        'nextDue': '2026-11-01',
        'history': [
          {'date': '2026-05-01'},
        ],
      });
      await store.put('page', 'b', {
        'template': 'appliance_care',
        'appliance': 'Hood',
        'every': '1',
        'unit': 'year',
        'lastDone': '2026-12-01',
        'nextDue': '2027-12-01',
        'history': [
          {'date': '2026-12-01'},
        ],
      });
      final en = await AppLocalizations.delegate.load(const Locale('en'));
      final glance = await const HomeCareModule().glance(
        store,
        en,
        DateTime(2026, 12, 10),
      );
      expect(glance.headline, '1 past due');
      expect(glance.detail, 'Longest overdue: Water filter');
      expect(glance.facts.first.label, 'Past due');
      expect(glance.facts.first.value, '1');
      final fa = await AppLocalizations.delegate.load(const Locale('fa'));
      final persian = await const HomeCareModule().glance(
        store,
        fa,
        DateTime(2026, 12, 10),
      );
      expect(persian.detail, 'بیشترین تأخیر: Water filter');
    });

    test(
      'nothing overdue is next-first, quiet when nothing is due at all',
      () async {
        final store = NexModuleStore(harness.services, 'home_care');
        final en = await AppLocalizations.delegate.load(const Locale('en'));
        final quiet = await const HomeCareModule().glance(
          store,
          en,
          DateTime(2026, 12, 10),
        );
        expect(quiet.headline, '0 pages');

        await store.put('page', 'b', {
          'template': 'appliance_care',
          'appliance': 'Hood',
          'every': '1',
          'unit': 'year',
          'lastDone': '2026-12-01',
          'nextDue': '2027-12-01',
        });
        final glance = await const HomeCareModule().glance(
          store,
          en,
          DateTime(2026, 12, 10),
        );
        expect(glance.headline, 'Next: Hood');
      },
    );
  });
}
