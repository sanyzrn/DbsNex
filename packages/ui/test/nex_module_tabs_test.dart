import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nex_ui/nex_ui.dart';

void main() {
  const tabs = [
    ButtonSegment(value: 0, label: Text('Today')),
    ButtonSegment(value: 1, label: Text('All records')),
    ButtonSegment(value: 2, label: Text('Upcoming costs')),
    ButtonSegment(value: 3, label: Text('Month'), icon: Icon(Icons.event)),
  ];

  for (final direction in TextDirection.values) {
    for (final medium in [
      nexSoftLightTheme(),
      nexSoftDarkTheme(),
      nexOledNightTheme(),
    ]) {
      testWidgets(
        'four tabs fit 320dp / 2x: $direction ${medium.colorScheme.surface}',
        (tester) async {
          final changes = <int>[];
          await tester.pumpWidget(
            MaterialApp(
              theme: medium,
              home: Scaffold(
                body: Center(
                  child: Directionality(
                    textDirection: direction,
                    child: MediaQuery(
                      data: const MediaQueryData(
                        textScaler: TextScaler.linear(2),
                      ),
                      child: SizedBox(
                        width: 320,
                        child: NexModuleTabs<int>(
                          tabs: tabs,
                          selected: 0,
                          keyFor: (value) => ValueKey('test-tab-$value'),
                          onChanged: changes.add,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          );
          await tester.pumpAndSettle();
          final first = find.byKey(const ValueKey('test-tab-0'));
          final last = find.byKey(const ValueKey('test-tab-3'));
          expect(
            tester.getSize(first).height,
            greaterThanOrEqualTo(nexMinTapTarget),
          );
          expect(tester.getSize(last).height, tester.getSize(first).height);
          final signs = tester.getCenter(last).dx - tester.getCenter(first).dx;
          expect(
            signs,
            direction == TextDirection.ltr ? isPositive : isNegative,
          );
          await tester.tap(first);
          await tester.tap(last);
          expect(changes, [3]);
          expect(tester.takeException(), isNull);
        },
      );
    }
  }

  testWidgets('busy and individually disabled tabs do not change selection', (
    tester,
  ) async {
    var changes = 0;
    for (final enabled in [true, false]) {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: NexModuleTabs<int>(
              tabs: [
                tabs.first,
                const ButtonSegment(
                  value: 1,
                  label: Text('Disabled'),
                  enabled: false,
                ),
                tabs.last,
              ],
              selected: 0,
              onChanged: enabled ? (_) => changes++ : null,
            ),
          ),
        ),
      );
      await tester.tap(find.text('Disabled'));
      await tester.tap(find.text('Month'));
      expect(changes, 1);
    }
  });
}
