import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nex_client/modules/module_api.dart';
import 'package:nex_client/modules/module_registry.dart';

import 'support/nex_harness.dart';
import 'support/notebook_test_flows.dart';
import 'support/text_input.dart' show enterNexText;

/// The shared notebook engine's own features (2.9.18): the reminders a
/// record stands for, the strip and the views the list opens on, the form a
/// person makes of a template, the summary a record becomes as text, and the
/// privacy an amount can be given. Everything here is the layer under every
/// notebook-based module, so its tests stand alone from any one of them.
void main() {
  group('a reminder stands for a record', () {
    test('the moment is the date field and the first time field', () {
      final moment = notebookReminderMoment(_visit, {
        'visitDate': '2027-03-02',
        'readyAt': '10:30',
      });
      expect(moment, isNotNull);
      expect(moment!.at, DateTime(2027, 3, 2, 10, 30));
      expect(moment.timed, isTrue);
    });

    test('a record with no clock on it is nine in the morning, unclaimed', () {
      final moment = notebookReminderMoment(_visit, {
        'visitDate': '2027-03-02',
      });
      expect(moment!.at, DateTime(2027, 3, 2, 9));
      expect(moment.timed, isFalse);
    });

    test('a journal whose title is its date is measured from that day', () {
      final moment = notebookReminderMoment(_journal, {'date': '2027-03-02'});
      expect(moment!.at, DateTime(2027, 3, 2, 9));
    });

    test('a record with only a due day is measured from that day', () {
      final moment = notebookReminderMoment(_order, {'delivery': '2027-03-02'});
      expect(moment!.at, DateTime(2027, 3, 2, 9));
    });

    test('a record with no day at all stands for nothing', () {
      expect(notebookReminderMoment(_visit, {'person': 'Sara'}), isNull);
      expect(notebookReminderMoment(_plain, {'name': 'Sara'}), isNull);
    });

    test('the plan takes the moment back by the lead the person chose', () {
      final body = {
        'remind': true,
        'visitDate': '2027-03-02',
        'readyAt': '10:30',
      };
      final now = DateTime(2027, 2, 1);
      expect(notebookReminderPlan(_visit, body, now: now), [
        (lead: NotebookReminderLead.at, at: DateTime(2027, 3, 2, 10, 30)),
      ]);
      expect(
        notebookReminderPlan(_visit, {...body, 'reminderLead': '1h'}, now: now),
        [(lead: NotebookReminderLead.hour, at: DateTime(2027, 3, 2, 9, 30))],
      );
      expect(
        notebookReminderPlan(_visit, {...body, 'reminderLead': '1d'}, now: now),
        [(lead: NotebookReminderLead.day, at: DateTime(2027, 3, 1, 10, 30))],
      );
    });

    test('nothing stands for a past lead, an archived or a finished page', () {
      final now = DateTime(2027, 3, 2, 12);
      expect(
        notebookReminderPlan(_visit, {
          'remind': true,
          'visitDate': '2027-03-02',
          'readyAt': '10:30',
        }, now: now),
        isEmpty,
      );
      expect(
        notebookReminderPlan(_visit, {
          'remind': true,
          'visitDate': '2027-03-02',
          'readyAt': '10:30',
          'archived': true,
        }, now: DateTime(2027, 2, 1)),
        isEmpty,
      );
      expect(
        notebookReminderPlan(_visit, {
          'remind': true,
          'visitDate': '2027-03-02',
          'status': 'done',
        }, now: DateTime(2027, 2, 1)),
        isEmpty,
      );
      expect(
        notebookReminderPlan(_visit, {
          'visitDate': '2027-03-02',
        }, now: DateTime(2027, 2, 1)),
        isEmpty,
      );
    });

    test('what the notification says, in both languages', () {
      final body = {
        'person': 'Sara',
        'visitDate': '2027-03-02',
        'readyAt': '10:30',
      };
      expect(
        notebookReminderText(_visit, body, persian: false),
        'Test planner · Sara · 2 March 2027 · 10:30',
      );
      // A record with no clock of its own never claims one.
      expect(
        notebookReminderText(_visit, {
          'person': 'Sara',
          'visitDate': '2027-03-02',
        }, persian: false),
        'Test planner · Sara · 2 March 2027',
      );
      expect(
        notebookReminderText(_visit, body, persian: true),
        contains('پلنر آزمایشی'),
      );
      expect(
        notebookReminderText(_visit, body, persian: true),
        contains('۱۰:۳۰'),
      );
    });
  });

  group('arming the reminders a record stands for', () {
    late NexTestHarness harness;
    setUp(() async => harness = await NexTestHarness.create(name: 'nb_arm_'));
    tearDown(() => harness.dispose());

    test('set on save, taken away on save, kept honest on upkeep', () async {
      final store = _AlarmStore(harness);
      final en = await AppLocalizations.delegate.load(const Locale('en'));
      final page = ModuleRecord(
        module: store.module,
        kind: 'page',
        id: 'a',
        body: {
          'template': 'test',
          'person': 'Sara',
          'visitDate': '2027-03-02',
          'readyAt': '10:30',
          'remind': true,
          'reminderLead': '1h',
        },
        updatedAt: DateTime.now(),
      );
      expect(
        await armNotebookReminders(
          store,
          _visit,
          page,
          en,
          now: DateTime(2027, 2, 1),
        ),
        isTrue,
      );
      expect(store.armed, ['page:a:1h']);
      expect(store.source, 'page:a');
      expect(store.lastTitle, 'Test planner');
      expect(store.lastBody, contains('Sara'));
      expect(store.lastBody, isNot(contains('200000')));

      // The person turned the reminder off: nothing of it stays behind —
      // not even the reminder record the first arm wrote, which the double
      // stands in for here exactly as the cheques' own tests do.
      store.stale = [
        ModuleRecord(
          module: store.module,
          kind: '__reminder',
          id: 'page:a:1h',
          body: const {},
          updatedAt: DateTime.now(),
        ),
      ];
      await armNotebookReminders(
        store,
        _visit,
        ModuleRecord(
          module: store.module,
          kind: 'page',
          id: 'a',
          body: {...page.body, 'remind': null},
          updatedAt: DateTime.now(),
        ),
        en,
        now: DateTime(2027, 2, 1),
      );
      expect(store.cleared, ['page:a:1h']);

      // Upkeep withdraws an alarm that no longer stands for anything — and
      // leaves a notice already in the shade alone, exactly as the cheques'
      // own upkeep does.
      store.stale = [
        ModuleRecord(
          module: store.module,
          kind: '__reminder',
          id: 'page:a:at',
          body: const {},
          updatedAt: DateTime.now(),
        ),
      ];
      await armNotebookReminders(
        store,
        _visit,
        page,
        en,
        upkeep: true,
        existing: store.stale,
        now: DateTime(2027, 2, 1),
      );
      expect(store.withdrawn, ['page:a:at']);
      expect(store.armed, ['page:a:1h', 'page:a:1h']);
    });

    test('a reminder that cannot be armed is said, not hidden', () async {
      final store = _AlarmStore(harness)..result = false;
      final en = await AppLocalizations.delegate.load(const Locale('en'));
      expect(
        await armNotebookReminders(
          store,
          _visit,
          ModuleRecord(
            module: store.module,
            kind: 'page',
            id: 'b',
            body: {
              'template': 'test',
              'visitDate': '2027-03-02',
              'remind': true,
            },
            updatedAt: DateTime.now(),
          ),
          en,
          now: DateTime(2027, 2, 1),
        ),
        isFalse,
      );
    });
  });

  group('the form a person makes of a template', () {
    test('a field round trips with everything it carries', () {
      final field = _visit.fields.last; // nextVisit: a due date
      final decoded = notebookFieldFromMap(notebookFieldToMap(field));
      expect(decoded, isNotNull);
      expect(decoded!.key, field.key);
      expect(decoded.en, field.en);
      expect(decoded.fa, field.fa);
      expect(decoded.input, field.input);
      expect(decoded.due, field.due);
      expect(decoded.hidden, field.hidden);

      final rows = _order.fields
          .where((field) => field.input == NotebookInput.rows)
          .first;
      final decodedRows = notebookFieldFromMap(notebookFieldToMap(rows));
      expect(decodedRows!.columns, hasLength(rows.columns.length));
      expect(
        decodedRows.columns.map((column) => column.key),
        rows.columns.map((column) => column.key),
      );

      final choice = _visit.fields
          .where((field) => field.input == NotebookInput.choice)
          .first;
      final decodedChoice = notebookFieldFromMap(notebookFieldToMap(choice));
      expect(decodedChoice!.options, hasLength(choice.options.length));
    });

    test('a field that cannot be trusted is not half-read', () {
      expect(
        notebookFieldFromMap({'key': '1bad', 'en': 'A', 'fa': 'ب'}),
        isNull,
      );
      expect(notebookFieldFromMap({'key': 'ok', 'en': '', 'fa': 'ب'}), isNull);
      expect(
        notebookFieldFromMap({
          'key': 'ok',
          'en': 'A',
          'fa': 'ب',
          'input': 'telepathy',
        }),
        isNull,
      );
      expect(
        notebookFieldsFromMaps([
          {'key': 'a', 'en': 'A', 'fa': 'ب', 'input': 'text'},
          {'key': 'a', 'en': 'A', 'fa': 'ب', 'input': 'text'},
        ]),
        isNull,
      );
    });

    test('an override hides, reorders and adds, in place', () {
      final effective = notebookMergeTemplates(
        [_visit],
        [
          ModuleRecord(
            module: 't',
            kind: 'tpl',
            id: 'custom:test',
            body: {
              'base': 'test',
              'fields': [
                notebookFieldToMap(_visit.fields.first), // person
                {
                  'key': 'spice',
                  'en': 'Spice level',
                  'fa': 'میزان ادویه',
                  'input': 'choice',
                  'options': [
                    {'key': 'mild', 'en': 'Mild', 'fa': 'ملایم'},
                  ],
                },
                for (final field in _visit.fields.skip(1))
                  {
                    ...notebookFieldToMap(field),
                    if (field.key == 'amountRial') 'hidden': true,
                  },
              ],
            },
            updatedAt: DateTime.now(),
          ),
        ],
      );
      expect(effective, hasLength(1));
      final fields = effective.single.fields;
      expect(fields.map((field) => field.key), [
        'person',
        'spice',
        'visitDate',
        'readyAt',
        'amountRial',
        'status',
        'nextVisit',
      ]);
      expect(fields.first.key, 'person');
      // A hidden field stays a field — its values ride along in the record.
      expect(fields.where((field) => field.hidden).map((field) => field.key), [
        'amountRial',
      ]);
      // The template's own rules travel with the arrangement.
      expect(effective.single.titleKey, 'person');
      expect(effective.single.validate({'person': 'Sara'}), isEmpty);
      expect(
        effective.single.encode(
          {'future': 7, 'amountRial': 200000},
          {'person': 'Sara', 'spice': 'mild'},
        ),
        allOf(containsPair('future', 7), containsPair('amountRial', 200000)),
      );
    });

    test('an override that loses the title is refused outright', () {
      final effective = notebookMergeTemplates(
        [_visit],
        [
          ModuleRecord(
            module: 't',
            kind: 'tpl',
            id: 'custom:test',
            body: {
              'base': 'test',
              'fields': [
                {'key': 'spice', 'en': 'Spice', 'fa': 'ادویه', 'input': 'text'},
              ],
            },
            updatedAt: DateTime.now(),
          ),
        ],
      );
      expect(effective.single.fields, _visit.fields);
    });

    test('a notebook of the person\'s own follows the built-ins', () {
      final personal = ModuleRecord(
        module: 't',
        kind: 'tpl',
        id: 'user:x',
        body: {
          'personal': true,
          'base': 'test',
          'name': 'VIP visits',
          'nameFa': 'ویزیت‌های ویژه',
          'titleKey': 'person',
          'fields': [
            notebookFieldToMap(_visit.fields.first),
            {'key': 'vip', 'en': 'Tier', 'fa': 'رده', 'input': 'text'},
          ],
        },
        updatedAt: DateTime.now(),
      );
      final effective = notebookMergeTemplates([_visit], [personal]);
      expect(effective, hasLength(2));
      expect(effective.last.key, 'user:x');
      expect(effective.last.en, 'VIP visits');
      expect(effective.last.titleKey, 'person');
      expect(effective.last.fields, hasLength(2));
      expect(effective.last.icon, _visit.icon);
      // A page of its own is a page like any other.
      expect(effective.last.title({'person': 'Sara'}), 'Sara');
      expect(
        effective.last.encode({'future': 7}, {'person': 'Sara', 'vip': 'gold'}),
        containsPair('vip', 'gold'),
      );
    });

    test('a personal notebook without fields is not one at all', () {
      final effective = notebookMergeTemplates(
        [_visit],
        [
          ModuleRecord(
            module: 't',
            kind: 'tpl',
            id: 'user:empty',
            body: {'personal': true, 'titleKey': 'person', 'fields': []},
            updatedAt: DateTime.now(),
          ),
        ],
      );
      expect(effective, hasLength(1));
    });

    test('records keep their own, whatever the arrangement', () {
      // A field the form no longer shows is not a value the record loses:
      // the seed's own amount rides along, because hidden is a way of
      // reading a form, never a way of forgetting what it held.
      final arranged = NotebookTemplate.rewrite(
        _visit,
        fields: [
          for (final field in _visit.fields)
            field.key == 'amountRial'
                ? NotebookField(
                    field.key,
                    field.en,
                    field.fa,
                    input: field.input,
                    hidden: true,
                  )
                : field,
        ],
      );
      final saved = arranged.encode(
        {'person': 'Sara', 'amountRial': 200000, 'template': 'test'},
        {'person': 'Sara'},
      );
      expect(saved['amountRial'], 200000);
      expect(saved['template'], 'test');
      // A visible field the person emptied is emptied — hiding and clearing
      // are two different acts, and only the first keeps the old value.
      expect(
        _visit.encode(
          {'person': 'Sara', 'amountRial': 200000},
          {'person': 'Sara'},
        )['amountRial'],
        isNull,
      );
    });
  });

  group('the strip of figures', () {
    test('active, overdue, done and open, from the records themselves', () {
      final now = DateTime(2027, 3, 2);
      final records = [
        _page('a', {
          'template': 'test',
          'person': 'Sara',
          'visitDate': '2027-03-01',
          'status': 'done',
        }),
        _page('b', {
          'template': 'test',
          'person': 'Ali',
          'visitDate': '2027-02-20',
          'nextVisit': '2027-02-25',
        }),
        _page('c', {
          'template': 'test',
          'person': 'Mary',
          'visitDate': '2027-03-10',
        }),
        _page('d', {'template': 'other', 'person': 'Gone'}),
        _page('e', {
          'template': 'test',
          'person': 'Archived',
          'archived': true,
        }),
      ];
      final metrics = notebookSummaryMetrics(_visit, records, now);
      expect(metrics.first.key, 'active');
      expect(metrics.first.value, 3);
      final overdue = metrics.where((metric) => metric.key == 'overdue').single;
      // Ali's visit is a day past; Sara's is finished, so only hers counts.
      expect(overdue.value, 1);
      expect(overdue.alert, isTrue);
      final done = metrics.where((metric) => metric.key == 'done').single;
      expect(done.value, 1);
      expect(done.total, 3);
      expect(metrics.where((metric) => metric.key == 'open'), isEmpty);
    });

    test('an order template states what is still owing', () {
      final now = DateTime(2027, 3, 2);
      final metrics = notebookSummaryMetrics(_order, [
        _page('a', {
          'template': 'order',
          'person': 'Sara',
          'amountRial': 200000,
          'depositRial': 50000,
        }),
        _page('b', {
          'template': 'order',
          'person': 'Ali',
          'amountRial': 100000,
          'depositRial': 100000,
        }),
      ], now);
      final open = metrics.where((metric) => metric.key == 'open').single;
      expect(open.value, 1);
      expect(open.amountRial, BigInt.from(150000));
    });

    test('a hidden due field is not counted as overdue', () {
      final now = DateTime(2027, 3, 2);
      final arranged = NotebookTemplate.rewrite(
        _visit,
        fields: [
          for (final field in _visit.fields)
            field.key == 'nextVisit'
                ? NotebookField(
                    field.key,
                    field.en,
                    field.fa,
                    input: field.input,
                    due: field.due,
                    hidden: true,
                  )
                : field,
        ],
      );
      final metrics = notebookSummaryMetrics(arranged, [
        _page('b', {
          'template': 'test',
          'person': 'Ali',
          'visitDate': '2027-02-20',
          'nextVisit': '2027-02-01',
        }),
      ], now);
      expect(metrics.where((metric) => metric.key == 'overdue'), isEmpty);
    });
  });

  group('the record as one text', () {
    test('in English, on the civil calendar', () {
      final text = notebookSummaryText(
        _visit,
        {
          'person': 'Sara',
          'visitDate': '2027-03-02',
          'readyAt': '10:30',
          'amountRial': 200000,
          'status': 'draft',
          'nextVisit': '2027-04-02',
        },
        persian: false,
        solar: false,
      );
      expect(text.split('\n').first, 'Sara');
      expect(text, contains('Client: Sara'));
      expect(text, contains('Visit date: 2 March 2027'));
      expect(text, contains('Ready by: 10:30'));
      expect(text, contains('Amount: 20,000 toman'));
      expect(text, contains('Stage: Draft'));
      expect(text, contains('Next visit: 2 April 2027'));
    });

    test('in Persian, on the solar calendar, with masked amounts', () {
      final text = notebookSummaryText(
        _visit,
        {
          'person': 'سارا',
          'visitDate': '2027-03-02',
          'amountRial': 200000,
          'status': 'draft',
        },
        persian: true,
        solar: true,
        maskAmounts: true,
      );
      expect(text.split('\n').first, 'سارا');
      expect(text, contains('مشتری: سارا'));
      expect(text, contains('مبلغ: ••••'));
      expect(text, isNot(contains('20,000')));
    });

    test('a hidden field is not shared', () {
      final arranged = NotebookTemplate.rewrite(
        _visit,
        fields: [
          for (final field in _visit.fields)
            field.key == 'amountRial'
                ? NotebookField(
                    field.key,
                    field.en,
                    field.fa,
                    input: field.input,
                    hidden: true,
                  )
                : field,
        ],
      );
      final text = notebookSummaryText(
        arranged,
        {'person': 'Sara', 'amountRial': 200000},
        persian: false,
        solar: false,
      );
      expect(text, isNot(contains('Amount:')));
    });
  });

  group('the timeline view', () {
    test('bands a day, and leaves nothing out', () {
      final rows = [
        _page('a', {
          'template': 'test',
          'person': 'Sara',
          'visitDate': '2027-03-02',
        }),
        _page('b', {
          'template': 'test',
          'person': 'Ali',
          'visitDate': '2027-03-02',
        }),
        _page('c', {
          'template': 'test',
          'person': 'Mary',
          'visitDate': '2027-02-02',
        }),
        _page('d', {'template': 'test', 'person': 'Nobody'}),
      ];
      final bands = notebookGroupedRows(notebookTimelineGroup, _visit, rows);
      expect(bands, hasLength(3));
      expect(bands.first.group!.key, '2027-03-02');
      expect(bands.first.count, 2);
      expect(bands[1].group!.key, '2027-02-02');
      expect(bands[2].count, 1);
      // The undated corner is the last band, not a dropped record.
      expect(bands[2].group, isNull);
      expect(bands[2].rows.single.id, 'd');
      expect(
        bands.expand((band) => band.rows).length,
        rows.length,
        reason: 'a view never drops a record',
      );
      // The journal template — whose title is its date — groups the same.
      final journalBands = notebookGroupedRows(
        notebookTimelineGroup,
        _journal,
        [
          _page('j', {'template': 'gratitude', 'date': '2027-03-02'}),
          _page('k', {'template': 'gratitude'}),
        ],
      );
      expect(journalBands, hasLength(2));
      expect(journalBands.first.rows.single.id, 'j');
      expect(journalBands.last.rows.single.id, 'k');
    });
  });

  group('the screens every notebook module shares', () {
    late NexTestHarness harness;
    setUp(() async {
      harness = await NexTestHarness.create(name: 'nb_screen_');
    });
    tearDown(() => harness.dispose());

    Widget host(Widget child) => MaterialApp(
      locale: const Locale('en'),
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: child,
    );

    testWidgets('the strip, the switcher and the timeline', (tester) async {
      final orders = nexModulesById['orders_projects']!;
      final store = NexModuleStore(harness.services, orders.id);
      await tester.runAsync(() {
        return store.put('page', 'a', {
          'template': 'tailoring',
          'person': 'Ali',
          'measured': '2026-12-08',
          'delivery': '2026-12-01',
          'amountRial': 200000,
          'depositRial': 50000,
        });
      });
      await tester.runAsync(() {
        return store.put('page', 'b', {
          'template': 'tailoring',
          'person': 'Sara',
          'measured': '2026-12-09',
          'amountRial': 100000,
          'depositRial': 100000,
        });
      });
      await tester.pumpWidget(
        host(
          orders.open(
            services: harness.services,
            preferences: harness.preferences,
          ),
        ),
      );
      await settleNotebook(tester);
      await tester.tap(
        find.byKey(const ValueKey('notebook-template-tailoring')),
      );
      await settleNotebook(tester);

      // The strip: one row above the list, stating the same figures the
      // records themselves hold — an open order with a balance, and a
      // delivery gone past.
      expect(find.byKey(const ValueKey('notebook-summary')), findsOneWidget);
      expect(
        find.byKey(const ValueKey('notebook-summary-overdue')),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey('notebook-summary-open')),
        findsOneWidget,
      );
      expect(find.text('15,000 toman'), findsOneWidget);

      // The switcher: list is where it opens, and the timeline keeps every
      // record, banded by its day.
      expect(
        find.byKey(const ValueKey('notebook-view-switcher')),
        findsOneWidget,
      );
      await tester.tap(find.text('Timeline'));
      await settleNotebook(tester);
      expect(find.byKey(const ValueKey('notebook-page-a')), findsOneWidget);
      expect(find.byKey(const ValueKey('notebook-page-b')), findsOneWidget);
      expect(
        find.byKey(const ValueKey('notebook-view-band')),
        findsNWidgets(2),
      );
    });

    testWidgets('the privacy of an amount is one tap, everywhere', (
      tester,
    ) async {
      final orders = nexModulesById['orders_projects']!;
      final store = NexModuleStore(harness.services, orders.id);
      await tester.runAsync(() {
        return store.put('page', 'a', {
          'template': 'tailoring',
          'person': 'Ali',
          'measured': '2026-12-08',
          'amountRial': 200000,
          'depositRial': 50000,
        });
      });
      await tester.pumpWidget(
        host(
          orders.open(
            services: harness.services,
            preferences: harness.preferences,
          ),
        ),
      );
      await settleNotebook(tester);
      await tester.tap(
        find.byKey(const ValueKey('notebook-template-tailoring')),
      );
      await settleNotebook(tester);
      expect(find.text('15,000 toman'), findsOneWidget);

      await tester.tap(find.byKey(const ValueKey('notebook-privacy')));
      await settleNotebook(tester);
      expect(find.text('15,000 toman'), findsNothing);
      // The row's ledger and the strip's open figure hide together.
      expect(find.text('••••'), findsWidgets);

      // The record itself hides with the list: the ledger follows the
      // choice in, and follows it back out.
      await tester.tap(find.byKey(ValueKey('notebook-page-a')));
      await settleNotebook(tester);
      expect(
        find.byKey(const ValueKey('notebook-field-amountRial')),
        findsOneWidget,
      );
      expect(find.text('••••'), findsWidgets);
      await tester.tap(find.byKey(const ValueKey('notebook-privacy')));
      await settleNotebook(tester);
      expect(
        find.byKey(const ValueKey('notebook-field-amountRial')),
        findsOneWidget,
      );
      // No photo thumbnail of any field hides behind the mask: a form
      // without a photo field shows none, whatever its key would be.
      expect(
        find.byWidgetPredicate(
          (widget) =>
              widget.key is ValueKey<String> &&
              (widget.key as ValueKey<String>).value.startsWith(
                'notebook-photo-thumb',
              ),
        ),
        findsNothing,
      );
      expect(find.text('15,000 toman'), findsOneWidget);
      Navigator.of(tester.element(find.byKey(const ValueKey('notebook-save'))))
          .pop();
      await settleNotebook(tester);
    });

    testWidgets('a reminder chosen on a page is part of the page', (
      tester,
    ) async {
      final home = nexModulesById['home_care']!;
      final store = NexModuleStore(harness.services, home.id);
      await tester.pumpWidget(
        host(
          home.open(
            services: harness.services,
            preferences: harness.preferences,
          ),
        ),
      );
      await settleNotebook(tester);
      await tester.tap(find.byKey(const ValueKey('notebook-template-cooking')));
      await settleNotebook(tester);
      await tester.tap(find.byKey(const ValueKey('notebook-new')));
      await settleNotebook(tester);
      await enterNotebook(tester, 'recipe', 'Soup');
      // The reminder section follows the date field; a cooking plan has one.
      expect(find.byKey(const ValueKey('notebook-reminder')), findsOneWidget);
      await settleNotebook(tester);
      await tester.tap(find.text('1 day before'));
      await settleNotebook(tester);
      final save = find.byKey(const ValueKey('notebook-save'));
      await scrollNotebook(tester, save);
      await tester.tap(save);
      await settleNotebook(tester);
      final pages = await tester.runAsync(() => store.list('page'));
      expect(pages, hasLength(1));
      expect(pages!.single.body['remind'], isTrue);
      expect(pages.single.body['reminderLead'], '1d');
    });

    testWidgets('the form a person makes of a template', (tester) async {
      final home = nexModulesById['home_care']!;
      final store = NexModuleStore(harness.services, home.id);
      await tester.pumpWidget(
        host(
          home.open(
            services: harness.services,
            preferences: harness.preferences,
          ),
        ),
      );
      await settleNotebook(tester);
      await tester.tap(
        find.byKey(const ValueKey('notebook-template-housekeeping')),
      );
      await settleNotebook(tester);
      // The tasks table is one the records can live without: hiding it is
      // the arrangement, not the loss of it.
      await tester.tap(find.byKey(const ValueKey('notebook-customize')));
      await settleNotebook(tester);
      await tester.tap(
        find.byKey(const ValueKey('notebook-customize-hide-tasks')),
      );
      await settleNotebook(tester);
      await tester.tap(find.byKey(const ValueKey('notebook-customize-done')));
      await settleNotebook(tester);

      await tester.tap(find.byKey(const ValueKey('notebook-new')));
      await settleNotebook(tester);
      expect(find.byKey(const ValueKey('notebook-field-area')), findsOneWidget);
      expect(find.byKey(const ValueKey('notebook-field-tasks')), findsNothing);
      // A week still arrives on the form, and the record still saves.
      await enterNotebook(tester, 'area', 'Kitchen');
      final save = find.byKey(const ValueKey('notebook-save'));
      await scrollNotebook(tester, save);
      await tester.tap(save);
      await settleNotebook(tester);
      final pages = await tester.runAsync(() => store.list('page'));
      expect(pages, hasLength(1));
      // The value the hidden field would have kept stays untouched: there
      // was never one to keep here, and the record says so.
      expect(pages!.single.body.containsKey('tasks'), isFalse);

      // Arrangements live in the module's own records, like every other
      // thing a person set in order.
      final customs = await tester.runAsync(() => store.list('tpl'));
      expect(customs, hasLength(1));
      expect(customs!.single.id, 'custom:housekeeping');
    });

    testWidgets('a notebook of the person own, from a duplicate', (
      tester,
    ) async {
      final home = nexModulesById['home_care']!;
      final store = NexModuleStore(harness.services, home.id);
      await tester.pumpWidget(
        host(
          home.open(
            services: harness.services,
            preferences: harness.preferences,
          ),
        ),
      );
      await settleNotebook(tester);
      await tester.tap(
        find.byKey(const ValueKey('notebook-template-housekeeping')),
      );
      await settleNotebook(tester);
      await tester.tap(find.byKey(const ValueKey('notebook-customize')));
      await settleNotebook(tester);
      await tester.tap(find.byKey(const ValueKey('notebook-save-personal')));
      await settleNotebook(tester);
      await enterNexText(
        tester,
        find.byKey(const ValueKey('notebook-name-en')),
        'My plan',
      );
      await enterNexText(
        tester,
        find.byKey(const ValueKey('notebook-name-fa')),
        'برنامهٔ من',
      );
      await tester.tap(find.byKey(const ValueKey('notebook-name-save')));
      await settleNotebook(tester);

      // The landing reads the stored list back: the built-in untouched,
      // and the person's own beside it.
      Navigator.of(tester.element(find.byKey(const ValueKey('notebook-new'))))
          .pop();
      await settleNotebook(tester);
      expect(find.text('My plan'), findsOneWidget);
      expect(find.text('Housekeeping planner'), findsOneWidget);
      final customs = await tester.runAsync(() => store.list('tpl'));
      expect(customs, hasLength(1));
      expect(customs!.single.body['personal'], isTrue);
      expect(customs.single.body['name'], 'My plan');
    });
  });
}

// --- fixtures -------------------------------------------------------------

const _visit = NotebookTemplate(
  1,
  'test',
  'Test planner',
  'پلنر آزمایشی',
  titleKey: 'person',
  dateKey: 'visitDate',
  statusKey: 'status',
  finished: ['done'],
  fields: [
    NotebookField('person', 'Client', 'مشتری', input: NotebookInput.person),
    NotebookField(
      'visitDate',
      'Visit date',
      'تاریخ مراجعه',
      input: NotebookInput.date,
    ),
    NotebookField(
      'readyAt',
      'Ready by',
      'ساعت آماده‌بودن',
      input: NotebookInput.time,
    ),
    NotebookField('amountRial', 'Amount', 'مبلغ', input: NotebookInput.money),
    NotebookField(
      'status',
      'Stage',
      'مرحله',
      input: NotebookInput.choice,
      options: [
        NotebookOption('draft', 'Draft', 'پیش‌نویس'),
        NotebookOption('done', 'Done', 'انجام شد'),
      ],
    ),
    NotebookField(
      'nextVisit',
      'Next visit',
      'مراجعهٔ بعد',
      input: NotebookInput.date,
      due: true,
    ),
  ],
);

const _order = NotebookTemplate(
  2,
  'order',
  'Order planner',
  'پلنر سفارش',
  titleKey: 'person',
  orderAmounts: true,
  fields: [
    NotebookField('person', 'Client', 'مشتری', input: NotebookInput.person),
    NotebookField(
      'delivery',
      'Delivery due',
      'موعد تحویل',
      input: NotebookInput.date,
      due: true,
    ),
    NotebookField(
      'items',
      'Items',
      'اقلام',
      input: NotebookInput.rows,
      columns: [
        NotebookField('item', 'Item', 'قلم', required: true),
        NotebookField('priceRial', 'Price', 'قیمت', input: NotebookInput.money),
      ],
    ),
    NotebookField('amountRial', 'Amount', 'مبلغ', input: NotebookInput.money),
    NotebookField(
      'depositRial',
      'Deposit',
      'بیعانه',
      input: NotebookInput.money,
    ),
  ],
);

const _journal = NotebookTemplate(
  3,
  'gratitude',
  'Gratitude journal',
  'پلنر شکرگزاری',
  titleKey: 'date',
  dateKey: 'date',
  fields: [
    NotebookField('date', 'Date', 'تاریخ', input: NotebookInput.date),
    NotebookField('first', 'One thing', 'یک چیز', input: NotebookInput.notes),
  ],
);

const _plain = NotebookTemplate(
  4,
  'plain',
  'Plain planner',
  'پلنر ساده',
  titleKey: 'name',
  fields: [NotebookField('name', 'Name', 'نام')],
);

ModuleRecord _page(String id, Map<String, Object?> body) => ModuleRecord(
  module: 'notebooks',
  kind: 'page',
  id: id,
  body: body,
  updatedAt: DateTime.now(),
);

/// The store as the cheques' own reminder tests hold it: a real store that
/// records what its reminders were asked to do, because that is the only way
/// to see the keys and the words a record's reminders actually produced.
class _AlarmStore extends NexModuleStore {
  _AlarmStore(NexTestHarness harness) : super(harness.services, 'notebooks');

  final armed = <String>[];
  final cleared = <String>[];
  final withdrawn = <String>[];
  List<ModuleRecord> stale = [];
  bool result = true;
  String? source, lastTitle, lastBody;
  DateTime? lastAt;

  @override
  Future<List<ModuleRecord>> list(String kind) async =>
      kind == '__reminder' ? stale : await super.list(kind);

  @override
  Future<bool> setReminder(
    String key, {
    required String sourceKind,
    required String sourceId,
    required DateTime at,
    required String title,
    required String body,
  }) async {
    armed.add(key);
    source = '$sourceKind:$sourceId';
    lastAt = at;
    lastTitle = title;
    lastBody = body;
    return result;
  }

  @override
  Future<void> clearReminder(String key) async {
    cleared.add(key);
  }

  @override
  Future<void> withdrawReminder(String key) async {
    withdrawn.add(key);
  }
}
