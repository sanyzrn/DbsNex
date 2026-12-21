import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nex_client/l10n/app_localizations.dart';
import 'package:nex_client/platform/nex_services.dart';
import 'package:nex_client/screens/tag_manager_screen.dart';

import 'support/nex_harness.dart';

/// Merging one tag into another moves every note that carries the source.
/// It used to happen on the tap of the target row — no word, no way back —
/// while deleting a tag in the same screen had always confirmed. It
/// confirms now, naming both tags and the notes that follow them.
void main() {
  testWidgets('merge names its cost, and cancel costs nothing', (tester) async {
    final harness = await NexTestHarness.create(name: 'nex_tag_merge_');
    addTearDown(harness.dispose);

    final note = await harness.services.captureText('carries the source tag');
    await harness.services.addTag(noteId: note!.id, name: 'alpha');
    await harness.services.createTag('beta');
    await harness.services.refreshTimeline();

    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: TagManagerScreen(
          services: harness.services,
          preferences: harness.preferences,
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('alpha'), findsOneWidget);
    expect(find.text('beta'), findsOneWidget);

    // alpha's row menu → Merge → the target sheet → beta. The sheet's row
    // is the last 'beta' on screen: the manager's own list is behind the
    // sheet, still built, still findable.
    await tester.tap(find.byIcon(Icons.more_vert).first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Merge'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('beta').last);
    await tester.pumpAndSettle();

    // The confirmation: one note moves, said with both names.
    expect(find.text('Merge tags?'), findsOneWidget);
    expect(find.textContaining('1 note carrying'), findsOneWidget);
    expect(find.textContaining('alpha'), findsWidgets);
    expect(find.textContaining('beta'), findsWidgets);

    // Cancel keeps both tags where they were.
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(find.text('alpha'), findsOneWidget);
    expect(find.text('beta'), findsOneWidget);
    expect(find.textContaining('1 note carrying'), findsNothing);
  });

  testWidgets('renaming a tag validates the name before it touches notes', (
    tester,
  ) async {
    final harness = await NexTestHarness.create(name: 'nex_tag_rename_');
    addTearDown(harness.dispose);
    final note = await harness.services.captureText('carries the source tag');
    await harness.services.addTag(noteId: note!.id, name: 'alpha');
    await harness.services.createTag('beta');

    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: TagManagerScreen(
          services: harness.services,
          preferences: harness.preferences,
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byType(FloatingActionButton));
    await tester.pumpAndSettle();
    final create = find.byType(TextField);
    await tester.enterText(create, '  ');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pumpAndSettle();
    expect(find.text('Enter a name.'), findsOneWidget);
    await tester.enterText(create, ' BeTa ');
    await tester.pumpAndSettle();
    expect(
      tester.widget<FilledButton>(find.byType(FilledButton)).onPressed,
      isNull,
    );
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('alpha'));
    await tester.pumpAndSettle();
    final field = find.byType(TextField);
    final rename = find.widgetWithText(TextButton, 'Rename');
    await tester.enterText(field, '  ');
    await tester.pump();
    expect(find.text('Enter a tag name.'), findsOneWidget);
    expect(tester.widget<TextButton>(rename).onPressed, isNull);

    await tester.enterText(field, ' beta ');
    await tester.pump();
    expect(find.text('A tag with this name already exists.'), findsOneWidget);
    expect(tester.widget<TextButton>(rename).onPressed, isNull);

    await tester.enterText(field, 'new name');
    await tester.pump();
    await tester.tap(rename);
    await tester.pumpAndSettle();
    expect(find.text('new name'), findsOneWidget);
    expect(find.text('beta'), findsOneWidget);
    final tags = await harness.services.tagUsage();
    expect(tags.singleWhere((tag) => tag.tag.name == 'new name').count, 1);
  });

  testWidgets('confirmed, the merge happens and says where the notes went', (
    tester,
  ) async {
    final harness = await NexTestHarness.create(name: 'nex_tag_merge2_');
    addTearDown(harness.dispose);

    final note = await harness.services.captureText('carries the source tag');
    await harness.services.addTag(noteId: note!.id, name: 'alpha');
    await harness.services.createTag('beta');
    await harness.services.refreshTimeline();

    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: TagManagerScreen(
          services: harness.services,
          preferences: harness.preferences,
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byIcon(Icons.more_vert).first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Merge'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('beta').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Merge').last);
    await tester.pumpAndSettle();

    // alpha is gone — its one note wears beta now — and the banner says the
    // name of the tag that kept the notes.
    expect(find.text('alpha'), findsNothing);
    expect(find.textContaining('Merged into beta'), findsOneWidget);
  });
}
