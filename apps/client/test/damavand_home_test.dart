import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nex_ai/cloud.dart';
import 'package:nex_client/modules/nex_module_store.dart';
import 'package:nex_client/platform/nex_preferences.dart';
import 'package:nex_client/platform/nex_services.dart';
import 'package:nex_client/screens/timeline_screen.dart';
import 'package:nex_client/widgets/landscape/landscape.dart';
import 'package:nex_client/widgets/nex_pull_refresh.dart';
import 'package:nex_client/widgets/tips/tip_schedule.dart';
import 'package:nex_ui/nex_ui.dart';

import 'support/nex_harness.dart';

Finder keyed(String key) => find.byKey(ValueKey(key));

void main() {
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
        expect(find.byType(NexPullRefresh), findsNothing);
        final swipe = Offset(lang == 'fa' ? 330 : -330, 0);
        await tester.drag(keyed('home-pages'), swipe);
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
        expect(tester.widget<Damavand>(sky).running, isFalse);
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
}
