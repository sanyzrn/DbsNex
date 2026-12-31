import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nex_client/l10n/app_localizations.dart';
import 'package:nex_client/platform/nex_preferences.dart';
import 'package:nex_client/platform/nex_services.dart';
import 'package:nex_client/screens/note_detail_sheet.dart';
import 'package:nex_client/screens/settings_sheet.dart';
import 'package:nex_client/screens/smoothness_lab_screen.dart';
import 'package:nex_client/widgets/folded_note.dart';
import 'package:nex_client/widgets/nex_dialog.dart';
import 'package:nex_client/widgets/nex_paragraph_editor.dart';
import 'package:nex_core/nex_core.dart';
import 'package:nex_ui/nex_ui.dart';

import 'support/hidden_lab.dart';
import 'support/nex_harness.dart';
import 'support/text_input.dart';

void main() {
  final blur = find.byKey(const ValueKey('note-depth-blur'));
  final depthSource = find.byKey(const ValueKey('home-note-depth'));
  final deferredPlaceholder = find.byKey(
    const ValueKey('detail-deferred-placeholder'),
  );

  Future<void> boundedSettle(WidgetTester tester, {int ticks = 20}) async {
    for (var i = 0; i < ticks; i++) {
      await tester.pump(const Duration(milliseconds: 40));
    }
  }

  double sourceScale(WidgetTester tester) =>
      tester.widget<Transform>(depthSource.first).transform.entry(0, 0);

  double? blurClipBottom(WidgetTester tester) {
    if (blur.evaluate().isEmpty) return null;
    final clip = tester.renderObject<RenderClipRRect>(
      find.ancestor(of: blur, matching: find.byType(ClipRRect)).first,
    );
    return (clip.debugLayer! as ClipRRectLayer).clipRRect!.outerRect.bottom;
  }

  double sheetTopInSource(WidgetTester tester) {
    final sourceBox = tester.renderObject<RenderBox>(depthSource.first);
    final detailBox = tester.renderObject<RenderBox>(
      find.byType(NoteDetailSheet).first,
    );
    final globalTop = detailBox.localToGlobal(Offset.zero);
    return sourceBox.globalToLocal(globalTop).dy;
  }

  group('defaults, persistence, and backup exclusion', () {
    test('note detail defaults are faster without changing other sheets', () {
      const defaults = NexSmoothnessLabConfig();
      expect(defaults.isDefault, isTrue);
      expect(defaults.depthEnabled, isFalse);
      expect(defaults.depthBlurEnabled, isTrue);
      expect(defaults.openDurationMs, 260);
      expect(defaults.closeDurationMs, 180);
      expect(defaults.curve, NexSmoothnessCurve.current);
      expect(defaults.openCurve, NexMotion.curve);
      expect(defaults.reverseCurve, NexMotion.sheet.reverseCurve);
      expect(defaults.sheetAnimationStyle.duration?.inMilliseconds, 260);
      expect(defaults.sheetAnimationStyle.reverseDuration?.inMilliseconds, 180);
      expect(defaults.sheetAnimationStyle.curve, NexMotion.sheet.curve);
      expect(defaults.loadMode, NexDetailLoadMode.immediate);
    });

    test('persists across reload, excludes from backup, and resets', () async {
      final harness = await NexTestHarness.create(name: 'nex_smooth_prefs_');
      addTearDown(harness.dispose);
      final prefs = harness.preferences;

      expect(prefs.smoothnessLab.isDefault, isTrue);
      expect(prefs.smoothnessLab.depthEnabled, isFalse);
      await prefs.setSmoothnessDepthEnabled(true);
      await prefs.setSmoothnessDepthBlurEnabled(false);
      await prefs.setSmoothnessOpenDurationMs(170);
      await prefs.setSmoothnessCloseDurationMs(410);
      await prefs.setSmoothnessCurve(NexSmoothnessCurve.softerEnd);
      await prefs.setSmoothnessLoadMode(NexDetailLoadMode.deferredHeavy);

      // Verify backup excludes all temporary lab keys.
      final backupPrefs =
          harness.preferences.backupSettings()['preferences']
              as Map<String, dynamic>;
      expect(
        backupPrefs.keys.where((k) => k.startsWith('lab.smoothness.')),
        isEmpty,
      );

      // Verify reload restores every selection.
      final reloaded = await NexPreferences.load();
      final lab = reloaded.smoothnessLab;
      expect(lab.isDefault, isFalse);
      expect(lab.depthEnabled, isTrue);
      expect(lab.depthBlurEnabled, isFalse);
      expect(lab.openDurationMs, 170);
      expect(lab.closeDurationMs, 410);
      expect(lab.curve, NexSmoothnessCurve.softerEnd);
      expect(lab.loadMode, NexDetailLoadMode.deferredHeavy);

      await reloaded.resetSmoothnessLab();
      expect(reloaded.smoothnessLab.isDefault, isTrue);
      expect(reloaded.smoothnessLab.openDurationMs, 260);
      expect(reloaded.smoothnessLab.closeDurationMs, 180);
    });
  });

  group('Settings UI (EN & FA)', () {
    for (final (locale, rowTitle, searchQuery, resetLabel) in [
      ('en', 'Developer Lab', 'blur', 'Reset motion settings'),
      ('fa', 'آزمایشگاه توسعه', 'بلور', 'بازنشانی تنظیمات حرکت'),
    ]) {
      testWidgets('hidden lab opens, toggles, and resets in $locale', (
        tester,
      ) async {
        tester.view.physicalSize = const Size(320, 760);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);

        final harness = await NexTestHarness.create(
          name: 'nex_smooth_ui_${locale}_',
        );
        addTearDown(harness.dispose);
        await harness.preferences.setLocale(locale);

        await tester.pumpWidget(
          MaterialApp(
            locale: Locale(locale),
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            builder: (context, child) => MediaQuery(
              data: MediaQuery.of(context)
                  .copyWith(textScaler: const TextScaler.linear(1.35)),
              child: child!,
            ),
            home: Scaffold(
              body: SettingsSheet(
                services: harness.services,
                preferences: harness.preferences,
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        // A hidden diagnostic must not show up in the ordinary settings search.
        final searchField = find.byType(TextField).first;
        await tester.enterText(searchField, searchQuery);
        await tester.pumpAndSettle();
        expect(find.widgetWithText(ListTile, rowTitle), findsNothing);
        await tester.enterText(searchField, '');
        FocusManager.instance.primaryFocus?.unfocus();
        await tester.pumpAndSettle();
        await openHiddenSmoothnessLab(tester);

        final listScroll = find
            .descendant(
              of: find.byType(SmoothnessLabScreen),
              matching: find.byType(Scrollable),
            )
            .first;

        // Reset button starts disabled at defaults.
        final resetBtn = find.byKey(const ValueKey('smoothness-reset'));
        await tester.scrollUntilVisible(resetBtn, 200, scrollable: listScroll);
        await tester.pumpAndSettle();
        expect(tester.widget<ButtonStyleButton>(resetBtn).onPressed, isNull);

        // Turn depth on independently of the default blur.
        final depthSwitch = find.byKey(
          const ValueKey('smoothness-depth-switch'),
        );
        final blurSwitch = find.byKey(const ValueKey('smoothness-blur-switch'));
        await tester.scrollUntilVisible(
          depthSwitch,
          -200,
          scrollable: listScroll,
        );
        await tester.pumpAndSettle();
        await tester.tap(depthSwitch);
        await tester.pumpAndSettle();
        expect(harness.preferences.smoothnessLab.depthEnabled, isTrue);
        await tester.tap(blurSwitch);
        await tester.pumpAndSettle();
        expect(harness.preferences.smoothnessLab.depthBlurEnabled, isFalse);

        await tester.tap(depthSwitch);
        await tester.pumpAndSettle();
        expect(harness.preferences.smoothnessLab.depthEnabled, isFalse);
        expect(tester.widget<NexSwitchTile>(blurSwitch).onChanged, isNotNull);

        // Re-enable depth: blur choice is preserved.
        await tester.tap(depthSwitch);
        await tester.pumpAndSettle();
        expect(harness.preferences.smoothnessLab.depthEnabled, isTrue);
        expect(harness.preferences.smoothnessLab.depthBlurEnabled, isFalse);
        expect(tester.widget<NexSwitchTile>(blurSwitch).onChanged, isNotNull);

        // Adjust both duration sliders independently.
        final openSlider = find.byKey(
          const ValueKey('smoothness-open-duration-slider'),
        );
        final closeSlider = find.byKey(
          const ValueKey('smoothness-close-duration-slider'),
        );
        await tester.ensureVisible(openSlider);
        await tester.pumpAndSettle();
        tester.widget<Slider>(openSlider).onChanged!(180);
        tester.widget<Slider>(closeSlider).onChanged!(390);
        await tester.pumpAndSettle();
        expect(harness.preferences.smoothnessLab.openDurationMs, 180);
        expect(harness.preferences.smoothnessLab.closeDurationMs, 390);

        // Switch curve and loading mode.
        final fasterStart = find.byKey(
          const ValueKey('smoothness-curve-faster_start'),
        );
        await tester.scrollUntilVisible(
          fasterStart,
          200,
          scrollable: listScroll,
        );
        await tester.pumpAndSettle();
        await tester.tap(fasterStart);
        await tester.pumpAndSettle();
        expect(
          harness.preferences.smoothnessLab.curve,
          NexSmoothnessCurve.fasterStart,
        );

        final deferred = find.byKey(const ValueKey('smoothness-load-deferred'));
        await tester.scrollUntilVisible(deferred, 200, scrollable: listScroll);
        await tester.pumpAndSettle();
        await tester.tap(deferred);
        await tester.pumpAndSettle();
        expect(
          harness.preferences.smoothnessLab.loadMode,
          NexDetailLoadMode.deferredHeavy,
        );

        // Reset restores all defaults.
        await tester.scrollUntilVisible(resetBtn, 200, scrollable: listScroll);
        await tester.pumpAndSettle();
        expect(find.text(resetLabel), findsOneWidget);
        await tester.tap(resetBtn);
        await tester.pumpAndSettle();
        expect(harness.preferences.smoothnessLab.isDefault, isTrue);
        expect(tester.takeException(), isNull);
      });
    }
  });

  group('independent transition controls and edge cases', () {
    testWidgets('depth OFF and blur OFF apply independently without restart', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(412, 880);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);

      final harness = await NexTestHarness.create(name: 'nex_smooth_depth_');
      addTearDown(harness.dispose);
      final note = (await harness.services.captureText('Hello depth test'))!;
      await harness.services.refreshTimeline();

      await tester.pumpWidget(harness.app());
      await boundedSettle(tester);

      // 1. Depth OFF + Blur OFF: no scale, no blur.
      await harness.preferences.setSmoothnessDepthEnabled(false);
      await harness.preferences.setSmoothnessDepthBlurEnabled(false);
      await tester.tap(find.byType(NoteCard).first);
      await boundedSettle(tester);
      expect(find.byType(NoteDetailSheet), findsOneWidget);
      expect(sourceScale(tester), 1.0);
      expect(blur, findsNothing);
      Navigator.of(tester.element(find.byType(NoteDetailSheet))).pop();
      await boundedSettle(tester);

      // 2. Depth ON + Blur OFF: scales, still no blur.
      await harness.preferences.setSmoothnessDepthEnabled(true);
      await harness.preferences.setSmoothnessDepthBlurEnabled(false);
      await tester.tap(find.byType(NoteCard).first);
      await boundedSettle(tester);
      expect(find.byType(NoteDetailSheet), findsOneWidget);
      expect(sourceScale(tester), lessThan(1.0));
      expect(blur, findsNothing);
      Navigator.of(tester.element(find.byType(NoteDetailSheet))).pop();
      await boundedSettle(tester);
      expect(sourceScale(tester), 1.0);

      // 3. Re-enable blur: blur returns immediately for the next open.
      await harness.preferences.setSmoothnessDepthBlurEnabled(true);
      await tester.tap(find.byType(NoteCard).first);
      await boundedSettle(tester);
      expect(sourceScale(tester), lessThan(1.0));
      expect(blur, findsOneWidget);
      expect(note.id, isNotEmpty);
      Navigator.of(tester.element(find.byType(NoteDetailSheet))).pop();
      await boundedSettle(tester);

      // 4. Blur only: blur is visible and the source never retreats.
      await harness.preferences.setSmoothnessDepthEnabled(false);
      await tester.tap(find.byType(NoteCard).first);
      await boundedSettle(tester);
      expect(sourceScale(tester), 1.0);
      expect(blur, findsOneWidget);
      Navigator.of(tester.element(find.byType(NoteDetailSheet))).pop();
      await boundedSettle(tester);
      expect(sourceScale(tester), 1.0);
      expect(blur, findsNothing);
      expect(tester.takeException(), isNull);
    });

    testWidgets(
      'custom open/close durations apply to detail sheet but not regular sheets',
      (tester) async {
        tester.view.physicalSize = const Size(412, 880);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);

        final harness = await NexTestHarness.create(name: 'nex_smooth_dur_');
        addTearDown(harness.dispose);
        final note = (await harness.services.captureText('Timing test note'))!;
        await harness.preferences.setSmoothnessOpenDurationMs(160);
        await harness.preferences.setSmoothnessCloseDurationMs(420);
        await harness.preferences.setSmoothnessCurve(
          NexSmoothnessCurve.softerEnd,
        );
        await harness.preferences.setSmoothnessDepthEnabled(false);
        await harness.preferences.setSmoothnessLoadMode(
          NexDetailLoadMode.deferredHeavy,
        );

        late BuildContext host;
        await tester.pumpWidget(
          NexSmoothnessLabScope(
            preferences: harness.preferences,
            child: MaterialApp(
              localizationsDelegates: AppLocalizations.localizationsDelegates,
              supportedLocales: AppLocalizations.supportedLocales,
              home: Scaffold(
                body: Builder(
                  builder: (context) {
                    host = context;
                    return const SizedBox();
                  },
                ),
              ),
            ),
          ),
        );

        late ModalRoute<dynamic> detailRoute;
        final detailClosed = nexShowNoteDepthSheet<DetailResult>(
          context: host,
          onRoute: (r) => detailRoute = r,
          builder: (_) => NoteDetailSheet(
            services: harness.services,
            preferences: harness.preferences,
            noteId: note.id,
            initialNote: note,
          ),
        );
        await tester.pump();
        expect(
          detailRoute.transitionDuration,
          const Duration(milliseconds: 160),
        );
        expect(
          detailRoute.reverseTransitionDuration,
          const Duration(milliseconds: 420),
        );
        await tester.pumpAndSettle();
        Navigator.of(host).pop();
        await tester.pumpAndSettle();
        await detailClosed;

        // Regular nexShowSheet (and Hold Menu / other dialogs) stay untouched.
        late ModalRoute<dynamic> regularRoute;
        final regularClosed = nexShowSheet<void>(
          context: host,
          builder: (context) {
            regularRoute = ModalRoute.of(context)!;
            return const SizedBox(height: 120, child: Text('Regular sheet'));
          },
        );
        await tester.pump();
        expect(regularRoute.transitionDuration, NexMotion.enter);
        expect(regularRoute.reverseTransitionDuration, NexMotion.exit);
        Navigator.of(host).pop();
        await tester.pumpAndSettle();
        await regularClosed;
      },
    );

    for (final curve in NexSmoothnessCurve.values) {
      testWidgets(
        'blur clip stays aligned for ${curve.wireName} during open, swipe, cancel, and close',
        (tester) async {
          tester.view.physicalSize = const Size(412, 880);
          tester.view.devicePixelRatio = 1;
          addTearDown(tester.view.reset);

          final harness = await NexTestHarness.create(
            name: 'nex_smooth_curve_${curve.wireName}_',
          );
          addTearDown(harness.dispose);
          final note = (await harness.services.captureText(
            'A note to test blur clipping alignment across curve ${curve.wireName}.',
          ))!;
          await harness.preferences.setSmoothnessCurve(curve);
          await harness.services.refreshTimeline();

          await tester.pumpWidget(harness.app());
          await boundedSettle(tester);

          await tester.tap(find.byType(NoteCard).first);
          await tester.pump();
          for (var i = 0; i < 12; i++) {
            await tester.pump(const Duration(milliseconds: 30));
            final clipBottom = blurClipBottom(tester);
            if (clipBottom != null &&
                find.byType(NoteDetailSheet).evaluate().isNotEmpty) {
              expect(
                clipBottom,
                greaterThanOrEqualTo(sheetTopInSource(tester) - 1.5),
                reason:
                    'No visible unblurred gap during open (${curve.wireName})',
              );
            }
          }
          await boundedSettle(tester);

          // Half-swipe down and cancel.
          final handle = find.byType(NexSheetHandle).last;
          final drag = await tester.startGesture(tester.getCenter(handle));
          await drag.moveBy(const Offset(0, 60));
          await tester.pump();
          final clipDuringSwipe = blurClipBottom(tester);
          if (clipDuringSwipe != null) {
            expect(
              clipDuringSwipe,
              greaterThanOrEqualTo(sheetTopInSource(tester) - 1.5),
              reason: 'No gap during swipe (${curve.wireName})',
            );
          }
          await drag.up();
          for (var i = 0; i < 10; i++) {
            await tester.pump(const Duration(milliseconds: 30));
            final clipAfterCancel = blurClipBottom(tester);
            if (clipAfterCancel != null) {
              expect(
                clipAfterCancel,
                greaterThanOrEqualTo(sheetTopInSource(tester) - 1.5),
                reason: 'No gap after swipe cancel (${curve.wireName})',
              );
            }
          }
          expect(find.byType(NoteDetailSheet), findsOneWidget);

          // Close.
          Navigator.of(tester.element(find.byType(NoteDetailSheet))).pop();
          for (var i = 0; i < 10; i++) {
            await tester.pump(const Duration(milliseconds: 25));
            final clipClosing = blurClipBottom(tester);
            if (clipClosing != null &&
                find.byType(NoteDetailSheet).evaluate().isNotEmpty) {
              expect(
                clipClosing,
                greaterThanOrEqualTo(sheetTopInSource(tester) - 1.5),
                reason: 'No gap during close (${curve.wireName})',
              );
            }
          }
          await boundedSettle(tester);
          expect(note.id, isNotEmpty);
          expect(blur, findsNothing);
          expect(tester.takeException(), isNull);
        },
      );
    }

    testWidgets(
      'deferred mode shows frame during open, reveals heavy content after animation, and keeps it across half-swipe',
      (tester) async {
        tester.view.physicalSize = const Size(412, 880);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);

        final harness = await NexTestHarness.create(name: 'nex_smooth_def_');
        addTearDown(harness.dispose);
        await harness.preferences.setSmoothnessLoadMode(
          NexDetailLoadMode.deferredHeavy,
        );
        final body = List.generate(
          20,
          (i) => 'Paragraph $i with enough words to build a folded note body.',
        ).join('\n\n');
        await harness.services.captureText(body);
        await harness.services.refreshTimeline();

        await tester.pumpWidget(harness.app());
        await boundedSettle(tester);

        await tester.tap(find.byType(NoteCard).first);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 80));

        // Mid-open: lightweight frame + placeholder visible, heavy body deferred.
        expect(find.byType(NoteDetailSheet), findsOneWidget);
        expect(deferredPlaceholder, findsOneWidget);
        expect(find.byType(FoldedNote), findsNothing);

        // Once animation finishes, heavy content appears and placeholder vanishes.
        await boundedSettle(tester);
        expect(deferredPlaceholder, findsNothing);
        expect(find.byType(FoldedNote), findsOneWidget);

        // Half-swipe down & cancel must NOT re-hide heavy content.
        final handle = find.byType(NexSheetHandle).last;
        final drag = await tester.startGesture(tester.getCenter(handle));
        await drag.moveBy(const Offset(0, 70));
        await tester.pump();
        expect(deferredPlaceholder, findsNothing);
        expect(find.byType(FoldedNote), findsOneWidget);
        await drag.up();
        await boundedSettle(tester);
        expect(deferredPlaceholder, findsNothing);
        expect(find.byType(FoldedNote), findsOneWidget);

        Navigator.of(tester.element(find.byType(NoteDetailSheet))).pop();
        await boundedSettle(tester);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'deferred mode under reduce motion shows heavy content immediately',
      (tester) async {
        tester.platformDispatcher.accessibilityFeaturesTestValue =
            const FakeAccessibilityFeatures(disableAnimations: true);
        addTearDown(
          tester.platformDispatcher.clearAccessibilityFeaturesTestValue,
        );

        final harness = await NexTestHarness.create(name: 'nex_smooth_rm_');
        addTearDown(harness.dispose);
        await harness.preferences.setSmoothnessLoadMode(
          NexDetailLoadMode.deferredHeavy,
        );
        await harness.services.captureText('Immediate under reduce motion');
        await harness.services.refreshTimeline();

        await tester.pumpWidget(harness.app());
        await boundedSettle(tester);

        await tester.tap(find.byType(NoteCard).first);
        await tester.pump();
        expect(find.byType(NoteDetailSheet), findsOneWidget);
        expect(deferredPlaceholder, findsNothing);
        expect(find.byType(FoldedNote), findsOneWidget);
      },
    );

    testWidgets(
      'rapid open and close across deferred mode settles cleanly with zero leaks',
      (tester) async {
        tester.view.physicalSize = const Size(412, 880);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);

        final harness = await NexTestHarness.create(name: 'nex_smooth_rapid_');
        addTearDown(harness.dispose);
        await harness.preferences.setSmoothnessLoadMode(
          NexDetailLoadMode.deferredHeavy,
        );
        await harness.preferences.setSmoothnessOpenDurationMs(260);
        await harness.preferences.setSmoothnessCloseDurationMs(180);
        final note = (await harness.services.captureText('Rapid toggle note'))!;
        await harness.services.refreshTimeline();

        await tester.pumpWidget(harness.app());
        await boundedSettle(tester);

        // Open, immediately pop mid-open before deferred content builds.
        await tester.tap(find.byType(NoteCard).first);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 50));
        expect(deferredPlaceholder, findsOneWidget);
        Navigator.of(tester.element(find.byType(NoteDetailSheet))).pop();
        await tester.pump(const Duration(milliseconds: 60));

        // Open again before previous exit has fully completed.
        final navHost = tester.element(find.byType(NoteCard).first);
        unawaited(
          nexShowNoteDepthSheet<DetailResult>(
            context: navHost,
            builder: (_) => NoteDetailSheet(
              services: harness.services,
              preferences: harness.preferences,
              noteId: note.id,
              initialNote: note,
            ),
          ),
        );
        await boundedSettle(tester, ticks: 25);
        expect(find.byType(NoteDetailSheet), findsOneWidget);
        expect(deferredPlaceholder, findsNothing);
        expect(find.byType(FoldedNote), findsOneWidget);

        Navigator.of(tester.element(find.byType(NoteDetailSheet))).pop();
        await boundedSettle(tester);
        expect(find.byType(NoteDetailSheet), findsNothing);
        expect(sourceScale(tester), 1.0);
        expect(blur, findsNothing);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'deferred mode with mid-open half-swipe still reveals heavy content after settling',
      (tester) async {
        tester.view.physicalSize = const Size(412, 880);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);

        final harness = await NexTestHarness.create(name: 'nex_smooth_mids_');
        addTearDown(harness.dispose);
        await harness.preferences.setSmoothnessLoadMode(
          NexDetailLoadMode.deferredHeavy,
        );
        await harness.preferences.setSmoothnessOpenDurationMs(350);
        await harness.services.captureText('Mid-open swipe note');
        await harness.services.refreshTimeline();

        await tester.pumpWidget(harness.app());
        await boundedSettle(tester);

        await tester.tap(find.byType(NoteCard).first);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 16));
        await tester.pump(const Duration(milliseconds: 240));
        expect(deferredPlaceholder, findsOneWidget);

        final handle = find.byType(NexSheetHandle).last;
        final drag = await tester.startGesture(tester.getCenter(handle));
        await drag.moveBy(const Offset(0, 22));
        await drag.moveBy(const Offset(0, 10));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 350));
        await drag.up();
        await boundedSettle(tester, ticks: 25);

        expect(find.byType(NoteDetailSheet), findsOneWidget);
        expect(deferredPlaceholder, findsNothing);
        expect(find.byType(FoldedNote), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'deferred mode preserves edit state for text edit, editOnOpen, and checklist toggle',
      (tester) async {
        tester.view.physicalSize = const Size(412, 880);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);

        final harness = await NexTestHarness.create(name: 'nex_smooth_edit_');
        addTearDown(harness.dispose);
        await harness.preferences.setSmoothnessLoadMode(
          NexDetailLoadMode.deferredHeavy,
        );
        await harness.preferences.setSmoothnessOpenDurationMs(400);
        final textNote = (await harness.services.captureText('Original text'))!;
        final checklistNote = (await harness.services.captureChecklist([
          const ChecklistItem(text: 'First item', done: false),
          const ChecklistItem(text: 'Second item', done: false),
        ]))!;
        await harness.services.refreshTimeline();

        await tester.pumpWidget(harness.app());
        await boundedSettle(tester);

        // 1. Open text note in deferred mode, tap Edit mid-open, save change.
        await tester.tap(
          find.byWidgetPredicate(
            (w) => w is NoteCard && w.note.id == textNote.id,
          ),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 16));
        await tester.pump(const Duration(milliseconds: 260));
        expect(deferredPlaceholder, findsOneWidget);
        await tester.tap(find.text('Edit'));
        await boundedSettle(tester);

        await enterNexText(
          tester,
          find.byType(NexParagraphEditor),
          'Updated text',
        );
        await tester.pump();
        await tester.tap(find.byTooltip('Save'));
        await boundedSettle(tester);

        expect(find.byType(NexParagraphEditor), findsNothing);
        expect(find.text('Updated text'), findsWidgets);
        final stored = await harness.services.getById(textNote.id);
        expect(stored?.content, 'Updated text');
        Navigator.of(tester.element(find.byType(NoteDetailSheet))).pop();
        await boundedSettle(tester);

        // 2. Open with editOnOpen in deferred mode.
        final host = tester.element(find.byType(NoteCard).first);
        unawaited(
          nexShowNoteDepthSheet<DetailResult>(
            context: host,
            builder: (_) => NoteDetailSheet(
              services: harness.services,
              preferences: harness.preferences,
              noteId: textNote.id,
              initialNote: stored,
              editOnOpen: true,
            ),
          ),
        );
        await boundedSettle(tester);
        expect(find.byTooltip('Save'), findsOneWidget);
        await enterNexText(
          tester,
          find.byType(NexParagraphEditor),
          'Edited via editOnOpen',
        );
        await tester.pump();
        await tester.tap(find.byTooltip('Save'));
        await boundedSettle(tester);
        expect(find.byType(NexParagraphEditor), findsNothing);
        expect(find.text('Edited via editOnOpen'), findsWidgets);
        final stored2 = await harness.services.getById(textNote.id);
        expect(stored2?.content, 'Edited via editOnOpen');
        Navigator.of(tester.element(find.byType(NoteDetailSheet))).pop();
        await boundedSettle(tester);

        // 3. Toggle checklist item after deferred reveal.
        await tester.tap(
          find.byWidgetPredicate(
            (w) => w is NoteCard && w.note.id == checklistNote.id,
          ),
        );
        await boundedSettle(tester);
        expect(deferredPlaceholder, findsNothing);
        await tester.tap(
          find.descendant(
            of: find.byType(NoteDetailSheet),
            matching: find.text('First item'),
          ),
        );
        await boundedSettle(tester);
        final updatedList = await harness.services.getById(checklistNote.id);
        expect(updatedList?.checklistItems.first.done, isTrue);
        expect(tester.takeException(), isNull);
      },
    );

    for (final (
          label,
          depthEnabled,
          blurEnabled,
          openMs,
          closeMs,
          curve,
          loadMode,
        )
        in [
          (
            'depth off fast fasterStart immediate',
            false,
            true,
            150,
            150,
            NexSmoothnessCurve.fasterStart,
            NexDetailLoadMode.immediate,
          ),
          (
            'blur off slow open fast close softerEnd deferred',
            true,
            false,
            450,
            150,
            NexSmoothnessCurve.softerEnd,
            NexDetailLoadMode.deferredHeavy,
          ),
        ]) {
      testWidgets('rapid open/close and half-swipe settle cleanly ($label)', (
        tester,
      ) async {
        tester.view.physicalSize = const Size(412, 880);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);

        final harness = await NexTestHarness.create(
          name: 'nex_smooth_combo_${openMs}_${closeMs}_',
        );
        addTearDown(harness.dispose);
        await harness.preferences.setSmoothnessDepthEnabled(depthEnabled);
        await harness.preferences.setSmoothnessDepthBlurEnabled(blurEnabled);
        await harness.preferences.setSmoothnessOpenDurationMs(openMs);
        await harness.preferences.setSmoothnessCloseDurationMs(closeMs);
        await harness.preferences.setSmoothnessCurve(curve);
        await harness.preferences.setSmoothnessLoadMode(loadMode);
        final note = (await harness.services.captureText(
          'Combo test note ($label)',
        ))!;
        await harness.services.refreshTimeline();

        await tester.pumpWidget(harness.app());
        await boundedSettle(tester);

        // Open and pop mid-open.
        await tester.tap(find.byType(NoteCard).first);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 50));
        Navigator.of(tester.element(find.byType(NoteDetailSheet))).pop();
        await tester.pump(const Duration(milliseconds: 40));

        // Re-open before previous exit settles.
        final navHost = tester.element(find.byType(NoteCard).first);
        unawaited(
          nexShowNoteDepthSheet<DetailResult>(
            context: navHost,
            builder: (_) => NoteDetailSheet(
              services: harness.services,
              preferences: harness.preferences,
              noteId: note.id,
              initialNote: note,
            ),
          ),
        );
        await boundedSettle(tester, ticks: 25);
        expect(find.byType(NoteDetailSheet), findsOneWidget);
        expect(find.byType(FoldedNote), findsOneWidget);

        // Half-swipe and cancel.
        final handle = find.byType(NexSheetHandle).last;
        final drag = await tester.startGesture(tester.getCenter(handle));
        await drag.moveBy(const Offset(0, 48));
        await tester.pump();
        await drag.up();
        await boundedSettle(tester, ticks: 20);
        expect(find.byType(NoteDetailSheet), findsOneWidget);
        expect(find.byType(FoldedNote), findsOneWidget);

        // Final close.
        Navigator.of(tester.element(find.byType(NoteDetailSheet))).pop();
        await boundedSettle(tester, ticks: 20);
        expect(find.byType(NoteDetailSheet), findsNothing);
        expect(sourceScale(tester), 1.0);
        expect(blur, findsNothing);
        expect(tester.takeException(), isNull);
      });
    }
  });
}
