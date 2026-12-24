import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nex_client/widgets/nex_pull_refresh.dart';

void main() {
  for (final parent in [
    const ClampingScrollPhysics(),
    const BouncingScrollPhysics(),
  ]) {
    testWidgets('$parent continuous reversal closes pull before scrolling', (
      tester,
    ) async {
      final scroll = ScrollController();
      final pull = NexPullRefreshController();
      addTearDown(scroll.dispose);
      var refreshed = 0;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: NexPullRefresh(
              controller: pull,
              onRefresh: () async {
                refreshed++;
              },
              child: ListView.builder(
                controller: scroll,
                physics: pull.physics(
                  parent: AlwaysScrollableScrollPhysics(parent: parent),
                ),
                itemCount: 100,
                itemBuilder: (_, i) =>
                    SizedBox(height: 60, child: Text('Note $i')),
              ),
            ),
          ),
        ),
      );
      final gesture = await tester.startGesture(const Offset(200, 180));
      await gesture.moveBy(const Offset(0, 230));
      await tester.pump();
      expect(pull.extent, greaterThan(100));
      expect(scroll.offset, 0);
      await gesture.moveBy(const Offset(0, -50));
      await tester.pump();
      expect(pull.extent, greaterThan(0));
      expect(scroll.offset, 0);
      await gesture.moveBy(const Offset(0, -80));
      await tester.pump();
      expect(pull.extent, greaterThan(0));
      expect(scroll.offset, 0);
      await gesture.moveBy(const Offset(0, -180));
      await tester.pump();
      expect(pull.extent, 0);
      expect(scroll.offset, greaterThan(0));
      await gesture.up();
      await tester.pumpAndSettle();
      expect(refreshed, 0);
      await tester.pumpWidget(const SizedBox());
    });
  }

  for (final kind in [
    'short',
    'success',
    'failure',
    'cancelled',
    'multitouch',
  ]) {
    testWidgets('$kind pull has the correct completion behavior', (
      tester,
    ) async {
      var calls = 0;
      var successes = 0;
      final pull = NexPullRefreshController();
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: NexPullRefresh(
              controller: pull,
              completion: () => kind == 'cancelled'
                  ? NexRefreshOutcome.cancelled
                  : NexRefreshOutcome.success,
              onSettled: () {
                successes++;
              },
              onRefresh: () async {
                calls++;
                if (kind == 'failure') throw StateError('offline');
              },
              child: ListView(
                physics: pull.physics(
                  parent: const AlwaysScrollableScrollPhysics(),
                ),
                children: const [SizedBox(height: 1000)],
              ),
            ),
          ),
        ),
      );
      final gesture = await tester.startGesture(const Offset(200, 150));
      await gesture.moveBy(Offset(0, kind == 'short' ? 60 : 240));
      await tester.pump();
      if (kind == 'multitouch') {
        // Let the tester allocate a fresh pointer ID. A fixed ID can
        // collide with the first gesture after randomized test ordering.
        final other = await tester.startGesture(const Offset(250, 200));
        await tester.pump();
        await other.up();
      }
      await gesture.up();
      await tester.pumpAndSettle();
      expect(calls, kind == 'short' || kind == 'multitouch' ? 0 : 1);
      expect(successes, kind == 'success' ? 1 : 0);
      expect(pull.extent, closeTo(0, 0.01));
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
    });
  }

  testWidgets(
    'the sky has four inset corners without moving the list sideways',
    (tester) async {
      final pull = NexPullRefreshController();
      final pending = Completer<void>();
      var refreshed = 0;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: NexPullRefresh(
              controller: pull,
              skyInset: 16,
              skyRadius: 20,
              onRefresh: () {
                refreshed++;
                return pending.future;
              },
              child: ListView(
                physics: pull.physics(
                  parent: const AlwaysScrollableScrollPhysics(),
                ),
                children: const [SizedBox(height: 1000)],
              ),
            ),
          ),
        ),
      );
      final strip = find.byKey(const ValueKey('nex-pull-surface'));
      final list = find.byType(ListView);
      final resting = tester.getRect(list);
      expect(strip, findsNothing);
      void checkStrip() {
        final clip = tester.widget<ClipRRect>(strip);
        final bounds = tester.getRect(strip);
        expect(clip.borderRadius, BorderRadius.circular(20));
        expect(clip.clipBehavior, Clip.antiAlias);
        expect(bounds.left, resting.left + 16);
        expect(bounds.right, resting.right - 16);
        expect(bounds.top, resting.top);
        expect(bounds.height, closeTo(pull.extent, 0.01));
        expect(tester.getRect(list).left, resting.left);
        expect(
          tester.getRect(list).top,
          closeTo(resting.top + pull.extent, 0.01),
        );
      }

      final gesture = await tester.startGesture(const Offset(200, 150));
      await gesture.moveBy(const Offset(0, 250));
      await tester.pump();
      checkStrip();
      await gesture.up();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 350));
      expect(refreshed, 1);
      expect(find.byKey(const ValueKey('nex-pull-refreshing')), findsOneWidget);
      checkStrip();
      pending.complete();
      await tester.pumpAndSettle();
      expect(strip, findsNothing);
      expect(tester.getRect(list), resting);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('disabling a pull keeps the list mounted and resets gestures', (
    tester,
  ) async {
    final scroll = ScrollController();
    final pull = NexPullRefreshController();
    final pulse = ValueNotifier(0);
    final pending = Completer<void>();
    final strip = find.byKey(const ValueKey('nex-pull-surface'));
    addTearDown(scroll.dispose);
    addTearDown(pulse.dispose);
    var calls = 0;
    Widget home(bool enabled) => MaterialApp(
      home: Scaffold(
        body: NexPullRefresh(
          enabled: enabled,
          controller: pull,
          onSettled: () => pulse.value++,
          onRefresh: () {
            calls++;
            return pending.future;
          },
          child: NexRefreshCompletion(
            enabled: enabled,
            pulse: pulse,
            child: ListView(
              controller: scroll,
              physics: pull.physics(
                parent: const AlwaysScrollableScrollPhysics(
                  parent: BouncingScrollPhysics(),
                ),
              ),
              children: const [SizedBox(height: 1000)],
            ),
          ),
        ),
      ),
    );
    await tester.pumpWidget(home(true));
    final position = scroll.position;

    // A mode change while the pull is armed discards it immediately.
    var gesture = await tester.startGesture(const Offset(200, 150));
    await gesture.moveBy(const Offset(0, 250));
    await tester.pump();
    expect(strip, findsOneWidget);
    await tester.pumpWidget(home(false));
    await gesture.up();
    await tester.pumpAndSettle();
    expect(scroll.positions, hasLength(1));
    expect(scroll.position, same(position));
    expect(pull.extent, 0);
    expect(strip, findsNothing);
    expect(calls, 0);

    // Disabled means ordinary platform scrolling and no custom sky.
    gesture = await tester.startGesture(const Offset(200, 150));
    await gesture.moveBy(const Offset(0, 250));
    await tester.pump();
    expect(scroll.offset, lessThan(0));
    expect(pull.extent, 0);
    await gesture.up();
    await tester.pumpAndSettle();
    expect(calls, 0);

    // The enabled gesture still works, but its pending completion may not
    // restart the sky or pulse after changing modes (even if reenabled).
    await tester.pumpWidget(home(true));
    gesture = await tester.startGesture(const Offset(200, 150));
    await gesture.moveBy(const Offset(0, 250));
    await tester.pump();
    await gesture.up();
    await tester.pump();
    expect(calls, 1);
    expect(find.byKey(const ValueKey('nex-pull-refreshing')), findsOneWidget);
    await tester.pumpWidget(home(false));
    await tester.pumpAndSettle();
    expect(strip, findsNothing);
    expect(pull.extent, 0);
    await tester.pumpWidget(home(true));
    pending.complete();
    await tester.pumpAndSettle();
    expect(pulse.value, 0);
    expect(scroll.position, same(position));
    expect(tester.takeException(), isNull);
  });

  testWidgets('completion respects reduced motion without a ticker', (
    tester,
  ) async {
    final pulse = ValueNotifier(0);
    addTearDown(pulse.dispose);
    await tester.pumpWidget(
      MaterialApp(
        home: MediaQuery(
          data: const MediaQueryData(disableAnimations: true),
          child: NexRefreshCompletion(
            pulse: pulse,
            child: const SizedBox(height: 200),
          ),
        ),
      ),
    );
    pulse.value++;
    await tester.pump();
    expect(tester.binding.transientCallbackCount, 0);
    expect(tester.takeException(), isNull);
  });

  testWidgets('completion repaints without moving or remounting its child', (
    tester,
  ) async {
    final pulse = ValueNotifier(0);
    addTearDown(pulse.dispose);
    var mounts = 0;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: NexRefreshCompletion(
            pulse: pulse,
            child: _MountCounter(
              onMount: () {
                mounts++;
              },
            ),
          ),
        ),
      ),
    );
    final before = tester.getRect(find.byKey(const ValueKey('stable-card')));
    pulse.value++;
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 120));
    expect(tester.getRect(find.byKey(const ValueKey('stable-card'))), before);
    expect(mounts, 1);
    await tester.pumpAndSettle();
    expect(mounts, 1);
  });
}

class _MountCounter extends StatefulWidget {
  const _MountCounter({required this.onMount});
  final VoidCallback onMount;
  @override
  State<_MountCounter> createState() => _MountCounterState();
}

class _MountCounterState extends State<_MountCounter> {
  @override
  void initState() {
    super.initState();
    widget.onMount();
  }

  @override
  Widget build(BuildContext context) =>
      const SizedBox(key: ValueKey('stable-card'), height: 160, width: 300);
}
