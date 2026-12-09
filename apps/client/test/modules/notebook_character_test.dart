import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nex_client/modules/beauty_services/module.dart';
import 'package:nex_client/modules/module_api.dart';
import 'package:nex_client/widgets/notebooks/notebook_screen.dart';

import '../support/nex_harness.dart';
import '../support/notebook_test_flows.dart' show settleNotebook;

ModuleRecord _record(String id, Map<String, Object?> body, {DateTime? at}) =>
    ModuleRecord(
      module: 'beauty_services',
      id: id,
      kind: 'page',
      body: body,
      updatedAt: at ?? DateTime(2026, 1, 1),
    );

void main() {
  const template = NotebookTemplate(
    0,
    'appointments',
    'Appointments',
    'نوبت‌ها',
    titleKey: 'person',
    dateKey: 'date',
    fields: [
      NotebookField('person', 'Person', 'شخص', input: NotebookInput.person),
      NotebookField('date', 'Date', 'تاریخ', input: NotebookInput.date),
      NotebookField('goal', 'Goal', 'هدف', input: NotebookInput.notes),
      NotebookField('totalRial', 'Total', 'مجموع', input: NotebookInput.money),
      NotebookField(
        'depositRial',
        'Deposit',
        'پیش‌پرداخت',
        input: NotebookInput.money,
      ),
      NotebookField(
        'payments',
        'Payments',
        'پرداخت‌ها',
        input: NotebookInput.rows,
        columns: [
          NotebookField(
            'amountRial',
            'Amount',
            'مبلغ',
            input: NotebookInput.money,
          ),
        ],
      ),
    ],
  );

  test('a solar week begins on Saturday and a civil week on Monday', () {
    final wednesday = DateTime(2026, 1, 7);
    expect(notebookWeekStart(wednesday, solar: true), DateTime(2026, 1, 3));
    expect(notebookWeekStart(wednesday, solar: false), DateTime(2026, 1, 5));
    expect(
      notebookWeekStart(DateTime(2026, 1, 3), solar: true),
      DateTime(2026, 1, 3),
    );
  });

  test('sessions are numbered oldest first, by date rather than edit time', () {
    final pages = [
      _record('c', {
        'template': 'appointments',
        'person': 'Sara',
        'date': '2026-03-01',
      }, at: DateTime(2026, 4, 1)),
      _record('a', {
        'template': 'appointments',
        'person': 'Sara',
        'date': '2026-01-01',
      }, at: DateTime(2026, 4, 9)),
      _record('b', {
        'template': 'appointments',
        'person': 'Sara',
        'date': '2026-02-01',
      }),
      _record('other', {
        'template': 'appointments',
        'person': 'Reza',
        'date': '2026-01-15',
      }),
      _record('gone', {
        'template': 'appointments',
        'person': 'Sara',
        'date': '2026-01-05',
        'archived': true,
      }),
      _record('elsewhere', {
        'template': 'study',
        'person': 'Sara',
        'date': '2026-01-02',
      }),
    ];
    final numbers = notebookSessionNumbers(pages, template);
    expect(numbers['a'], 1);
    expect(numbers['b'], 2);
    expect(numbers['c'], 3);
    expect(numbers['other'], 1);
    expect(numbers.containsKey('gone'), isFalse);
    expect(numbers.containsKey('elsewhere'), isFalse);
  });

  test('previous session stays in the same course and respects the day', () {
    ModuleRecord session(String id, String person, String date) => _record(id, {
      'template': 'appointments',
      'person': person,
      'date': date,
    });
    final first = session('a', 'Sara', '2026-01-01');
    final sameDay = session('b', 'Sara', '2026-01-03');
    final current = session('c', 'Sara', '2026-01-03');
    final laterOnSameDay = session('d', 'Sara', '2026-01-03');
    final other = session('e', 'Reza', '2026-01-03');
    final pages = [first, sameDay, current, laterOnSameDay, other];
    expect(
      notebookPreviousSession(template, current, pages, body: current.body)?.id,
      'b',
    );
    expect(
      notebookPreviousSession(template, other, pages, body: other.body),
      isNull,
    );
    expect(
      notebookPreviousSession(
        template,
        current,
        pages,
        body: {...current.body, 'date': '2026-01-02'},
      )?.id,
      'a',
    );
  });

  test('journal date stamp uses the selected calendar', () {
    final day = DateTime(2026, 12, 5);
    expect(notebookDayStamp(day, solar: true), (day: 14, month: 9, year: 1405));
    expect(notebookDayStamp(day, solar: false), (
      day: 5,
      month: 12,
      year: 2026,
    ));
  });

  test('one client is one person across spellings and keeps their history', () {
    final pages = [
      _record('a', {
        'template': 'appointments',
        'person': {'id': 'sara', 'name': 'Sara'},
        'date': '2026-01-01',
      }),
      _record('b', {
        'template': 'appointments',
        'person': 'Sara  ',
        'date': '2026-02-01',
      }),
      _record('c', {
        'template': 'appointments',
        'person': 'Reza',
        'date': '2026-02-02',
      }),
      _record('gone', {
        'template': 'appointments',
        'person': 'Sara',
        'date': '2026-03-01',
        'archived': true,
      }),
    ];
    final history = notebookVisitsByClient(pages, dateKey: 'date');
    expect(history['sara']?.map((record) => record.id), ['b', 'a']);
    expect(history['reza']?.map((record) => record.id), ['c']);
    expect(
      history.values.expand((visits) => visits).map((record) => record.id),
      isNot(contains('gone')),
    );
  });

  testWidgets('a cancelled visit is not counted as an earlier visit', (
    tester,
  ) async {
    late BuildContext context;
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Builder(
          builder: (builderContext) {
            context = builderContext;
            return const SizedBox();
          },
        ),
      ),
    );
    final record = _record('current', {
      'template': 'appointments',
      'person': 'Sara',
      'date': '2026-01-10',
    });
    final siblings = [
      record,
      _record('earlier', {
        'template': 'appointments',
        'person': 'Sara',
        'date': '2026-01-01',
      }),
      _record('cancelled', {
        'template': 'appointments',
        'person': 'Sara',
        'date': '2026-01-02',
        'status': 'cancelled',
      }),
      _record('noShow', {
        'template': 'appointments',
        'person': 'Sara',
        'date': '2026-01-03',
        'status': 'no_show',
      }),
    ];
    final note = notebookRowNote(
      context,
      NotebookFamily.beauty,
      template,
      record,
      siblings,
    );
    expect(
      note?.text,
      notebookScreenStrings(context, 'earlierVisits', {'n': 1}),
    );
  });

  test('a gratitude page leads with the first thing, not its notes', () {
    const gratitude = NotebookTemplate(
      21,
      'gratitude',
      'Gratitude',
      'شکرگزاری',
      titleKey: 'date',
      dateKey: 'date',
      fields: [
        NotebookField('date', 'Date', 'تاریخ', input: NotebookInput.date),
        NotebookField('first', 'First', 'اول', input: NotebookInput.notes),
        NotebookField('notes', 'Notes', 'یادداشت', input: NotebookInput.notes),
      ],
    );
    expect(
      notebookRecordEcho(gratitude, {
        'first': 'My family',
        'notes': 'A long note',
      }),
      'My family',
    );
  });

  test('a cancelled visit asks for no next appointment', () {
    const template = NotebookTemplate(
      1,
      'keratin',
      'Keratin',
      'کراتین',
      titleKey: 'person',
      dateKey: 'visitDate',
      fields: [
        NotebookField('person', 'Client', 'مشتری', input: NotebookInput.person),
        NotebookField(
          'visitDate',
          'Visit date',
          'تاریخ مراجعه',
          input: NotebookInput.date,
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
    final records = [
      _record('cancelled', {
        'template': 'keratin',
        'person': 'Sara',
        'visitDate': '2026-01-01',
        'nextVisit': '2026-02-01',
        'status': 'cancelled',
      }),
      _record('open', {
        'template': 'keratin',
        'person': 'Reza',
        'visitDate': '2026-01-02',
        'nextVisit': '2026-02-02',
      }),
    ];
    final dues = notebookDues(
      records,
      [template],
      DateTime(2026, 1, 1),
      DateTime(2026, 3, 1),
    );
    expect(dues.map((due) => due.recordId), ['open']);
  });

  test('an order reads total, paid and balance from the same sums', () {
    final reading = notebookMoneyReading({
      'totalRial': 1000000,
      'depositRial': 200000,
      'payments': [
        {'amountRial': 300000},
      ],
    });
    expect(reading.total, BigInt.from(1000000));
    expect(reading.paid, BigInt.from(500000));
    expect(reading.balance, BigInt.from(500000));
    expect(
      notebookMoneyReading({'totalRial': 900000, 'payments': []}).balance,
      isNull,
    );
  });

  test('an excerpt keeps whole words and survives mixed direction text', () {
    expect(notebookExcerpt('  کوتاه\nبا   فاصله  '), 'کوتاه با فاصله');
    final long = notebookExcerpt(
      'یک جملهٔ فارسی با واژه‌های روشن و انگلیسی mixed text و ادامه',
      max: 24,
    );
    expect(long.endsWith('…'), isTrue);
    expect(long.length <= 25, isTrue);
  });

  testWidgets('a returning client is recognizable on the record itself', (
    tester,
  ) async {
    final harness = await NexTestHarness.create(name: 'notebook_character_');
    addTearDown(harness.dispose);
    const module = BeautyServicesModule();
    await harness.preferences.setModuleOn(module.id, true);
    final store = NexModuleStore(harness.services, module.id);
    final first = module.templates.first;
    await store.put('client', 'sara', {
      'person': {'id': 'sara', 'name': 'Sara'},
    });
    await store.put('page', 'visit-1', {
      'template': first.key,
      'person': {'id': 'sara', 'name': 'Sara'},
      'visitDate': '2026-01-10',
      'service': 'Trim',
      'result': 'Shorter, easy to style',
    });
    await store.put('page', 'visit-2', {
      'template': first.key,
      'person': {'id': 'sara', 'name': 'Sara'},
      'visitDate': '2026-02-10',
      'service': 'Colour',
    });
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: module.screen(store),
      ),
    );
    await settleNotebook(tester);
    await tester.tap(find.byKey(ValueKey('notebook-template-${first.key}')));
    await settleNotebook(tester);
    await tester.tap(find.byKey(const ValueKey('notebook-page-visit-2')));
    await settleNotebook(tester);
    expect(find.byKey(const ValueKey('notebook-recap-beauty')), findsOneWidget);
    expect(find.textContaining('Returning client'), findsOneWidget);
    expect(find.textContaining('Trim'), findsOneWidget);
    expect(find.textContaining('Shorter, easy to style'), findsOneWidget);
    expect(find.byKey(const ValueKey('notebook-record-head')), findsOneWidget);
    expect(find.text('Edit visit'), findsOneWidget);
  });
}
