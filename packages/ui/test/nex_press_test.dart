import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nex_ui/nex_ui.dart';

class _StatefulProbe extends StatefulWidget {
  const _StatefulProbe({super.key});

  @override
  State<_StatefulProbe> createState() => _StatefulProbeState();
}

class _StatefulProbeState extends State<_StatefulProbe> {
  @override
  Widget build(BuildContext context) =>
      const SizedBox(width: 100, height: 48, child: Text('tap'));
}

void main() {
  double currentScale(WidgetTester tester) => tester
      .widget<Transform>(
        find.descendant(
          of: find.byType(NexPress),
          matching: find.byType(Transform),
        ),
      )
      .transform
      .entry(0, 0);

  testWidgets('idle NexPress stays at scale 1 with no pending animation', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: Center(child: NexPress(child: _StatefulProbe())),
        ),
      ),
    );
    expect(currentScale(tester), 1.0);
    expect(tester.binding.transientCallbackCount, 0);
  });

  testWidgets('press scales to 0.97, preserves child state, and releases', (
    tester,
  ) async {
    const probeKey = Key('probe');
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: Center(
            child: NexPress(child: _StatefulProbe(key: probeKey)),
          ),
        ),
      ),
    );
    final stateBefore = tester.state(find.byKey(probeKey));

    final gesture = await tester.startGesture(
      tester.getCenter(find.byType(NexPress)),
    );
    await tester.pump();
    // Child element/state must stay mounted across controller creation.
    expect(identical(tester.state(find.byKey(probeKey)), stateBefore), isTrue);

    await tester.pump(NexMotion.fast ~/ 2);
    expect(currentScale(tester), inExclusiveRange(0.97, 1.0));

    await tester.pump(NexMotion.fast);
    expect(currentScale(tester), closeTo(0.97, 0.001));

    await gesture.up();
    await tester.pump();
    await tester.pump(NexMotion.fast ~/ 2);
    expect(currentScale(tester), inExclusiveRange(0.97, 1.0));

    await tester.pump(NexMotion.fast);
    expect(currentScale(tester), closeTo(1.0, 0.001));
    expect(identical(tester.state(find.byKey(probeKey)), stateBefore), isTrue);
  });

  testWidgets('mid-press release reverses smoothly back to 1.0', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: Center(child: NexPress(child: _StatefulProbe())),
        ),
      ),
    );
    final gesture = await tester.startGesture(
      tester.getCenter(find.byType(NexPress)),
    );
    await tester.pump();
    await tester.pump(NexMotion.fast ~/ 3);
    final pressedScale = currentScale(tester);
    expect(pressedScale, inExclusiveRange(0.97, 1.0));

    await gesture.up();
    await tester.pump();
    await tester.pump(NexMotion.fast);
    expect(currentScale(tester), closeTo(1.0, 0.001));
  });

  testWidgets('disabled and reduce-motion stay at scale 1.0', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: Center(
            child: NexPress(enabled: false, child: _StatefulProbe()),
          ),
        ),
      ),
    );
    var gesture = await tester.startGesture(
      tester.getCenter(find.byType(NexPress)),
    );
    await tester.pump(NexMotion.fast);
    expect(currentScale(tester), 1.0);
    await gesture.up();
    await tester.pump();

    await tester.pumpWidget(
      const MaterialApp(
        home: MediaQuery(
          data: MediaQueryData(disableAnimations: true),
          child: Scaffold(
            body: Center(child: NexPress(child: _StatefulProbe())),
          ),
        ),
      ),
    );
    gesture = await tester.startGesture(
      tester.getCenter(find.byType(NexPress)),
    );
    await tester.pump(NexMotion.fast);
    expect(currentScale(tester), 1.0);
    await gesture.up();
    await tester.pump();
  });
}
