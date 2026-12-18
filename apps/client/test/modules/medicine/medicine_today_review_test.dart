import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nex_client/modules/medicine/medicine_models.dart';
import 'package:nex_client/modules/medicine/medicine_today_page.dart';
import 'package:nex_client/modules/module_api.dart';

import 'medicine_upgrade_support.dart';

void main() {
  final now = DateTime(2026, 11, 27, 12, 30);
  const output = String.fromEnvironment('NEX_CAPTURE');
  for (final language in ['en', 'fa']) {
    final persian = language == 'fa';
    final font = persian ? 'Vazirmatn' : 'Inter';
    for (final appearance in ['light', 'dark', 'night']) {
      final theme = switch (appearance) {
        'dark' => nexSoftDarkTheme(fontFamily: font),
        'night' => nexNightTheme(fontFamily: font),
        _ => nexSoftLightTheme(fontFamily: font),
      };
      for (final compact in [false, true]) {
        final size = compact ? 'compact' : 'regular';
        testWidgets('Today renders in $language $appearance at $size', (
          tester,
        ) async {
          tester.view.devicePixelRatio = 1;
          tester.view.physicalSize = compact
              ? const Size(320, 520)
              : const Size(390, 844);
          addTearDown(tester.view.resetDevicePixelRatio);
          addTearDown(tester.view.resetPhysicalSize);
          final h = await upgradeHarness();
          final store = NexModuleStore(h.services, 'medicine');
          await store.put('medicine', 'm1', {
            'v': 3,
            'name': persian ? 'داروی نمونهٔ روزانه' : 'Daily example medicine',
            'person': {'name': persian ? 'سارا' : 'Sara'},
            'times': ['08:00', '11:00', '14:00', '20:00'],
          });
          await store.put('medicine', 'm2', {
            'v': 3,
            'name': persian ? 'داروی نمونهٔ دوم' : 'Second example medicine',
            'times': ['09:00'],
          });
          await store.put(
            'dose',
            'taken-in-morning',
            MedicineModels.doseBody(
              medicineId: 'm1',
              action: 'taken',
              at: DateTime(2026, 11, 27, 8),
              slot: '08:00',
              recordedAt: DateTime(2026, 11, 27, 8, 24),
            ),
          );
          await store.put(
            'dose',
            'skip-in-morning',
            MedicineModels.doseBody(
              medicineId: 'm1',
              action: 'skipped',
              at: DateTime(2026, 11, 27, 11),
              slot: '11:00',
              recordedAt: DateTime(2026, 11, 27, 11, 12),
            ),
          );
          await tester.runAsync(() async {
            final uiFont = FontLoader(font)
              ..addFont(
                rootBundle.load(
                  persian
                      ? 'assets/fonts/VazirmatnVariable.ttf'
                      : 'assets/fonts/Inter-subset.ttf',
                ),
              );
            final iconFont = FontLoader('MaterialIcons')
              ..addFont(rootBundle.load('fonts/MaterialIcons-Regular.otf'));
            await Future.wait([uiFont.load(), iconFont.load()]);
          });
          final boundary = GlobalKey();
          await tester.pumpWidget(
            RepaintBoundary(
              key: boundary,
              child: MaterialApp(
                theme: theme,
                locale: Locale(language),
                debugShowCheckedModeBanner: false,
                localizationsDelegates: AppLocalizations.localizationsDelegates,
                supportedLocales: AppLocalizations.supportedLocales,
                builder: (context, child) => MediaQuery(
                  data: MediaQuery.of(context).copyWith(
                    textScaler: TextScaler.linear(compact ? 2 : 1),
                    disableAnimations: true,
                  ),
                  child: child!,
                ),
                home: MedicineTodayPage(store: store, clock: () => now),
              ),
            ),
          );
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
          final hero = find.byKey(const ValueKey('medicine-today-next'));
          final time = find.descendant(
            of: hero,
            matching: find.text(persian ? '۱۴:۰۰' : '14:00'),
          );
          expect(time, findsOneWidget);
          expect(
            nexContrast(
              tester.widget<Text>(time).style!.color!,
              tester.widget<NexSurface>(hero).color,
            ),
            greaterThanOrEqualTo(4.5),
          );
          if (output.isNotEmpty) {
            await _capture(tester, boundary, '${language}_${appearance}_$size');
          }

          final list = find.byType(Scrollable).first;
          final logged = find.text(
            persian ? 'زمان ثبت · ۰۸:۲۴' : 'Recorded · 08:24',
          );
          await tester.scrollUntilVisible(logged, 160, scrollable: list);
          expect(logged, findsOneWidget);
          final status = find.text(persian ? 'مصرف ثبت شد' : 'Taken');
          expect(
            nexContrast(
              tester.widget<Text>(status).style!.color!,
              theme.colorScheme.primaryContainer,
            ),
            greaterThanOrEqualTo(4.5),
          );
          final undo = find.byKey(
            const ValueKey('medicine-today-correct-2026-11-27-m1-08:00'),
          );
          await tester.ensureVisible(undo);
          await tester.pumpAndSettle();
          expect(tester.getSize(undo).height, greaterThanOrEqualTo(48));
          expect(tester.takeException(), isNull);
          if (output.isNotEmpty && compact) {
            await _capture(tester, boundary, '${language}_${appearance}_logs');
          }

          final late = find.byKey(
            const ValueKey('medicine-today-taken-2026-11-27-m1-20:00'),
          );
          await tester.scrollUntilVisible(late, 160, scrollable: list);
          expect(tester.getSize(late).height, greaterThanOrEqualTo(48));
          expect(tester.takeException(), isNull);
          await tester.pumpWidget(const SizedBox.shrink());
        });
      }
    }
  }
}

Future<void> _capture(
  WidgetTester tester,
  GlobalKey boundary,
  String name,
) async {
  await tester.runAsync(() async {
    final render =
        boundary.currentContext!.findRenderObject()! as RenderRepaintBoundary;
    final image = await render.toImage();
    final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
    const output = String.fromEnvironment('NEX_CAPTURE');
    final dir = Directory(output)..createSync(recursive: true);
    await File('${dir.path}/medicine_today_$name.png')
        .writeAsBytes(bytes!.buffer.asUint8List());
    image.dispose();
  });
}
