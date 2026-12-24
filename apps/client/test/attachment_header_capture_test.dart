import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nex_client/l10n/app_localizations.dart';
import 'package:nex_client/platform/nex_services.dart';
import 'package:nex_client/screens/note_detail_sheet.dart';
import 'package:nex_core/nex_core.dart' show AttachmentKind;
import 'package:nex_ui/nex_ui.dart';

import 'support/nex_harness.dart';

void main() {
  const output = String.fromEnvironment('NEX_POLISH_CAPTURE');
  for (final fa in [false, true]) {
    testWidgets('combined attachment heading on a phone (fa=$fa)', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      if (output.isNotEmpty) {
        await tester.runAsync(() async {
          final latin = FontLoader(nexLatinFont)
            ..addFont(rootBundle.load('assets/fonts/Inter-subset.ttf'));
          final persian = FontLoader(nexPersianFont)
            ..addFont(rootBundle.load('assets/fonts/VazirmatnVariable.ttf'));
          final icons = FontLoader('MaterialIcons')
            ..addFont(
              File(
                '${Platform.environment['FLUTTER_ROOT']}/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf',
              ).readAsBytes().then((bytes) => ByteData.sublistView(bytes)),
            );
          await latin.load();
          await persian.load();
          await icons.load();
        });
      }
      final h = await NexTestHarness.create();
      addTearDown(h.dispose);
      final note = (await tester.runAsync(() async {
        final note = (await h.services.captureText(
          fa ? 'یادداشت آزمایشی' : 'A sample note',
        ))!;
        await h.services.attachBytes(
          note.id,
          Uint8List(150 * 1024),
          kind: AttachmentKind.file,
          extension: '.txt',
        );
        await h.services.attachBytes(
          note.id,
          Uint8List(157 * 1024),
          kind: AttachmentKind.file,
          extension: '.txt',
        );
        return note;
      }))!;
      final boundary = GlobalKey();
      await tester.pumpWidget(
        RepaintBoundary(
          key: boundary,
          child: MaterialApp(
            debugShowCheckedModeBanner: false,
            theme: fa
                ? nexOledNightTheme(fontFamily: nexPersianFont)
                : nexSoftLightTheme(fontFamily: nexLatinFont),
            locale: Locale(fa ? 'fa' : 'en'),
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
        ),
      );
      await tester.pumpAndSettle();
      final summary = find.byKey(const ValueKey('attachments-summary'));
      expect(
        tester.widget<Text>(summary).data,
        fa ? '(۲ فایل · \u2066۳۰۷ KB\u2069)' : '(2 files · 307 KB)',
      );
      expect(find.byKey(const ValueKey('attachments-size')), findsNothing);
      expect(tester.takeException(), isNull);
      if (output.isNotEmpty) {
        await tester.runAsync(() async {
          final image =
              await (boundary.currentContext!.findRenderObject()!
                      as RenderRepaintBoundary)
                  .toImage(pixelRatio: 2);
          final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
          final dir = Directory(output)..createSync(recursive: true);
          await File('${dir.path}/attachments_${fa ? 'fa' : 'en'}.png')
              .writeAsBytes(bytes!.buffer.asUint8List());
          image.dispose();
        });
      }
      await tester.pumpWidget(const SizedBox());
      await tester.pumpAndSettle();
      await tester.runAsync(h.dispose);
    });
  }
}
