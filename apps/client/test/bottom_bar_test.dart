import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nex_ui/nex_ui.dart';

import 'package:nex_client/app.dart';
import 'package:nex_client/l10n/app_localizations.dart';
import 'package:nex_ai/cloud.dart';
import 'package:nex_client/platform/nex_preferences.dart';
import 'package:nex_client/platform/nex_services.dart';
import 'package:nex_client/screens/timeline_screen.dart';
import 'package:nex_client/screens/settings_sheet.dart';
import 'package:nex_client/widgets/ai_chat_sheet.dart';
import 'package:nex_client/widgets/capture_sheet.dart';

import 'support/nex_harness.dart';

/// The bar along the bottom of the timeline, and the recap above it.
///
/// The four destinations keep their places and full tap targets. Capture is
/// higher than the dock so it reads as the primary action at a glance.
void main() {
  late NexTestHarness harness;
  late NexServices services;
  late NexPreferences preferences;

  setUp(() async {
    harness = await NexTestHarness.create(
      name: 'nex_bottom_bar_',
      onboarded: true,
    );
    services = harness.services;
    preferences = harness.preferences;
    await preferences.setShowDamavand(true);
    await services.captureText('a note to put a timeline under the bar');
    await services.refreshTimeline();
  });

  tearDown(() async {
    // The recap's failure banner outlives the widget tree it was raised over.
    await harness.dispose();
  });

  Future<void> open(WidgetTester tester) async {
    await tester.pumpWidget(
      NexApp(services: services, preferences: preferences),
    );
    await tester.pumpAndSettle();
  }

  AppLocalizations labels(WidgetTester tester) =>
      AppLocalizations.of(tester.element(find.byType(TimelineScreen)));

  Finder dockShortcut(String label) => find.descendant(
    of: find.byType(NexNavigationDock),
    matching: find.byTooltip(label),
  );

  testWidgets('the dock mirrors the destination order in Persian', (
    tester,
  ) async {
    for (final locale in ['en', 'fa']) {
      await preferences.setLocale(locale);
      await open(tester);

      final l10n = labels(tester);
      final positions = [
        for (final name in [
          l10n.settings,
          l10n.libraryTitle,
          l10n.capture,
          l10n.planTitle,
          l10n.modulesTitle,
        ])
          tester.getCenter(dockShortcut(name)).dx,
      ];
      final leftToRight = [...positions]..sort();
      expect(positions, locale == 'en' ? leftToRight : leftToRight.reversed);
    }
  });

  for (final enabled in [true, false]) {
    for (final icon in [Icons.inventory_2_outlined, Icons.extension_outlined]) {
      testWidgets('$icon respects haptics=$enabled', (tester) async {
        await preferences.setHaptics(enabled);
        await open(tester);
        final taps = <Object?>[];
        tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
          SystemChannels.platform,
          (call) async {
            if (call.method == 'HapticFeedback.vibrate') {
              taps.add(call.arguments);
            }
            return null;
          },
        );
        addTearDown(
          () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
            SystemChannels.platform,
            null,
          ),
        );
        await tester.tap(find.byIcon(icon));
        await tester.pump();
        await tester.pump(NexMotion.enter);
        expect(
          taps
              .where((value) => value == 'HapticFeedbackType.selectionClick')
              .length,
          enabled ? 1 : 0,
        );
        await tester.pumpWidget(const SizedBox());
        await tester.pumpAndSettle();
      });
    }
  }

  group('reading down the list', () {
    Future<void> longList(WidgetTester tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(400, 900);
      addTearDown(tester.view.reset);
      for (var i = 0; i < 40; i++) {
        await services.captureText('note number $i');
      }
      await services.refreshTimeline();
      await open(tester);
    }

    final dock = find.byType(NexNavigationDock);
    bool away(WidgetTester tester) =>
        tester.widget<NexNavigationDock>(dock).away;
    double shown(WidgetTester tester) => tester
        .widget<FadeTransition>(find.byKey(const ValueKey('dock-destinations')))
        .opacity
        .value;

    testWidgets('the destinations step back, capture stays, and turning '
        'round brings them back', (tester) async {
      await longList(tester);
      expect(away(tester), isFalse);
      expect(shown(tester), 1);
      final capture = tester.getRect(find.byType(FloatingActionButton));
      final list = find.byType(CustomScrollView);

      // A finger carrying the list down: the bar gives the notes the bottom
      // of the screen. The one primary action has not moved a pixel.
      await tester.drag(list, const Offset(0, -400));
      await tester.pumpAndSettle();
      expect(away(tester), isTrue);
      expect(shown(tester), 0);
      expect(tester.getRect(find.byType(FloatingActionButton)), capture);
      // Faded out is also out of reach: a touch there goes to the note that
      // is now showing under it, never to a control nobody can see.
      expect(find.byIcon(Icons.extension_outlined).hitTestable(), findsNothing);
      expect(
        find.byIcon(Icons.inventory_2_outlined).hitTestable(),
        findsNothing,
      );
      expect(dock, findsOneWidget);
      // Capture still captures.
      await tester.tap(find.byType(FloatingActionButton));
      await tester.pumpAndSettle();
      expect(find.byType(CaptureSheet), findsOneWidget);
      await tester.tapAt(const Offset(200, 40));
      await tester.pumpAndSettle();

      // A little way back up is the whole signal.
      await tester.drag(list, const Offset(0, 70));
      await tester.pumpAndSettle();
      expect(away(tester), isFalse);
      expect(shown(tester), 1);
    });

    testWidgets('a quick flick steps the destinations back as a slow drag '
        'does (2.8.1)', (tester) async {
      await longList(tester);
      // A short stroke under the finger, the rest of the way gliding: past
      // the touch slop the finger alone carries the list less than the
      // threshold, and the glide takes it most of a screen further.
      await tester.fling(
        find.byType(CustomScrollView),
        const Offset(0, -60),
        2400,
      );
      await tester.pumpAndSettle();
      expect(away(tester), isTrue);
      expect(shown(tester), 0);
    });

    testWidgets('stepping back, the capsule draws in to capture and capture '
        'ends where it started (2.8.1)', (tester) async {
      await longList(tester);
      final capsule = find.byKey(const ValueKey('dock-destinations'));
      double wide() => tester
          .getRect(
            find
                .ancestor(of: capsule, matching: find.byType(NexGlassSurface))
                .first,
          )
          .width;
      final whole = wide();
      final capture = tester.getRect(find.byType(FloatingActionButton));
      await tester.drag(find.byType(CustomScrollView), const Offset(0, -400));
      await tester.pump();
      await tester.pump(NexMotion.slow ~/ 2);
      expect(wide(), lessThan(whole));
      expect(wide(), greaterThan(NexNavigationDock.height));
      await tester.pumpAndSettle();
      expect(tester.getRect(find.byType(FloatingActionButton)), capture);

      // Back: it opens out again, a touch past whole, then settles there.
      await tester.drag(find.byType(CustomScrollView), const Offset(0, 70));
      var widest = 0.0;
      for (var i = 0; i < 30; i++) {
        await tester.pump(const Duration(milliseconds: 16));
        if (wide() > widest) widest = wide();
      }
      await tester.pumpAndSettle();
      expect(widest, greaterThan(whole));
      expect(wide(), whole);
    });

    testWidgets('at the top of the home screen the dock is always whole', (
      tester,
    ) async {
      await longList(tester);
      // A short way down is still the top: this is where the destinations
      // are looked for.
      await tester.drag(find.byType(CustomScrollView), const Offset(0, -90));
      await tester.pumpAndSettle();
      expect(away(tester), isFalse);
      expect(shown(tester), 1);
    });

    testWidgets('someone finding their way by touch keeps the dock where '
        'they found it', (tester) async {
      tester.platformDispatcher.accessibilityFeaturesTestValue =
          const FakeAccessibilityFeatures(accessibleNavigation: true);
      addTearDown(
        tester.platformDispatcher.clearAccessibilityFeaturesTestValue,
      );
      await longList(tester);
      await tester.drag(find.byType(CustomScrollView), const Offset(0, -400));
      await tester.pumpAndSettle();
      expect(away(tester), isFalse);
      expect(shown(tester), 1);
    });
  });

  testWidgets('capture rises above a single home dock', (tester) async {
    await open(tester);

    final capture = tester.getRect(find.byType(FloatingActionButton));
    expect(capture.height, closeTo(nexCaptureFabSize, 1));

    final dock = tester.getRect(find.byType(NexNavigationDock));
    expect(
      dock.height,
      closeTo(NexNavigationDock.height + NexNavigationDock.lift, 1),
    );
    expect(capture.center.dx, closeTo(dock.center.dx, 1));
    expect(capture.top, closeTo(dock.top, 1));
    expect(capture.center.dy, lessThan(dock.center.dy));
  });

  testWidgets('closing capture restores the dock without rotation or zoom', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(400, 1000);
    addTearDown(tester.view.reset);
    await open(tester);
    final dock = find.byType(NexNavigationDock);
    final restingRect = tester.getRect(dock);

    await tester.tap(find.byType(FloatingActionButton));
    await tester.pumpAndSettle();
    expect(find.byType(CaptureSheet), findsOneWidget);
    tester.view.viewInsets = const FakeViewPadding(bottom: 300);
    await tester.pumpAndSettle();
    expect(dock, findsNothing);

    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.byType(CaptureSheet), findsNothing);
    tester.view.viewInsets = FakeViewPadding.zero;

    // Inspect the returning frames, before settling could hide the old spin.
    for (final milliseconds in [0, 16, 80, 160]) {
      await tester.pump(Duration(milliseconds: milliseconds));
      expect(dock, findsOneWidget);
      final turns = tester.widgetList<RotationTransition>(
        find.ancestor(of: dock, matching: find.byType(RotationTransition)),
      );
      final scales = tester.widgetList<ScaleTransition>(
        find.ancestor(of: dock, matching: find.byType(ScaleTransition)),
      );
      expect(turns, isNotEmpty);
      expect(scales, isNotEmpty);
      for (final transition in turns) {
        expect(transition.turns.value, closeTo(1, 0.0001));
      }
      for (final transition in scales) {
        expect(transition.scale.value, closeTo(1, 0.0001));
      }
      expect(tester.getRect(dock), restingRect);
    }
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
    await tester.pumpAndSettle();
  });

  testWidgets('every action in the bar is a full tap target', (tester) async {
    await open(tester);
    final l10n = labels(tester);
    for (final name in [
      l10n.settings,
      l10n.libraryTitle,
      l10n.planTitle,
      l10n.modulesTitle,
    ]) {
      final slot = tester.getRect(
        find.ancestor(
          of: dockShortcut(name),
          matching: find.byType(NexDockAction),
        ),
      );
      // The kit draws a 36pt symbol. A 36pt *button* is under every
      // platform's floor, so the slot is 48 and the glyph inside it is 22 —
      // which lands the centres exactly where the kit puts them anyway.
      expect(slot.width, greaterThanOrEqualTo(nexMinTapTarget));
      expect(slot.height, greaterThanOrEqualTo(nexMinTapTarget));
    }
  });

  testWidgets('the dock fits a narrow phone without shrinking tap targets', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });
    // Down to 192dp the dock keeps four full 48dp targets by giving up its
    // outer margin and then its centre gap, and never overflows the window.
    for (final width in [320.0, 280.0, 256.0, 248.0, 240.0, 200.0, 192.0]) {
      tester.view.physicalSize = Size(width, 700);
      await open(tester);
      final dock = tester.getRect(find.byType(NexNavigationDock));
      // A hair of float noise from centring at the viewport edge is not an
      // overflow; a real one is a whole pixel or more.
      expect(dock.left, greaterThanOrEqualTo(-0.01));
      expect(dock.right, lessThanOrEqualTo(width + 0.01));
      for (final action in tester.widgetList<NexDockAction>(
        find.byType(NexDockAction),
      )) {
        final slot = tester.getRect(find.byWidget(action));
        expect(slot.width, greaterThanOrEqualTo(nexMinTapTarget));
        expect(slot.height, greaterThanOrEqualTo(nexMinTapTarget));
      }
      expect(tester.takeException(), isNull, reason: 'no overflow at $width');
    }
  });

  testWidgets('the glass choice reaches the dock material', (tester) async {
    await preferences.setLiquidGlass(true);
    await open(tester);
    expect(preferences.liquidGlass, isTrue);
    expect(preferences.effectiveLiquidGlass, nexLiquidGlassAvailable);
    final dockContext = tester.element(find.byType(NexNavigationDock));
    final visual = Theme.of(dockContext).extension<NexVisualStyle>()!;
    expect(visual.liquidGlass, nexLiquidGlassAvailable);
    if (!nexLiquidGlassAvailable) {
      // Paused (2.6.26): a stored choice draws the plain dock, which still
      // opens capture.
      await tester.tap(find.byType(FloatingActionButton));
      await tester.pumpAndSettle();
      expect(find.byType(BottomSheet), findsWidgets);
      expect(tester.takeException(), isNull);
      return;
    }
    // The dock is the floating material: more backdrop through it than a
    // reading panel, and the lit edge that makes it read as a pane.
    final transmission =
        visual.floatingGlassWash.over(Colors.white).r -
        visual.floatingGlassWash.over(Colors.black).r;
    expect(transmission, greaterThan(0.24));
    expect(visual.glassSpecular.a, greaterThan(0.3));
    await tester.tap(find.byType(FloatingActionButton));
    await tester.pumpAndSettle();
    expect(find.byType(BottomSheet), findsWidgets);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'settings opens from the dock; hold capture offers assistant setup',
    (tester) async {
      await open(tester);
      expect(find.byIcon(Icons.auto_awesome), findsNothing);
      expect(find.byType(NexDockAction), findsNWidgets(4));
      await tester.tap(dockShortcut(labels(tester).settings));
      await tester.pumpAndSettle();
      expect(find.byType(SettingsSheet), findsOneWidget);
      await tester.pageBack();
      await tester.pumpAndSettle();
      final l10n = AppLocalizations.of(
        tester.element(find.byType(TimelineScreen)),
      );
      final hold = await tester.startGesture(
        tester.getCenter(find.byType(FloatingActionButton)),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 250));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      await hold.up();
      await tester.pumpAndSettle();
      expect(find.text(l10n.assistantNeedsIntelligence), findsOneWidget);
      expect(find.byType(AiChatSheet), findsNothing);
    },
  );

  testWidgets('the brief is the first card, and the sponsor is not', (
    tester,
  ) async {
    // A provider is what puts the brief on screen at all. The key is never
    // used: `flutter_test` answers every request with a 400, and a brief that
    // failed to generate still occupies its place on the page.
    await preferences.setAiEnabled(true);
    await preferences.setAiProvider(
      const AiProviderConfig(provider: AiProvider.openai, apiKey: 'k'),
    );
    await open(tester);

    await tester.tap(find.byKey(const ValueKey('home-page-switch')));
    await tester.pumpAndSettle();
    final brief = find.byKey(const ValueKey('timeline-recap'));
    expect(brief, findsOneWidget);

    // Above the notes, in the slot the sponsor card was built for.
    expect(
      tester.getRect(brief).top,
      lessThan(tester.getRect(find.byType(NoteCard).first).top),
      reason: 'the first card on the page is the app reading the day back',
    );

    // The recap fills its fixed slot, leaving only the vertical insets.
    final slot = tester.getRect(find.byKey(const ValueKey('home-pages')));
    final card = tester.getRect(brief);
    expect(card.top, closeTo(slot.top + NexSpacing.xs, 0.1));
    expect(card.bottom, closeTo(slot.bottom - NexSpacing.xs, 0.1));

    unawaited(
      tester
          .state<TimelineScreenState>(find.byType(TimelineScreen))
          .revealSearch(),
    );
    await tester.pumpAndSettle();
    expect(brief, findsNothing, reason: 'search contains only search results');
  });
}
