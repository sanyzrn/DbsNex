import 'dart:io';

import 'package:file_selector_platform_interface/file_selector_platform_interface.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nex_client/modules/beauty_services/module.dart';
import 'package:nex_client/modules/module_api.dart';

import '../../support/nex_harness.dart';
import '../../support/notebook_test_flows.dart'
    show enterNotebook, settleNotebook;

/// The landing page of a group of notebooks follows the person back: after a
/// visit is saved or customers are imported away from the page, the counts
/// say so on return — through the same reload the arrange sheet uses, so the
/// arrangement itself is read back and never reset.

// The file chooser answered by hand, as the CSV tests do: a real file on
// disk, never the platform's own dialog.
class _FakeFileSelector extends FileSelectorPlatform {
  _FakeFileSelector(this.pickPath);

  final String? pickPath;

  @override
  Future<XFile?> openFile({
    List<XTypeGroup>? acceptedTypeGroups,
    String? initialDirectory,
    String? confirmButtonText,
  }) async => pickPath == null ? null : XFile(pickPath!);
}

void main() {
  late NexTestHarness harness;
  late NexModuleStore store;

  setUp(() async {
    harness = await NexTestHarness.create(name: 'notebook_refresh_');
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

  testWidgets(
    'a saved visit refreshes the counts without resetting the arrangement',
    (tester) async {
      await openScreen(tester);
      // The arrangement under test: one notebook hidden on this page.
      await tester.tap(find.byKey(const ValueKey('notebook-arrange')));
      await settleNotebook(tester);
      await tester.tap(
        find.byKey(const ValueKey('notebook-arrange-hide-facial')),
      );
      await settleNotebook(tester);
      Navigator.of(
        tester.element(find.byKey(const ValueKey('notebook-arrange-keratin'))),
      ).pop();
      await settleNotebook(tester);
      expect(
        find.byKey(const ValueKey('notebook-template-facial')),
        findsNothing,
      );
      // Nine tiles left on the page, all still empty.
      expect(find.textContaining('0 visits'), findsNWidgets(9));

      // Away: a visit is saved in one of the notebooks.
      await tester.tap(find.byKey(const ValueKey('notebook-template-keratin')));
      await settleNotebook(tester);
      await tester.tap(find.byKey(const ValueKey('notebook-new')));
      await settleNotebook(tester);
      await enterNotebook(tester, 'visitDate', '2026-12-06');
      final save = find.byKey(const ValueKey('notebook-save'));
      await tester.ensureVisible(save);
      await tester.tap(save);
      await settleNotebook(tester);

      // Back on the landing page.
      Navigator.of(tester.element(find.byKey(const ValueKey('notebook-new'))))
          .pop();
      await settleNotebook(tester);
      // The count followed the person back.
      expect(find.textContaining('1 visits'), findsOneWidget);
      expect(find.textContaining('0 visits'), findsNWidgets(8));
      // And the arrangement was read back, not reset: facial stays hidden.
      expect(
        find.byKey(const ValueKey('notebook-template-facial')),
        findsNothing,
      );
      expect(
        find.byKey(const ValueKey('notebook-template-keratin')),
        findsOneWidget,
      );
    },
  );

  testWidgets('imported customers refresh the history count on return', (
    tester,
  ) async {
    await openScreen(tester);
    expect(find.text('0 customers'), findsOneWidget);

    // Away: two customers are imported from a file.
    final dir = Directory.systemTemp.createTempSync('notebook_refresh_in_');
    addTearDown(() => dir.deleteSync(recursive: true));
    final file = File('${dir.path}/customers.csv')
      ..writeAsStringSync('\uFEFFName\r\nSara\r\nMina\r\n');
    FileSelectorPlatform.instance = _FakeFileSelector(file.path);

    await tester.tap(find.byKey(const ValueKey('notebook-client-history')));
    await settleNotebook(tester);
    // Taking the list in and out lives in the page's own menu. Both taps are
    // given to the platform's own loop, so the whole import — the menu's
    // answer, the file, the preview — runs where real I/O can finish.
    await tester.runAsync(() async {
      await tester.tap(find.byKey(const ValueKey('notebook-clients-more')));
    });
    await settleNotebook(tester);
    await tester.runAsync(() async {
      await tester.tap(find.byKey(const ValueKey('notebook-clients-import')));
      await Future<void>.delayed(const Duration(milliseconds: 400));
    });
    await settleNotebook(tester);
    expect(
      find.text('2 to add · 0 possible duplicates · 0 invalid'),
      findsOneWidget,
    );
    await tester.tap(find.byKey(const ValueKey('notebook-import-confirm')));
    await settleNotebook(tester);

    // Back on the landing page.
    Navigator.of(
      tester.element(find.byKey(const ValueKey('notebook-clients-more'))),
    ).pop();
    await settleNotebook(tester);
    expect(find.text('2 customers'), findsOneWidget);
    expect(find.text('0 customers'), findsNothing);
  });
}
