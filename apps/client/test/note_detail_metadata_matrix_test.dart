import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nex_client/l10n/app_localizations.dart';
import 'package:nex_client/platform/nex_services.dart';
import 'package:nex_client/screens/note_detail_sheet.dart';
import 'package:nex_core/nex_core.dart' show AttachmentKind;
import 'package:nex_ui/nex_ui.dart';

import 'support/nex_harness.dart';

void main() {
  for (final (language, mask) in [
    for (var mask = 0; mask < 8; mask++) ('fa', mask),
    ('en', 0),
    ('en', 3),
  ]) {
    final hasCaption = mask & 4 != 0;
    final hasTag = mask & 2 != 0;
    final hasAttachment = mask & 1 != 0;
    testWidgets('filled sections precede empty actions: caption=$hasCaption '
        'tag=$hasTag attachment=$hasAttachment ($language)', (tester) async {
      tester.view.physicalSize = const Size(356, 820);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final h = await NexTestHarness.create();
      addTearDown(h.dispose);
      const tagName = 'Checklist tag';
      final noteId = (await tester.runAsync(() async {
        final note = (await h.services.captureText('متن یادداشت'))!;
        if (hasCaption) {
          await h.services.setCaption(note.id, 'توضیح ثبت‌شده');
        }
        if (hasTag) {
          await h.services.addTag(noteId: note.id, name: tagName);
        }
        if (hasAttachment) {
          await h.services.attachBytes(
            note.id,
            Uint8List.fromList([110, 101, 120]),
            kind: AttachmentKind.file,
            extension: '.txt',
          );
        }
        return note.id;
      }))!;
      final locale = Locale(language);
      final rtl = language == 'fa';
      await tester.pumpWidget(
        MaterialApp(
          locale: locale,
          theme: nexLightTheme(),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(
            body: NoteDetailSheet(
              services: h.services,
              preferences: h.preferences,
              noteId: noteId,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      final l = lookupAppLocalizations(locale);
      final captionAction = find.byKey(const ValueKey('detail-caption-add'));
      final tagAction = find.widgetWithText(ActionChip, l.tag);
      final attachmentAction = find.byKey(const ValueKey('attachment-add'));
      final filledCaption = find.byKey(const ValueKey('detail-filled-caption'));
      final filledTag = find.text(tagName);
      final attachmentStrip = find.byKey(const ValueKey('attachments-summary'));
      expect(filledCaption, hasCaption ? findsOneWidget : findsNothing);
      expect(find.text(l.caption), hasCaption ? findsNothing : findsOneWidget);
      expect(captionAction, hasCaption ? findsNothing : findsOneWidget);
      expect(find.text(l.noCaption), findsNothing);
      final tagTitle = find.text(l.tags);
      final addAnotherTag = find.byKey(
        const ValueKey('detail-add-another-tag'),
      );
      expect(tagAction, hasTag ? findsNothing : findsOneWidget);
      expect(tagTitle, hasTag ? findsOneWidget : findsNothing);
      expect(addAnotherTag, hasTag ? findsOneWidget : findsNothing);
      if (hasTag) {
        final add = tester.widget<ActionChip>(addAnotherTag);
        expect((add.label as Icon).icon, Icons.add);
        expect(add.tooltip, l.addTag);
        expect(
          tester.getBottomLeft(tagTitle).dy,
          lessThan(tester.getTopLeft(filledTag).dy),
        );
      }
      final attachmentTitle = find.text(l.attachmentsTitle);
      final size = find.byKey(const ValueKey('attachments-size'));
      expect(size, hasAttachment ? findsOneWidget : findsNothing);
      if (hasAttachment) {
        expect(tester.widget<Text>(size).data, matches(r'^\(.+\)$'));
        expect(
          tester.getCenter(size).dy,
          closeTo(tester.getCenter(attachmentTitle).dy, 2),
        );
        final sizeX = tester.getCenter(size).dx;
        final titleX = tester.getCenter(attachmentTitle).dx;
        final countX = tester.getCenter(attachmentStrip).dx;
        expect(sizeX, rtl ? lessThan(titleX) : greaterThan(titleX));
        expect(sizeX, rtl ? greaterThan(countX) : lessThan(countX));
        if (hasTag) {
          expect(
            tester.widget<Text>(tagTitle).style,
            tester.widget<Text>(attachmentTitle).style,
          );
        }
      }
      expect(filledTag, hasTag ? findsOneWidget : findsNothing);
      expect(attachmentStrip, hasAttachment ? findsOneWidget : findsNothing);
      expect(attachmentAction, findsOneWidget);
      expect(
        tester.widget(attachmentAction),
        hasAttachment ? isA<InkWell>() : isA<ActionChip>(),
      );
      final filled = [
        if (hasCaption) filledCaption,
        if (hasAttachment) attachmentStrip,
        if (hasTag) filledTag,
      ];
      for (var i = 1; i < filled.length; i++) {
        expect(
          tester.getTopLeft(filled[i]).dy,
          greaterThan(tester.getBottomLeft(filled[i - 1]).dy),
        );
      }
      final empty = [
        if (!hasCaption) captionAction,
        if (!hasTag) tagAction,
        if (!hasAttachment) attachmentAction,
      ];
      if (empty.isNotEmpty && filled.isNotEmpty) {
        expect(
          tester.getTopLeft(empty.first).dy,
          greaterThan(tester.getBottomLeft(filled.last).dy),
        );
      }
      for (var i = 1; i < empty.length; i++) {
        expect(tester.getCenter(empty[i]).dy, tester.getCenter(empty[0]).dy);
        expect(
          tester.getCenter(empty[i]).dx,
          rtl
              ? lessThan(tester.getCenter(empty[i - 1]).dx)
              : greaterThan(tester.getCenter(empty[i - 1]).dx),
        );
        final leading = tester.getRect(empty[i - 1]);
        final trailing = tester.getRect(empty[i]);
        final gap = rtl
            ? leading.left - trailing.right
            : trailing.left - leading.right;
        expect(gap, closeTo(NexSpacing.xs, 0.1));
      }
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
      await tester.pumpAndSettle();
      await tester.runAsync(h.dispose);
    });
  }
}
