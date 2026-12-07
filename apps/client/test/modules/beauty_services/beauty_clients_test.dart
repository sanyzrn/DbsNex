import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nex_client/l10n/app_localizations.dart';
import 'package:nex_client/modules/beauty_services/module.dart';
import 'package:nex_client/modules/module_api.dart';

import '../../support/nex_harness.dart';
import '../../support/notebook_test_flows.dart' show settleNotebook;
import '../../support/text_input.dart';

/// The shared-client work scoped to Beauty services in 2.9.14: the picker
/// searches every spelling of a name, and the visit history reads in visit
/// order with a count and a last visit, whoever was edited last.
void main() {
  late NexTestHarness harness;
  late NexModuleStore store;

  setUp(() async {
    harness = await NexTestHarness.create(name: 'beauty_clients_');
    await harness.preferences.setModuleOn('beauty_services', true);
    store = NexModuleStore(harness.services, 'beauty_services');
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
      find.descendant(of: sara, matching: find.textContaining('2 visits')),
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
}
