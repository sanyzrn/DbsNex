import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nex_client/l10n/app_localizations.dart';
import 'package:nex_client/platform/nex_preferences.dart';
import 'package:nex_client/screens/landscape/screen.dart';
import 'package:nex_client/screens/timeline_screen.dart';
import 'package:nex_client/widgets/landscape/landscape.dart';
import 'package:nex_client/widgets/landscape/tilt.dart';
import 'package:nex_client/widgets/search_field_header.dart';
import 'package:nex_ui/nex_ui.dart';

import 'support/nex_harness.dart';

void main() {
  test('tilt calibrates per rotation and ignores tremor and jolts', () {
    final tilt = LandscapeTilt();
    tilt.sample([0.0, 9.81, 0.0, 0]);
    tilt.sample([.05, 9.81, .08, 0]);
    expect(tilt.target, Offset.zero);
    tilt.sample([1.5, 9.5, 1.5, 0]);
    expect(tilt.target.dx, inExclusiveRange(-1, 0));
    expect(tilt.target.dy, inExclusiveRange(0, 1));
    final steady = tilt.target;
    tilt.sample([0.0, 23.0, 8.0, 0]);
    expect(tilt.target, steady);
    tilt.sample([5.0, 7.0, 5.0, 0]);
    expect(tilt.target, const Offset(-1, 1));
    tilt.sample([1.0, 1.0, 9.7, 1]);
    expect(tilt.target, Offset.zero);
    tilt.sample([1.0, 3.0, 9.3, 1]);
    expect(tilt.target.dy, lessThan(0));
    tilt.reset();
    tilt.sample([2.0, 9.6, 0.0, 1]);
    expect(tilt.target, Offset.zero);
  });

  test('a modest tilt produces more parallax without changing its limit', () {
    final tilt = LandscapeTilt();
    tilt.sample([0.0, 9.81, 0.0, 0]);
    tilt.sample([1.5, 9.5, 1.5, 0]);
    // The old .31 response range yielded about .438 for each axis.
    // This roughly 20% stronger response still remains far from full tilt.
    expect(tilt.target.dx, inExclusiveRange(-.55, -.48));
    expect(tilt.target.dy, inExclusiveRange(.48, .55));
    tilt.sample([5.0, 7.0, 5.0, 0]);
    expect(tilt.target, const Offset(-1, 1));
  });

  test('both parallax axes ease within bounds regardless of wind speed', () {
    final frame = LandscapeFrame(18, Season.autumn, Weather.clear);
    addTearDown(frame.dispose);
    void move(double amount) => frame.update(
      0,
      18,
      Season.autumn,
      Weather.clear,
      .24,
      amount,
      vertical: -amount,
      motionDelta: 1 / 60,
    );
    move(2);
    expect(frame.pan, inExclusiveRange(0, .2));
    expect(frame.pitch, -frame.pan);
    for (var i = 0; i < 80; i++) {
      move(2);
      expect(frame.pan, lessThanOrEqualTo(1));
      expect(frame.pitch, greaterThanOrEqualTo(-1));
    }
    expect(frame.pan, closeTo(1, .001));
    for (var i = 0; i < 80; i++) {
      move(0);
    }
    expect(frame.pan, closeTo(0, .001));
    expect(frame.pitch, closeTo(0, .001));
    expect(frame.seconds, 0);
  });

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
  test(
    'season follows the local Persian calendar and corrupt options fall back',
    () {
      expect(
        LandscapeOptions.automatic(DateTime(2026, 3, 19)).season,
        Season.winter,
      );
      expect(
        LandscapeOptions.automatic(DateTime(2026, 3, 22)).season,
        Season.spring,
      );
      expect(LandscapeOptions.decode('bad'), isNull);
      final raw = LandscapeOptions.automatic(DateTime(2026, 7, 1)).encode();
      expect(
        LandscapeOptions.decode(raw.replaceAll('summer', 'unknown')),
        isNull,
      );
      expect(
        LandscapeOptions.decode(
          raw.replaceAll('"minutes":0', '"minutes":1555'),
        )!.minutes,
        1439,
      );
    },
  );

  Finder key(String id) => find.byKey(ValueKey('landscape-$id'));
  Damavand scene(WidgetTester t) => t.widget<Damavand>(find.byType(Damavand));
  DateTime now = DateTime(2026, 7, 7, 11, 30);

  Future<void> open(
    WidgetTester t,
    NexPreferences preferences, {
    bool fa = false,
    bool reduced = false,
    Size size = const Size(390, 844),
    ThemeData? theme,
    double scale = 1,
  }) async {
    t.view.physicalSize = size;
    t.view.devicePixelRatio = 1;
    t.view.padding = const FakeViewPadding(top: 28);
    addTearDown(t.view.reset);
    await t.pumpWidget(
      MaterialApp(
        theme: theme ?? nexSoftLightTheme(),
        locale: Locale(fa ? 'fa' : 'en'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Builder(
          builder: (context) => MediaQuery(
            data: MediaQuery.of(context).copyWith(
              disableAnimations: reduced,
              textScaler: TextScaler.linear(scale),
            ),
            child: DamavandScreen(preferences: preferences, clock: () => now),
          ),
        ),
      ),
    );
    await t.pump();
  }

  Future<void> tap(WidgetTester t, Finder target) async {
    await t.ensureVisible(target);
    await t.pump();
    await t.tap(target);
    await t.pump();
    await t.pump(const Duration(milliseconds: 450));
    await t.pump();
  }

  testWidgets('manual scene survives automatic mode and matches actual Home', (
    t,
  ) async {
    final h = await NexTestHarness.create();
    addTearDown(h.dispose);
    final prefs = h.preferences;
    await open(t, prefs);
    expect(prefs.showDamavand, isFalse);
    expect(scene(t).home, isTrue);
    expect(scene(t).hour, 11.5);
    expect(find.byType(NexSearchPill), findsOneWidget);
    expect(find.text('Beta'), findsOneWidget);
    expect(find.byType(Slider), findsNothing);
    final viewport = find.byKey(const ValueKey('home-sky-clip'));
    final landscape = find.byType(Damavand);
    final size = t.getSize(viewport);
    // Compare the visible clip, not just the child's paint buffer. Home
    // deliberately renders extra scenery on both sides for the depth gutters.
    expect(size.width, 390);
    expect(t.getSize(landscape), size);
    await tap(t, key('custom'));
    expect(prefs.showDamavand, isFalse);
    await tap(t, key('enable'));
    await tap(t, key('winter'));
    void adjust(String id, double value) {
      final slider = t.widget<Slider>(key(id));
      slider.onChanged!(value);
      slider.onChangeEnd!(value);
    }

    adjust('hour', 1365);
    await t.pump();
    await tap(t, find.text('Weather'));
    await tap(t, key('snow'));
    adjust('wind', .81);
    await t.pump();
    await tap(t, find.text('Motion'));
    await tap(t, find.text('Still'));
    void checkManual({bool home = false}) {
      final d = scene(t);
      expect(d.season, Season.winter);
      expect(d.hour, 22.75);
      expect(d.weather, Weather.snow);
      expect(d.wind, .81);
      expect(d.motionScale, 0);
      expect(t.getSize(viewport), size);
      expect(d.edges, home ? isNotNull : isNull);
      final paintSize = t.getSize(landscape);
      expect(paintSize.height, size.height);
      expect(
        paintSize.width,
        closeTo(size.width * (home ? 1 + 2 * homeLandscapeBleed : 1), .001),
      );
      // The visible centre is identical: neither depth gutter shifts the
      // mountain composition inside the actual Home frame.
      expect(
        t.getCenter(landscape).dx,
        closeTo(t.getCenter(viewport).dx, .001),
      );
    }

    checkManual();
    await tap(t, key('custom'));
    expect(scene(t).hour, 11.5);
    expect(scene(t).season, Season.summer);
    expect(scene(t).motionScale, 1);
    expect(find.byType(Slider), findsNothing);
    await t.pumpWidget(const SizedBox.shrink());
    await open(t, prefs);
    expect(scene(t).hour, 11.5);
    await tap(t, key('custom'));
    checkManual();
    expect(prefs.showDamavand, isTrue);
    final reloaded = await NexPreferences.load();
    addTearDown(reloaded.dispose);
    await t.pumpWidget(
      MaterialApp(
        theme: nexSoftLightTheme(),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: TimelineScreen(
          services: h.services,
          preferences: reloaded,
          clock: () => now,
        ),
      ),
    );
    await t.pumpAndSettle();
    checkManual(home: true);
    expect(t.takeException(), isNull);
  });

  testWidgets('device clock advances while the custom scene stays fixed', (
    t,
  ) async {
    final h = await NexTestHarness.create();
    addTearDown(h.dispose);
    final original = now;
    addTearDown(() {
      now = original;
    });
    now = DateTime(2026, 3, 20, 23, 59, 59);
    await open(t, h.preferences, reduced: true);
    expect(scene(t).season, Season.winter);
    now = now.add(const Duration(seconds: 1));
    await t.pump(const Duration(seconds: 1));
    expect(scene(t).hour, 0);
    expect(scene(t).season, Season.spring);
    await tap(t, key('custom'));
    now = now.add(const Duration(hours: 9));
    await t.pump(const Duration(minutes: 1));
    expect(scene(t).hour, 0);
    await tap(t, key('custom'));
    expect(scene(t).hour, 9);
  });

  testWidgets('still mode freezes the painter through lifecycle changes', (
    t,
  ) async {
    final h = await NexTestHarness.create();
    addTearDown(h.dispose);
    await h.preferences.setLandscapeOptions(
      LandscapeOptions.automatic(now)
          .copyWith(custom: true, speed: 0, weather: Weather.rain),
    );
    await open(t, h.preferences);
    final paint = t.widget<CustomPaint>(
      find
          .descendant(
            of: find.byType(Damavand),
            matching: find.byType(CustomPaint),
          )
          .first,
    );
    final frame = (paint.painter! as LandscapePainter).frame;
    await t.pump(const Duration(seconds: 2));
    expect(frame.seconds, 0);
    await tap(t, find.text('Motion'));
    await tap(t, find.text('2.0×'));
    await t.pump(const Duration(milliseconds: 150));
    expect(frame.seconds, greaterThan(0));
    t.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    t.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
    t.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    final frozen = frame.seconds;
    await t.pump(const Duration(seconds: 2));
    expect(frame.seconds, frozen);
    t.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
    t.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    t.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await t.pump(); // Publish the visible route to the painter before its next tick.
    expect(scene(t).running, isTrue);
    await t.pump(const Duration(milliseconds: 150));
    expect(frame.seconds, greaterThan(frozen));
  });

  testWidgets('slider is live, coalesces writes and flushes on exit', (
    t,
  ) async {
    final h = await NexTestHarness.create();
    addTearDown(h.dispose);
    await open(t, h.preferences);
    await tap(t, key('custom'));
    final slider = t.widget<Slider>(key('hour'));
    for (final v in [0.0, 720.0, 1439.0]) {
      slider.onChanged!(v);
      await t.pump(Damavand.homeInterval);
      expect(scene(t).hour, v / 60);
    }
    expect(h.preferences.landscapeOptions!.hour, 11.5);
    await t.pumpWidget(const SizedBox.shrink());
    await t.pump();
    expect(h.preferences.landscapeOptions!.minutes, 1439);
  });

  for (final (label, theme) in [
    ('dark', nexSoftDarkTheme()),
    ('night', nexOledNightTheme()),
    ('glass', nexLightTheme(liquidGlass: true, transparentScaffold: true)),
    ('light', nexSoftLightTheme()),
  ]) {
    testWidgets('$label narrow RTL, large text, still scene and rotation', (
      t,
    ) async {
      final h = await NexTestHarness.create();
      addTearDown(h.dispose);
      await open(
        t,
        h.preferences,
        fa: true,
        reduced: true,
        size: const Size(320, 640),
        theme: theme,
        scale: 1.6,
      );
      expect(find.text('آزمایشی'), findsOneWidget);
      await tap(t, key('custom'));
      await tap(t, find.text('آب‌وهوا'));
      await tap(t, key('storm'));
      expect(scene(t).weather, Weather.storm);
      expect(t.takeException(), isNull);
      t.view.physicalSize = const Size(760, 360);
      await t.pumpAndSettle();
      await tap(t, find.text('حرکت'));
      await tap(t, find.text('ثابت'));
      expect(scene(t).motionScale, 0);
      expect(t.takeException(), isNull);
    });
  }
}
