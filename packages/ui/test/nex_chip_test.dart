import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nex_ui/nex_ui.dart';
import 'package:nex_ui/widgets/nex_selection_highlight.dart';

void main() {
  testWidgets('NexChip renders action and input variants with theme tokens', (
    tester,
  ) async {
    var pressed = 0;
    var deleted = 0;
    await tester.pumpWidget(
      MaterialApp(
        theme: nexLightTheme(),
        home: Scaffold(
          body: Wrap(
            spacing: NexSpacing.xs,
            children: [
              NexChip(
                key: const ValueKey('action-chip'),
                avatar: const Icon(Icons.add, size: 16),
                label: const Text('Tag'),
                tooltip: 'Add tag',
                onPressed: () => pressed++,
              ),
              NexChip(
                key: const ValueKey('input-chip'),
                inputStyle: true,
                label: const Text('Work'),
                onDeleted: () => deleted++,
              ),
              const NexChip(
                key: ValueKey('compact-badge'),
                inputStyle: true,
                compact: true,
                shrinkWrap: true,
                label: Text('Read-only'),
              ),
            ],
          ),
        ),
      ),
    );

    expect(find.byType(RawChip), findsNothing);
    expect(
      tester.getSize(find.byKey(const ValueKey('action-chip'))).height,
      greaterThanOrEqualTo(nexMinTapTarget),
    );
    expect(
      tester.getSize(find.byKey(const ValueKey('compact-badge'))).height,
      lessThan(nexMinTapTarget),
    );
    expect(find.byTooltip('Add tag'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('action-chip')));
    expect(pressed, 1);

    final deleteIcon = find.descendant(
      of: find.byKey(const ValueKey('input-chip')),
      matching: find.byIcon(Icons.clear),
    );
    await tester.tap(deleteIcon);
    expect(deleted, 1);
  });

  testWidgets('NexChip honours soft borderless ChipTheme and RTL', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: nexSoftLightTheme(),
        home: const Directionality(
          textDirection: TextDirection.rtl,
          child: Scaffold(
            body: Center(
              child: NexChip(
                avatar: Icon(Icons.notes_rounded, size: 16),
                label: Text('توضیح'),
              ),
            ),
          ),
        ),
      ),
    );

    final box = tester.widget<DecoratedBox>(
      find.descendant(
        of: find.byType(NexChip),
        matching: find.byType(DecoratedBox),
      ),
    );
    final shape = (box.decoration as ShapeDecoration).shape as OutlinedBorder;
    expect(shape.side, BorderSide.none);
    expect(tester.takeException(), isNull);
  });

  testWidgets('NexTappable mounts with zero active tickers and animates press', (
    tester,
  ) async {
    var tapped = 0;
    await tester.pumpWidget(
      MaterialApp(
        theme: nexLightTheme(),
        home: Scaffold(
          body: Center(
            child: NexTappable(
              shape: const CircleBorder(),
              semanticLabel: 'Action',
              onTap: () => tapped++,
              child: const SizedBox.square(dimension: 40),
            ),
          ),
        ),
      ),
    );

    expect(find.byType(AnimatedScale), findsNothing);
    expect(tester.binding.transientCallbackCount, 0);
    expect(
      tester.getSize(find.byType(NexTappable)),
      const Size.square(nexMinTapTarget),
    );

    await tester.tap(find.byType(NexTappable));
    await tester.pumpAndSettle();
    expect(tapped, 1);
  });

  testWidgets(
    'NexSelectionHighlight skips spurious empty-to-empty repaints',
    (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: NexSelectionArea(
              levelHighlight: true,
              child: Text('Selectable body text'),
            ),
          ),
        ),
      );
      await tester.pump();

      final customPaint = tester.renderObject<RenderCustomPaint>(
        find
            .descendant(
              of: find.byType(NexSelectionHighlight),
              matching: find.byType(CustomPaint),
            )
            .first,
      );
      final beforeLayer = customPaint.debugLayer;

      // Pump additional frames right after mount (when SelectionArea registers
      // selectables with empty geometry): no repaint should be scheduled.
      await tester.pump(const Duration(milliseconds: 16));
      await tester.pump(const Duration(milliseconds: 16));
      expect(customPaint.debugNeedsPaint, isFalse);
      expect(customPaint.debugLayer, same(beforeLayer));
    },
  );
}
