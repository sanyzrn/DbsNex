import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nex_client/l10n/app_localizations.dart';
import 'package:nex_client/platform/nex_services.dart';
import 'package:nex_client/screens/note_detail_sheet.dart';
import 'package:nex_client/widgets/nex_paragraph_editor.dart';
import 'package:nex_client/widgets/note_editor_sheet.dart';
import 'package:nex_core/nex_core.dart' show AttachmentKind;
import 'package:nex_ui/nex_ui.dart';

import 'support/nex_harness.dart';

void main() {
  for (final language in ['en', 'fa']) {
    testWidgets('$language text caption and urgency are independent actions', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(356, 820);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final h = await NexTestHarness.create();
      addTearDown(h.dispose);
      final note = (await h.services.captureText(
        'Primary content remains unchanged.',
      ))!;
      await tester.pumpWidget(
        MaterialApp(
          locale: Locale(language),
          theme: nexLightTheme(),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(
            body: NoteDetailSheet(
              services: h.services,
              preferences: h.preferences,
              noteId: note.id,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      final l = AppLocalizations.of(
        tester.element(find.byType(NoteDetailSheet)),
      );
      final addCaption = find.byKey(const ValueKey('detail-caption-add'));
      final addTag = find.widgetWithText(ActionChip, l.tag);
      final addAttachment = find.byKey(const ValueKey('attachment-add'));
      await tester.ensureVisible(addCaption);
      expect(find.text(l.noCaption), findsNothing);
      expect(tester.widget<ActionChip>(addCaption).tooltip, l.addCaption);
      final positions = [
        tester.getCenter(addCaption),
        tester.getCenter(addTag),
        tester.getCenter(addAttachment),
      ];
      expect(positions.map((point) => point.dy).toSet(), hasLength(1));
      for (var i = 1; i < positions.length; i++) {
        expect(
          positions[i].dx,
          language == 'fa'
              ? lessThan(positions[i - 1].dx)
              : greaterThan(positions[i - 1].dx),
        );
      }
      await tester.tap(addCaption);
      await tester.pumpAndSettle();
      final field = find.descendant(
        of: find.byType(NoteEditorSheet),
        matching: find.byType(NexParagraphEditor),
      );
      const caption = 'Separate caption needle260.';
      tester
          .widget<NexParagraphEditor>(field)
          .controller
          .value = const TextEditingValue(
        text: caption,
        selection: TextSelection.collapsed(offset: caption.length),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip(l.save));
      await tester.pumpAndSettle();
      var saved = (await h.services.getById(note.id))!;
      expect(saved.caption, 'Separate caption needle260.');
      expect(saved.content, note.content);
      final filled = find.byKey(const ValueKey('detail-filled-caption'));
      final edit = find.byTooltip(l.editCaption);
      expect(find.text(l.editCaption), findsNothing);
      expect(find.text(l.caption), findsNothing);
      expect(edit, findsOneWidget);
      expect(tester.getSize(edit), const Size.square(nexMinTapTarget));
      final line = find.descendant(
        of: filled,
        matching: find.byWidgetPredicate(
          (w) =>
              w is DecoratedBox &&
              w.decoration is BoxDecoration &&
              (w.decoration as BoxDecoration).border is BorderDirectional,
        ),
      );
      expect(line, findsOneWidget);
      final border =
          (tester.widget<DecoratedBox>(line).decoration as BoxDecoration).border
              as BorderDirectional;
      expect(border.start.width, 2);
      expect(border.end, BorderSide.none);
      expect(
        tester.getCenter(edit).dx,
        language == 'fa'
            ? lessThan(tester.getCenter(line).dx)
            : greaterThan(tester.getCenter(line).dx),
      );
      expect(addCaption, findsNothing);
      await tester.ensureVisible(edit);
      await tester.tap(edit);
      await tester.pumpAndSettle();
      expect(tester.widget<NexParagraphEditor>(field).controller.text, caption);
      Navigator.of(tester.element(find.byType(NoteEditorSheet))).pop();
      await tester.pumpAndSettle();
      await tester.tap(find.byIcon(Icons.more_horiz));
      await tester.pumpAndSettle();
      expect(find.text(l.noteEmoji), findsOneWidget);
      await tester.tap(find.text(l.noteEmoji));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('note-emoji-pick-🔥')));
      await tester.pumpAndSettle();
      saved = (await h.services.getById(note.id))!;
      expect(saved.hasFireMark, isTrue);
      expect(saved.pinnedAt, isNull);
      expect(saved.content, note.content);
      expect(saved.caption, 'Separate caption needle260.');
      await tester.tap(find.byIcon(Icons.more_horiz));
      await tester.pumpAndSettle();
      expect(find.text(l.noteEmoji), findsOneWidget);
      await tester.tap(find.text(l.noteEmoji));
      await tester.pumpAndSettle();
      expect(
        find.descendant(
          of: find.byKey(const ValueKey('note-emoji-pick-🔥')),
          matching: find.byKey(const ValueKey('note-mark-selected')),
        ),
        findsOneWidget,
      );
      await tester.tap(find.byKey(const ValueKey('note-emoji-pick-🔥')));
      await tester.pumpAndSettle();
      expect((await h.services.getById(note.id))!.hasFireMark, isFalse);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
      await tester.pumpAndSettle();
      await tester.runAsync(h.dispose);
    });
  }

  testWidgets('the attachment strip stays above caption and tag actions', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(356, 820);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final h = await NexTestHarness.create();
    addTearDown(h.dispose);
    final (note, attachment) = (await tester.runAsync(() async {
      final note = (await h.services.captureText('نمونهٔ پیوست'))!;
      final attachment = (await h.services.attachBytes(
        note.id,
        Uint8List.fromList([110, 101, 120]),
        kind: AttachmentKind.file,
        extension: '.txt',
      ))!;
      return (note, attachment);
    }))!;
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('fa'),
        theme: nexLightTheme(),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(
          body: NoteDetailSheet(
            services: h.services,
            preferences: h.preferences,
            noteId: note.id,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final l = lookupAppLocalizations(const Locale('fa'));
    final caption = find.byKey(const ValueKey('detail-caption-add'));
    final tag = find.widgetWithText(ActionChip, l.tag);
    final file = find.byKey(ValueKey('attachment-${attachment.id}'));
    final addAnother = find.byKey(const ValueKey('attachment-add'));
    expect(find.text(l.noCaption), findsNothing);
    expect(find.text(l.attachmentsTitle), findsOneWidget);
    expect(find.byKey(const ValueKey('attachments-summary')), findsOneWidget);
    expect(file, findsOneWidget);
    expect(addAnother, findsOneWidget);
    expect(tester.widget(addAnother), isA<InkWell>());
    expect(
      tester.getBottomLeft(file).dy,
      lessThan(tester.getTopLeft(caption).dy),
    );
    expect(tester.getCenter(caption).dy, tester.getCenter(tag).dy);
    expect(tester.getCenter(caption).dx, greaterThan(tester.getCenter(tag).dx));
    await tester.ensureVisible(caption);
    await tester.tap(caption);
    await tester.pumpAndSettle();
    expect(find.byType(NoteEditorSheet), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
    await tester.pumpAndSettle();
    await tester.runAsync(h.dispose);
  });

  testWidgets('existing tags stay above the caption and attachment actions', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(356, 820);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    for (final language in ['en', 'fa']) {
      final h = await NexTestHarness.create();
      addTearDown(h.dispose);
      final note = (await h.services.captureText('Body words.'))!;
      await h.services.addTag(noteId: note.id, name: 'Existing tag');
      await tester.pumpWidget(
        MaterialApp(
          locale: Locale(language),
          theme: nexLightTheme(),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(
            body: NoteDetailSheet(
              services: h.services,
              preferences: h.preferences,
              noteId: note.id,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      final l = AppLocalizations.of(
        tester.element(find.byType(NoteDetailSheet)),
      );
      final caption = find.byKey(const ValueKey('detail-caption-add'));
      final attachment = find.byKey(const ValueKey('attachment-add'));
      final tagAction = find.byKey(const ValueKey('detail-add-another-tag'));
      final existing = find.text('Existing tag');
      expect(find.text(l.noCaption), findsNothing);
      expect(existing, findsOneWidget);
      expect(find.text(l.attachmentsTitle), findsNothing);
      expect(tester.widget<ActionChip>(caption).tooltip, l.addCaption);
      expect(tester.widget<ActionChip>(attachment).tooltip, l.attachAdd);
      expect(tester.getCenter(caption).dy, tester.getCenter(attachment).dy);
      expect(
        tester.getBottomLeft(existing).dy,
        lessThan(tester.getTopLeft(caption).dy),
      );
      expect(
        tester.getBottomLeft(tagAction).dy,
        lessThan(tester.getTopLeft(caption).dy),
      );
      expect(
        tester.getCenter(caption).dx,
        language == 'fa'
            ? greaterThan(tester.getCenter(attachment).dx)
            : lessThan(tester.getCenter(attachment).dx),
      );
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
      await tester.pumpAndSettle();
      await tester.runAsync(h.dispose);
    }
  });
}
