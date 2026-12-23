import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nex_client/platform/nex_services.dart';
import 'package:nex_client/screens/note_detail_sheet.dart';
import 'package:nex_ui/nex_ui.dart';

import '../support/nex_harness.dart';

/// Timing harness for the note detail open/close transition — the app's most
/// executed animation. Not a correctness test: it prints timings, in the
/// spirit of `packages/ui/test/perf/nex_backdrop_bench_test.dart`.
///
/// Run: flutter test test/perf/note_detail_transition_bench_test.dart
///
/// What it measures, on a phone-sized logical frame:
///  * firstFrame — UI-thread cost of the frame that builds the sheet's
///    content for the first time (the perceived start of the rise);
///  * rise/close — UI-thread cost of each animation frame of the 300ms rise
///    and the 220ms close, while the depth surface follows the route;
///  * photo delta — the same first frame for a photo note, whose build probes
///    the media file (stat + header read) synchronously.
///
/// These are debug-mode, UI-thread-only numbers: no GPU/raster cost of the
/// backdrop blur passes is included, and JIT overhead inflates everything.
/// Compare runs against each other, not against profile-mode traces.
void main() {
  testWidgets('BENCH note detail open and close frame costs', (tester) async {
    tester.view.physicalSize = const Size(412, 880);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final harness = await NexTestHarness.create(name: 'nex_bench_depth_');
    addTearDown(harness.dispose);
    final note = (await harness.services.captureText(
      'A quiet afternoon of measured transition costs '
      'repeated to give the fold something to hold.',
    ))!;
    await harness.services.refreshTimeline();
    await tester.pumpWidget(harness.app());
    await tester.pumpAndSettle();

    // Two open/close cycles: the first pays the JIT and the harness's first
    // layout, so the second is the number worth comparing between builds.
    for (var cycle = 0; cycle < 2; cycle++) {
      final card = find.byWidgetPredicate(
        (widget) => widget is NoteCard && widget.note.id == note.id,
      );
      await tester.tap(card);
      var sw = Stopwatch()..start();
      await tester.pump();
      final firstFrame = sw.elapsedMicroseconds;
      final rise = <int>[];
      for (var i = 0; i < 18; i++) {
        sw = Stopwatch()..start();
        await tester.pump(const Duration(milliseconds: 16));
        rise.add(sw.elapsedMicroseconds);
      }
      await tester.pumpAndSettle();

      final sheet = find.byType(NoteDetailSheet);
      expect(sheet, findsOneWidget);
      final close = <int>[];
      Navigator.of(tester.element(sheet)).pop();
      for (var i = 0; i < 14; i++) {
        sw = Stopwatch()..start();
        await tester.pump(const Duration(milliseconds: 16));
        close.add(sw.elapsedMicroseconds);
      }
      await tester.pumpAndSettle();

      // ignore: avoid_print
      print(
        'BENCH note-detail-rise cycle=$cycle '
        'firstFrame=${firstFrame.toString().padLeft(6)}us '
        'maxFrame=${rise.reduce(math.max).toString().padLeft(6)}us '
        'median=${(rise..sort())[rise.length ~/ 2].toString().padLeft(6)}us',
      );
      // ignore: avoid_print
      print(
        'BENCH note-detail-close cycle=$cycle '
        'maxFrame=${close.reduce(math.max).toString().padLeft(6)}us '
        'median=${(close..sort())[close.length ~/ 2].toString().padLeft(6)}us',
      );
    }
  });

  testWidgets('BENCH photo note first frame cost', (tester) async {
    tester.view.physicalSize = const Size(412, 880);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final harness = await NexTestHarness.create(name: 'nex_bench_photo_');
    addTearDown(harness.dispose);
    // A real PNG header so the synchronous probe and the async decoder both
    // take the image path.
    final media = File('${harness.root.path}/media/shot.png')
      ..writeAsBytesSync(_onePixelPng);
    final note = await harness.services.capturePhoto(
      mediaUri: media.path,
      mediaHash: 'bench',
    );
    await harness.services.refreshTimeline();
    await tester.pumpWidget(harness.app());
    await tester.pumpAndSettle();

    for (var cycle = 0; cycle < 2; cycle++) {
      final card = find.byWidgetPredicate(
        (widget) => widget is NoteCard && widget.note.id == note.id,
      );
      await tester.tap(card);
      final sw = Stopwatch()..start();
      await tester.pump();
      // ignore: avoid_print
      print(
        'BENCH note-detail-photo cycle=$cycle '
        'firstFrame=${sw.elapsedMicroseconds}us',
      );
      await tester.pumpAndSettle();
      final sheet = find.byType(NoteDetailSheet);
      expect(sheet, findsOneWidget);
      Navigator.of(tester.element(sheet)).pop();
      await tester.pumpAndSettle();
    }
  });
}

const _onePixelPng = <int>[
  0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A, //
  0x00, 0x00, 0x00, 0x0D, 0x49, 0x48, 0x44, 0x52, 0x00, 0x00, 0x00, 0x01,
  0x00, 0x00, 0x00, 0x01, 0x08, 0x06, 0x00, 0x00, 0x00, 0x1F, 0x15, 0xC4,
  0x89, 0x00, 0x00, 0x00, 0x0A, 0x49, 0x44, 0x41, 0x54, 0x78, 0x9C, 0x63,
  0x00, 0x01, 0x00, 0x00, 0x05, 0x00, 0x01, 0x0D, 0x0A, 0x2D, 0xB4, 0x00,
  0x00, 0x00, 0x00, 0x49, 0x45, 0x4E, 0x44, 0xAE, 0x42, 0x60, 0x82,
];
