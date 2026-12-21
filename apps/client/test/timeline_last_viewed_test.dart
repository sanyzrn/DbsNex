import 'dart:ui' as ui;

import 'package:flutter/rendering.dart' show RenderRepaintBoundary;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nex_client/platform/nex_services.dart';
import 'package:nex_client/screens/note_detail_sheet.dart';
import 'package:nex_ui/nex_ui.dart';

import 'support/nex_harness.dart';

void main() {
  testWidgets('the last-viewed edge stays behind the mark on a grid card', (
    tester,
  ) async {
    final h = await NexTestHarness.create(
      preferences: {
        'appearance.timeline_grid': true,
        'appearance.locale': 'fa',
      },
    );
    addTearDown(h.dispose);
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(412, 900);
    addTearDown(tester.view.reset);
    final note = (await h.services.captureText('Marked item'))!;
    await h.services.setNoteEmoji(note.id, '👀');
    const frame = ValueKey('grid-frame');
    await tester.pumpWidget(RepaintBoundary(key: frame, child: h.app()));
    await tester.pumpAndSettle();
    final tile = find.byKey(ValueKey('grid-${note.id}'));
    final badge = find.byKey(const ValueKey('note-emoji-badge'));
    // Sample the row where the bottom outline would cross the eyes.
    Future<List<int>?> pixels() => tester.runAsync(() async {
      final center = tester.getCenter(badge);
      final edge = tester.getBottomLeft(tile).dy;
      final image = await tester
          .renderObject<RenderRepaintBoundary>(find.byKey(frame))
          .toImage();
      try {
        final bytes = (await image.toByteData(
          format: ui.ImageByteFormat.rawRgba,
        ))!;
        return [
          for (int y = edge.floor() - 2; y <= edge.ceil(); y++)
            for (int x = center.dx.floor() - 5; x <= center.dx.floor() + 5; x++)
              bytes.getUint32((y * image.width + x) * 4),
        ];
      } finally {
        image.dispose();
      }
    });
    final before = await pixels();
    expect(before, isNotEmpty);
    await tester.tap(tile);
    await tester.pumpAndSettle();
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(
      find.byKey(ValueKey('last-viewed-highlight-${note.id}')),
      findsOneWidget,
    );
    expect(await pixels(), before);
  });

  testWidgets(
    'only the last closed card gains the accent across timeline views',
    (tester) async {
      final h = await NexTestHarness.create(
        preferences: {'appearance.timeline_grid': false},
      );
      addTearDown(h.dispose);
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(412, 1200);
      addTearDown(tester.view.reset);

      final first = (await h.services.captureText('Viewed first'))!;
      final second = (await h.services.captureText('Viewed second'))!;
      final third = (await h.services.captureText('Never viewed'))!;
      await h.services.refreshTimeline();
      await tester.pumpWidget(h.app());
      await tester.pumpAndSettle();

      const sheet = NoteDetailSheet;
      Finder highlight(String id, {bool skipOffstage = true}) => find.byKey(
        ValueKey('last-viewed-highlight-$id'),
        skipOffstage: skipOffstage,
      );
      Finder listCard(String id) => find.byWidgetPredicate(
        (widget) => widget is NoteCard && widget.note.id == id,
      );
      Finder anyHighlight() => find.byWidgetPredicate(
        (widget) =>
            widget.key is ValueKey<String> &&
            (widget.key! as ValueKey<String>).value.startsWith(
              'last-viewed-highlight-',
            ),
      );
      Color accent(String id) {
        final widget = tester.widget<DecoratedBox>(highlight(id));
        final decoration = widget.decoration as BoxDecoration;
        return (decoration.border! as Border).top.color;
      }

      Future<void> open(String label) async {
        await tester.tap(find.text(label));
        await tester.pumpAndSettle();
        expect(find.byType(sheet), findsOneWidget);
      }

      void dismiss() => Navigator.of(tester.element(find.byType(sheet))).pop();

      expect(anyHighlight(), findsNothing);
      final firstRect = tester.getRect(listCard(first.id));
      await open('Viewed first');
      expect(highlight(first.id, skipOffstage: false), findsNothing);
      dismiss();

      // Drive the route out and catch the first frame of the new outline.
      for (
        var frame = 0;
        frame < 30 && highlight(first.id).evaluate().isEmpty;
        frame++
      ) {
        await tester.pump(const Duration(milliseconds: 16));
      }
      expect(highlight(first.id), findsOneWidget);
      expect(accent(first.id).a, lessThan(0.35));
      await tester.pump(const Duration(milliseconds: 200));
      final scheme = Theme.of(tester.element(listCard(first.id))).colorScheme;
      expect(accent(first.id), scheme.primary.withValues(alpha: 0.35));
      expect(tester.getRect(listCard(first.id)), firstRect);
      expect(
        tester.getRect(highlight(first.id)),
        nexCardInsetsFor(tester.element(listCard(first.id)))
            .deflateRect(firstRect),
      );

      await open('Viewed second');
      expect(highlight(first.id, skipOffstage: false), findsOneWidget);
      expect(highlight(second.id, skipOffstage: false), findsNothing);
      final rebuilt = <Key>{};
      debugOnRebuildDirtyWidget = (element, _) {
        final key = element.widget.key;
        if (key is ValueKey<String> &&
            key.value.startsWith('last-viewed-outline-')) {
          rebuilt.add(key);
        }
      };
      try {
        dismiss();
        await tester.pumpAndSettle();
      } finally {
        debugOnRebuildDirtyWidget = null;
      }
      expect(rebuilt, {
        ValueKey('last-viewed-outline-${first.id}'),
        ValueKey('last-viewed-outline-${second.id}'),
      });
      expect(anyHighlight(), findsOneWidget);
      expect(highlight(second.id), findsOneWidget);
      expect(highlight(third.id), findsNothing);

      for (final grid in [false, true]) {
        await h.preferences.setTimelineGrid(grid);
        for (final density in NexCardDensity.values) {
          await h.preferences.setCardDensity(density);
          await tester.pumpAndSettle();
          expect(anyHighlight(), findsOneWidget);
          final tile = grid || density == NexCardDensity.readable
              ? find.byKey(
                  ValueKey('${grid ? 'grid' : 'list-wide'}-${second.id}'),
                )
              : listCard(second.id);
          final bounds = tester.getRect(tile);
          expect(
            tester.getRect(highlight(second.id)),
            grid || density == NexCardDensity.readable
                ? bounds
                : nexCardInsetsFor(tester.element(tile)).deflateRect(bounds),
          );
        }
      }

      final gridCard = find.byKey(ValueKey('grid-${second.id}'));
      final rect = tester.getRect(gridCard);
      await tester.tap(find.byKey(ValueKey('note-pick-${second.id}')));
      await tester.pumpAndSettle();
      expect(find.byType(sheet), findsNothing);
      expect(tester.getRect(gridCard), rect);
      expect(tester.getRect(highlight(second.id)), rect.deflate(2));
      expect(anyHighlight(), findsOneWidget);

      await tester.tap(find.byKey(ValueKey('pick-shield-${second.id}')));
      await tester.pumpAndSettle();
      expect(tester.getRect(highlight(second.id)), rect);
      await open('Never viewed');
      expect(highlight(second.id, skipOffstage: false), findsOneWidget);
      dismiss();
      await tester.pumpAndSettle();
      expect(highlight(third.id), findsOneWidget);
      expect(anyHighlight(), findsOneWidget);

      final lifecycle = tester.binding.handleAppLifecycleStateChanged;
      lifecycle(AppLifecycleState.inactive);
      await tester.pump();
      expect(highlight(third.id), findsOneWidget);
      lifecycle(AppLifecycleState.hidden);
      lifecycle(AppLifecycleState.paused);
      lifecycle(AppLifecycleState.hidden);
      lifecycle(AppLifecycleState.inactive);
      lifecycle(AppLifecycleState.resumed);
      await tester.pumpAndSettle();
      expect(anyHighlight(), findsNothing);

      // A Back gesture followed immediately by Home can leave the detail
      // animation in flight. That old visit must not restore the outline.
      await open('Never viewed');
      dismiss();
      await tester.pump();
      lifecycle(AppLifecycleState.inactive);
      lifecycle(AppLifecycleState.hidden);
      lifecycle(AppLifecycleState.paused);
      lifecycle(AppLifecycleState.hidden);
      lifecycle(AppLifecycleState.inactive);
      lifecycle(AppLifecycleState.resumed);
      await tester.pumpAndSettle();
      expect(anyHighlight(), findsNothing);

      await open('Never viewed');
      dismiss();
      await tester.pumpAndSettle();
      expect(highlight(third.id), findsOneWidget);

      await tester.pumpWidget(const SizedBox());
      await tester.pumpAndSettle();
      await tester.pumpWidget(h.app());
      await tester.pumpAndSettle();
      expect(anyHighlight(), findsNothing);
    },
  );
}
