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
  for (var mask = 0; mask < 8; mask++) {
    final hasCaption = mask & 4 != 0;
    final hasTag = mask & 2 != 0;
    final hasAttachment = mask & 1 != 0;
    testWidgets('filled sections precede empty actions: caption=$hasCaption '
        'tag=$hasTag attachment=$hasAttachment', (tester) async {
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
      const locale = Locale('fa');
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
      expect(tagAction, findsOneWidget);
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
          lessThan(tester.getCenter(empty[i - 1]).dx),
        );
        final leading = tester.getRect(empty[i - 1]);
        final trailing = tester.getRect(empty[i]);
        expect(leading.left - trailing.right, closeTo(NexSpacing.xs, 0.1));
      }
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
      await tester.pumpAndSettle();
      await tester.runAsync(h.dispose);
    });
  }
}
