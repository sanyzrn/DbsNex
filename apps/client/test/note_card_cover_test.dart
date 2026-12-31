import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nex_client/l10n/app_localizations.dart';
import 'package:nex_client/platform/hold_menu.dart';
import 'package:nex_client/platform/nex_services.dart';
import 'package:nex_client/screens/note_detail_sheet.dart';
import 'package:nex_client/screens/settings_sheet.dart';
import 'package:nex_client/widgets/note_grid_card.dart';
import 'package:nex_client/widgets/note_card_cover_sheet.dart';
import 'package:nex_core/nex_core.dart';
import 'package:nex_ui/nex_ui.dart';

import 'support/nex_harness.dart';

void main() {
  late NexTestHarness h;
  late Note note;
  final cover = NoteCardCover(
    background: '#006644',
    foreground: '#FFDD77',
    text: 'روی کارت',
  );

  setUp(() async {
    h = await NexTestHarness.create(
      preferences: {'appearance.timeline_grid': false},
    );
    note = (await h.services.captureText('The actual note content'))!;
    await h.services.refreshTimeline();
  });
  tearDown(() => h.dispose());

  Future<void> open(WidgetTester tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(412, 1000);
    addTearDown(tester.view.reset);
    await tester.pumpWidget(h.app());
    await tester.pumpAndSettle();
  }

  Finder card() => find.byWidgetPredicate(
    (w) =>
        (w is NoteCard && w.note.id == note.id) ||
        (w is NexNoteGridCard && w.note.id == note.id),
  );

  testWidgets('cover is absent from the default hold menu', (tester) async {
    await h.preferences.setCardDensity(NexCardDensity.standard);
    await open(tester);
    await tester.longPress(card());
    await tester.pumpAndSettle();
    expect(find.text('Cover'), findsNothing);
    expect(find.text('Select'), findsOneWidget);
    expect(find.text('Pin'), findsOneWidget);
  });

  testWidgets('Settings Hold menu lets the user enable and disable cover', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 3200);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('en'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(
          body: SettingsSheet(services: h.services, preferences: h.preferences),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('settings-category-gestures')));
    await tester.pumpAndSettle();
    final choice = find.byKey(const ValueKey('hold-action-cover'));
    expect(choice, findsOneWidget);
    expect(h.preferences.holdMenuActions, isNot(contains(NexHoldAction.cover)));
    await tester.ensureVisible(choice);
    await tester.tap(choice);
    await tester.pumpAndSettle();
    expect(h.preferences.holdMenuActions, contains(NexHoldAction.cover));
    expect(h.preferences.holdMenuActions, contains(NexHoldAction.copy));
    expect(h.preferences.holdMenuActions, contains(NexHoldAction.delete));
    await tester.tap(choice);
    await tester.pumpAndSettle();
    expect(
      h.preferences.holdMenuActions,
      unorderedEquals(NexHoldAction.defaults),
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('disabled hold menu choice does not delete a saved cover', (
    tester,
  ) async {
    await h.preferences.setCardDensity(NexCardDensity.standard);
    await h.preferences.setHoldMenuActions([NexHoldAction.cover]);
    await h.services.setNoteCardCover(note.id, cover);
    await h.preferences.setHoldMenuActions(NexHoldAction.defaults);
    await open(tester);
    expect(find.byKey(const ValueKey('note-card-cover')), findsOneWidget);
    await tester.longPress(card());
    await tester.pumpAndSettle();
    expect(find.text('Cover'), findsNothing);
    expect(find.text('Select'), findsOneWidget);
    expect((await h.services.worker.getById(note.id))!.cardCover, cover);
  });

  testWidgets('cover can be set, edited and removed only through hold menu', (
    tester,
  ) async {
    await h.preferences.setHoldMenuActions([
      NexHoldAction.copy,
      NexHoldAction.cover,
    ]);
    await h.preferences.setCardDensity(NexCardDensity.standard);
    await open(tester);
    final before = tester.getSize(card());
    expect(find.text('Cover'), findsNothing);
    await tester.longPress(card());
    await tester.pumpAndSettle();
    await tester.tap(find.text('Cover'));
    await tester.pumpAndSettle();
    expect(find.byType(NoteCardCoverSheet), findsOneWidget);
    await tester.enterText(
      find.byKey(const ValueKey('cover-text')),
      'My cover',
    );
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('cover-preview')), findsNothing);
    expect(
      find.descendant(
        of: find.byType(NoteCardCoverSheet),
        matching: find.byType(NexCardCoverFace),
      ),
      findsNothing,
    );
    expect(
      tester
          .widget<TextField>(find.byKey(const ValueKey('cover-text')))
          .maxLength,
      NoteCardCover.maxCharacters,
    );
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    expect(find.byType(NoteCardCoverSheet), findsNothing);
    expect(find.byKey(const ValueKey('note-card-cover')), findsOneWidget);
    expect(tester.getSize(card()), before);
    final saved = (await h.services.worker.getById(note.id))!;
    expect(saved.content, note.content);
    expect(saved.cardCover?.text, 'My cover');
    await tester.tap(find.byKey(const ValueKey('note-card-cover')));
    await tester.pumpAndSettle();
    expect(find.byType(NoteDetailSheet), findsOneWidget);
    expect(find.text(note.content!), findsWidgets);
    expect(find.text('Cover'), findsNothing);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();

    await tester.longPress(card());
    await tester.pumpAndSettle();
    await tester.tap(find.text('Cover'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Remove cover'));
    await tester.pumpAndSettle();
    expect(find.byType(NexCardCoverFace), findsNothing);
    expect((await h.services.worker.getById(note.id))!.cardCover, isNull);
    expect(tester.getSize(card()), before);
  });

  testWidgets('list and grid retain dimensions and colors at every density', (
    tester,
  ) async {
    await h.preferences.setLocale('fa');
    await open(tester);
    for (final grid in [false, true]) {
      await h.preferences.setTimelineGrid(grid);
      for (final density in NexCardDensity.values) {
        await h.preferences.setCardDensity(density);
        await h.services.setNoteCardCover(note.id, null);
        await tester.pumpAndSettle();
        final before = tester.getSize(card());
        await h.services.setNoteCardCover(note.id, cover);
        await tester.pumpAndSettle();
        final face = find.byKey(const ValueKey('note-card-cover'));
        expect(tester.getSize(card()), before, reason: '$grid $density');
        final widget = tester.widget<NexCardCoverFace>(face);
        expect(widget.cover, cover);
        final mark = find.byKey(ValueKey('note-pick-${note.id}'));
        expect(
          tester.getCenter(find.text(cover.text)).dy,
          closeTo(tester.getCenter(face).dy, 1),
        );
        expect(
          tester.getRect(mark).overlaps(tester.getRect(find.text(cover.text))),
          isFalse,
        );
        await tester.tap(mark);
        await tester.pumpAndSettle();
        expect(tester.widget<NexCardCoverFace>(face).selected, isTrue);
        await tester.tap(find.byKey(ValueKey('pick-shield-${note.id}')));
        await tester.pumpAndSettle();
        expect(tester.widget<NexCardCoverFace>(face).selected, isNull);
        final paint = tester.widget<Material>(
          find.descendant(of: face, matching: find.byType(Material)).first,
        );
        expect(paint.color, const Color(0xFF006644));
        expect(
          tester.widget<Text>(find.text(cover.text)).style!.color,
          const Color(0xFFFFDD77),
        );
        expect(tester.takeException(), isNull);
      }
    }
  });
}
