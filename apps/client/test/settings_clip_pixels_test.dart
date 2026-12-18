import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nex_client/l10n/app_localizations.dart';
import 'package:nex_client/screens/settings_sheet.dart';
import 'package:nex_ui/nex_ui.dart';

import 'support/nex_harness.dart';

void main() {
  testWidgets('a settings card is visibly rounded at each fixed scroll edge', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 580);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final h = await NexTestHarness.create(onboarded: false);
    addTearDown(h.dispose);
    if (Platform.environment.containsKey('NEX_EDGE_SHOTS')) {
      await tester.runAsync(() async {
        for (final (family, path) in [
          ('Inter', 'assets/fonts/Inter-subset.ttf'),
        ]) {
          await (FontLoader(family)..addFont(rootBundle.load(path))).load();
        }
        final flutter = Platform.environment['FLUTTER_ROOT']!;
        await (FontLoader('MaterialIcons')..addFont(
              File(
                '$flutter/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf',
              ).readAsBytes().then((bytes) => ByteData.sublistView(bytes)),
            ))
            .load();
      });
    }
    const shot = ValueKey('settings-edge-shot');
    await tester.pumpWidget(
      RepaintBoundary(
        key: shot,
        child: MaterialApp(
          theme: nexLightTheme(),
          debugShowCheckedModeBanner: false,
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: SettingsSheet(services: h.services, preferences: h.preferences),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final list = find.byKey(const ValueKey('settings-home'));
    final scroll = find.descendant(of: list, matching: find.byType(Scrollable));
    final position = tester.state<ScrollableState>(scroll).position;
    final frame = tester.getRect(find.byType(NexScrollFrame));
    final search = find.byKey(const ValueKey('settings-search-surface'));
    final originalBottom = tester.getRect(search);
    final originalTop = tester.getRect(find.byType(NexAppBar));
    final cards = find.descendant(of: list, matching: find.byType(NexSurface));
    final colors = <(List<int>, List<int>, List<int>, List<int>)>[];
    for (final top in [true, false]) {
      final border = top ? frame.top : frame.bottom;
      Rect? crossing;
      for (
        var offset = top ? 160.0 : 32.0;
        offset < position.maxScrollExtent;
        offset += 12
      ) {
        position.jumpTo(offset);
        await tester.pumpAndSettle();
        for (final candidate in cards.evaluate()) {
          final box = candidate.renderObject as RenderBox;
          if (!box.hasSize) continue;
          final bounds = box.localToGlobal(Offset.zero) & box.size;
          if (bounds.width > frame.width - 40 &&
              bounds.top < border - 34 &&
              bounds.bottom > border + 34) {
            crossing = bounds;
            break;
          }
        }
        if (crossing != null) break;
      }
      expect(crossing, isNotNull);
      final card = crossing!;
      final y = (top ? frame.top + 2 : frame.bottom - 3).round();
      final x = (card.left + 2).round();
      final rx = (card.right - 3).round();
      final boundary = tester.renderObject<RenderRepaintBoundary>(
        find.byKey(shot),
      );
      final row = await tester.runAsync(() async {
        final image = await boundary.toImage();
        try {
          final byteData = (await image.toByteData(
            format: ui.ImageByteFormat.rawRgba,
          ))!;
          List<int> pixel(int x) => List.generate(
            4,
            (i) => byteData.getUint8((y * image.width + x) * 4 + i),
          );
          if (Platform.environment['NEX_EDGE_SHOTS'] case final dir?) {
            final png = (await image.toByteData(
              format: ui.ImageByteFormat.png,
            ))!;
            File('$dir/${top ? 'top' : 'bottom'}.png')
                .writeAsBytesSync(png.buffer.asUint8List());
          }
          return (pixel(x), pixel(rx), pixel(4), pixel(x + 24));
        } finally {
          image.dispose();
        }
      });
      colors.add(row!);
      expect(tester.getRect(search), originalBottom);
      expect(tester.getRect(find.byType(NexAppBar)), originalTop);
    }
    for (final (left, right, background, inside) in colors) {
      expect(left, background);
      expect(right, background);
      expect(inside, isNot(background));
    }
  });
}
