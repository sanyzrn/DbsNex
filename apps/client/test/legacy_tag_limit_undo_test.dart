import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nex_client/l10n/app_localizations.dart';
import 'package:nex_client/platform/nex_services.dart';
import 'package:nex_client/screens/note_detail_sheet.dart';
import 'package:nex_ui/nex_ui.dart';
import 'package:sqlite3/sqlite3.dart';

import 'support/nex_harness.dart';

/// A note that predates the three-tag cap can still carry four tags; the
/// picker says so and refuses to add a fifth. Removing one of them, though,
/// is allowed — and Undoing that removal re-adds a tag to a note that is
/// back at the cap. That add used to throw out of the banner's callback: the
/// tag stayed off, the banner was already gone, and the failure only reached
/// the crash log. The undo now says the limit instead of dying quietly.
void main() {
  testWidgets('undoing a removal on a four-tag note says the limit', (
    tester,
  ) async {
    final harness = await NexTestHarness.create(name: 'nex_tag_undo_');
    addTearDown(harness.dispose);

    final note = await harness.services.captureText('carries four old tags');
    for (final name in ['one', 'two', 'three']) {
      await harness.services.addTag(noteId: note!.id, name: name);
    }

    // The fourth tag is what a library written before the cap looks like:
    // written straight to the rows, because every path that would add it
    // today refuses it.
    final raw = sqlite3.open(harness.db.dbPath);
    addTearDown(raw.close);
    raw.execute(
      "INSERT INTO tags (id, name, color, created_at) "
      "VALUES ('legacy-four', 'fourth', NULL, ?)",
      [DateTime.now().toUtc().toIso8601String()],
    );
    raw.execute(
      "INSERT INTO note_tags (note_id, tag_id) VALUES (?, 'legacy-four')",
      [note!.id],
    );
    await harness.services.refreshTimeline();

    tester.view.physicalSize = const Size(800, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('en'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(disableAnimations: true),
          child: child!,
        ),
        home: Scaffold(
          body: NoteDetailSheet(
            services: harness.services,
            noteId: note.id,
            preferences: harness.preferences,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.widgetWithText(NexChip, 'fourth'), findsOneWidget);

    // The ✕ on the fourth tag.
    final chip = find.widgetWithText(NexChip, 'fourth');
    await tester.tap(
      find.descendant(of: chip, matching: find.byType(Icon)).first,
    );
    await tester.pumpAndSettle();

    // The removal happened, and the banner offers Undo.
    expect(
      (await harness.services.getById(note.id))!.tags.map((t) => t.name),
      isNot(contains('fourth')),
    );
    expect(find.text('Undo'), findsOneWidget);

    // Undo: the note is back at the cap, so the re-add cannot land. The
    // limit is said to the reader — not a silent failure.
    await tester.tap(find.text('Undo'));
    await tester.pumpAndSettle();
    expect(find.text('Each note can have at most 3 tags.'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
