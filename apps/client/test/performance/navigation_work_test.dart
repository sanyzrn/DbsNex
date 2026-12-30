@Tags(['budget'])
library;

import 'dart:async';

import 'package:flutter/cupertino.dart' show CupertinoPageTransition;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nex_ui/nex_ui.dart';

void main() {
  testWidgets('a page transition ticks without rebuilding its gesture wrapper', (
    tester,
  ) async {
    final navigator = GlobalKey<NavigatorState>();
    await tester.pumpWidget(
      MaterialApp(
        navigatorKey: navigator,
        theme: nexLightTheme(),
        home: const Scaffold(),
      ),
    );
    var transitions = 0, builds = 0;
    debugOnRebuildDirtyWidget = (element, _) {
      builds++;
      if (element.widget is CupertinoPageTransition) transitions++;
    };
    addTearDown(() => debugOnRebuildDirtyWidget = null);
    final timings = <int>[];
    for (var i = 0; i < 4; i++) {
      if (i == 1) {
        transitions = 0;
        builds = 0;
      }
      unawaited(
        navigator.currentState!.push(
          NexPageRoute<void>(
            builder: (_) =>
                const Scaffold(body: Center(child: Text('next page'))),
          ),
        ),
      );
      for (final push in [true, false]) {
        if (!push) navigator.currentState!.pop();
        for (var j = 0; j < 20; j++) {
          final watch = Stopwatch()..start();
          await tester.pump(const Duration(milliseconds: 16));
          if (i > 0) timings.add(watch.elapsedMicroseconds);
        }
        await tester.pumpAndSettle();
        expect(find.text('next page'), push ? findsOneWidget : findsNothing);
      }
    }
    timings.sort();
    debugPrint(
      'Page transitions=$transitions builds=$builds p50=${timings[60]}us p95=${timings[114]}us',
    );
    expect(transitions, inInclusiveRange(3, 18));
  });
}
