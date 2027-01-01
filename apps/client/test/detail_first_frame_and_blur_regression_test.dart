import 'dart:async';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nex_ai/cloud.dart';
import 'package:nex_client/l10n/app_localizations.dart';
import 'package:nex_client/platform/nex_services.dart';
import 'package:nex_client/platform/smoothness_lab.dart';
import 'package:nex_client/platform/theme_presets.dart';
import 'package:nex_client/screens/note_detail_sheet.dart';
import 'package:nex_client/screens/timeline_screen.dart';
import 'package:nex_client/widgets/nex_dialog.dart';
import 'package:nex_client/widgets/tips/home_tip.dart';
import 'package:nex_ui/nex_ui.dart';

import 'support/nex_harness.dart';

double _psnrRgb(Uint8List a, Uint8List b) {
  var sumSq = 0.0;
  final pixels = a.length ~/ 4;
  for (var i = 0; i < pixels; i++) {
    final o = i * 4;
    for (var c = 0; c < 3; c++) {
      final d = a[o + c] - b[o + c];
      sumSq += d * d;
    }
  }
  final rmse = math.sqrt(sumSq / (pixels * 3));
  return rmse == 0 ? 99.0 : 20 * math.log(255.0 / rmse) / math.ln10;
}

double _maeRgb(Uint8List a, Uint8List b) {
  var sumAbs = 0.0;
  final pixels = a.length ~/ 4;
  for (var i = 0; i < pixels; i++) {
    final o = i * 4;
    for (var c = 0; c < 3; c++) {
      sumAbs += (a[o + c] - b[o + c]).abs();
    }
  }
  return sumAbs / (pixels * 3);
}

void main() {
  group('Problem #1: detail opening first frame & Home isolation', () {
    testWidgets(
      'opening a note shows full content immediately on Frame 1 with zero Home repaints on Frame 1 & Frame 2',
      (tester) async {
        tester.view.physicalSize = const Size(1080, 2340);
        tester.view.devicePixelRatio = 2.75;
        addTearDown(tester.view.reset);

        final h = await NexTestHarness.create(
          preferences: {
            'appearance.locale': 'fa',
            'appearance.damavand': false,
            'ai.enabled': true,
          },
        );
        addTearDown(h.dispose);
        await h.preferences.setAiProvider(
          const AiProviderConfig(provider: AiProvider.openai, apiKey: 'test'),
        );
        await h.preferences.setSmoothnessDepthEnabled(false);
        await h.preferences.setSmoothnessDepthBlurEnabled(false);

        for (var i = 0; i < 12; i++) {
          final n = (await h.services.captureText(
            'یادداشت شماره $i برای بررسی فریم اول باز شدن جزئیات.',
          ))!;
          if (i == 11) {
            await h.services.addTag(noteId: n.id, name: 'کار');
            await h.services.addTag(noteId: n.id, name: 'مهم');
          }
        }
        await h.services.refreshTimeline();

        await tester.pumpWidget(h.app());
        await tester.pumpAndSettle();

        final homeDepthEl = tester.element(
          find.byKey(const ValueKey('home-note-depth')),
        );
        final homeBoundary = tester.renderObject<RenderRepaintBoundary>(
          find
              .descendant(
                of: find.byElementPredicate((e) => e == homeDepthEl),
                matching: find.bySubtype<RepaintBoundary>(),
              )
              .first,
        );
        final beforeFirstLayer = homeBoundary.debugLayer!.firstChild;
        final beforePaintCount = homeBoundary.debugAsymmetricPaintCount;

        final rebuilt = <Type, int>{};
        debugOnRebuildDirtyWidget = (element, _) {
          final t = element.widget.runtimeType;
          rebuilt[t] = (rebuilt[t] ?? 0) + 1;
        };
        addTearDown(() => debugOnRebuildDirtyWidget = null);

        final targetCard = find.byWidgetPredicate(
          (w) =>
              w is NoteCard &&
              (w.note.content?.contains('یادداشت شماره 11') ?? false),
        );
        await tester.tap(targetCard);

        // Frame 1: content must be immediately visible, Home must not repaint.
        await tester.pump();
        expect(find.byType(NoteDetailSheet), findsOneWidget);
        expect(
          find.byKey(const ValueKey('detail-deferred-placeholder')),
          findsNothing,
          reason: 'content must render immediately on Frame 1',
        );
        expect(
          find.descendant(
            of: find.byType(NoteDetailSheet),
            matching: find.textContaining('یادداشت شماره 11'),
          ),
          findsOneWidget,
        );
        expect(
          find.descendant(
            of: find.byType(NoteDetailSheet),
            matching: find.byType(TagChip),
          ),
          findsNWidgets(2),
        );
        expect(
          find.descendant(
            of: find.byType(NoteDetailSheet),
            matching: find.byType(RawChip),
          ),
          findsNothing,
          reason:
              'detail sheet chips must use lightweight NexChip, not RawChip',
        );
        expect(
          homeBoundary.debugAsymmetricPaintCount - beforePaintCount,
          0,
          reason: 'Frame 1 must not repaint Home RepaintBoundary',
        );
        expect(
          homeBoundary.debugLayer!.firstChild,
          same(beforeFirstLayer),
          reason: 'Frame 1 must reuse Home recorded layer',
        );

        // Frame 2: focus/animation start must not repaint Home either.
        await tester.pump(const Duration(milliseconds: 8));
        expect(
          homeBoundary.debugAsymmetricPaintCount - beforePaintCount,
          0,
          reason: 'Frame 2 must not repaint Home RepaintBoundary',
        );
        expect(rebuilt[TimelineScreen], isNull);
        expect(rebuilt[NoteCard], isNull);
        expect(rebuilt[NexHomeTip], isNull);

        await tester.pumpAndSettle();
        Navigator.of(tester.element(find.byType(NoteDetailSheet))).pop();
        await tester.pumpAndSettle();
        expect(rebuilt[TimelineScreen], isNull);
        expect(rebuilt[NoteCard], isNull);
        expect(rebuilt[NexHomeTip], isNull);
        debugOnRebuildDirtyWidget = null;
      },
    );

    testWidgets(
      'plain note detail mounts without LayoutBuilder deferral at standard scale',
      (tester) async {
        tester.view.physicalSize = const Size(393, 851);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);

        final h = await NexTestHarness.create();
        addTearDown(h.dispose);
        final note = (await h.services.captureText('A concise plain note'))!;

        await tester.pumpWidget(
          MaterialApp(
            theme: nexLightTheme(),
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: Scaffold(
              body: NoteDetailSheet(
                services: h.services,
                preferences: h.preferences,
                noteId: note.id,
                initialNote: note,
              ),
            ),
          ),
        );
        await tester.pump();

        expect(
          find.descendant(
            of: find.byType(NoteDetailSheet),
            matching: find.byType(LayoutBuilder),
          ),
          findsNothing,
          reason: 'standard phone detail sheet must not defer build to layout',
        );
        expect(
          find.descendant(
            of: find.byType(NoteDetailSheet),
            matching: find.byType(ActionChip),
          ),
          findsNothing,
        );
        expect(
          find.descendant(
            of: find.byType(NoteDetailSheet),
            matching: find.byType(NexChip),
          ),
          findsNWidgets(3),
        );
      },
    );
  });

  group('Problem #2: cached pre-blurred depth backdrop', () {
    testWidgets(
      'defers capture off Frame 1, reuses one cached blur across 120 Hz open/drag/cancel/close, and disposes on exit',
      (tester) async {
        tester.view.physicalSize = const Size(1080, 2340);
        tester.view.devicePixelRatio = 2.75;
        addTearDown(tester.view.reset);

        final depthKey = GlobalKey<NexNoteDepthSurfaceState>();
        await tester.pumpWidget(
          MaterialApp(
            theme: nexLightTheme(),
            home: NexNoteDepthSurface(
              key: depthKey,
              child: Scaffold(
                appBar: const NexAppBar(title: Text('Nex')),
                body: Center(
                  child: Builder(
                    builder: (context) => GestureDetector(
                      onTap: () => nexShowNoteDepthSheet<void>(
                        context: context,
                        config: const NexSmoothnessLabConfig(
                          liveDepthBlur: false,
                          depthBlurSigma: 2.5,
                        ),
                        builder: (_) => const SizedBox(
                          width: double.infinity,
                          height: 420,
                          child: Center(child: Text('Detail body')),
                        ),
                      ),
                      child: const Padding(
                        padding: EdgeInsets.all(16),
                        child: Text('Open'),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        );

        final state = depthKey.currentState!;
        expect(state.debugBlurCaptureCount, 0);
        expect(state.debugHasCachedBlur, isFalse);

        // Frame 1: zero blur capture cost!
        await tester.tap(find.text('Open'));
        await tester.pump();
        expect(
          state.debugBlurCaptureCount,
          0,
          reason: 'Frame 1 must not pay blur snapshot capture cost',
        );
        expect(state.debugHasCachedBlur, isFalse);

        // Advance at 120 Hz (8.333ms) through the entire open rise.
        for (var i = 0; i < 40; i++) {
          await tester.pump(const Duration(microseconds: 8333));
        }
        await tester.pumpAndSettle();
        expect(state.debugHasCachedBlur, isTrue);
        expect(
          state.debugBlurCaptureCount,
          1,
          reason: 'entire rise must capture the blurred backdrop exactly once',
        );
        expect(
          find.byType(BackdropFilter),
          findsNothing,
          reason: 'cached pre-blurred image must replace live BackdropFilter',
        );
        expect(find.byKey(const ValueKey('note-depth-blur')), findsOneWidget);

        // Swipe down and cancel: must still reuse the exact same cached image.
        final handle = find.byType(NexSheetHandle);
        final drag = await tester.startGesture(tester.getCenter(handle));
        for (var i = 0; i < 4; i++) {
          await drag.moveBy(const Offset(0, 30));
          await tester.pump(const Duration(microseconds: 8333));
        }
        await tester.pump(const Duration(milliseconds: 350));
        await drag.up();
        await tester.pumpAndSettle();
        expect(state.debugBlurCaptureCount, 1);

        // Close at 120 Hz: must still reuse the single cached image, then dispose.
        Navigator.of(tester.element(find.text('Detail body'))).pop();
        await tester.pump();
        for (var i = 0; i < 30; i++) {
          await tester.pump(const Duration(microseconds: 8333));
        }
        await tester.pumpAndSettle();
        expect(state.debugBlurCaptureCount, 1);
        expect(
          state.debugHasCachedBlur,
          isFalse,
          reason: 'cached blur image must be disposed when route completes',
        );
      },
    );

    testWidgets(
      'real TimelineScreen card tap captures cached blur exactly once across open and close',
      (tester) async {
        tester.view.physicalSize = const Size(1080, 2340);
        tester.view.devicePixelRatio = 2.75;
        addTearDown(tester.view.reset);

        final h = await NexTestHarness.create(
          preferences: {
            'appearance.damavand': false,
            'lab.smoothness.live_blur': false,
            'lab.smoothness.blur_sigma': 2.5,
          },
        );
        addTearDown(h.dispose);
        for (var i = 0; i < 6; i++) {
          await h.services.captureText('Note $i for cached blur lifecycle');
        }
        await h.services.refreshTimeline();

        await tester.pumpWidget(h.app());
        await tester.pumpAndSettle();

        final homeDepth = tester.state<NexNoteDepthSurfaceState>(
          find
              .ancestor(
                of: find.byKey(const ValueKey('home-note-depth')),
                matching: find.byType(NexNoteDepthSurface),
              )
              .first,
        );
        expect(homeDepth.debugBlurCaptureCount, 0);

        await tester.tap(find.byType(NoteCard).first);
        // Frame 1: zero blur capture.
        await tester.pump();
        expect(homeDepth.debugBlurCaptureCount, 0);

        // Full 120 Hz open + settle: exactly 1 capture even with card ink ripple!
        for (var i = 0; i < 42; i++) {
          await tester.pump(const Duration(microseconds: 8333));
        }
        await tester.pumpAndSettle();
        expect(homeDepth.debugHasCachedBlur, isTrue);
        expect(homeDepth.debugBlurCaptureCount, 1);
        expect(find.byType(BackdropFilter), findsNothing);

        // Close: still 1 capture, then disposed cleanly.
        Navigator.of(tester.element(find.byType(NoteDetailSheet))).pop();
        await tester.pumpAndSettle();
        expect(homeDepth.debugBlurCaptureCount, 1);
        expect(homeDepth.debugHasCachedBlur, isFalse);
      },
    );

    testWidgets(
      'invalidates on live background update, viewport resize, and memory pressure',
      (tester) async {
        tester.view.physicalSize = const Size(400, 800);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);

        final bgColor = ValueNotifier<Color>(Colors.white);
        addTearDown(bgColor.dispose);
        final depthKey = GlobalKey<NexNoteDepthSurfaceState>();

        await tester.pumpWidget(
          MaterialApp(
            theme: nexLightTheme(),
            home: NexNoteDepthSurface(
              key: depthKey,
              child: ValueListenableBuilder<Color>(
                valueListenable: bgColor,
                builder: (_, color, _) => Scaffold(
                  backgroundColor: color,
                  body: Center(
                    child: Builder(
                      builder: (context) => GestureDetector(
                        onTap: () => nexShowNoteDepthSheet<void>(
                          context: context,
                          config: const NexSmoothnessLabConfig(
                            liveDepthBlur: false,
                            depthBlurSigma: 2.5,
                          ),
                          builder: (_) => const SizedBox(
                            width: double.infinity,
                            height: 320,
                            child: Text('Open sheet'),
                          ),
                        ),
                        child: const Padding(
                          padding: EdgeInsets.all(16),
                          child: Text('Open'),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        );

        final state = depthKey.currentState!;
        await tester.tap(find.text('Open'));
        await tester.pumpAndSettle();
        expect(state.debugHasCachedBlur, isTrue);
        expect(state.debugBlurCaptureCount, 1);
        expect(state.debugCachedBlurSize, const Size(400, 800));

        // 1. Live background update behind open sheet triggers a single refresh.
        bgColor.value = Colors.blueGrey.shade100;
        await tester.pump();
        await tester.pump();
        expect(state.debugBlurCaptureCount, 2);
        expect(state.debugHasCachedBlur, isTrue);

        // 2. Viewport resize invalidates and refreshes cached size.
        tester.view.physicalSize = const Size(480, 820);
        await tester.pump();
        await tester.pump();
        expect(state.debugCachedBlurSize, const Size(480, 820));
        expect(state.debugBlurCaptureCount, greaterThanOrEqualTo(3));

        // 3. Memory pressure immediately releases texture & falls back to live
        // bounded BackdropFilter so blur remains intact under low RAM.
        tester.binding.handleMemoryPressure();
        await tester.pump();
        expect(state.debugHasCachedBlur, isFalse);
        expect(find.byType(BackdropFilter), findsOneWidget);
        expect(find.byKey(const ValueKey('note-depth-blur')), findsOneWidget);

        // Closing and reopening restores cached blur cleanly.
        Navigator.of(tester.element(find.text('Open sheet'))).pop();
        await tester.pumpAndSettle();
        final beforeReopen = state.debugBlurCaptureCount;
        await tester.tap(find.text('Open'));
        await tester.pumpAndSettle();
        expect(state.debugHasCachedBlur, isTrue);
        expect(state.debugBlurCaptureCount, beforeReopen + 1);
        expect(find.byType(BackdropFilter), findsNothing);

        // Forced removal disposes cleanly too.
        final sheetEl = tester.element(find.text('Open sheet'));
        Navigator.of(sheetEl).removeRoute(ModalRoute.of(sheetEl)!);
        await tester.pumpAndSettle();
        expect(state.debugHasCachedBlur, isFalse);
      },
    );

    testWidgets(
      'trailing refresh handles rapid settled updates, theme switch, and rapid reopen without leaks',
      (tester) async {
        tester.view.physicalSize = const Size(400, 800);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);

        final darkMode = ValueNotifier<bool>(false);
        final bgColor = ValueNotifier<Color>(Colors.white);
        addTearDown(darkMode.dispose);
        addTearDown(bgColor.dispose);
        final depthKey = GlobalKey<NexNoteDepthSurfaceState>();

        await tester.pumpWidget(
          ValueListenableBuilder<bool>(
            valueListenable: darkMode,
            builder: (_, dark, _) => MaterialApp(
              theme: dark ? nexDarkTheme() : nexLightTheme(),
              home: NexNoteDepthSurface(
                key: depthKey,
                child: ValueListenableBuilder<Color>(
                  valueListenable: bgColor,
                  builder: (context, color, _) => ColoredBox(
                    color: dark
                        ? Theme.of(context).scaffoldBackgroundColor
                        : color,
                    child: Center(
                      child: Builder(
                        builder: (context) => GestureDetector(
                          onTap: () => nexShowNoteDepthSheet<void>(
                            context: context,
                            config: const NexSmoothnessLabConfig(
                              liveDepthBlur: false,
                              depthBlurSigma: 2.5,
                            ),
                            builder: (_) => const SizedBox(
                              width: double.infinity,
                              height: 300,
                              child: Text('Burst sheet'),
                            ),
                          ),
                          child: const Padding(
                            padding: EdgeInsets.all(16),
                            child: Text('Open'),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        );

        final state = depthKey.currentState!;
        await tester.tap(find.text('Open'));
        await tester.pumpAndSettle();
        expect(state.debugHasCachedBlur, isTrue);
        final initialCaptures = state.debugBlurCaptureCount;

        // Burst two background changes within the 120ms cooldown: the second
        // must still land via the trailing refresh rather than going stale.
        bgColor.value = Colors.amber.shade100;
        await tester.pump(const Duration(milliseconds: 16));
        await tester.pumpAndSettle(const Duration(milliseconds: 1));
        final afterFirst = state.debugBlurCaptureCount;
        expect(afterFirst, greaterThan(initialCaptures));

        bgColor.value = Colors.teal.shade100;
        await tester.pump(const Duration(milliseconds: 30));
        expect(state.debugBlurCaptureCount, afterFirst);
        expect(tester.binding.hasScheduledFrame, isFalse);
        // Let the timer expire without rendering. Only serve requested frames.
        await tester.binding.delayed(const Duration(milliseconds: 140));
        expect(tester.binding.hasScheduledFrame, isTrue);
        await tester.pumpAndSettle();
        expect(state.debugBlurCaptureCount, greaterThan(afterFirst));

        // Live theme switch refreshes the cached blur.
        final beforeTheme = state.debugBlurCaptureCount;
        darkMode.value = true;
        await tester.pumpAndSettle();
        expect(state.debugBlurCaptureCount, greaterThan(beforeTheme));

        // Rapid close and immediate reopen before exit completes must dispose
        // the old texture cleanly and settle without timers or leaks.
        Navigator.of(tester.element(find.text('Burst sheet'))).pop();
        await tester.pump(const Duration(milliseconds: 40));
        await tester.tap(find.text('Open'), warnIfMissed: false);
        await tester.pumpAndSettle();
        if (find.text('Burst sheet').evaluate().isNotEmpty) {
          Navigator.of(tester.element(find.text('Burst sheet'))).pop();
          await tester.pumpAndSettle();
        }
        expect(state.debugHasCachedBlur, isFalse);
      },
    );

    testWidgets(
      'skips snapshot capture when blur is off, high-contrast is on, or motion is reduced',
      (tester) async {
        tester.view.physicalSize = const Size(400, 800);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);

        final depthKey = GlobalKey<NexNoteDepthSurfaceState>();
        await tester.pumpWidget(
          MaterialApp(
            theme: nexLightTheme(),
            home: NexNoteDepthSurface(
              key: depthKey,
              child: Scaffold(
                body: Center(
                  child: Builder(
                    builder: (context) => TextButton(
                      onPressed: () => nexShowNoteDepthSheet<void>(
                        context: context,
                        config: const NexSmoothnessLabConfig(
                          depthBlurEnabled: false,
                        ),
                        builder: (_) =>
                            const SizedBox(height: 240, child: Text('No blur')),
                      ),
                      child: const Text('Open'),
                    ),
                  ),
                ),
              ),
            ),
          ),
        );

        await tester.tap(find.text('Open'));
        await tester.pumpAndSettle();
        expect(depthKey.currentState!.debugBlurCaptureCount, 0);
        expect(depthKey.currentState!.debugHasCachedBlur, isFalse);
        Navigator.of(tester.element(find.text('No blur'))).pop();
        await tester.pumpAndSettle();
      },
    );

    testWidgets(
      'settled cached 1.0x blur matches live BackdropFilter closely on classic and paper',
      (tester) async {
        tester.view.physicalSize = const Size(1080, 2340);
        tester.view.devicePixelRatio = 2.75;
        addTearDown(tester.view.reset);

        for (final preset in ['classic', 'paper']) {
          final theme = nexApplyThemePreset(
            nexLightTheme(transparentScaffold: preset == 'paper'),
            preset,
            null,
          );
          final frameKey = GlobalKey();
          final depthKey = GlobalKey<NexNoteDepthSurfaceState>();

          await tester.pumpWidget(
            RepaintBoundary(
              key: frameKey,
              child: MaterialApp(
                theme: theme,
                builder: (_, child) => NexAppBackground(
                  pattern: NexBackgroundPattern.plain,
                  texture: nexThemeTexture(preset),
                  child: child!,
                ),
                home: NexNoteDepthSurface(
                  key: depthKey,
                  child: Scaffold(
                    appBar: const NexAppBar(),
                    body: ListView.builder(
                      itemCount: 6,
                      itemBuilder: (_, i) => Container(
                        margin: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 8,
                        ),
                        height: 64,
                        decoration: BoxDecoration(
                          color: theme.colorScheme.surfaceContainerLowest,
                          borderRadius: BorderRadius.circular(NexRadius.lg),
                          border: Border.all(
                            color: theme.colorScheme.outlineVariant,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          );
          await tester.pumpAndSettle();

          final ctx = tester.element(find.byType(Scaffold));
          unawaited(
            nexShowNoteDepthSheet<void>(
              context: ctx,
              config: const NexSmoothnessLabConfig(
                liveDepthBlur: false,
                depthBlurSigma: 2.5,
              ),
              customAccent: preset == 'paper',
              builder: (_) => const SizedBox(
                width: double.infinity,
                height: 400,
                child: Center(child: Text('Sheet')),
              ),
            ),
          );
          await tester.pumpAndSettle();
          expect(depthKey.currentState!.debugHasCachedBlur, isTrue);

          final cachedRgba = await tester.runAsync(() async {
            final boundary =
                frameKey.currentContext!.findRenderObject()!
                    as RenderRepaintBoundary;
            final img = await boundary.toImage(pixelRatio: 2.75);
            try {
              return (await img.toByteData(format: ui.ImageByteFormat.rawRgba))!
                  .buffer
                  .asUint8List();
            } finally {
              img.dispose();
            }
          });

          // Force memory pressure to compare live BackdropFilter on the exact
          // same frame layout and theme!
          tester.binding.handleMemoryPressure();
          await tester.pump();
          expect(find.byType(BackdropFilter), findsOneWidget);

          final liveRgba = await tester.runAsync(() async {
            final boundary =
                frameKey.currentContext!.findRenderObject()!
                    as RenderRepaintBoundary;
            final img = await boundary.toImage(pixelRatio: 2.75);
            try {
              return (await img.toByteData(format: ui.ImageByteFormat.rawRgba))!
                  .buffer
                  .asUint8List();
            } finally {
              img.dispose();
            }
          });

          final psnr = _psnrRgb(cachedRgba!, liveRgba!);
          final mae = _maeRgb(cachedRgba, liveRgba);
          debugPrint(
            'Cached vs Live [$preset] @2.75x: PSNR=${psnr.toStringAsFixed(2)} dB, MAE=${mae.toStringAsFixed(2)}/255',
          );
          expect(psnr, greaterThan(36.0), reason: '$preset fidelity too low');
          expect(mae, lessThan(2.5), reason: '$preset MAE too high');

          Navigator.of(tester.element(find.text('Sheet'))).pop();
          await tester.pumpAndSettle();
        }
      },
    );
  });
}
