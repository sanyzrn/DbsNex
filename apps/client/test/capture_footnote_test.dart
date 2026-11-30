import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:shared_preferences/shared_preferences.dart';

import 'package:nex_client/l10n/app_localizations.dart';
import 'package:nex_client/platform/backup_policy.dart';
import 'package:nex_client/platform/nex_preferences.dart';
import 'package:nex_client/platform/nex_services.dart';
import 'package:nex_client/widgets/capture_sheet.dart';

import 'support/in_process_db.dart';
import 'support/text_input.dart';

/// The line under the capture box — the checklist count, the link's site or
/// verdict, and the send glyph that says where the words are going — follows
/// the words while they are being typed.
///
/// The sheet's chrome deliberately rebuilds only on empty↔typed flips
/// (NEX-UI-02, `capture_typing_rebuild_test.dart`), so every one of these
/// used to be computed once, from the text at the last flip, and frozen
/// there: a three-line list said "1 item" until something else rebuilt the
/// sheet, and an address typed character by character kept whatever verdict
/// its first character suggested. They read the field themselves now, and
/// each rebuilds only when what it shows has changed.
void main() {
  late Directory tmp;
  late InProcessDb db;
  late NexServices services;
  late NexPreferences preferences;
  final committed = <String>[];

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    tmp = Directory.systemTemp.createTempSync('nex_capture_footnote_');
    final dbPath = p.join(tmp.path, 'nex.sqlite');
    db = InProcessDb(dbPath: dbPath, deviceId: 'test');
    preferences = await NexPreferences.load();
    services = NexServices.forTest(
      worker: db,
      deviceId: 'test',
      preferences: preferences,
      backupPolicy: BackupPolicy(await SharedPreferences.getInstance()),
      dbPath: dbPath,
      mediaDir: p.join(tmp.path, 'media'),
      backupDir: p.join(tmp.path, 'backups'),
    );
    committed.clear();
  });

  tearDown(() async {
    await services.dispose();
    if (tmp.existsSync()) tmp.deleteSync(recursive: true);
  });

  Future<void> showSheet(WidgetTester tester) async {
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(
          body: CaptureSheet(
            services: services,
            preferences: preferences,
            onCamera: () {},
            onGallery: () {},
            onFile: () {},
            onCommitted: committed.add,
          ),
        ),
      ),
    );
    await tester.pump();
  }

  Future<void> pickKind(WidgetTester tester, String tooltip) async {
    await tester.tap(
      find
          .byWidgetPredicate(
            (widget) => widget is Tooltip && widget.message == tooltip,
          )
          .first,
    );
    await tester.pump();
    await tester.pump();
  }

  testWidgets('the checklist count follows the lines typed', (tester) async {
    await showSheet(tester);
    await pickKind(tester, 'Checklist');

    final field = nexInputs();
    await enterNexText(tester, field, 'milk');
    await tester.pump();
    expect(find.text('1 item'), findsOneWidget);

    // No flip happens between these two states — the box was typed before
    // and stays typed — so this is exactly the case that used to freeze.
    await enterNexText(tester, field, 'milk\neggs\nbread');
    await tester.pump();
    expect(find.text('3 items'), findsOneWidget);
    expect(find.text('1 item'), findsNothing);
  });

  testWidgets('the site line follows edits to the same link caption', (
    tester,
  ) async {
    await showSheet(tester);
    await pickKind(tester, 'Link');

    final field = nexInputs();
    await enterNexText(tester, field, 'https://example.com/words');
    // The verdict waits for the words to be still.
    await tester.pump(const Duration(milliseconds: 700));
    await tester.pump();

    expect(find.text('example.com'), findsOneWidget);
    expect(find.text('That does not look like a link.'), findsNothing);

    await enterNexText(tester, field, 'Read later https://example.com/words');
    await tester.pumpAndSettle();
    expect(find.text('example.com · Read later'), findsOneWidget);

    await enterNexText(tester, field, 'Read today https://example.com/words');
    await tester.pumpAndSettle();
    expect(find.text('example.com · Read today'), findsOneWidget);
  });

  testWidgets('text changes rearm the verdict pause, caret moves do not', (
    tester,
  ) async {
    await showSheet(tester);
    await pickKind(tester, 'Link');

    final field = nexInputs();
    await enterNexText(tester, field, 'not a link');
    await tester.pump(const Duration(milliseconds: 700));
    await tester.pump();
    expect(find.text('That does not look like a link.'), findsOneWidget);

    nexInputController(tester, field).selection = const TextSelection.collapsed(
      offset: 0,
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 250));
    expect(find.text('That does not look like a link.'), findsOneWidget);

    // More words, no flip: the red line steps aside while they arrive.
    await enterNexText(tester, field, 'not a link at all');
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 250));
    expect(find.text('That does not look like a link.'), findsNothing);

    await tester.pump(const Duration(milliseconds: 700));
    await tester.pump();
    expect(find.text('That does not look like a link.'), findsOneWidget);
  });

  testWidgets('Send says where the words are going, as the words change', (
    tester,
  ) async {
    await showSheet(tester);
    await pickKind(tester, 'Link');
    final send = find.byKey(const ValueKey('capture-send'));

    final field = nexInputs();
    await enterNexText(tester, field, 'hello there');
    await tester.pumpAndSettle();
    // Not an address: Send keeps the words as the note they already are.
    expect(
      find.descendant(of: send, matching: find.byKey(const ValueKey('note'))),
      findsOneWidget,
    );

    await enterNexText(tester, field, 'https://example.com/words');
    await tester.pumpAndSettle();
    // An address: Send sends, as its glyph always said it would.
    expect(
      find.descendant(of: send, matching: find.byKey(const ValueKey('up'))),
      findsOneWidget,
    );
  });
}
