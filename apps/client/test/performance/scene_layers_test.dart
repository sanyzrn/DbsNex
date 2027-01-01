@Tags(['budget'])
library;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nex_client/platform/nex_services.dart';
import 'package:nex_client/screens/note_detail_sheet.dart';
import 'package:nex_client/widgets/landscape/landscape.dart';
import 'package:nex_ui/nex_ui.dart';
import 'package:nex_ui/widgets/nex_note_depth.dart';

import '../support/nex_harness.dart';

/// Compare identical navigation at the top of Home where the scene is visible.
/// Counts actual widget builds and blur captures. Host timings exclude GPU work.
void main() {
  for (final (sky, depth, blur) in [
    (false, false, false),
    (false, true, true),
    (true, false, false),
    (true, true, false),
    (true, false, true),
    (true, true, true),
  ]) {
    testWidgets('landscape=$sky depth=$depth blur=$blur', (tester) async {
      tester.view.physicalSize = const Size(1080, 2340);
      tester.view.devicePixelRatio = 2.75;
      addTearDown(tester.view.reset);
      final h = await NexTestHarness.create();
      addTearDown(h.dispose);
      await h.preferences.setShowDamavand(sky);
      await h.preferences.setSmoothnessDepthEnabled(depth);
      await h.preferences.setSmoothnessDepthBlurEnabled(blur);
      await h.preferences.setSmoothnessLiveDepthBlur(false);
      await h.preferences.setSmoothnessDepthBlurSigma(2.5);
      for (var i = 0; i < 32; i++) {
        await h.services.captureText('Note $i');
      }
      await h.services.refreshTimeline();
      await tester.pumpWidget(h.app());
      await tester.pumpAndSettle();
      final surface = tester.state<NexNoteDepthSurfaceState>(
        find.byType(NexNoteDepthSurface).first,
      );
      var rebuilt = 0, sceneBuilds = 0, captures = 0;
      final seen = Expando<bool>();
      debugOnRebuildDirtyWidget = (e, _) {
        if (seen[e] == true) rebuilt++;
        seen[e] = true;
        if (e.widget is Damavand) sceneBuilds++;
      };
      addTearDown(() => debugOnRebuildDirtyWidget = null);
      final samples = <int>[];
      final watch = Stopwatch();
      final blurPaints = Set<Widget>.identity();
      final texture = find.byKey(const ValueKey('note-depth-blur'));
      for (var i = 0; i < 3; i++) {
        if (i == 1) {
          rebuilt = 0;
          sceneBuilds = 0;
          captures = surface.debugBlurCaptureCount;
        }
        await tester.tap(find.byType(NoteCard).hitTestable().first);
        for (final opening in [true, false]) {
          if (!opening) {
            Navigator.of(tester.element(find.byType(NoteDetailSheet))).pop();
          }
          for (var j = 0; j < 20; j++) {
            watch
              ..reset()
              ..start();
            await tester.pump(const Duration(milliseconds: 16));
            if (i > 0) {
              samples.add(watch.elapsedMicroseconds);
              if (blur) {
                blurPaints.addAll(
                  tester.widgetList(texture).whereType<CustomPaint>(),
                );
              }
            }
          }
          await tester.pumpAndSettle();
        }
      }
      samples.sort();
      debugPrint(
        'Scene $sky/$depth/$blur builds=$rebuilt skyBuilds=$sceneBuilds blurPaints=${blurPaints.length} captures=${surface.debugBlurCaptureCount - captures} p50=${samples[40]}us p95=${samples[76]}us',
      );
      expect(find.byType(NoteDetailSheet), findsNothing);
      expect(surface.debugBlurCaptureCount - captures, blur ? 2 : 0);
      expect(blurPaints.length, blur ? 2 : 0);
      expect(surface.debugHasCachedBlur, isFalse);
      expect(sceneBuilds, lessThanOrEqualTo(sky ? 6 : 0));
    });
  }
}
