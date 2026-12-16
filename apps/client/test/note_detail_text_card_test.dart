import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nex_client/l10n/app_localizations.dart';
import 'package:nex_client/platform/nex_services.dart';
import 'package:nex_client/screens/note_detail_sheet.dart';
import 'package:nex_client/widgets/folded_note.dart';
import 'package:nex_core/nex_core.dart' show AttachmentKind;
import 'package:nex_ui/nex_ui.dart';

import 'support/nex_harness.dart';

void main() {
  for (final (language, dark) in [('fa', false), ('en', true)]) {
    testWidgets('main text has its own soft reading surface ($language)', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(356, 820);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final h = await NexTestHarness.create();
      addTearDown(h.dispose);
      final rtl = language == 'fa';
      final locale = Locale(language);
      final l = lookupAppLocalizations(locale);
      final note = (await tester.runAsync(() async {
        final n = (await h.services.captureText(
          rtl
              ? 'متن اصلی برای بررسی خوانایی'
              : 'Plain note for the reading surface',
        ))!;
        await h.services.setCaption(
          n.id,
          rtl ? 'توضیح کوتاه' : 'Short caption',
        );
        await h.services.addTag(noteId: n.id, name: 'Testing');
        await h.services.attachBytes(
          n.id,
          Uint8List.fromList([110, 101, 120]),
          kind: AttachmentKind.file,
          extension: '.txt',
        );
        return n;
      }))!;
      final theme = dark ? nexOledNightTheme() : nexSoftLightTheme();
      await tester.pumpWidget(
        MaterialApp(
          locale: locale,
          theme: theme,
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
      final box = find.byKey(const ValueKey('detail-note-text-card'));
      final body = find.descendant(of: box, matching: find.byType(FoldedNote));
      final bodyText = find.descendant(
        of: body,
        matching: find.byType(NexLinkText),
      );
      final decoration =
          tester.widget<DecoratedBox>(box).decoration as BoxDecoration;
      expect(decoration.borderRadius, BorderRadius.circular(NexRadius.xl));
      expect(
        decoration.color!.computeLuminance(),
        greaterThan(
          theme.colorScheme.surfaceContainerLowest.computeLuminance(),
        ),
      );
      expect(
        nexContrast(theme.textTheme.bodyLarge!.color!, decoration.color!),
        greaterThanOrEqualTo(4.5),
      );
      final style = tester.widget<NexLinkText>(bodyText).style!;
      expect(style.fontSize, theme.textTheme.bodyLarge!.fontSize! + 1);
      expect(style.color, theme.textTheme.bodyLarge!.color);
      expect(style.fontWeight, theme.textTheme.bodyLarge!.fontWeight);
      expect(style.height, 1.62);

      double start(Finder f) =>
          rtl ? tester.getTopRight(f).dx : tester.getTopLeft(f).dx;
      final edge = start(body);
      expect((edge - start(box)).abs(), NexSpacing.sm + NexSpacing.xs);
      for (final metadata in [
        find.byKey(const ValueKey('detail-filled-caption')),
        find.text(l.attachmentsTitle),
        find.byType(TagChip),
      ]) {
        expect(start(metadata), closeTo(edge, 0.1));
      }
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
      await tester.pumpAndSettle();
      await tester.runAsync(h.dispose);
    });
  }
}
