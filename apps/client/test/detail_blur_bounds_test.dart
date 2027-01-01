import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nex_client/platform/smoothness_lab.dart';
import 'package:nex_client/widgets/nex_dialog.dart';
import 'package:nex_ui/nex_ui.dart';

void main() {
  testWidgets('opaque detail bounds the live reverse blur at 120 Hz', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(400, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        theme: nexLightTheme(),
        home: NexNoteDepthSurface(
          child: Scaffold(
            body: Center(
              child: Builder(
                builder: (context) => TextButton(
                  onPressed: () => nexShowNoteDepthSheet<void>(
                    context: context,
                    config: const NexSmoothnessLabConfig(
                      openDurationMs: 240,
                      closeDurationMs: 170,
                      liveDepthBlur: true,
                      depthBlurSigma: 3.5,
                    ),
                    builder: (_) =>
                        const SizedBox(width: double.infinity, height: 460),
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
    await tester.binding.handlePopRoute();
    await tester.pump();
    var clipped = 0.0;
    var total = 0.0;
    var samples = 0;
    final blur = find.byKey(const ValueKey('note-depth-blur'));
    for (var i = 0; i < 21; i++) {
      await tester.pump(const Duration(microseconds: 8333));
      if (blur.evaluate().isEmpty) continue;
      final clip = tester.renderObject<RenderClipRRect>(
        find.ancestor(of: blur, matching: find.byType(ClipRRect)).first,
      );
      // Inspect the applied layer, not a second invocation of the clipper.
      final bounds = (clip.debugLayer! as ClipRRectLayer).clipRRect!.outerRect;
      final top = tester.getTopLeft(find.byType(NexGlassSurface).last).dy;
      expect(
        clip.localToGlobal(bounds.bottomLeft).dy,
        greaterThanOrEqualTo(top + NexRadius.xl - 0.5),
      );
      clipped += bounds.width * bounds.height;
      total += clip.size.width * clip.size.height;
      samples++;
    }
    debugPrint('reverse $samples area $clipped/$total = ${clipped / total}');
    // Sigma 3.5 stays above the visibility threshold for 17 frames at 120 Hz.
    // Keep the per-frame clip and total-area bounds unchanged.
    expect(samples, 17);
    expect(clipped / total, lessThan(0.7));
    await tester.pumpAndSettle();
    expect(blur, findsNothing);

    // Forced removal bypasses the zero-progress tick. The driver must
    // restore identity and release the old overlay even in this case.
    await tester.tap(find.text('Open'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 125));
    expect(blur, findsOneWidget);
    final sheet = tester.element(find.byType(NexSheetHandle));
    Navigator.of(sheet).removeRoute(ModalRoute.of(sheet)!);
    await tester.pumpAndSettle();
    expect(blur, findsNothing);
    final source = tester.widget<Transform>(
      find.byKey(const ValueKey('note-depth-source')).first,
    );
    expect(source.transform.isIdentity(), isTrue);
  });
}
