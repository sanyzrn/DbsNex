import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nex_client/modules/module_api.dart';
import 'package:nex_client/modules/my_library/module.dart';

import '../../support/nex_harness.dart';
import '../../support/notebook_test_flows.dart';

void main() {
  testNotebookModule(const MyLibraryModule(), [28]);

  testWidgets('a book marked read is not counted as still being read', (
    tester,
  ) async {
    final harness = await NexTestHarness.create(name: 'my_library_reading_');
    addTearDown(harness.dispose);
    await harness.preferences.setModuleOn('my_library', true);
    final store = NexModuleStore(harness.services, 'my_library');
    await store.put('page', 'b1', {
      'template': 'books',
      'title': 'Finished book',
      'state': 'finished',
      'started': '2026-01-01',
    });
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: const MyLibraryModule().screen(store),
      ),
    );
    await settleNotebook(tester);
    expect(find.textContaining('1 reading'), findsNothing);
  });
}
