import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nex_client/modules/beauty_services/module.dart';
import 'package:nex_client/modules/module_api.dart';

import '../../support/nex_harness.dart';
import '../../support/notebook_test_flows.dart'
    show enterNotebook, settleNotebook;
import '../../support/text_input.dart';

/// The shared-client work scoped to Beauty services in 2.9.14: the picker
/// searches every spelling of a name, and the visit history reads in visit
/// order with a count and a last visit, whoever was edited last.
void main() {
  late NexTestHarness harness;
  late _DraftReadStore store;

  setUp(() async {
    harness = await NexTestHarness.create(name: 'beauty_clients_');
    await harness.preferences.setModuleOn('beauty_services', true);
    store = _DraftReadStore(harness);
  });
  tearDown(() => harness.dispose());

  Widget host(Widget child, {String language = 'en'}) => MaterialApp(
    locale: Locale(language),
    localizationsDelegates: AppLocalizations.localizationsDelegates,
    supportedLocales: AppLocalizations.supportedLocales,
    home: child,
  );

  Future<void> putVisit(
    String id,
    String template,
    String name,
    String visitDate,
  ) async {
    // What a saved page looks like: the editor canonicalizes the person and
    // registers the client, so a seeded page must do the same.
    final clientId = notebookClientId(name);
    await store.put('client', clientId, {
      'person': {'id': clientId, 'name': name},
    });
    await store.put('page', id, {
      'template': template,
      'person': {'id': clientId, 'name': name},
      'visitDate': visitDate,
    });
  }

  Finder key(String value) => find.byKey(ValueKey(value));

  Future<void> tap(WidgetTester tester, String value) async {
    await tester.tap(key(value).hitTestable());
    await settleNotebook(tester);
  }

  testWidgets('the row keeps completed visits and shows the earliest booking', (
    tester,
  ) async {
    final now = DateTime.now();
    final past = DateTime(now.year, now.month, now.day - 3);
    final next = DateTime(now.year, now.month, now.day + 10);
    final later = DateTime(now.year, now.month, now.day + 20);
    await putVisit('past', 'keratin', 'Sara', notebookDateText(past));
    await putVisit('later', 'keratin', 'Sara', notebookDateText(later));
    await putVisit('next', 'keratin', 'Sara', notebookDateText(next));
    await tester.pumpWidget(host(const BeautyServicesModule().screen(store)));
    await settleNotebook(tester);
    await tester.tap(find.byKey(const ValueKey('notebook-client-history')));
    await settleNotebook(tester);
    final tile = find.byKey(const ValueKey('notebook-client-tile-sara'));
    final context = tester.element(tile);
    expect(
      find.textContaining(
        '1 records · latest ${nexModuleDateLabel(context, past)}',
      ),
      findsOneWidget,
    );
    expect(
      find.text('Next appointment ${nexModuleDateLabel(context, next)}'),
      findsOneWidget,
    );
    expect(
      find.text('Next appointment ${nexModuleDateLabel(context, later)}'),
      findsNothing,
    );
  });

  testWidgets(
    'cancelled and missed visits stay visible without visit numbers',
    (tester) async {
      final today = DateTime.now();
      final latest = DateTime(today.year, today.month, today.day - 2);
      final cancelled = DateTime(today.year, today.month, today.day - 1);
      for (final (id, daysAgo) in [
        ('first', 7),
        ('missed', 5),
        ('latest', 2),
        ('cancelled', 1),
      ]) {
        final day = DateTime(today.year, today.month, today.day - daysAgo);
        await putVisit(id, 'keratin', 'Sara', notebookDateText(day));
      }
      for (final (id, status) in [
        ('cancelled', 'cancelled'),
        ('missed', 'no_show'),
      ]) {
        await store.put('page', id, {
          ...(await store.get('page', id))!,
          'status': status,
        });
      }
      await tester.pumpWidget(host(const BeautyServicesModule().screen(store)));
      await settleNotebook(tester);
      final tile = find.byKey(const ValueKey('notebook-template-keratin'));
      final context = tester.element(tile);
      final subtitle = tester.widget<NexShelfTile>(tile).subtitle;
      expect(
        subtitle,
        endsWith('latest ${nexModuleDateLabel(context, latest)}'),
      );
      expect(subtitle, isNot(contains(nexModuleDateLabel(context, cancelled))));

      await tap(tester, 'notebook-client-history');
      expect(find.textContaining('2 records · latest'), findsOneWidget);
      await tap(tester, 'notebook-client-tile-sara');
      for (final (id, number) in [('first', '1'), ('latest', '2')]) {
        expect(
          find.descendant(
            of: key('notebook-client-visit-$id'),
            matching: find.text(number),
          ),
          findsOneWidget,
        );
      }
      for (final id in ['cancelled', 'missed']) {
        expect(
          find.descendant(
            of: key('notebook-client-visit-$id'),
            matching: find.byIcon(Icons.event_busy_outlined),
          ),
          findsOneWidget,
        );
      }
    },
  );

  testWidgets('the client picker searches and picks a name', (tester) async {
    await putVisit('v1', 'keratin', 'Sara', '2026-11-01');
    await putVisit('v2', 'facial', 'Maryam', '2026-11-20');
    await tester.pumpWidget(host(const BeautyServicesModule().screen(store)));
    await settleNotebook(tester);
    await tester.tap(find.byKey(const ValueKey('notebook-template-keratin')));
    await settleNotebook(tester);
    await tester.tap(find.byKey(const ValueKey('notebook-new')));
    await settleNotebook(tester);
    await tester.tap(find.text('Choose an existing client'));
    await settleNotebook(tester);
    expect(find.text('Sara'), findsOneWidget);
    expect(find.text('Maryam'), findsOneWidget);
    await enterNexText(
      tester,
      find.byKey(const ValueKey('notebook-client-search')),
      'mar',
    );
    await settleNotebook(tester);
    expect(find.text('Sara'), findsNothing);
    expect(find.text('Maryam'), findsOneWidget);
    await tester.tap(find.text('Maryam'));
    await settleNotebook(tester);
    final personField = find.byKey(const ValueKey('notebook-field-person'));
    final controller = (tester.widget(
      find.descendant(of: personField, matching: nexInputs()).first,
    ) as TextField).controller!;
    expect(controller.text, 'Maryam');
  });

  Future<void> openKeratin(WidgetTester tester) async {
    await tester.pumpWidget(host(const BeautyServicesModule().screen(store)));
    await settleNotebook(tester);
    await tap(tester, 'notebook-template-keratin');
  }

  String clientName(WidgetTester tester) => nexInputController(
    tester,
    find
        .descendant(of: key('notebook-field-person'), matching: nexInputs())
        .first,
  ).text;

  testWidgets('visit draft read failure blocks editing until retry', (
    tester,
  ) async {
    await putVisit('v1', 'keratin', 'Sara', '2026-11-01');
    final original = (await store.get('page', 'v1'))!;
    final draft = {
      'base': jsonEncode(original),
      'fields': {'person': 'Unsaved name'},
    };
    await store.put('draft', 'page:v1', draft);
    store.failDraft = 'page:v1';
    await openKeratin(tester);
    await tap(tester, 'notebook-page-v1');
    expect(key('notebook-field-person'), findsNothing);
    expect(key('notebook-save'), findsNothing);
    expect(await store.get('draft', 'page:v1'), draft);
    await tester.tap(find.text('Retry'));
    await settleNotebook(tester);
    expect(clientName(tester), 'Unsaved name');
  });

  testWidgets('an archived visit keeps its pending edit draft', (tester) async {
    await putVisit('v1', 'keratin', 'Sara', '2026-11-01');
    await openKeratin(tester);
    await tap(tester, 'notebook-page-v1');
    await enterNotebook(tester, 'person', 'Unsaved name');
    await tap(tester, 'notebook-archive');
    expect((await store.get('page', 'v1'))!['archived'], isTrue);
    expect(notebookText((await store.get('page', 'v1'))!['person']), 'Sara');
    await tap(tester, 'notebook-archive-filter');
    await tap(tester, 'notebook-page-v1');
    expect(clientName(tester), 'Unsaved name');
  });

  testWidgets('selected and copied visits keep the restored client ID', (
    tester,
  ) async {
    const legacy = {'id': 'legacy-42', 'name': 'Sara', 'phone': '555'};
    await store.put('client', 'legacy-42', {'person': legacy});
    await store.put('client', 'sara', {
      'person': {'id': 'sara', 'name': 'Sara'},
    });
    await store.put('page', 'v1', {
      'template': 'keratin',
      'person': legacy,
      'visitDate': '2026-11-01',
    });
    await openKeratin(tester);
    await tap(tester, 'notebook-new');
    await tester.tap(find.text('Choose an existing client'));
    await settleNotebook(tester);
    await tap(tester, 'notebook-client-pick-legacy-42');
    await tester.pageBack();
    await settleNotebook(tester);
    await tap(tester, 'notebook-new');
    expect(clientName(tester), 'Sara');
    await tap(tester, 'notebook-save');
    await tap(tester, 'notebook-page-v1');
    expect(find.text('Start a new visit with these details'), findsOneWidget);
    await tap(tester, 'notebook-copy-visit');
    expect(clientName(tester), 'Sara');
    await tap(tester, 'notebook-save');
    expect(await store.list('client'), hasLength(2));
    final pages = await store.list('page');
    expect(pages, hasLength(3));
    expect(pages.map((page) => page.body['person']), everyElement(legacy));
  });

  testWidgets('history reads in visit order with a count and last visit', (
    tester,
  ) async {
    await putVisit('v1', 'keratin', 'Sara', '2026-10-05');
    await putVisit('v2', 'facial', 'Sara', '2026-11-20');
    await putVisit('v3', 'nails', 'Maryam', '2026-11-25');
    // Editing the oldest page last must not float it to the top.
    await putVisit('v1', 'keratin', 'Sara', '2026-10-05');

    await tester.pumpWidget(host(const BeautyServicesModule().screen(store)));
    await settleNotebook(tester);
    await tester.tap(find.byKey(const ValueKey('notebook-client-history')));
    await settleNotebook(tester);

    final maryam = find.byKey(
      ValueKey('notebook-client-tile-${notebookClientId('Maryam')}'),
    );
    final sara = find.byKey(
      ValueKey('notebook-client-tile-${notebookClientId('Sara')}'),
    );
    expect(maryam, findsOneWidget);
    expect(sara, findsOneWidget);
    // The most recently seen client leads the list.
    expect(tester.getTopLeft(maryam).dy, lessThan(tester.getTopLeft(sara).dy));
    expect(
      find.descendant(of: sara, matching: find.textContaining('2 records')),
      findsOneWidget,
    );

    await tester.tap(sara);
    await settleNotebook(tester);
    final first = find.byKey(const ValueKey('notebook-client-visit-v2'));
    final second = find.byKey(const ValueKey('notebook-client-visit-v1'));
    expect(
      tester.getTopLeft(first).dy,
      lessThan(tester.getTopLeft(second).dy),
      reason: 'the newest visit reads first',
    );
  });

  testWidgets('a previous visit seeds an editable and distinct visit', (
    tester,
  ) async {
    await putVisit('prior', 'hair_color', 'Sara', '2020-04-03');
    final original = {
      ...(await store.get('page', 'prior'))!,
      'archived': true,
      'photo': 'old photo',
      'receipt': 'old receipt',
      'amountRial': 750000,
      'reminder': true,
      'nextVisit': '2020-05-03',
      'result': 'old result',
      'formula': [
        {
          'area': 'Roots',
          'brandCode': '7.1',
          'ratio': '1:2',
          'minutes': 25,
          'photo': 'old nested photo',
        },
      ],
    };
    await store.put('page', 'prior', original);
    await tester.pumpWidget(host(const BeautyServicesModule().screen(store)));
    await settleNotebook(tester);
    await tester.tap(
      find.byKey(const ValueKey('notebook-template-hair_color')),
    );
    await settleNotebook(tester);
    await tester.tap(find.byKey(const ValueKey('notebook-archive-filter')));
    await settleNotebook(tester);
    await tester.tap(find.byKey(const ValueKey('notebook-page-prior')));
    await settleNotebook(tester);
    await tester.tap(find.byKey(const ValueKey('notebook-copy-visit')));
    await settleNotebook(tester);

    expect(await store.list('page'), hasLength(1));
    expect(await store.get('page', 'prior'), original);
    final shade = find.byKey(
      const ValueKey('notebook-field-formula.0.brandCode'),
    );
    await tester.scrollUntilVisible(
      shade,
      220,
      scrollable: find
          .descendant(
            of: find.byKey(const ValueKey('notebook-editor-scroll')),
            matching: find.byType(Scrollable),
          )
          .first,
    );
    expect(nexInputController(tester, shade).text, '7.1');
    await enterNexText(tester, shade, '7.2');
    await tester.tap(find.byKey(const ValueKey('notebook-save')).hitTestable());
    await settleNotebook(tester);

    final pages = await store.list('page');
    expect(pages, hasLength(2));
    final copy = pages.singleWhere((page) => page.id != 'prior').body;
    expect(copy['template'], 'hair_color');
    expect(copy['person'], original['person']);
    expect(copy['visitDate'], isNot(original['visitDate']));
    expect(copy['formula'], [
      {'area': 'Roots', 'brandCode': '7.2', 'ratio': '1:2', 'minutes': 25},
    ]);
    for (final field in [
      'archived',
      'photo',
      'receipt',
      'amountRial',
      'reminder',
      'nextVisit',
      'result',
    ]) {
      expect(copy.containsKey(field), isFalse, reason: field);
    }
    expect(await store.get('page', 'prior'), original);
    expect(await store.list('client'), hasLength(1));
  });

  group('client history fixes (2.9.14)', () {
    Future<void> putVisit(
      String id,
      String template,
      String name,
      String visitDate, {
      String? service,
    }) async {
      final clientId = notebookClientId(name);
      await store.put('client', clientId, {
        'person': {'id': clientId, 'name': name},
      });
      await store.put('page', id, {
        'template': template,
        'person': {'id': clientId, 'name': name},
        'visitDate': visitDate,
        'service': ?service,
      });
    }

    Future<void> openPages(WidgetTester tester, String template) async {
      await tester.pumpWidget(host(const BeautyServicesModule().screen(store)));
      await settleNotebook(tester);
      await tester.tap(find.byKey(ValueKey('notebook-template-$template')));
      await settleNotebook(tester);
    }

    /// The recap's own lines, so a test reads what the record recalls without
    /// depending on where a name sits in the widget tree.
    String recapText(WidgetTester tester) => tester
        .widgetList<Text>(
          find.descendant(
            of: find.byKey(const ValueKey('notebook-recap-beauty')),
            matching: find.byType(Text),
          ),
        )
        .map((text) => text.data ?? '')
        .join('\n');

    Future<void> openHistory(
      WidgetTester tester, {
      String language = 'en',
    }) async {
      await tester.pumpWidget(
        host(const BeautyServicesModule().screen(store), language: language),
      );
      await settleNotebook(tester);
      await tester.tap(find.byKey(const ValueKey('notebook-client-history')));
      await settleNotebook(tester);
    }

    testWidgets('an appointment booked ahead is not a completed visit', (
      tester,
    ) async {
      await putVisit('past', 'nails', 'Sara', '2026-11-01');
      await putVisit('booked', 'nails', 'Sara', '2100-01-01');
      await putVisit('cancelled', 'nails', 'Sara', '2100-01-03');
      final cancelled = (await store.get('page', 'cancelled'))!;
      await store.put('page', 'cancelled', {
        ...cancelled,
        'status': 'cancelled',
      });
      await openHistory(tester);
      final sara = find.byKey(
        ValueKey('notebook-client-tile-${notebookClientId('Sara')}'),
      );
      // The count says one visit; the appointment is named as what it is.
      expect(
        find.descendant(of: sara, matching: find.textContaining('1 record')),
        findsOneWidget,
      );
      await tester.tap(sara);
      await settleNotebook(tester);
      expect(
        find.descendant(
          of: sara,
          matching: find.byKey(const ValueKey('notebook-client-visit-past')),
        ),
        findsOneWidget,
      );
      expect(find.text('Upcoming appointments'), findsOneWidget);
      final cancelledRow = find.byKey(
        const ValueKey('notebook-client-visit-cancelled'),
      );
      expect(
        find.descendant(
          of: cancelledRow,
          matching: find.textContaining('Cancelled'),
        ),
        findsOneWidget,
      );
      expect(
        tester.getTopLeft(cancelledRow).dy,
        lessThan(tester.getTopLeft(find.text('Upcoming appointments')).dy),
      );
      expect(
        find.byKey(const ValueKey('notebook-client-visit-booked')),
        findsOneWidget,
      );
    });

    testWidgets('a visit saved before the shared list still finds its client', (
      tester,
    ) async {
      await store.put('client', 'sara', {
        'person': {'id': 'sara', 'name': 'Sara'},
      });
      await store.put('page', 'legacy', {
        'template': 'nails',
        'person': 'Sara',
        'visitDate': '2026-11-01',
      });
      await openHistory(tester);
      final sara = find.byKey(
        ValueKey('notebook-client-tile-${notebookClientId('Sara')}'),
      );
      expect(sara, findsOneWidget);
      await tester.tap(sara);
      await settleNotebook(tester);
      expect(
        find.byKey(const ValueKey('notebook-client-visit-legacy')),
        findsOneWidget,
      );
    });

    testWidgets('two clients with one name keep their own visits', (
      tester,
    ) async {
      await store.put('client', 'sara-a', {
        'person': {'id': 'sara-a', 'name': 'Sara'},
      });
      await store.put('client', 'sara-b', {
        'person': {'id': 'sara-b', 'name': 'Sara'},
      });
      await store.put('page', 'linked', {
        'template': 'nails',
        'person': {'id': 'sara-b', 'name': 'Sara'},
        'visitDate': '2026-11-02',
      });
      await store.put('page', 'legacy', {
        'template': 'nails',
        'person': 'Sara',
        'visitDate': '2026-11-01',
      });
      await openHistory(tester);
      final a = find.byKey(const ValueKey('notebook-client-tile-sara-a'));
      final b = find.byKey(const ValueKey('notebook-client-tile-sara-b'));
      expect(a, findsOneWidget);
      expect(b, findsOneWidget);

      await tester.tap(b);
      await settleNotebook(tester);
      expect(
        find.byKey(const ValueKey('notebook-client-visit-linked')),
        findsOneWidget,
      );
      // A name shared by two customers is not evidence for either one.
      expect(
        find.byKey(const ValueKey('notebook-client-visit-legacy')),
        findsNothing,
      );
      await tester.tap(find.descendant(of: b, matching: find.text('Sara')));
      await settleNotebook(tester);

      await tester.tap(a);
      await settleNotebook(tester);
      expect(
        find.byKey(const ValueKey('notebook-client-visit-linked')),
        findsNothing,
      );
      expect(
        find.byKey(const ValueKey('notebook-client-visit-legacy')),
        findsNothing,
      );
    });

    testWidgets('a namesake is not a returning client on the row', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(800, 2000);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await store.put('client', 'sara-a', {
        'person': {'id': 'sara-a', 'name': 'Sara'},
      });
      await store.put('client', 'sara-b', {
        'person': {'id': 'sara-b', 'name': 'Sara'},
      });
      await store.put('page', 'a-visit', {
        'template': 'nails',
        'person': {'id': 'sara-a', 'name': 'Sara'},
        'visitDate': '2026-11-01',
      });
      await store.put('page', 'b-old', {
        'template': 'nails',
        'person': {'id': 'sara-b', 'name': 'Sara'},
        'visitDate': '2026-10-01',
      });
      await store.put('page', 'b-visit', {
        'template': 'nails',
        'person': {'id': 'sara-b', 'name': 'Sara'},
        'visitDate': '2026-11-02',
      });
      // A visit from before the shared list: its name alone matches both
      // customers, so it is evidence about neither.
      await store.put('page', 'legacy', {
        'template': 'nails',
        'person': 'Sara',
        'visitDate': '2026-11-03',
      });
      await openPages(tester, 'nails');

      String note(String id) =>
          tester.widget<Text>(find.byKey(ValueKey('notebook-note-$id'))).data!;
      // Her own earlier visit is counted; her namesake's and the ambiguous
      // name-only visit are not.
      expect(note('b-visit'), contains('1 earlier visits'));
      expect(note('b-old'), contains('First visit'));
      expect(note('a-visit'), contains('First visit'));
      expect(note('legacy'), contains('First visit'));
    });

    testWidgets('a namesake is not in a returning client’s recap', (
      tester,
    ) async {
      await store.put('client', 'sara-a', {
        'person': {'id': 'sara-a', 'name': 'Sara'},
      });
      await store.put('client', 'sara-b', {
        'person': {'id': 'sara-b', 'name': 'Sara'},
      });
      await store.put('page', 'a-visit', {
        'template': 'nails',
        'person': {'id': 'sara-a', 'name': 'Sara'},
        'visitDate': '2026-11-01',
        'service': 'Hydra',
      });
      await store.put('page', 'b-old', {
        'template': 'nails',
        'person': {'id': 'sara-b', 'name': 'Sara'},
        'visitDate': '2026-10-01',
        'service': 'Trim',
      });
      await store.put('page', 'b-visit', {
        'template': 'nails',
        'person': {'id': 'sara-b', 'name': 'Sara'},
        'visitDate': '2026-11-02',
        'service': 'Colour',
      });
      await openPages(tester, 'nails');
      await tap(tester, 'notebook-page-b-visit');

      // The recap recalls her own earlier visit and nothing of her namesake's.
      final recap = recapText(tester);
      expect(recap, contains('Returning client'));
      expect(recap, contains('Trim'));
      expect(recap, isNot(contains('Hydra')));
    });

    testWidgets(
      'an ambiguous legacy visit is not recalled for either namesake',
      (tester) async {
        await store.put('client', 'sara-a', {
          'person': {'id': 'sara-a', 'name': 'Sara'},
        });
        await store.put('client', 'sara-b', {
          'person': {'id': 'sara-b', 'name': 'Sara'},
        });
        await store.put('page', 'legacy', {
          'template': 'nails',
          'person': 'Sara',
          'visitDate': '2026-09-01',
          'service': 'Old',
        });
        await store.put('page', 'a-visit', {
          'template': 'nails',
          'person': {'id': 'sara-a', 'name': 'Sara'},
          'visitDate': '2026-11-01',
        });
        await store.put('page', 'b-visit', {
          'template': 'nails',
          'person': {'id': 'sara-b', 'name': 'Sara'},
          'visitDate': '2026-11-02',
        });
        await openPages(tester, 'nails');
        await tap(tester, 'notebook-page-b-visit');
        final recap = recapText(tester);
        expect(recap, contains('First visit'));
        expect(recap, isNot(contains('Old')));

        await tester.pageBack();
        await settleNotebook(tester);
        await tap(tester, 'notebook-page-a-visit');
        final other = recapText(tester);
        expect(other, contains('First visit'));
        expect(other, isNot(contains('Old')));
      },
    );

    testWidgets('an unambiguous legacy visit still returns to its client', (
      tester,
    ) async {
      await store.put('client', 'sara', {
        'person': {'id': 'sara', 'name': 'Sara'},
      });
      await store.put('page', 'legacy', {
        'template': 'nails',
        'person': 'Sara',
        'visitDate': '2026-09-01',
        'service': 'Old',
      });
      await store.put('page', 'visit', {
        'template': 'nails',
        'person': {'id': 'sara', 'name': 'Sara'},
        'visitDate': '2026-11-02',
      });
      await openPages(tester, 'nails');
      await tap(tester, 'notebook-page-visit');
      final recap = recapText(tester);
      expect(recap, contains('Returning client'));
      expect(recap, contains('Old'));
    });

    testWidgets('a cancelled visit is not the next appointment on the shelf', (
      tester,
    ) async {
      final now = DateTime.now();
      final cancelledDay = DateTime(now.year, now.month, now.day + 5);
      final nextDay = DateTime(now.year, now.month, now.day + 10);
      await putVisit(
        'cancelled',
        'nails',
        'Sara',
        notebookDateText(cancelledDay),
      );
      await store.put('page', 'cancelled', {
        ...(await store.get('page', 'cancelled'))!,
        'status': 'cancelled',
      });
      await putVisit('next', 'nails', 'Sara', notebookDateText(nextDay));
      await store.put('page', 'legacy-earlier', {
        'template': 'nails',
        'person': 'Sara',
        'visitDate': '2026-09-01',
      });
      await tester.pumpWidget(host(const BeautyServicesModule().screen(store)));
      await settleNotebook(tester);
      final tile = tester.widget<NexShelfTile>(
        find.byKey(const ValueKey('notebook-template-nails')),
      );
      final context = tester.element(
        find.byKey(const ValueKey('notebook-template-nails')),
      );
      expect(tile.subtitle, contains(nexModuleDateLabel(context, nextDay)));
      expect(
        tile.subtitle,
        isNot(contains(nexModuleDateLabel(context, cancelledDay))),
      );
    });

    testWidgets('alphabetical reads in the Persian order, and in English', (
      tester,
    ) async {
      await putVisit('v1', 'nails', 'ویدا', '2026-11-01');
      await putVisit('v2', 'nails', 'هانا', '2026-11-02');
      await putVisit('v3', 'nails', 'alice', '2026-11-03');
      await putVisit('v4', 'nails', 'Bob', '2026-11-04');

      await openHistory(tester);
      await tester.tap(find.byKey(const ValueKey('notebook-clients-sort')));
      await settleNotebook(tester);
      final order = [
        for (final tile in tester.widgetList<ExpansionTile>(
          find.byType(ExpansionTile),
        ))
          (tile.title as Row),
      ];
      String name(Row row) =>
          ((row.children.first as Expanded).child as Text).data!;
      // Code points alone would put «ه» before «و»; the Persian alphabet
      // puts «و» first, and Latin names read case-folded.
      final names = order.map(name).toList();
      expect(names, ['ویدا', 'هانا', 'alice', 'Bob']);
    });

    testWidgets(
      'service, range and name filters combine, with a visible reset',
      (tester) async {
        // The range picker opens in the current month. Seed the visits
        // relative to it instead of relying on the month CI happens to run.
        final now = DateTime.now();
        final previousMonth = notebookDateText(
          DateTime(now.year, now.month - 1),
        );
        final currentMonth = notebookDateText(DateTime(now.year, now.month));
        await putVisit('k1', 'keratin', 'Sara', previousMonth);
        await putVisit('k2', 'keratin', 'Sara', currentMonth);
        await putVisit('f1', 'facial', 'Sara', currentMonth, service: 'Hydra');
        await putVisit('n1', 'nails', 'Maryam', currentMonth);
        await openHistory(tester);
        final saraTile = find.byKey(
          ValueKey('notebook-client-tile-${notebookClientId('Sara')}'),
        );
        await tester.tap(saraTile);
        await settleNotebook(tester);

        // Service: keratin only.
        await tester.tap(
          find.byKey(const ValueKey('notebook-clients-service')),
        );
        await tester.pump();
        await tester.tap(find.text('Keratin planner').last);
        await settleNotebook(tester);
        expect(
          find.byKey(const ValueKey('notebook-client-visit-k1')),
          findsOneWidget,
        );
        expect(
          find.byKey(const ValueKey('notebook-client-visit-f1')),
          findsNothing,
        );
        expect(
          find.byKey(const ValueKey('notebook-clients-filtered')),
          findsOneWidget,
        );
        expect(find.text('Showing 2 of 4 records'), findsOneWidget);
        expect(
          find.byKey(const ValueKey('notebook-clients-reset')),
          findsOneWidget,
        );

        // Range on top: the current month only.
        await tester.tap(find.byKey(const ValueKey('notebook-clients-date')));
        await settleNotebook(tester);
        await tester.tap(find.byKey(const ValueKey('notebook-range-from')));
        await settleNotebook(tester);
        await tester.tap(find.text('1').last);
        await tester.tap(find.text('OK').last);
        await settleNotebook(tester);
        Navigator.of(
          tester.element(find.byKey(const ValueKey('notebook-range-from'))),
        ).pop();
        await settleNotebook(tester);
        expect(
          find.byKey(const ValueKey('notebook-client-visit-k1')),
          findsNothing,
        );
        expect(
          find.byKey(const ValueKey('notebook-client-visit-k2')),
          findsOneWidget,
        );

        // Name search narrows within that.
        await enterNexText(tester, find.byType(TextField).first, 'mar');
        await settleNotebook(tester);
        expect(
          find.byKey(
            ValueKey('notebook-client-tile-${notebookClientId('Sara')}'),
          ),
          findsNothing,
        );

        // Reset brings everything back.
        await tester.tap(find.byKey(const ValueKey('notebook-clients-reset')));
        await settleNotebook(tester);
        await tester.tap(
          find.byKey(
            ValueKey('notebook-client-tile-${notebookClientId('Maryam')}'),
          ),
        );
        await settleNotebook(tester);
        expect(
          find.byKey(const ValueKey('notebook-client-visit-n1')),
          findsOneWidget,
        );
        expect(
          find.byKey(const ValueKey('notebook-clients-filtered')),
          findsNothing,
        );
      },
    );
  });

  group('booking the next appointment (2.9.14)', () {
    Future<String> seedVisit(
      String id,
      String template,
      String name,
      String visitDate, {
      String? service,
      String? photo,
      int? amountRial,
      String? design,
    }) async {
      final clientId = notebookClientId(name);
      await store.put('client', clientId, {
        'person': {'id': clientId, 'name': name},
      });
      await store.put('page', id, {
        'template': template,
        'person': {'id': clientId, 'name': name},
        'visitDate': visitDate,
        'service': ?service,
        'photo': ?photo,
        'amountRial': ?amountRial,
        'design': ?design,
      });
      return clientId;
    }

    Future<void> openHistory(WidgetTester tester) async {
      await tester.pumpWidget(host(const BeautyServicesModule().screen(store)));
      await settleNotebook(tester);
      await tester.tap(find.byKey(const ValueKey('notebook-client-history')));
      await settleNotebook(tester);
    }

    testWidgets(
      'customer bookings resume independently of generic and edit drafts',
      (tester) async {
        final alice = await seedVisit(
          'alice-old',
          'nails',
          'Alice',
          '2026-10-01',
        );
        final bob = await seedVisit('bob-old', 'nails', 'Bob', '2026-10-02');
        await store.put('draft', 'page:nails:new', {
          'v': 1,
          'base': '{}',
          'fields': {
            'person': 'Generic',
            'design': 'Generic draft',
            'recordId': 'generic-new',
          },
        });
        final original = (await store.get('page', 'bob-old'))!;
        await openHistory(tester);

        Finder field(String id) => find.byKey(ValueKey('notebook-field-$id'));
        Future<void> book(String client) async {
          final button = find.byKey(ValueKey('notebook-client-book-$client'));
          await tester.ensureVisible(button);
          await tester.tap(button.hitTestable());
          await settleNotebook(tester);
        }

        String person() => (tester.widget(
          find.descendant(of: field('person'), matching: nexInputs()).first,
        ) as TextField).controller!.text;

        await book(alice);
        expect(person(), 'Alice');
        await enterNexText(tester, field('design'), 'Alice draft');
        await tester.pageBack();
        await settleNotebook(tester);
        final aliceDraft = (await store.get(
          'draft',
          'page:nails:booking:$alice:new',
        ))!;
        final aliceId = notebookMap(aliceDraft['fields'])['recordId'];

        await book(bob);
        expect(person(), 'Bob');
        expect(nexInputController(tester, field('design')).text, isEmpty);
        await enterNexText(tester, field('design'), 'Bob booking');
        await tester.tap(
          find.byKey(const ValueKey('notebook-save')).hitTestable(),
        );
        await settleNotebook(tester);
        final booking = (await store.list('page'))
            .singleWhere((page) => page.body['design'] == 'Bob booking');
        expect(notebookMap(booking.body['person'])['id'], bob);
        expect(booking.id, isNot(aliceId));
        expect(booking.id, isNot('generic-new'));
        expect(await store.get('page', 'bob-old'), original);

        // An edit draft, even one with a stale record ID, belongs to the
        // existing page and cannot overwrite the independent appointment.
        await store.put('draft', 'page:bob-old', {
          'v': 1,
          'base': jsonEncode(original),
          'fields': {'design': 'Edit old visit', 'recordId': booking.id},
        });
        await tester.tap(
          find.byKey(ValueKey('notebook-client-tile-$bob')).hitTestable(),
        );
        await settleNotebook(tester);
        final oldVisit = find.byKey(
          const ValueKey('notebook-client-visit-bob-old'),
        );
        await tester.ensureVisible(oldVisit);
        await tester.tap(oldVisit.hitTestable());
        await settleNotebook(tester);
        expect(
          nexInputController(tester, field('design')).text,
          'Edit old visit',
        );
        await tester.tap(
          find.byKey(const ValueKey('notebook-save')).hitTestable(),
        );
        await settleNotebook(tester);
        expect(
          (await store.get('page', 'bob-old'))!['design'],
          'Edit old visit',
        );
        expect(await store.get('page', booking.id), booking.body);

        await book(alice);
        expect(person(), 'Alice');
        expect(nexInputController(tester, field('design')).text, 'Alice draft');
        await tester.tap(
          find.byKey(const ValueKey('notebook-save')).hitTestable(),
        );
        await settleNotebook(tester);
        expect(
          (await store.get('page', aliceId as String))!['design'],
          'Alice draft',
        );
        expect(await store.get('draft', 'page:nails:new'), isNotNull);
      },
    );

    testWidgets('a customer without any visits can be found and booked', (
      tester,
    ) async {
      const id = 'imported-stable-id';
      await store.put('client', id, {
        'person': {'id': id, 'name': 'مریم'},
      });
      await openHistory(tester);
      await enterNexText(tester, find.byType(TextField).first, 'مریم');
      await settleNotebook(tester);
      final book = find.byKey(const ValueKey('notebook-client-book-$id'));
      await tester.tap(book.hitTestable());
      await settleNotebook(tester);
      await tester.tap(
        find.byKey(const ValueKey('notebook-save')).hitTestable(),
      );
      await settleNotebook(tester);
      final visit = (await store.list('page')).single;
      expect(visit.body['person'], {'id': id, 'name': 'مریم'});
      expect(await store.list('client'), hasLength(1));
    });

    testWidgets('an existing visit opens as an edit, in its own words', (
      tester,
    ) async {
      await seedVisit('first', 'nails', 'Sara', '2026-11-01', design: 'French');
      await openHistory(tester);
      await tester.tap(
        find.byKey(
          ValueKey('notebook-client-tile-${notebookClientId('Sara')}'),
        ),
      );
      await settleNotebook(tester);
      await tester.tap(
        find.byKey(const ValueKey('notebook-client-visit-first')),
      );
      await settleNotebook(tester);
      // The screen says it is an edit of a visit; so does the button.
      expect(find.text('Edit visit'), findsOneWidget);
      expect(find.text('Update visit'), findsOneWidget);
      expect(find.text('Save'), findsNothing);
    });

    testWidgets(
      'booking creates a separate record with the customer selected',
      (tester) async {
        await seedVisit('first', 'nails', 'Sara', '2026-11-01');
        await openHistory(tester);
        await tester.tap(
          find.byKey(
            ValueKey('notebook-client-tile-${notebookClientId('Sara')}'),
          ),
        );
        await settleNotebook(tester);
        await tester.tap(
          find.byKey(
            ValueKey('notebook-client-book-cta-${notebookClientId('Sara')}'),
          ),
        );
        await settleNotebook(tester);
        // The words of a booking, and the customer already in the field.
        expect(find.text('Book appointment'), findsAtLeastNWidgets(1));
        final person = find.byKey(const ValueKey('notebook-field-person'));
        final controller = (tester.widget(
          find.descendant(of: person, matching: nexInputs()).first,
        ) as TextField).controller!;
        expect(controller.text, 'Sara');

        await tester.tap(find.byKey(const ValueKey('notebook-save')));
        await settleNotebook(tester);

        final pages = await tester.runAsync(() => store.list('page'));
        expect(pages, hasLength(2));
        final booking = pages!.singleWhere((page) => page.id != 'first');
        expect(booking.body['template'], 'nails');
        expect(notebookMap(booking.body['person'])['name'], 'Sara');
        expect(booking.body['visitDate'], isNot('2026-11-01'));
        // The first record is exactly what it was.
        expect(await store.get('page', 'first'), {
          'template': 'nails',
          'person': {'id': notebookClientId('Sara'), 'name': 'Sara'},
          'visitDate': '2026-11-01',
        });
      },
    );

    testWidgets('previous details copy only what is worth carrying', (
      tester,
    ) async {
      await seedVisit(
        'first',
        'nails',
        'Sara',
        '2026-11-01',
        design: 'French',
        photo: 'old.jpg',
        amountRial: 500000,
      );
      await openHistory(tester);
      await tester.tap(
        find.byKey(
          ValueKey('notebook-client-tile-${notebookClientId('Sara')}'),
        ),
      );
      await settleNotebook(tester);
      await tester.tap(
        find.byKey(
          ValueKey('notebook-client-book-cta-${notebookClientId('Sara')}'),
        ),
      );
      await settleNotebook(tester);
      await tester.tap(find.byKey(const ValueKey('notebook-use-previous')));
      await settleNotebook(tester);

      await tester.tap(find.byKey(const ValueKey('notebook-save')));
      await settleNotebook(tester);
      final pages = await tester.runAsync(() => store.list('page'));
      final booking = pages!.singleWhere((page) => page.id != 'first');
      // What suits the next visit: the design. Never the old day, the
      // amounts, the photo or anything of the old record's state.
      expect(booking.body['design'], 'French');
      // The photo, the amount and the archive state stay behind; the day
      // is the new record's own (today, the day it was booked), never the
      // old visit's.
      for (final field in ['photo', 'amountRial', 'archived']) {
        expect(booking.body.containsKey(field), isFalse, reason: field);
      }
      expect(
        notebookDay(booking.body['visitDate']),
        isNot(DateTime(2026, 11, 1)),
      );
    });

    testWidgets(
      'booking a second appointment, then editing it, leaves the first record unchanged',
      (tester) async {
        await seedVisit(
          'first',
          'nails',
          'Sara',
          '2026-11-01',
          design: 'French',
        );
        await openHistory(tester);
        await tester.tap(
          find.byKey(
            ValueKey('notebook-client-tile-${notebookClientId('Sara')}'),
          ),
        );
        await settleNotebook(tester);
        await tester.tap(
          find.byKey(
            ValueKey('notebook-client-book-cta-${notebookClientId('Sara')}'),
          ),
        );
        await settleNotebook(tester);
        await tester.tap(find.byKey(const ValueKey('notebook-save')));
        await settleNotebook(tester);

        // Back in the history: the appointment is upcoming, and it opens for
        // what it is — an edit of its own record. The client's card is
        // still open from the booking, the way the person left it, so the
        // appointment's row is already there.
        final pages = await tester.runAsync(() => store.list('page'));
        final bookingId = pages!.singleWhere((page) => page.id != 'first').id;
        await tester.ensureVisible(
          find.byKey(ValueKey('notebook-client-visit-$bookingId')),
        );
        await tester.tap(
          find.byKey(ValueKey('notebook-client-visit-$bookingId')),
        );
        await settleNotebook(tester);
        expect(find.text('Edit visit'), findsOneWidget);
        await enterNexText(
          tester,
          find.byKey(const ValueKey('notebook-field-design')),
          'Stiletto',
        );
        await tester.tap(find.byKey(const ValueKey('notebook-save')));
        await settleNotebook(tester);

        // From the stored records: the booking changed, the first visit did
        // not move.
        final after = await tester.runAsync(() => store.list('page'));
        expect(after, hasLength(2));
        final booking = after!.singleWhere((page) => page.id == bookingId);
        expect(booking.body['design'], 'Stiletto');
        expect(await store.get('page', 'first'), {
          'template': 'nails',
          'person': {'id': notebookClientId('Sara'), 'name': 'Sara'},
          'visitDate': '2026-11-01',
          'design': 'French',
        });
      },
    );
  });

  testWidgets('a narrow Persian phone holds the client history', (
    tester,
  ) async {
    await store.put('client', notebookClientId('سارا'), {
      'person': {'id': notebookClientId('سارا'), 'name': 'سارا'},
    });
    await store.put('page', 'v1', {
      'template': 'nails',
      'person': {'id': notebookClientId('سارا'), 'name': 'سارا'},
      'visitDate': '2026-11-20',
      'design': 'کاشت با طرح گل‌رز',
    });
    tester.view.physicalSize = const Size(320, 480);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      host(const BeautyServicesModule().screen(store), language: 'fa'),
    );
    await settleNotebook(tester);
    await tester.tap(find.byKey(const ValueKey('notebook-client-history')));
    await settleNotebook(tester);
    await tester.tap(
      find.byKey(ValueKey('notebook-client-tile-${notebookClientId('سارا')}')),
    );
    await settleNotebook(tester);
    expect(
      find.byKey(const ValueKey('notebook-client-visit-v1')),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);
  });

  group('the calendar is not an edit', () {
    Widget solarHost() => host(
      NexModuleCalendar(
        solar: true,
        child: BeautyServicesModule().screen(store),
      ),
    );

    testWidgets('an untouched new visit writes no draft', (tester) async {
      await tester.pumpWidget(solarHost());
      await settleNotebook(tester);
      await tester.tap(find.byKey(const ValueKey('notebook-template-keratin')));
      await settleNotebook(tester);
      await tester.tap(find.byKey(const ValueKey('notebook-new')));
      await settleNotebook(tester);
      // The Jalali field settles the seeded day into its own spelling on the
      // first frame. That is not something the person typed.
      await tester.pageBack();
      await settleNotebook(tester);
      expect(await store.get('draft', 'page:keratin:new'), isNull);
    });

    testWidgets('opening a saved visit writes no edit draft', (tester) async {
      await putVisit('v1', 'keratin', 'Sara', '2026-11-01');
      await tester.pumpWidget(solarHost());
      await settleNotebook(tester);
      await tester.tap(find.byKey(const ValueKey('notebook-client-history')));
      await settleNotebook(tester);
      final client = notebookClientId('Sara');
      await tester.tap(
        find.byKey(ValueKey('notebook-client-tile-$client')).hitTestable(),
      );
      await settleNotebook(tester);
      final visit = find.byKey(const ValueKey('notebook-client-visit-v1'));
      await tester.ensureVisible(visit);
      await tester.tap(visit.hitTestable());
      await settleNotebook(tester);
      await tester.pageBack();
      await settleNotebook(tester);
      expect(await store.get('draft', 'page:v1'), isNull);
    });

    testWidgets('an untouched booking writes no draft', (tester) async {
      await putVisit('v1', 'keratin', 'Sara', '2026-11-01');
      final client = notebookClientId('Sara');
      await tester.pumpWidget(solarHost());
      await settleNotebook(tester);
      await tester.tap(find.byKey(const ValueKey('notebook-client-history')));
      await settleNotebook(tester);
      final book = find.byKey(ValueKey('notebook-client-book-$client'));
      await tester.ensureVisible(book);
      await tester.tap(book.hitTestable());
      await settleNotebook(tester);
      await tester.pageBack();
      await settleNotebook(tester);
      expect(
        await store.get('draft', 'page:keratin:booking:$client:new'),
        isNull,
      );
    });
  });
}

class _DraftReadStore extends NexModuleStore {
  _DraftReadStore(NexTestHarness harness)
    : super(harness.services, 'beauty_services');

  String? failDraft;

  @override
  Future<Map<String, Object?>?> get(String kind, String id) async {
    if (kind == 'draft' && id == failDraft) {
      failDraft = null;
      throw StateError('Draft read failed');
    }
    return super.get(kind, id);
  }
}
