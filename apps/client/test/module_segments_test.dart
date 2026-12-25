import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nex_client/modules/module_segments.dart';
import 'package:nex_ui/nex_ui.dart';

const _segments = [
  ButtonSegment(value: 0, label: Text('Today')),
  ButtonSegment(value: 1, label: Text('More')),
  ButtonSegment(value: 2, label: Text('Manage')),
];

final _indicator = find.byKey(const ValueKey('nex-module-tab-indicator'));
final _track = find.byKey(const ValueKey('nex-module-tab-track'));

Finder _target(String text) =>
    find.ancestor(of: find.text(text), matching: find.byType(InkWell)).first;

Widget _host({
  required Widget child,
  TextDirection direction = TextDirection.ltr,
  ThemeData? theme,
  bool reduceMotion = false,
  double width = 320,
  double scale = 1,
}) => MaterialApp(
  theme: theme,
  home: Scaffold(
    body: Center(
      child: Directionality(
        textDirection: direction,
        child: MediaQuery(
          data: MediaQueryData(
            textScaler: TextScaler.linear(scale),
            disableAnimations: reduceMotion,
          ),
          child: SizedBox(width: width, child: child),
        ),
      ),
    ),
  ),
);

void main() {
  for (final direction in TextDirection.values) {
    for (final theme in [
      nexSoftLightTheme(),
      nexSoftDarkTheme(),
      nexOledNightTheme(),
    ]) {
      testWidgets('single capsule slides without shifting targets: $direction '
          '${theme.colorScheme.surface}', (tester) async {
        var selected = 0;
        var changes = 0;
        await tester.pumpWidget(
          _host(
            direction: direction,
            theme: theme,
            child: StatefulBuilder(
              builder: (_, update) => NexAdaptiveSegments<int>(
                segments: _segments,
                selected: {selected},
                onSelectionChanged: (value) => update(() {
                  selected = value.single;
                  changes++;
                }),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(_track, findsOneWidget);
        expect(_indicator, findsOneWidget);
        expect(find.byType(SegmentedButton<int>), findsNothing);
        expect(find.byIcon(Icons.check), findsNothing);

        final targets = [
          for (final text in ['Today', 'More', 'Manage'])
            tester.getRect(_target(text)),
        ];
        final first = targets.first;
        final last = targets.last;
        for (final target in targets) {
          expect(target.width, closeTo(first.width, 0.01));
          expect(target.height, greaterThanOrEqualTo(nexMinTapTarget));
        }
        expect(tester.getSize(_track).height, lessThan(first.height));
        final pill = tester.widget<Material>(
          find.descendant(of: _indicator, matching: find.byType(Material)),
        );
        expect(pill.color, theme.colorScheme.surface);
        expect(tester.getCenter(_indicator).dx, closeTo(first.center.dx, 0.01));
        expect(
          last.center.dx - first.center.dx,
          direction == TextDirection.ltr ? isPositive : isNegative,
        );

        // The selected segment is a no-op, even on the transparent touch
        // margin. No checkmark or new row appears when the other is selected.
        await tester.tapAt(first.topCenter + const Offset(0, 1));
        expect(changes, 0);
        await tester.tapAt(last.topCenter + const Offset(0, 1));
        await tester.pump();
        await tester.pump(NexMotion.standard ~/ 2);
        expect(
          tester.getCenter(_indicator).dx,
          closeTo(
            first.center.dx +
                (last.center.dx - first.center.dx) *
                    NexMotion.moveCurve.transform(.5),
            1,
          ),
        );
        await tester.pumpAndSettle();
        expect(changes, 1);
        expect(tester.getCenter(_indicator).dx, closeTo(last.center.dx, 0.01));
        for (final (i, label) in ['Today', 'More', 'Manage'].indexed) {
          expect(tester.getRect(_target(label)), targets[i]);
        }
        expect(
          find.ancestor(
            of: find.text('Manage'),
            matching: find.byWidgetPredicate(
              (widget) =>
                  widget is Semantics && widget.properties.selected == true,
            ),
          ),
          findsOneWidget,
        );
        expect(tester.takeException(), isNull);
      });
    }
  }

  testWidgets('reduced motion moves the capsule immediately', (tester) async {
    var selected = 0;
    await tester.pumpWidget(
      _host(
        reduceMotion: true,
        child: StatefulBuilder(
          builder: (_, update) => NexAdaptiveSegments<int>(
            segments: _segments,
            selected: {selected},
            onSelectionChanged: (value) =>
                update(() => selected = value.single),
          ),
        ),
      ),
    );
    final target = tester.getCenter(_target('Manage'));
    await tester.tap(find.text('Manage'));
    await tester.pump();
    expect(tester.getCenter(_indicator).dx, closeTo(target.dx, 0.01));
  });

  testWidgets('individually disabled or entirely disabled choices do nothing', (
    tester,
  ) async {
    var changes = 0;
    const segments = [
      ButtonSegment(value: 0, label: Text('Today')),
      ButtonSegment(value: 1, label: Text('More'), enabled: false),
      ButtonSegment(value: 2, label: Text('Manage')),
    ];
    for (final enabled in [true, false]) {
      await tester.pumpWidget(
        _host(
          child: NexAdaptiveSegments<int>(
            segments: segments,
            selected: const {0},
            onSelectionChanged: enabled ? (_) => changes++ : null,
          ),
        ),
      );
      await tester.tap(find.text('More'), warnIfMissed: false);
      await tester.tap(find.text('Manage'), warnIfMissed: false);
      expect(changes, 1);
    }
  });

  for (final direction in TextDirection.values) {
    testWidgets(
      'long labels wrap into choices at narrow/large text: $direction',
      (tester) async {
        final changes = <Set<int>>[];
        await tester.pumpWidget(
          _host(
            direction: direction,
            width: 220,
            scale: 2,
            child: NexAdaptiveSegments<int>(
              segments: const [
                ButtonSegment(value: 0, label: Text('Today')),
                ButtonSegment(value: 1, label: Text('All records')),
                ButtonSegment(value: 2, label: Text('Manage')),
              ],
              selected: const {0},
              onSelectionChanged: changes.add,
            ),
          ),
        );
        expect(_track, findsNothing);
        expect(find.byType(ChoiceChip), findsNWidgets(3));
        await tester.tap(find.text('All records'));
        expect(changes.single, {1});
        expect(tester.takeException(), isNull);
      },
    );
  }

  testWidgets('a saved legacy value outside the offered choices is preserved', (
    tester,
  ) async {
    final changes = <Set<int>>[];
    await tester.pumpWidget(
      _host(
        child: NexAdaptiveSegments<int>(
          segments: _segments,
          selected: const {99},
          onSelectionChanged: changes.add,
        ),
      ),
    );
    expect(_indicator, findsNothing);
    expect(changes, isEmpty);
    expect(tester.takeException(), isNull);
    await tester.tap(find.text('Manage'));
    await tester.pumpAndSettle();
    expect(changes, [
      {2},
    ]);
  });

  testWidgets('multiple choices remain independent selections', (tester) async {
    for (final width in [180.0, 400.0]) {
      var selected = {0, 1};
      await tester.pumpWidget(
        _host(
          width: width,
          child: StatefulBuilder(
            builder: (_, update) => NexAdaptiveSegments<int>(
              segments: _segments,
              selected: selected,
              multiSelectionEnabled: true,
              onSelectionChanged: (value) => update(() => selected = value),
            ),
          ),
        ),
      );
      expect(_indicator, findsNothing);
      await tester.tap(find.text('Today'));
      await tester.pumpAndSettle();
      expect(selected, {1});
      await tester.tap(find.text('Manage'));
      await tester.pumpAndSettle();
      expect(selected, {1, 2});
      expect(tester.takeException(), isNull);
    }
  });
}
