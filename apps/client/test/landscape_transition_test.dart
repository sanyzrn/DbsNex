import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nex_client/platform/landscape_options.dart'
    show LandscapeOptions;
import 'package:nex_client/platform/nex_services.dart';
import 'package:nex_client/screens/note_detail_sheet.dart';
import 'package:nex_client/screens/settings_sheet.dart';
import 'package:nex_client/screens/timeline_screen.dart';
import 'package:nex_client/widgets/landscape/landscape.dart';
import 'package:nex_client/widgets/nex_dialog.dart' show NexSheetHandle;
import 'package:nex_ui/nex_ui.dart';

import 'support/home_menu_flows.dart';
import 'support/nex_harness.dart';

void main() {
  for (final settings in [false, true]) {
    testWidgets(
      'landscape stays still through ${settings ? "Settings" : "detail"} return',
      (tester) async {
        tester.view.physicalSize = const Size(1080, 2340);
        tester.view.devicePixelRatio = 2.75;
        addTearDown(tester.view.reset);
        final h = await NexTestHarness.create();
        addTearDown(h.dispose);
        await h.preferences.setShowDamavand(true);
        await h.preferences.setSmoothnessDepthEnabled(false);
        await h.preferences.setSmoothnessDepthBlurEnabled(false);
        await h.preferences.setSmoothnessOpenDurationMs(240);
        await h.preferences.setSmoothnessCloseDurationMs(170);
        await h.preferences.setLandscapeOptions(
          const LandscapeOptions(
            custom: true,
            minutes: 720,
            season: Season.summer,
            weather: Weather.clear,
          ),
        );
        await h.services.captureText('Plain note');
        await h.services.refreshTimeline();
        await tester.pumpWidget(h.app());
        await tester.pumpAndSettle();
        final sky = find.byKey(
          const ValueKey('home-damavand'),
          skipOffstage: false,
        );
        LandscapePainter painter() =>
            tester
                    .widget<CustomPaint>(
                      find
                          .descendant(
                            of: sky,
                            matching: find.byType(
                              CustomPaint,
                              skipOffstage: false,
                            ),
                            skipOffstage: false,
                          )
                          .first,
                    )
                    .painter!
                as LandscapePainter;
        final initial = painter();
        final frame = initial.frame;
        final plates = await tester.runAsync(() => loadRelief(width: 1024));
        frame.replacePlates(plates!);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 500));
        int updates = 0, homeBuilds = 0, sceneBuilds = 0;
        frame.addListener(() => updates++);
        debugOnRebuildDirtyWidget = (e, _) {
          if (e.widget is TimelineScreen) homeBuilds++;
          if (e.widget is Damavand) sceneBuilds++;
        };
        addTearDown(() => debugOnRebuildDirtyWidget = null);
        final layer = tester.renderObject<RenderRepaintBoundary>(sky);
        int bytes() {
          Layer node = layer.debugLayer!;
          while (node is ContainerLayer) {
            node = node.firstChild!;
          }
          return (node as PictureLayer).picture!.approximateBytesUsed;
        }

        final live = bytes();
        if (settings) {
          // The dock now opens a menu first. Sample just before the Settings
          // route starts rather than including time spent opening that menu.
          await tester.tap(homeProfileMenu(tester));
          await tester.pumpAndSettle();
          updates = 0;
          homeBuilds = 0;
          sceneBuilds = 0;
        }
        Future<Uint8List?> pixels() => tester.runAsync(() async {
          final image = await layer.toImage(
            pixelRatio: tester.view.devicePixelRatio,
          );
          try {
            final data = (await image.toByteData())!;
            return data.buffer.asUint8List(
              data.offsetInBytes,
              data.lengthInBytes,
            );
          } finally {
            image.dispose();
          }
        });
        final before = await pixels();
        // Optional, diagnostic only. This includes software readback and
        // must never become a machine-dependent CI timing threshold.
        Future<void> replay(String label) async {
          if (!const bool.fromEnvironment('NEX_SCENE_REPLAY')) return;
          await tester.runAsync(() async {
            final samples = <int>[];
            for (int i = 0; i < 11; i++) {
              final watch = Stopwatch()..start();
              final image = await layer.toImage(
                pixelRatio: tester.view.devicePixelRatio,
              );
              await image.toByteData();
              watch.stop();
              image.dispose();
              if (i >= 2) samples.add(watch.elapsedMicroseconds);
            }
            samples.sort();
            debugPrint('replay $label us $samples');
          });
        }

        await replay('live');

        if (settings) {
          await tester.tap(find.byIcon(Icons.settings_outlined).hitTestable());
        } else {
          await tester.tap(find.byType(NoteCard).first);
        }
        await tester.pump();
        await tester.pump(const Duration(microseconds: 8333));
        final covered = bytes();
        final after = await pixels();
        expect(after!.length, before!.length);
        var maxDelta = 0;
        for (var i = 0; i < before.length; i++) {
          final delta = (before[i] - after[i]).abs();
          if (delta > maxDelta) maxDelta = delta;
        }
        // Full native-resolution RGBA, including fractional edge pixels.
        expect(maxDelta, lessThanOrEqualTo(1));
        await replay('held');

        for (int i = 1; i < 42; i++) {
          await tester.pump(const Duration(microseconds: 8333));
        }
        final route = ModalRoute.of(
          tester.element(
            settings
                ? find.byType(SettingsSheet)
                : find.byType(NoteDetailSheet),
          ),
        )!;
        debugPrint(
          'OPEN settings=$settings changes=$updates bytes=$live -> $covered builds=$homeBuilds/$sceneBuilds',
        );
        expect(homeBuilds, 0);
        expect(updates, 0);
        expect(sceneBuilds, lessThanOrEqualTo(2));
        final frozen = frame.seconds;
        updates = 0;
        await tester.pump(const Duration(seconds: 2));
        expect(frame.seconds, frozen);
        expect(updates, 0);
        expect(tester.widget<Damavand>(sky).running, isFalse);
        updates = 0;
        homeBuilds = 0;
        sceneBuilds = 0;
        Navigator.of(tester.element(sky)).pop();
        await tester.pump();
        var samples = 0;
        while (route.animation?.status == AnimationStatus.reverse &&
            samples < 40) {
          samples++;
          await tester.pump(const Duration(microseconds: 8333));
        }
        final during = updates;
        expect(homeBuilds, 0);
        expect(sceneBuilds, lessThanOrEqualTo(2));
        expect(bytes(), covered);
        debugPrint(
          'CLOSE settings=$settings samples=$samples changes=$updates duration=${frame.seconds - frozen} builds=$homeBuilds/$sceneBuilds samePainter=${identical(painter(), initial)} plates=${identical(frame.plates, plates)}',
        );
        await tester.pumpAndSettle();
        await tester.pump(const Duration(milliseconds: 140));
        expect(bytes(), greaterThan(covered));
        expect(painter(), same(initial));
        expect(frame.plates, same(plates));
        expect(frame.seconds, greaterThan(frozen));
        expect(samples, greaterThan(15));
        expect(during, 0);
        expect(covered, lessThan(live ~/ 4));
      },
    );
  }

  testWidgets(
    'a cancelled drag, immediate re-cover and offscreen Home never restart motion',
    (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final h = await NexTestHarness.create();
      addTearDown(h.dispose);
      await h.preferences.setShowDamavand(true);
      for (var i = 0; i < 16; i++) {
        await h.services.captureText('Note $i');
      }
      await h.services.refreshTimeline();
      await tester.pumpWidget(h.app());
      await tester.pumpAndSettle();
      final sky = find.byKey(
        const ValueKey('home-damavand'),
        skipOffstage: false,
      );
      final frame =
          (tester
                      .widget<CustomPaint>(
                        find
                            .descendant(
                              of: sky,
                              matching: find.byType(CustomPaint),
                            )
                            .first,
                      )
                      .painter!
                  as LandscapePainter)
              .frame;
      final scroll = tester
          .widget<CustomScrollView>(find.byType(CustomScrollView).first)
          .controller!;
      final nav = Navigator.of(tester.element(sky));
      await tester.tap(find.byType(NoteCard).first);
      await tester.pumpAndSettle();
      final frozen = frame.seconds;
      final handle = find.byType(NexSheetHandle).last;
      final drag = await tester.startGesture(tester.getCenter(handle));
      await drag.moveBy(const Offset(0, 40));
      await tester.pump(const Duration(milliseconds: 350));
      await drag.up();
      await tester.pumpAndSettle();
      expect(find.byType(NoteDetailSheet), findsOneWidget);
      expect(frame.seconds, frozen);
      nav.pop();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 35));
      final next = NexPageRoute<void>(
        builder: (_) => const Scaffold(body: Text('Next')),
      );
      final pushed = nav.push(next);
      await tester.pumpAndSettle();
      await tester.pump(const Duration(seconds: 1));
      expect(frame.seconds, frozen);
      nav.pop();
      await pushed;
      await tester.pumpAndSettle();
      await tester.pump(const Duration(milliseconds: 140));
      expect(frame.seconds, greaterThan(frozen));

      scroll.jumpTo(500);
      await tester.pumpAndSettle();
      final hidden = frame.seconds;
      await tester.pump(const Duration(seconds: 2));
      expect(frame.seconds, hidden);
      scroll.jumpTo(0);
      await tester.pumpAndSettle();
      await tester.pump(const Duration(milliseconds: 140));
      expect(frame.seconds, greaterThan(hidden));
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'changes to a held scene invalidate the texture and memory pressure releases it',
    (tester) async {
      Future<void> show({required bool hold, required double hour}) async {
        await tester.pumpWidget(
          MaterialApp(
            home: Center(
              child: SizedBox(
                width: 320,
                height: 230,
                child: Damavand(
                  home: true,
                  holdFrame: hold,
                  hour: hour,
                  season: Season.winter,
                  weather: Weather.snow,
                ),
              ),
            ),
          ),
        );
      }

      await show(hold: false, hour: 12);
      final scene = find.byType(Damavand);
      final frame =
          (tester
                      .widget<CustomPaint>(
                        find
                            .descendant(
                              of: scene,
                              matching: find.byType(CustomPaint),
                            )
                            .first,
                      )
                      .painter!
                  as LandscapePainter)
              .frame;
      await show(hold: true, hour: 12);
      final controller = tester
          .widget<SnapshotWidget>(
            find.descendant(of: scene, matching: find.byType(SnapshotWidget)),
          )
          .controller;
      expect(controller.allowSnapshotting, isTrue);
      final layer = tester.renderObject<RenderRepaintBoundary>(scene);
      Object? picture() =>
          (layer.debugLayer!.firstChild! as PictureLayer).picture;
      final before = picture();
      final time = frame.seconds;
      await show(hold: true, hour: 1);
      expect(frame.hour, 1);
      expect(picture(), isNot(same(before)));
      await tester.pump(const Duration(seconds: 1));
      expect(frame.seconds, time);
      tester.binding.handleMemoryPressure();
      await tester.pump();
      expect(controller.allowSnapshotting, isFalse);
      await show(hold: false, hour: 1);
      await tester.pump(const Duration(milliseconds: 140));
      expect(frame.seconds, greaterThan(time));
    },
  );
}
