import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nex_client/l10n/app_localizations.dart';
import 'package:nex_client/platform/nex_services.dart';
import 'package:nex_client/screens/note_detail_sheet.dart';
import 'package:nex_client/screens/timeline_screen.dart';

import 'support/nex_harness.dart';

/// Home and note management polish: the list keeps the reader's place across
/// search and filters, and open search results never keep a deleted note.
void main() {
  Future<NexTestHarness> createHarness(WidgetTester tester) async {
    tester.view.physicalSize = const Size(400, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final harness = await NexTestHarness.create(name: 'nex_home_items_ux_');
    addTearDown(harness.dispose);
    return harness;
  }

  Future<void> pumpApp(WidgetTester tester, NexTestHarness harness) async {
    await tester.pumpWidget(harness.app());
    await tester.pumpAndSettle();
  }

  double homeOffset(WidgetTester tester) => tester
      .state<ScrollableState>(
        find
            .descendant(
              of: find.byType(CustomScrollView).first,
              matching: find.byType(Scrollable),
            )
            .first,
      )
      .position
      .pixels;

  testWidgets('closing search restores where the reader was on home', (
    tester,
  ) async {
    final harness = await createHarness(tester);
    for (var i = 0; i < 30; i++) {
      await harness.services.captureText('Home note $i');
    }
    await harness.services.refreshTimeline();
    await pumpApp(tester, harness);

    await tester.drag(
      find.byType(CustomScrollView).first,
      const Offset(0, -1200),
    );
    await tester.pumpAndSettle();
    final before = homeOffset(tester);
    expect(before, greaterThan(200));

    await tester.tap(find.byType(TextField).first);
    await tester.pumpAndSettle();
    expect(homeOffset(tester), closeTo(0, 1));

    await tester.tap(find.byTooltip('Close'));
    await tester.pumpAndSettle();
    expect(homeOffset(tester), closeTo(before, 1));
  });

  testWidgets('a filter opens at the top and clearing it restores home', (
    tester,
  ) async {
    final harness = await createHarness(tester);
    for (var i = 0; i < 10; i++) {
      await harness.services.captureText('Older note $i');
    }
    for (var i = 0; i < 12; i++) {
      final note = await harness.services.captureText('Work match $i');
      await harness.services.addTag(noteId: note!.id, name: 'Work');
    }
    for (var i = 0; i < 20; i++) {
      await harness.services.captureText('Other note $i');
    }
    await harness.services.refreshTimeline();
    await pumpApp(tester, harness);

    await tester.drag(
      find.byType(CustomScrollView).first,
      const Offset(0, -2500),
    );
    await tester.pumpAndSettle();
    final before = homeOffset(tester);
    expect(before, greaterThan(1000));

    await tester.tap(find.text('Work').first);
    await tester.pumpAndSettle();
    final timeline = tester.state<TimelineScreenState>(
      find.byType(TimelineScreen),
    );
    expect(timeline.model.notes, hasLength(12));
    expect(
      homeOffset(tester),
      closeTo(0, 1),
      reason: 'the first filtered note must be at the top, not off screen',
    );
    expect(find.text('Work match 11'), findsOneWidget);

    // Tapping the active tag again clears the filter; the reader returns to
    // the place the filter found them.
    await tester.tap(find.text('Work').first);
    await tester.pumpAndSettle();
    expect(timeline.model.filtering, isFalse);
    expect(homeOffset(tester), closeTo(before, 1));
  });

  testWidgets('deleting a search result drops it, and Undo brings it back', (
    tester,
  ) async {
    final harness = await createHarness(tester);
    await harness.services.captureText('platypus rare note');
    await harness.services.captureText('something else');
    await harness.services.refreshTimeline();
    await pumpApp(tester, harness);

    await tester.tap(find.byType(TextField).first);
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).first, 'platypus');
    await tester.pump(const Duration(milliseconds: 250));
    await tester.pumpAndSettle();
    expect(find.text('platypus rare note'), findsOneWidget);

    await tester.tap(find.text('platypus rare note'));
    await tester.pumpAndSettle();
    final sheet = find.byType(NoteDetailSheet);
    expect(sheet, findsOneWidget);
    await tester.tap(
      find.descendant(of: sheet, matching: find.byIcon(Icons.more_horiz)),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Delete'));
    await tester.pumpAndSettle();

    expect(sheet, findsNothing);
    expect(
      find.text('platypus rare note'),
      findsNothing,
      reason: 'open search results must not keep a deleted note',
    );
    final l10n = AppLocalizations.of(
      tester.element(find.byType(TimelineScreen)),
    );
    expect(find.text(l10n.undo), findsOneWidget);

    await tester.tap(find.text(l10n.undo));
    await tester.pumpAndSettle();
    expect(
      find.text('platypus rare note'),
      findsOneWidget,
      reason: 'Undo restores the note in the results still on screen',
    );
  });
}
