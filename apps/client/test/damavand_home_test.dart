import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nex_ai/cloud.dart';
import 'package:nex_client/l10n/app_localizations.dart';
import 'package:nex_client/modules/nex_module_store.dart';
import 'package:nex_client/platform/nex_preferences.dart';
import 'package:nex_client/platform/nex_services.dart';
import 'package:nex_client/screens/timeline_screen.dart';
import 'package:nex_client/screens/profile/profile_header.dart';
import 'package:nex_client/widgets/landscape/landscape.dart';
import 'package:nex_client/widgets/nex_brand.dart';
import 'package:nex_client/widgets/nex_pull_refresh.dart';
import 'package:nex_client/widgets/tips/tip_schedule.dart';
import 'package:nex_ui/nex_ui.dart';

import 'support/nex_harness.dart';

Finder keyed(String key) => find.byKey(ValueKey(key));

void main() {
  test('sky shadow contrasts with each foreground across seasons', () {
    for (final season in Season.values) {
      for (final hour in [0.0, 6.0, 12.0, 18.0, 22.0]) {
        final light = homeLandscapeLight(hour, season, Weather.clear);
        for (final ground in [light.zenith, light.greeting, light.date]) {
          final ink = ground.computeLuminance() > .179
              ? Colors.black
              : Colors.white;
          final shade = nexSkyShadows(ink)!.single;
          expect(shade.color.a, lessThan(.6));
          expect(shade.color.computeLuminance(), ink == Colors.white ? 0 : 1);
        }
      }
    }
  });
  for (final glass in [false, true]) {
    testWidgets(
      'Landscape respects transparent chrome and tag bounds, glass=$glass',
      (tester) async {
        tester.view.devicePixelRatio = 1;
        tester.view.physicalSize = const Size(390, 844);
        tester.view.padding = const FakeViewPadding(top: 28);
        addTearDown(tester.view.reset);
        final h = await NexTestHarness.create();
        addTearDown(h.dispose);
        await h.preferences.setShowDamavand(true);
        await h.preferences.setShowTagRow(true);
        final note = (await h.services.captureText('A tagged note'))!;
        await h.services.addTag(noteId: note.id, name: 'Design');
        for (int i = 0; i < 15; i++) {
          await h.services.captureText('Note $i');
        }
        await h.services.refreshTimeline();
        // Exercise the materials directly even when the gallery is disabled.
        final theme = nexLightTheme(
          transparentScaffold: true,
          liquidGlass: glass,
        );
        await tester.pumpWidget(
          MaterialApp(
            theme: theme,
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: NexAppBackground(
              pattern: NexBackgroundPattern.weave,
              child: TimelineScreen(
                services: h.services,
                preferences: h.preferences,
                clock: () => DateTime(2026, 6, 11, 23),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        final sky = keyed('home-damavand');
        expect(tester.getTopLeft(sky).dy, 0);
        final tags = find.byType(TagFilterRow);
        final controller = tester
            .widget<CustomScrollView>(find.byType(CustomScrollView).first)
            .controller!;
        final logo = find.byType(NexLivingLogotype);
        expect(tester.widget<NexLivingLogotype>(logo).ink, Colors.white);
        ProfileAvatar avatar() =>
            tester.widget<ProfileAvatar>(find.byType(ProfileAvatar).first);
        expect(avatar().ring!.width, 1.5);
        expect(tester.widget<NexLivingLogotype>(logo).shadow, isNotNull);
        final clip = keyed('home-sky-clip');
        final height =
            tester.getTopLeft(keyed('filter-header-background')).dy -
            tester.getTopLeft(keyed('timeline-viewport-frame')).dy;
        for (final offset in [0.0, height / 2, height - 27]) {
          controller.jumpTo(offset);
          await tester.pumpAndSettle();
          expect(avatar().ring!.width, 1.5);
          expect(avatar().size, 40);
          final opacity = tester
              .widget<Opacity>(
                find.descendant(of: clip, matching: find.byType(Opacity)),
              )
              .opacity;
          expect(
            avatar().ring!.color,
            Color.lerp(theme.colorScheme.surface, Colors.white, opacity),
          );
          final path = tester
              .widget<ClipPath>(clip)
              .clipper!
              .getClip(tester.getSize(clip));
          final row = tester.getRect(tags);
          expect(path.contains(row.topLeft + const Offset(1, 1)), isFalse);
          expect(path.contains(row.topRight + const Offset(-1, 1)), isFalse);
          expect(path.contains(row.topCenter - const Offset(0, 1)), isTrue);
          // No opaque scaffold or colour wash under the moving edge.
          expect(
            tester
                .widget<Scaffold>(find.byType(Scaffold).first)
                .backgroundColor,
            Colors.transparent,
          );
          expect(
            find.descendant(of: clip, matching: find.byType(DecoratedBox)),
            findsNothing,
          );
        }
        final ink = tester.widget<NexLivingLogotype>(logo).ink!;
        final background = Color.lerp(
          theme.extension<NexVisualStyle>()!.baseColor,
          homeLandscapeLight(23, Season.spring, Weather.clear).zenith,
          tester
              .widget<Opacity>(
                find.descendant(of: clip, matching: find.byType(Opacity)),
              )
              .opacity,
        )!;
        expect(nexContrast(ink, background), greaterThanOrEqualTo(4.5));
        controller.jumpTo(500);
        await tester.pumpAndSettle();
        expect(sky, findsNothing);
        expect(avatar().ring!.width, 1.5);
        expect(tester.widget<NexLivingLogotype>(logo).shadow, isNull);
        expect(
          tester.widget<NexLivingLogotype>(logo).ink,
          NexBrand.ink(theme.brightness),
        );
        expect(find.byType(NexGlassBar), glass ? findsOneWidget : findsNothing);
        await tester.tap(find.byType(TextField).first);
        await tester.pump();
        expect(sky, findsNothing);
        await tester.pumpAndSettle();
        expect(
          tester
              .widget<TextField>(find.byType(TextField).first)
              .focusNode!
              .hasFocus,
          isTrue,
        );
        await tester.binding.handlePopRoute();
        await tester.pump();
        expect(sky, findsNothing);
        await tester.pumpAndSettle();
        expect(controller.offset, closeTo(500, .5));
        controller.jumpTo(0);
        await tester.pumpAndSettle();
        final drag = await tester.startGesture(const Offset(170, 480));
        await drag.moveBy(const Offset(0, -40));
        await tester.pump();
        expect(tester.widget<Damavand>(sky).running, isFalse);
        expect(tester.widget<Damavand>(sky).holdFrame, isTrue);
        expect(
          tester
              .widget<SnapshotWidget>(
                find.descendant(
                  of: sky,
                  matching: find.byType(SnapshotWidget),
                ),
              )
              .controller
              .allowSnapshotting,
          isTrue,
        );
        await drag.up();
        await tester.pumpAndSettle();
        expect(tester.widget<Damavand>(sky).running, isTrue);
        expect(tester.widget<Damavand>(sky).holdFrame, isFalse);
        expect(tester.takeException(), isNull);
      },
    );
  }

  for (final lang in ['fa', 'en']) {
    testWidgets(
      'A swipe moves only the overlay and long recaps scroll inside ($lang)',
      (tester) async {
        tester.view.devicePixelRatio = 1;
        tester.view.physicalSize = const Size(390, 844);
        addTearDown(tester.view.reset);
        final h = await NexTestHarness.create();
        expect(h.preferences.showDamavand, isFalse);
        await h.preferences.setShowDamavand(true);
        addTearDown(h.dispose);
        await h.preferences.setLocale(lang);
        await h.preferences.setAiEnabled(true);
        await h.preferences.setAiProvider(
          const AiProviderConfig(
            provider: AiProvider.openai,
            apiKey: 'fixture',
          ),
        );
        await h.preferences.setAiDaySummary(
          text: List.generate(14, (i) => 'Review item $i').join('\n'),
          dateKey: NexPreferences.daySummaryDateKey(DateTime.now()),
        );
        await h.preferences.setDaySummaryFolded(true);
        final n = (await h.services.captureText('A tagged note'))!;
        await h.services.addTag(noteId: n.id, name: 'Design');
        for (int i = 0; i < 15; i++) {
          await h.services.captureText('Note $i');
        }
        await tester.pumpWidget(h.app());
        await tester.pumpAndSettle();
        final sky = keyed('home-damavand');
        final mountain = tester.state(sky);
        final tags = find.byType(TagFilterRow);
        final start = tester.getRect(tags);
        final scene = tester.getRect(sky);
        expect(
          tester.widget<NexPullRefresh>(find.byType(NexPullRefresh)).enabled,
          isFalse,
        );
        final swipe = Offset(lang == 'fa' ? 330 : -330, 0);
        final slide = await tester.startGesture(
          tester.getCenter(keyed('home-pages')),
        );
        await slide.moveBy(swipe * .1);
        await slide.moveBy(swipe * .5);
        await tester.pump();
        final frame = keyed('timeline-viewport-frame');
        final clip = find
            .descendant(of: frame, matching: find.byType(ClipPath))
            .first;
        final size = tester.getSize(clip);
        final path = tester.widget<ClipPath>(clip).clipper!.getClip(size);
        for (final x in [2.0, size.width - 2]) {
          expect(path.contains(Offset(x, 8)), isTrue);
          expect(path.contains(Offset(x, size.height - 8)), isFalse);
        }
        await slide.moveBy(swipe * .4);
        await slide.up();
        await tester.pumpAndSettle();
        expect(tester.state(sky), same(mountain));
        expect(tester.getRect(sky), scene);
        final card = keyed('home-brief-scroll');
        expect(card.hitTestable(), findsOneWidget);
        expect(tester.getSize(card).width, greaterThan(340));
        final line = find.text('Review item 0');
        final before = tester.getTopLeft(line).dy;
        await tester.drag(card, const Offset(0, -95));
        await tester.pumpAndSettle();
        expect(tester.getTopLeft(line).dy, lessThan(before - 40));
        expect(tester.getRect(tags), start);
        expect(tester.getRect(sky), scene);
        expect(keyed('brief-fold-arrow'), findsNothing);
        expect(keyed('brief-refresh').hitTestable(), findsOneWidget);
        expect(
          find.descendant(
            of: keyed('timeline-recap'),
            matching: find.byType(RawScrollbar),
          ),
          findsNothing,
        );
        final position = tester.getTopLeft(line).dy;
        final home = tester.state<TimelineScreenState>(
          find.byType(TimelineScreen),
        );
        final search = home.revealSearch();
        await tester.pump();
        await search;
        await tester.pumpAndSettle();
        expect(sky, findsNothing);
        expect(
          tester
              .widget<Damavand>(find.byType(Damavand, skipOffstage: false))
              .running,
          isFalse,
        );
        expect(
          tester
              .renderObject<RenderSliver>(
                find.byKey(
                  const ValueKey('timeline-header'),
                  skipOffstage: false,
                ),
              )
              .geometry!
              .scrollExtent,
          0,
        );
        await tester.binding.handlePopRoute();
        await tester.pumpAndSettle();
        expect(tester.state(sky), same(mountain));
        expect(tester.widget<Damavand>(sky).running, isTrue);
        expect(card.hitTestable(), findsOneWidget);
        expect(tester.getTopLeft(line).dy, closeTo(position, 1));
        await tester.drag(card, -swipe);
        await tester.pumpAndSettle();
        expect(card.hitTestable(), findsNothing);
        expect(tester.getRect(tags), start);
        final builds = home.debugRowBuilds;
        await tester.pump(const Duration(seconds: 1));
        expect(home.debugRowBuilds, builds);
        final scroll = tester
            .widget<CustomScrollView>(find.byType(CustomScrollView))
            .controller!;
        scroll.jumpTo(500);
        await tester.pumpAndSettle();
        expect(
          tester
              .widget<Damavand>(find.byType(Damavand, skipOffstage: false))
              .running,
          isFalse,
        );
        scroll.jumpTo(0);
        await tester.pumpAndSettle();
        expect(tester.widget<Damavand>(sky).running, isTrue);
        await h.preferences.setShowDaySummary(false);
        await tester.pumpAndSettle();
        expect(keyed('home-pages'), findsNothing);
        expect(keyed('home-page-switch'), findsNothing);
        expect(card, findsNothing);
        expect(tester.getRect(tags), start);
        await h.preferences.setShowDaySummary(true);
        await tester.pumpAndSettle();
        await h.preferences.setShowDamavand(false);
        await tester.pumpAndSettle();
        expect(sky, findsNothing);
        expect(keyed('timeline-recap'), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );
  }

  testWidgets(
    'Dates and tips keep their actions on a small phone with large text',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(320, 600);
      tester.platformDispatcher.textScaleFactorTestValue = 2;
      tester.platformDispatcher.accessibilityFeaturesTestValue =
          const FakeAccessibilityFeatures(disableAnimations: true);
      addTearDown(tester.view.reset);
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      addTearDown(
        tester.platformDispatcher.clearAccessibilityFeaturesTestValue,
      );
      final h = await NexTestHarness.create();
      await h.preferences.setShowDamavand(true);
      addTearDown(h.dispose);
      final now = DateTime.now();
      await h.preferences.setLocale('fa');
      await h.preferences.setBriefStyle(NexBriefStyle.report);
      await h.preferences.setShowTips(true);
      await h.preferences.setTipState(
        NexTipState(
          current: 'reminder-clears',
          currentSince: now,
          firstSeenAt: now.subtract(const Duration(days: 2)),
        ).toJson(),
      );
      await h.preferences.setShowToolDates(true);
      await h.preferences.setModuleOn('maintenance', true);
      await h.preferences.setPinnedTools([
        'module.maintenance',
        'vault.card',
        'vault.message',
      ]);
      final expires = now.add(const Duration(days: 3)).toIso8601String();
      await NexModuleStore(h.services, 'maintenance').put('asset', 'car', {
        'nickname': 'Pride',
        'type': 'car',
        'meterKind': 'none',
        'insuranceExpiresAt': expires,
        'schema': 2,
      });
      final note = (await h.services.captureText('Test'))!;
      await h.services.setDueAt(note.id, now.add(const Duration(hours: 1)));
      await tester.pumpWidget(h.app());
      await tester.pumpAndSettle();
      await tester.tap(keyed('home-page-switch'));
      await tester.pumpAndSettle();
      final skySize = tester.getSize(keyed('home-damavand'));
      await tester.tap(keyed('brief-refresh'));
      await tester.pumpAndSettle();
      expect(keyed('brief-updated-age'), findsOneWidget);
      await tester.tap(keyed('brief-read-more'));
      await tester.pumpAndSettle();
      expect(find.text('مرور'), findsWidgets);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(tester.getSize(keyed('home-damavand')), skySize);
      expect(keyed('home-tools').hitTestable(), findsOneWidget);
      expect(keyed('home-tips').hitTestable(), findsOneWidget);
      expect(keyed('home-dates').hitTestable(), findsOneWidget);
      await tester.tap(keyed('home-dates'));
      await tester.pumpAndSettle();
      expect(keyed('tool-dates'), findsOneWidget);
      expect(tester.widget<Damavand>(keyed('home-damavand')).running, isFalse);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      await tester.tap(keyed('home-tips'));
      await tester.pumpAndSettle();
      await tester.tap(keyed('home-tip-close'));
      await tester.pumpAndSettle();
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(keyed('home-tips'), findsNothing);
      expect(keyed('home-dates'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'Landscape refreshes hour and season right after sheet closes without rebuilding cards',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(390, 844);
      addTearDown(tester.view.reset);
      final h = await NexTestHarness.create();
      addTearDown(h.dispose);
      await h.preferences.setShowDamavand(true);
      await h.services.captureText('Landscape clock check');
      await h.services.refreshTimeline();

      var now = DateTime(2026, 6, 11, 23, 0);
      await tester.pumpWidget(
        MaterialApp(
          theme: nexLightTheme(transparentScaffold: true),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: NexAppBackground(
            pattern: NexBackgroundPattern.plain,
            child: TimelineScreen(
              services: h.services,
              preferences: h.preferences,
              clock: () => now,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final sky = keyed('home-damavand');
      expect(tester.widget<Damavand>(sky).running, isTrue);
      expect(tester.widget<Damavand>(sky).season, Season.spring);
      expect(tester.widget<Damavand>(sky).hour, closeTo(23.0, 0.01));

      var rebuiltCards = 0;
      debugOnRebuildDirtyWidget = (element, _) {
        if (element.widget is NoteCard) rebuiltCards++;
      };
      addTearDown(() => debugOnRebuildDirtyWidget = null);

      await tester.tap(find.byType(NoteCard).first);
      await tester.pumpAndSettle();
      // Background animation pauses while covered by the detail sheet.
      expect(tester.widget<Damavand>(sky).running, isFalse);
      expect(rebuiltCards, 0);

      // Advance clock across hour & season (to mid-winter) while the sheet is open.
      now = DateTime(2027, 1, 15, 10, 0);
      await tester.binding.handlePopRoute();
      // On the very first frame after pop starts, Home becomes current again
      // and the landscape immediately picks up the new hour and season.
      await tester.pump();
      expect(tester.widget<Damavand>(sky).running, isTrue);
      expect(tester.widget<Damavand>(sky).season, Season.winter);
      expect(tester.widget<Damavand>(sky).hour, closeTo(10.0, 0.01));
      await tester.pumpAndSettle();
      expect(rebuiltCards, 0);
    },
  );
}
