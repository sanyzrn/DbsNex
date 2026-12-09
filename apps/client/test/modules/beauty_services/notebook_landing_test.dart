import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nex_client/modules/module_api.dart';
import 'package:nex_client/modules/beauty_services/module.dart';

import '../../support/nex_harness.dart';
import '../../support/notebook_test_flows.dart' show settleNotebook;

/// The landing page of a group of notebooks: one compact, labelled tile a
/// notebook with the shared client history easy to find, the person's own
/// arrangement of them saved with their data, and the archive view of a
/// notebook's pages said in words, not a box-and-arrow icon.
void main() {
  late NexTestHarness harness;
  late NexModuleStore store;

  setUp(() async {
    harness = await NexTestHarness.create(name: 'notebook_landing_');
    await harness.preferences.setModuleOn('beauty_services', true);
    store = NexModuleStore(harness.services, 'beauty_services');
  });
  tearDown(() => harness.dispose());

  Future<void> openScreen(WidgetTester tester) async {
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: const BeautyServicesModule().screen(store),
      ),
    );
    await settleNotebook(tester);
  }

  testWidgets('arrange is reachable at 320dp with 1.6x Persian text', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(320, 640);
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('fa'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context)
              .copyWith(textScaler: TextScaler.linear(1.6)),
          child: child!,
        ),
        home: const BeautyServicesModule().screen(store),
      ),
    );
    await settleNotebook(tester);
    final arrange = find.byKey(const ValueKey('notebook-arrange'));
    final context = tester.element(arrange);
    expect(Directionality.of(context), TextDirection.rtl);
    expect(MediaQuery.textScalerOf(context).scale(10), 16);
    expect(tester.takeException(), isNull);
    expect(tester.widget<IconButton>(arrange).tooltip, isNotEmpty);
    await tester.tap(arrange.hitTestable());
    await settleNotebook(tester);
    expect(
      find.byKey(const ValueKey('notebook-arrange-keratin')),
      findsOneWidget,
    );
  });

  testWidgets('compact labelled entries, the client history first among them', (
    tester,
  ) async {
    await openScreen(tester);
    // The shared client history stays one tap from the landing page.
    expect(
      find.byKey(const ValueKey('notebook-client-history')),
      findsOneWidget,
    );
    expect(find.text('Client visit history'), findsOneWidget);
    // One distinct, labelled entry a notebook, not a plain list of lines.
    expect(
      find.byKey(const ValueKey('notebook-template-nails')),
      findsOneWidget,
    );
    expect(
      find.byKey(const ValueKey('notebook-template-keratin')),
      findsOneWidget,
    );
    expect(find.text('Nail planner'), findsOneWidget);
    expect(find.byIcon(Icons.back_hand_outlined), findsOneWidget);
    expect(find.byIcon(Icons.face_retouching_natural_outlined), findsOneWidget);
    // Each says how much it holds, in its own word.
    expect(find.textContaining('0 visits'), findsNWidgets(10));
    // The visible way to arrange them, on every landing page.
    expect(find.byKey(const ValueKey('notebook-arrange')), findsOneWidget);
    expect(find.text('Arrange notebooks'), findsOneWidget);
  });

  testWidgets(
    'arranging reorders, hides and brings back, and it survives a restart',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(800, 1400);
      addTearDown(tester.view.reset);
      await openScreen(tester);
      await tester.tap(find.byKey(const ValueKey('notebook-arrange')));
      await settleNotebook(tester);
      expect(
        find.byKey(const ValueKey('notebook-arrange-keratin')),
        findsOneWidget,
      );

      // Nails moves to the top of ten: dragged by its handle, five rows up.
      final handle = find.byKey(const ValueKey('notebook-arrange-drag-nails'));
      final drag = await tester.startGesture(tester.getCenter(handle));
      for (var i = 0; i < 12; i++) {
        await drag.moveBy(const Offset(0, -30));
        await tester.pump(const Duration(milliseconds: 16));
      }
      await drag.up();
      await settleNotebook(tester);
      // Facial hides.
      await tester.tap(
        find.byKey(const ValueKey('notebook-arrange-hide-facial')),
      );
      await settleNotebook(tester);
      expect(find.text('Hidden'), findsOneWidget);
      Navigator.of(
        tester.element(find.byKey(const ValueKey('notebook-arrange-list'))),
      ).pop();
      await settleNotebook(tester);

      // The landing reads in the arranged order, without the hidden one.
      final order = [
        for (final tile in tester.widgetList<NexShelfTile>(
          find.byType(NexShelfTile),
        ))
          tile.title,
      ];
      expect(order.first, 'Nail planner');
      expect(order, isNot(contains('Facial planner')));
      expect(
        find.byKey(const ValueKey('notebook-template-facial')),
        findsNothing,
      );
      // The layout is a record of the module, kept across restarts.
      final saved = await store.get('layout', 'landing');
      expect(saved!['order'], isA<List<Object?>>());
      expect((saved['order'] as List<Object?>).first, 'nails');
      expect(saved['hidden'], ['facial']);

      // A restart keeps the arrangement.
      await openScreen(tester);
      final afterRestart = [
        for (final tile in tester.widgetList<NexShelfTile>(
          find.byType(NexShelfTile),
        ))
          tile.title,
      ];
      expect(afterRestart.first, 'Nail planner');
      expect(afterRestart, isNot(contains('Facial planner')));

      // Hidden only affects this page: the pages, the history and the dues
      // keep their records, and the client history still shows them.
      await store.put('client', notebookClientId('Sara'), {
        'person': {'id': notebookClientId('Sara'), 'name': 'Sara'},
      });
      await store.put('page', 'hidden-visit', {
        'template': 'facial',
        'person': {'id': notebookClientId('Sara'), 'name': 'Sara'},
        'visitDate': '2026-11-20',
      });
      await openScreen(tester);
      expect(
        find.byKey(const ValueKey('notebook-template-facial')),
        findsNothing,
      );
      await tester.tap(find.byKey(const ValueKey('notebook-client-history')));
      await settleNotebook(tester);
      await tester.tap(
        find.byKey(
          ValueKey('notebook-client-tile-${notebookClientId('Sara')}'),
        ),
      );
      await settleNotebook(tester);
      expect(
        find.byKey(const ValueKey('notebook-client-visit-hidden-visit')),
        findsOneWidget,
      );
    },
  );

  testWidgets('a way back when every entry is hidden', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(800, 1400);
    addTearDown(tester.view.reset);
    await openScreen(tester);
    await tester.tap(find.byKey(const ValueKey('notebook-arrange')));
    await settleNotebook(tester);
    for (final template in const BeautyServicesModule().templates) {
      await tester.tap(
        find.byKey(ValueKey('notebook-arrange-hide-${template.key}')),
      );
      await settleNotebook(tester);
    }
    Navigator.of(
      tester.element(find.byKey(const ValueKey('notebook-arrange-list'))),
    ).pop();
    await settleNotebook(tester);

    // Nothing left to tap — and a clear way to bring them back.
    expect(find.byType(NexShelfTile), findsNothing);
    expect(find.text('All notebooks are hidden on this page.'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('notebook-show-hidden')));
    await settleNotebook(tester);
    await tester.tap(find.byKey(const ValueKey('notebook-arrange-hide-nails')));
    await settleNotebook(tester);
    Navigator.of(
      tester.element(find.byKey(const ValueKey('notebook-arrange-list'))),
    ).pop();
    await settleNotebook(tester);
    expect(
      find.byKey(const ValueKey('notebook-template-nails')),
      findsOneWidget,
    );
  });

  testWidgets('the archive view of a notebook says its name', (tester) async {
    await store.put('page', 'p1', {
      'template': 'nails',
      'person': {'id': 'sara', 'name': 'Sara'},
      'visitDate': '2026-11-20',
    });
    await openScreen(tester);
    await tester.tap(find.byKey(const ValueKey('notebook-template-nails')));
    await settleNotebook(tester);
    // A labelled Archive beside the month filter, not a lone download-like
    // icon in the app bar.
    final archive = find.byKey(const ValueKey('notebook-archive-filter'));
    expect(archive, findsOneWidget);
    expect(find.text('Archive'), findsOneWidget);
    expect(
      find.descendant(of: archive, matching: find.byType(Text)),
      findsOneWidget,
    );

    await tester.tap(archive);
    await settleNotebook(tester);
    // The view says what it is, and the way back to the active pages.
    expect(
      find.byKey(const ValueKey('notebook-archived-view')),
      findsOneWidget,
    );
    expect(find.text('Archived pages'), findsOneWidget);
    expect(
      find.byKey(const ValueKey('notebook-back-to-active')),
      findsOneWidget,
    );
    // The page itself is where it was: the toggle changed the view only.
    expect(await store.list('page'), hasLength(1));
    await tester.tap(find.byKey(const ValueKey('notebook-back-to-active')));
    await settleNotebook(tester);
    expect(find.byKey(const ValueKey('notebook-archived-view')), findsNothing);
    expect(find.byKey(ValueKey('notebook-page-p1')), findsOneWidget);
  });
}
