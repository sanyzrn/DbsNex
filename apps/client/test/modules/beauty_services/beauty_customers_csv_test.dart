import 'dart:convert';
import 'dart:io';

import 'package:file_selector_platform_interface/file_selector_platform_interface.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nex_client/modules/module_api.dart'
    show AppLocalizations, NexModuleStore, notebookClientId;
import 'package:nex_client/widgets/notebooks/notebook_screen.dart'
    show
        NotebookClientsRowKind,
        importNotebookClients,
        notebookClientsCsvText,
        notebookClientsSampleCsv,
        previewNotebookClientsCsv,
        readNotebookClientsCsv;
import 'package:nex_client/modules/beauty_services/module.dart';

import '../../support/nex_harness.dart';
import '../../support/notebook_test_flows.dart' show settleNotebook;

/// The file choosers the import and export flows use, answered by hand: a
/// real CSV on disk for opening, a real path for saving. The platform's
/// own dialog is not exercised here — only what the app does with it.
class _FakeFileSelector extends FileSelectorPlatform {
  _FakeFileSelector({this.pickPath, this.savePath});

  final String? pickPath;
  final String? savePath;

  @override
  Future<XFile?> openFile({
    List<XTypeGroup>? acceptedTypeGroups,
    String? initialDirectory,
    String? confirmButtonText,
  }) async => pickPath == null ? null : XFile(pickPath!);

  @override
  Future<FileSaveLocation?> getSaveLocation({
    List<XTypeGroup>? acceptedTypeGroups,
    SaveDialogOptions options = const SaveDialogOptions(),
  }) async => savePath == null ? null : FileSaveLocation(savePath!);
}

/// The customer list in and out as a Persian-safe CSV: one header column,
/// one customer a line, RFC 4180 quoting, UTF-8 with the BOM Excel reads.
/// Everything happens on the phone, nothing joins a backup, and no
/// customer is merged or overwritten by a name that merely matches.
void main() {
  late NexTestHarness harness;
  late NexModuleStore store;

  setUp(() async {
    harness = await NexTestHarness.create(name: 'beauty_csv_');
    await harness.preferences.setModuleOn('beauty_services', true);
    store = NexModuleStore(harness.services, 'beauty_services');
  });
  tearDown(() => harness.dispose());

  group('the codec', () {
    test('a plain list round-trips through the file', () {
      final names = ['Sara', 'سارا خانم', 'Maryam'];
      final read = readNotebookClientsCsv(
        notebookClientsCsvText(names, 'Name'),
      );
      expect(read.headerOk, isTrue);
      expect([for (final row in read.rows) row.values.single], names);
    });

    test('commas, quotes and line breaks survive as one name', () {
      final names = ['Sara, the regular', 'He said "yes"', 'Two\nlines'];
      final read = readNotebookClientsCsv(
        notebookClientsCsvText(names, 'Name'),
      );
      expect([for (final row in read.rows) row.values.single], names);
    });

    test('the header is recognised in either language, and BOM is nothing', () {
      expect(readNotebookClientsCsv('Name\r\nSara\r\n').headerOk, isTrue);
      expect(readNotebookClientsCsv('name\nSara\n').headerOk, isTrue);
      expect(readNotebookClientsCsv('نام\r\nسارا\r\n').headerOk, isTrue);
      expect(readNotebookClientsCsv('\uFEFFName\r\nسارا\r\n').headerOk, isTrue);
      // Anything else is a file this format does not know.
      expect(
        readNotebookClientsCsv('Name,Phone\r\nSara,0912\r\n').headerOk,
        isFalse,
      );
      expect(readNotebookClientsCsv('').headerOk, isFalse);
    });

    test('a wholly blank line is skipped; an empty name is not a customer', () {
      final read = readNotebookClientsCsv('Name\r\nSara\r\n\r\n\r\nMina\r\n');
      expect(read.rows, hasLength(2));
      // A line that holds a name-shaped space is a row — an invalid one.
      final blank = readNotebookClientsCsv('Name\r\n \r\n');
      expect(blank.rows, hasLength(1));
      expect(
        previewNotebookClientsCsv(blank, const {}).single.kind,
        NotebookClientsRowKind.invalid,
      );
    });

    test('the sample file is what the format asks for', () {
      final text = notebookClientsSampleCsv('Name');
      final read = readNotebookClientsCsv(text);
      expect(read.headerOk, isTrue);
      expect(read.rows, hasLength(2));
      expect(read.rows.first.values.single, 'Sara');
      expect(read.rows.last.values.single, 'سارا');
      // The BOM is written with the file, in the export path.
    });
  });

  group('the preview', () {
    test('new, duplicate and invalid rows are each said plainly', () {
      final existing = {notebookClientId('Sara')};
      final text =
          'Name\r\nSara\r\nعلی\r\n\r\nمینا,extra\r\n\r\nAli\r\nعلی\r\n';
      final parsed = readNotebookClientsCsv(text);
      expect(parsed.headerOk, isTrue);
      final preview = previewNotebookClientsCsv(parsed, existing);
      final byLine = {for (final row in preview) row.row.line: row};
      // On the list already — kept out, with the reason.
      expect(byLine[2]!.kind, NotebookClientsRowKind.duplicateList);
      expect(byLine[2]!.problem, 'importDuplicate');
      // New.
      expect(byLine[3]!.kind, NotebookClientsRowKind.add);
      // A wholly blank line never reached the preview at all.
      expect(byLine[4], isNull);
      // More values than the header: invalid, with the reason.
      expect(byLine[5]!.kind, NotebookClientsRowKind.invalid);
      expect(byLine[5]!.problem, 'importInvalidColumns');
      expect(byLine[7]!.kind, NotebookClientsRowKind.add);
      // The same name as an earlier row of this file.
      expect(byLine[8]!.kind, NotebookClientsRowKind.duplicateFile);
      expect(byLine[8]!.problem, 'importDuplicateFile');
      // The same name spelt the Arabic way folds to the same customer.
      expect(
        previewNotebookClientsCsv(readNotebookClientsCsv('Name\r\nعلي\r\n'), {
          notebookClientId('علی'),
        }).single.kind,
        NotebookClientsRowKind.duplicateList,
      );
    });

    test('the import writes client records of their own', () async {
      await importNotebookClients(store, ['Sara', 'سارا خانم']);
      final clients = await store.list('client');
      expect(clients, hasLength(2));
      expect(clients.map((client) => client.id), contains('sara'));
      // A customer that already exists is not written over.
      await store.put('client', 'sara', {
        'person': {'id': 'sara', 'name': 'Sara K'},
      });
      await importNotebookClients(store, ['Sara']);
      expect((await store.get('client', 'sara'))!['person'], {
        'id': 'sara',
        'name': 'Sara K',
      });
    });
  });

  group('the screens', () {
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

    testWidgets('import previews, confirms, and adds only the chosen rows', (
      tester,
    ) async {
      final dir = Directory.systemTemp.createTempSync('beauty_csv_in_');
      addTearDown(() => dir.deleteSync(recursive: true));
      final file = File('${dir.path}/customers.csv')
        ..writeAsStringSync('\uFEFFName\r\nSara\r\nMina\r\nSara\r\n\r\n');
      await store.put('client', notebookClientId('Mina'), {
        'person': {'id': notebookClientId('Mina'), 'name': 'Mina'},
      });
      FileSelectorPlatform.instance = _FakeFileSelector(pickPath: file.path);

      await openHistory(tester);
      // The menu and the import are both given to the platform's own loop, so
      // the file is read where real I/O can finish.
      await tester.runAsync(() async {
        await tester.tap(find.byKey(const ValueKey('notebook-clients-more')));
      });
      await settleNotebook(tester);
      await tester.runAsync(() async {
        await tester.tap(find.byKey(const ValueKey('notebook-clients-import')));
        await Future<void>.delayed(const Duration(milliseconds: 400));
      });
      await settleNotebook(tester);

      // The preview names its rows: one to add, one already on the list,
      // one repeating an earlier row of the file.
      expect(
        find.text('1 to add · 2 possible duplicates · 0 invalid'),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey('notebook-import-row-2')),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey('notebook-import-row-3')),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey('notebook-import-row-4')),
        findsOneWidget,
      );
      expect(find.text('Add 1 customers'), findsOneWidget);

      await tester.tap(find.byKey(const ValueKey('notebook-import-confirm')));
      await settleNotebook(tester);

      final clients = await tester.runAsync(() => store.list('client'));
      expect(clients!.map((client) => client.id), contains('sara'));
      expect(clients, hasLength(2));
      // Mina was never overwritten — she is still the one record she was.
      expect((await store.get('client', notebookClientId('Mina')))!['person'], {
        'id': notebookClientId('Mina'),
        'name': 'Mina',
      });
    });

    testWidgets('export writes the names to a UTF-8 file with a BOM', (
      tester,
    ) async {
      final dir = Directory.systemTemp.createTempSync('beauty_csv_out_');
      addTearDown(() => dir.deleteSync(recursive: true));
      final out = '${dir.path}/customers.csv';
      await store.put('client', notebookClientId('سارا خانم'), {
        'person': {'id': notebookClientId('سارا خانم'), 'name': 'سارا خانم'},
      });
      await store.put('client', notebookClientId('Ali'), {
        'person': {'id': notebookClientId('Ali'), 'name': 'Ali'},
      });
      FileSelectorPlatform.instance = _FakeFileSelector(savePath: out);

      await openHistory(tester);
      await tester.runAsync(() async {
        await tester.tap(find.byKey(const ValueKey('notebook-clients-more')));
      });
      await settleNotebook(tester);
      // The export writes a real file and hands it to the platform's save
      // dialog — both on the platform's own loop, so the tap is given to
      // it, the way the kit's own end-to-end test taps.
      final bytes = await tester.runAsync(() async {
        await tester.tap(find.byKey(const ValueKey('notebook-clients-export')));
        await Future<void>.delayed(const Duration(milliseconds: 400));
        return File(out).readAsBytes();
      });
      // Excel opens Persian names because the BOM says UTF-8.
      expect(bytes!.take(3).toList()[0], 0xEF);
      final read = readNotebookClientsCsv(utf8.decode(bytes));
      expect(read.headerOk, isTrue);
      expect(
        [for (final row in read.rows) row.values.single],
        // Alphabetical, Persian names first in a mixed list — the same
        // order the history sorts by name with.
        ['سارا خانم', 'Ali'],
      );
    });

    testWidgets('an empty list is not exported as an empty file', (
      tester,
    ) async {
      FileSelectorPlatform.instance = _FakeFileSelector(savePath: '/dev/null');
      await openHistory(tester);
      await tester.runAsync(() async {
        await tester.tap(find.byKey(const ValueKey('notebook-clients-more')));
      });
      await settleNotebook(tester);
      await tester.runAsync(() async {
        await tester.tap(find.byKey(const ValueKey('notebook-clients-export')));
        await Future<void>.delayed(const Duration(milliseconds: 200));
      });
      await settleNotebook(tester);
      expect(find.text('There is no customer to export yet.'), findsOneWidget);
    });
  });
}
