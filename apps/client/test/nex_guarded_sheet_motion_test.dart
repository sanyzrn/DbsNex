import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nex_client/widgets/nex_dialog.dart';

const _handle = ValueKey('nex-sheet-swipe-handle');
const _body = ValueKey('sheet-motion-body');

Future<void> _open(WidgetTester tester, WidgetBuilder builder) async {
  await tester.pumpWidget(
    MaterialApp(
      home: Scaffold(
        body: Builder(
          builder: (context) => TextButton(
            onPressed: () => nexShowSheet<void>(
              context: context,
              dismissible: false,
              swipeToClose: true,
              builder: builder,
            ),
            child: const Text('Open sheet'),
          ),
        ),
      ),
    ),
  );
  await tester.tap(find.text('Open sheet'));
  await tester.pumpAndSettle();
}

Widget _content() => const SizedBox(key: _body, height: 330);

double _top(WidgetTester tester) => tester.getTopLeft(find.byKey(_body)).dy;

Future<TestGesture> _drag(WidgetTester tester, double distance) async {
  final gesture = await tester.startGesture(
    tester.getCenter(find.byKey(_handle)),
  );
  await gesture.moveBy(const Offset(0, 25));
  await gesture.moveBy(Offset(0, distance));
  // Let the gesture tracker settle so distance, not speed, commits the drag.
  await tester.pump(const Duration(milliseconds: 150));
  return gesture;
}

Future<void> _expectSmoothExit(WidgetTester tester, double releasedAt) async {
  var previous = releasedAt;
  for (var i = 0; i < 17 && find.byKey(_body).evaluate().isNotEmpty; i++) {
    await tester.pump(const Duration(milliseconds: 16));
    if (find.byKey(_body).evaluate().isEmpty) break;
    final current = _top(tester);
    expect(current, greaterThanOrEqualTo(previous - 0.1), reason: 'frame $i');
    previous = current;
  }
  expect(find.byKey(_body), findsNothing);
}

void main() {
  testWidgets('committed pull continues down from the release position', (
    tester,
  ) async {
    await _open(tester, (_) => _content());
    final start = _top(tester);
    final gesture = await _drag(tester, 170);
    final releasedAt = _top(tester);
    expect(releasedAt - start, greaterThan(100));
    await gesture.up();
    await _expectSmoothExit(tester, releasedAt);
  });

  testWidgets('short pull returns to rest without asking the guard', (
    tester,
  ) async {
    var asks = 0;
    await _open(
      tester,
      (_) => PopScope<void>(
        canPop: false,
        onPopInvokedWithResult: (_, _) => asks++,
        child: _content(),
      ),
    );
    final start = _top(tester);
    final gesture = await _drag(tester, 44);
    expect(_top(tester), greaterThan(start));
    await gesture.up();
    await tester.pumpAndSettle();
    expect(_top(tester), start);
    expect(asks, 0);
  });

  testWidgets('an asynchronous checkpoint does not pull the sheet back', (
    tester,
  ) async {
    final checkpoint = Completer<void>();
    await _open(
      tester,
      (context) => PopScope<void>(
        canPop: false,
        onPopInvokedWithResult: (didPop, _) {
          if (!didPop) {
            nexResolveSheetDismiss(context, () async {
              await checkpoint.future;
              if (context.mounted) Navigator.of(context).pop();
            });
          }
        },
        child: _content(),
      ),
    );
    final gesture = await _drag(tester, 170);
    final releasedAt = _top(tester);
    await gesture.up();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 275));
    expect(_top(tester), releasedAt);
    checkpoint.complete();
    await _expectSmoothExit(tester, releasedAt);
  });

  for (final leave in [false, true]) {
    testWidgets('discard prompt preserves the guard (leave: $leave)', (
      tester,
    ) async {
      await _open(
        tester,
        (context) => PopScope<void>(
          canPop: false,
          onPopInvokedWithResult: (didPop, _) {
            if (!didPop) {
              nexResolveSheetDismiss(context, () async {
                final result = await showDialog<bool>(
                  context: context,
                  builder: (dialog) => AlertDialog(
                    title: const Text('Discard changes?'),
                    actions: [
                      TextButton(
                        onPressed: () => Navigator.pop(dialog, leave),
                        child: const Text('Respond'),
                      ),
                    ],
                  ),
                );
                if (result == true && context.mounted) {
                  Navigator.of(context).pop();
                }
              });
            }
          },
          child: _content(),
        ),
      );
      final start = _top(tester);
      final gesture = await _drag(tester, 170);
      final releasedAt = _top(tester);
      await gesture.up();
      await tester.pumpAndSettle();
      expect(find.text('Discard changes?'), findsOneWidget);
      expect(_top(tester), releasedAt);
      await tester.tap(find.text('Respond'));
      if (leave) {
        await _expectSmoothExit(tester, releasedAt);
        await tester.pumpAndSettle();
      } else {
        await tester.pumpAndSettle();
        expect(_top(tester), start);
      }
    });
  }
}
