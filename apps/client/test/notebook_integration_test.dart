import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nex_client/modules/lent_borrowed/equipment.dart';
import 'package:nex_client/modules/lent_borrowed/loan_model.dart';
import 'package:nex_client/modules/lent_borrowed/loan_people.dart';
import 'package:nex_client/modules/module_api.dart';
import 'package:nex_client/modules/module_registry.dart';
import 'package:nex_client/modules/occasions/occasion_math.dart';
import 'package:nex_client/modules/occasions/occasion_model.dart';
import 'package:nex_client/modules/occasions/occasion_reminders.dart';
import 'package:nex_client/widgets/capture_sheet.dart';
import 'package:nex_client/platform/nex_services.dart';
import 'package:nex_data/nex_data.dart'
    show NexDatabase, SqliteModuleRecordRepository;

import 'support/nex_harness.dart';
import 'support/notebook_test_flows.dart';

void main() {
  late NexTestHarness harness;
  setUp(
    () async =>
        harness = await NexTestHarness.create(name: 'notebook_integration_'),
  );
  tearDown(() => harness.dispose());

  NexModuleStore store(String module) =>
      NexModuleStore(harness.services, module);

  Widget host(Widget child, {String language = 'en'}) => MaterialApp(
    locale: Locale(language),
    localizationsDelegates: AppLocalizations.localizationsDelegates,
    supportedLocales: AppLocalizations.supportedLocales,
    home: child,
  );

  testWidgets('two salon visits share a client and reopen in Jalali history', (
    tester,
  ) async {
    await harness.preferences.setSolarCalendar(true);
    final module = nexModulesById['beauty_services']!;
    await tester.pumpWidget(
      host(
        module.open(
          services: harness.services,
          preferences: harness.preferences,
        ),
        language: 'fa',
      ),
    );
    await settleNotebook(tester);

    for (final (template, spelling) in [
      ('keratin', 'علي'),
      ('facial', 'علی'),
    ]) {
      await tester.tap(find.byKey(ValueKey('notebook-template-$template')));
      await settleNotebook(tester);
      await tester.tap(find.byKey(const ValueKey('notebook-new')));
      await settleNotebook(tester);
      expect(find.byKey(const ValueKey('module-date-solar')), findsOneWidget);
      expect(
        Directionality.of(
          tester.element(find.byKey(const ValueKey('module-date-solar'))),
        ),
        TextDirection.rtl,
      );
      await enterNotebook(tester, 'person', spelling);
      await scrollNotebook(tester, find.byKey(const ValueKey('notebook-save')));
      await tester.tap(find.byKey(const ValueKey('notebook-save')));
      await settleNotebook(tester);
      final list = find.byKey(const ValueKey('notebook-new'));
      Navigator.of(tester.element(list)).pop();
      await settleNotebook(tester);
    }
    final salon = store('beauty_services');
    final visits = await tester.runAsync(() => salon.list('page'));
    final clients = await tester.runAsync(() => salon.list('client'));
    expect(clients, hasLength(1));
    expect(visits, hasLength(2));
    expect(visits!.map((visit) => visit.body['template']).toSet(), {
      'keratin',
      'facial',
    });
    expect(
      visits.map((visit) => notebookMap(visit.body['person'])['id']).toSet(),
      {clients!.single.id},
    );

    // Queued notices can cover History after the two saves. Advance the
    // test clock until the button itself can receive a tap.
    final history = find.byKey(const ValueKey('notebook-client-history'));
    expect(history, findsOneWidget);
    final target = history.hitTestable();
    for (var i = 0; i < 10 && target.evaluate().isEmpty; i++) {
      await tester.pump(const Duration(seconds: 1));
      await tester.pumpAndSettle();
    }
    expect(target, findsOneWidget);
    await tester.tap(target);
    await settleNotebook(tester);
    await tester.tap(find.text('علي'));
    await settleNotebook(tester);
    for (final visit in visits) {
      expect(
        find.byKey(ValueKey('notebook-client-visit-${visit.id}')),
        findsOneWidget,
      );
    }
  });

  testWidgets(
    'equipment UI saves physical loans without affecting currency totals',
    (tester) async {
      final lending = store('lent_borrowed');
      const old = <String, Object?>{
        'direction': 'lent',
        'person': 'Ali',
        'type': 'money',
        'amount': 50000,
        'issued': '2026-12-01',
      };
      await tester.runAsync(() => lending.put('loan', 'old', old));
      await tester.pumpWidget(
        host(
          nexModulesById['lent_borrowed']!.open(
            services: harness.services,
            preferences: harness.preferences,
          ),
        ),
      );
      await settleNotebook(tester);
      await tester.tap(find.byKey(const ValueKey('loans-equipment')));
      await settleNotebook(tester);
      await tester.tap(find.byKey(const ValueKey('notebook-new')));
      await settleNotebook(tester);
      await enterNotebook(tester, 'object', 'Camera');
      await enterNotebook(tester, 'person', 'Ali');
      await enterNotebook(tester, 'outCondition', 'Clean lens');
      await scrollNotebook(tester, find.byKey(const ValueKey('notebook-save')));
      await tester.tap(find.byKey(const ValueKey('notebook-save')));
      await settleNotebook(tester);
      final equipment = await tester.runAsync(() => lending.list('equipment'));
      expect(equipment, hasLength(1));
      expect(equipment!.single.body['outCondition'], 'Clean lens');
      final template = equipmentTemplates.single;
      expect(
        template.validate({...equipment.single.body, 'state': 'returned'}),
        contains('returnedAt'),
      );
      final loans = (await tester.runAsync(() => lending.list('loan')))!
          .map(Loan.fromRecord)
          .toList();
      final returns = (await tester.runAsync(() => lending.list('return')))!
          .map(LoanReturn.fromRecord)
          .toList();
      expect(await tester.runAsync(() => lending.get('loan', 'old')), old);
      expect(LoanSummary.of(loans, returns).money.single.minor, 50000);
      expect(LoanSummary.of(loans, returns).itemsOut, 0);
    },
  );

  test('order rows calculate whole rials and preserve unrecorded amounts', () {
    final module = nexModulesById['orders_projects']! as NotebookShelfModule;
    final order = module.templates.singleWhere(
      (template) => template.number == 26,
    );
    final raw = {
      'number': 'A-1',
      'date': '2026-12-01',
      'items': [
        {'item': 'Prints', 'quantity': '۳', 'priceRial': '۱٬۰۰۰'},
      ],
      'depositRial': '500',
      'payments': [
        {'date': '2026-12-02', 'amountRial': '750'},
      ],
    };
    expect(order.validate(raw), isEmpty);
    expect(notebookOrderAmounts(order.encode({}, raw)), (
      total: BigInt.from(3000),
      balance: BigInt.from(1750),
    ));
    expect(
      notebookOrderAmounts({
        ...raw,
        'items': [
          {'item': 'Prints', 'quantity': '۳'},
        ],
      }),
      (total: null, balance: null),
    );
    expect(
      order.validate({
        ...raw,
        'payments': [
          {'date': '2026-02-30', 'amountRial': '750'},
        ],
      }),
      contains('payments.0.date'),
    );
  });

  test('ordinary backup preserves all notebook kinds, links, IDs and local content', () async {
    final source = <(String, String, String, Map<String, Object?>)>[];
    for (final module in nexModules.whereType<NotebookShelfModule>()) {
      for (final template in module.templates) {
        final raw = {
          for (final field in template.fields)
            field.key: notebookFixture(field),
        };
        final body = template.encode({}, raw);
        if (template.number == 1) {
          const person = {'name': 'Sample', 'id': 'sample'};
          body['person'] = person;
          await ensureNotebookClient(store(module.id), person);
          source.add((module.id, 'client', 'sample', {'person': person}));
        }
        source.add((module.id, 'page', template.key, body));
        await store(module.id).put('page', template.key, body);
      }
    }
    final equipment = equipmentTemplates.single.encode({}, {
      'object': 'Camera',
      'person': 'Ali',
      'checkedOut': '2026-12-01',
      'state': 'returned',
      'returnedAt': '2026-12-03',
      'returnCondition': 'Clean',
    });
    await store('lent_borrowed').put('equipment', 'camera', equipment);
    source.add(('lent_borrowed', 'equipment', 'camera', equipment));
    await harness.db.backup(harness.backupDir, mediaDir: harness.mediaDir);
    final backup = (await harness.services.listBackups()).single;
    await store('beauty_services').delete('page', 'keratin');
    final result = await harness.services.restoreBackup(backup);
    expect(result.error, isNull);
    final restored = NexDatabase.open(harness.dbPath);
    try {
      final records = SqliteModuleRecordRepository(restored);
      for (final (module, kind, id, body) in source) {
        expect(records.get(module, kind, id)?.body, body, reason: id);
      }
    } finally {
      restored.close();
    }
  });

  test(
    'one-time occasions preserve their exact year and invalid days never roll',
    () {
      final original = {
        'title': 'Date',
        'kind': 'other',
        'calendar': 'jalali',
        'month': 12,
        'day': 30,
        'year': 1403,
        'remindDays': 1,
      };
      final one = Occasion.fromBody('one', {...original, 'annual': false});
      final day = nexGregorianDate(1403, 12, 30);
      final tomorrow = DateTime(day.year, day.month, day.day + 1);
      expect(upcomingDays(one, DateTime(2020), 4).single.date, day);
      expect(upcomingDays(one, tomorrow, 4), isEmpty);
      expect(displayedOccasionDay(one, tomorrow)?.date, day);
      expect(occasionAlarms(one, tomorrow), isEmpty);
      expect(Occasion.fromBody('old', original).annual, isTrue);
      final invalid = Occasion.fromBody('invalid', {
        ...original,
        'annual': false,
        'year': 1404,
      });
      expect(upcomingDays(invalid, DateTime(2020), 4), isEmpty);
    },
  );

  testWidgets('daily plan stays in the regular checklist capture and saves', (
    tester,
  ) async {
    await tester.pumpWidget(
      host(
        Builder(
          builder: (context) => Scaffold(
            body: TextButton(
              onPressed: () => nexShowSheet<void>(
                context: context,
                builder: (_) => CaptureSheet(
                  initialKind: CaptureKind.checklist,
                  services: harness.services,
                  preferences: harness.preferences,
                  onCamera: () {},
                  onGallery: () {},
                  onFile: () {},
                ),
              ),
              child: const Text('Open capture'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Open capture'));
    await settleNotebook(tester);
    await tester.tap(find.byKey(const ValueKey('capture-daily-plan')));
    await settleNotebook(tester);
    final capture = find.byType(CaptureSheet);
    final editor = find
        .descendant(of: capture, matching: find.byType(NexTextField))
        .first;
    expect(
      tester.widget<NexTextField>(editor).controller.text,
      contains('Untimed task'),
    );
    await tester.binding.handlePopRoute();
    await settleNotebook(tester);
    final notes = await tester.runAsync(() => harness.db.timeline(limit: 20));
    expect(notes!.single.type.name, 'checklist');
    expect(notes.single.content, contains('End-of-day review'));
  });
}
