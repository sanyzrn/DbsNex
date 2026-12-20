import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nex_client/l10n/app_localizations.dart';
import 'package:nex_client/modules/damavand/screen.dart';
import 'package:nex_client/widgets/landscape/landscape.dart';

void main() {
  test('crosses midnight by the short path, crossfades weather and clears to a rainbow', () {
    final f = LandscapeFrame(23.98, Season.autumn, Weather.rain);
    addTearDown(f.dispose);
    f.update(.04, .05, Season.winter, Weather.clear, .63, .5);
    expect(f.hour, anyOf(greaterThan(23.97), lessThan(.05)));
    expect(f.seasons.last, inExclusiveRange(0, 1));
    expect(f.weather[Weather.rain.index], inExclusiveRange(0, 1));
    for (int i = 0; i < 45; i++) {
      f.update(.04, .05, Season.winter, Weather.clear, .63, .5);
    }
    expect(f.rainbow, greaterThan(.5));
    expect(f.pan, closeTo(.5, .01));
    for (int i = 0; i < 410; i++) {
      f.update(.04, .05, Season.winter, Weather.clear, .63, 0);
    }
    expect(f.rainbow, 0);
    expect(f.seasons.last, closeTo(1, .001));
  });
  testWidgets(
    'every relief plate has the same dimensions and transparent sky',
    (tester) async {
      await tester.runAsync(() async {
        final plates = await loadRelief();
        try {
          expect(plates, hasLength(6));
          for (final p in plates) {
            expect((p.width, p.height), (1600, 544));
            final pixels = await p.toByteData();
            expect(pixels!.getUint8(3), 0);
          }
        } finally {
          for (final p in plates) {
            p.dispose();
          }
        }
      });
    },
  );
  Future<void> open(
    WidgetTester tester, {
    bool fa = false,
    bool reduced = false,
  }) async {
    tester.view.physicalSize = const Size(360, 780);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      MaterialApp(
        theme: fa ? ThemeData.dark() : ThemeData.light(),
        locale: Locale(fa ? 'fa' : 'en'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Builder(
          builder: (context) => MediaQuery(
            data: MediaQuery.of(context).copyWith(
              disableAnimations: reduced,
              textScaler: TextScaler.linear(fa ? 1.6 : 1),
            ),
            child: const DamavandScreen(),
          ),
        ),
      ),
    );
    await tester.pump();
  }

  testWidgets('the preview plays one day and keeps its state in full screen', (
    tester,
  ) async {
    await open(tester);
    Damavand scene() => tester.widget<Damavand>(find.byType(Damavand));
    await tester.tap(find.byKey(const ValueKey('day-cycle')));
    await tester.pump();
    await tester.pump(const Duration(seconds: 15));
    expect(scene().hour, closeTo(0, .01));
    await tester.tap(find.byTooltip('Full screen'));
    await tester.pump();
    expect(find.byType(Slider), findsNothing);
    await tester.tap(find.byTooltip('Back to controls'));
    await tester.pump();
    await tester.pump(const Duration(seconds: 45));
    await tester.pump();
    expect(scene().hour, 18);
    expect(scene().running, isFalse);
    for (final label in ['Winter', 'Snow', 'Tokyo']) {
      final item = find.text(label).first;
      await tester.ensureVisible(item);
      await tester.pump();
      await tester.tap(item);
      await tester.pump();
    }
    expect(scene().season, Season.winter);
    expect(scene().weather, Weather.snow);
    expect(scene().hour, 23.5);
    expect(tester.takeException(), isNull);
  });
  testWidgets('compact RTL supports manual time with reduced motion', (
    tester,
  ) async {
    await open(tester, fa: true, reduced: true);
    expect(find.byKey(const ValueKey('day-cycle')), findsNothing);
    final slider = tester.widget<Slider>(
      find.byKey(const ValueKey('local-minute')),
    );
    slider.onChanged!(360);
    await tester.pumpAndSettle();
    expect(tester.widget<Damavand>(find.byType(Damavand)).hour, 6);
    expect(find.text('۰۶:۰۰'), findsOneWidget);
    tester.view.physicalSize = const Size(780, 360);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });
}
