import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nex_client/modules/beauty_services/module.dart';
import 'package:nex_client/modules/module_api.dart';

import '../../support/nex_harness.dart';
import '../../support/notebook_test_flows.dart';

/// The controller behind one field of the editor's form.
TextEditingController fieldController(WidgetTester tester, String key) {
  final field = find.byKey(ValueKey('notebook-field-$key'));
  return (tester.widget(
    find.descendant(of: field, matching: find.byType(TextField)).first,
  ) as TextField).controller!;
}

/// Opens the optional details, where the craft fields of the form live.
Future<void> openCraftDetails(WidgetTester tester) async {
  await scrollNotebook(tester, find.byKey(const ValueKey('notebook-details')));
  await tester.tap(find.byKey(const ValueKey('notebook-details')));
  await settleNotebook(tester);
}

/// The client history of a salon notebook (2.9.18): the one-tap repeat of
/// the last service — a new visit with the customer already chosen and the
/// repeatable craft of the last one already in the form — and the
/// technical line each earlier visit carries, so the person can read what
/// was done last time without opening the record.
void main() {
  late NexTestHarness harness;
  late NexModuleStore store;

  setUp(() async {
    harness = await NexTestHarness.create(name: 'beauty_repeat_');
    await harness.preferences.setModuleOn('beauty_services', true);
    store = NexModuleStore(harness.services, 'beauty_services');
  });
  tearDown(() => harness.dispose());

  Future<void> openHistory(WidgetTester tester) async {
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: const BeautyServicesModule().screen(store),
      ),
    );
    await settleNotebook(tester);
    await tester.tap(find.byKey(const ValueKey('notebook-client-history')));
    await settleNotebook(tester);
  }

  testWidgets('a visit carries the craft of its own craft fields', (
    tester,
  ) async {
    await tester.runAsync(() async {
      await store.put('client', 'sara', {
        'person': {'id': 'sara', 'name': 'Sara'},
      });
      await store.put('page', 'v1', {
        'template': 'lashes',
        'person': {'id': 'sara', 'name': 'Sara'},
        'visitDate': '2026-12-01',
        'style': 'Cat eye',
        'map': [
          {'zone': 'Outer', 'length': '12', 'curl': 'C'},
        ],
      });
    });
    await openHistory(tester);
    await tester.tap(find.byKey(const ValueKey('notebook-client-tile-sara')));
    await settleNotebook(tester);
    final row = find.byKey(const ValueKey('notebook-client-visit-v1'));
    await tester.ensureVisible(row);
    // The craft line says both halves together — the style and the map's
    // own rows — as one line of prose under the visit.
    expect(
      find.descendant(of: row, matching: find.textContaining('Cat eye')),
      findsOneWidget,
    );
    expect(
      find.descendant(of: row, matching: find.textContaining('Outer')),
      findsOneWidget,
    );
  });

  testWidgets('one tap repeats the last service as a new visit', (
    tester,
  ) async {
    await tester.runAsync(() async {
      await store.put('client', 'sara', {
        'person': {'id': 'sara', 'name': 'Sara'},
      });
      await store.put('page', 'v1', {
        'template': 'lashes',
        'person': {'id': 'sara', 'name': 'Sara'},
        'visitDate': '2026-12-01',
        'style': 'Cat eye',
        'amountRial': 200000,
      });
    });
    await openHistory(tester);
    await tester.tap(find.byKey(const ValueKey('notebook-client-tile-sara')));
    await settleNotebook(tester);
    await tester.tap(find.byKey(const ValueKey('notebook-client-repeat-sara')));
    await settleNotebook(tester);

    // The person is the client's own, and the craft of the last visit is
    // already in the form — a new page, not an edit of the old one.
    expect(fieldController(tester, 'person').text, 'Sara');
    // The craft fields live with the optional details; the carried craft
    // is in the form where the person would type it.
    await openCraftDetails(tester);
    expect(fieldController(tester, 'style').text, 'Cat eye');
    // The amounts of the old visit are not carried: a repeat is the craft,
    // not the price.
    expect(fieldController(tester, 'amountRial').text, '');

    final save = find.byKey(const ValueKey('notebook-save'));
    await scrollNotebook(tester, save);
    await tester.tap(save);
    await settleNotebook(tester);
    final pages = await tester.runAsync(() => store.list('page'));
    expect(pages, hasLength(2));
    final fresh = pages!.firstWhere((page) => page.id != 'v1');
    expect(fresh.body['template'], 'lashes');
    expect(notebookText(fresh.body['person']), 'Sara');
    expect(fresh.body['style'], 'Cat eye');
    expect(fresh.body['amountRial'], isNull);
  });

  testWidgets('a client with no earlier visit has nothing to repeat', (
    tester,
  ) async {
    await tester.runAsync(() async {
      await store.put('client', 'sara', {
        'person': {'id': 'sara', 'name': 'Sara'},
      });
    });
    await openHistory(tester);
    await tester.tap(find.byKey(const ValueKey('notebook-client-tile-sara')));
    await settleNotebook(tester);
    expect(
      find.byKey(const ValueKey('notebook-client-repeat-sara')),
      findsNothing,
    );
  });
}
