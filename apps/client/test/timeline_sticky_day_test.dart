import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nex_client/screens/timeline_screen.dart';
import 'package:nex_client/widgets/nex_brand.dart';
import 'package:nex_client/platform/nex_services.dart';
import 'package:nex_data/nex_data.dart';

import 'support/nex_harness.dart';

/// W7.1: scrolling through older notes, the day of the card passing under
/// the filter row is named there.
void main() {
  late NexTestHarness harness;

  setUp(() async {
    harness = await NexTestHarness.create(name: 'nex_sticky_day_');
    final db = NexDatabase.open(harness.dbPath);
    // Sixty notes, one every eight hours, all well in the past.
    final start = DateTime.now().toUtc().subtract(const Duration(days: 60));
    db.db.execute('BEGIN IMMEDIATE');
    for (var i = 0; i < 60; i++) {
      final at = start.add(Duration(hours: i * 8)).toIso8601String();
      db.db.execute(
        'INSERT INTO notes (id, type, content, created_at, updated_at, '
        "device_id, rev, sync_state) VALUES (?, 'text', ?, ?, ?, 't', 1, "
        "'synced')",
        ['n$i', 'note number $i', at, at],
      );
    }
    db.db.execute('COMMIT');
    db.close();
    await harness.services.refreshTimeline();
  });

  tearDown(() => harness.dispose());

  /// The date the chip shows once settled, or null while it is tucked away:
  /// hidden, it builds nothing at all.
  String? shown(WidgetTester tester) {
    final text = find.descendant(
      of: find.byType(TimelineStickyDay),
      matching: find.byType(Text),
    );
    if (text.evaluate().isEmpty) return null;
    return tester.widget<Text>(text.last).data;
  }

  testWidgets('the day appears once the list has moved, and follows it', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1080, 2340);
    tester.view.devicePixelRatio = 2.75;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(harness.app());
    await tester.pumpAndSettle();
    expect(shown(tester), isNull, reason: 'at the top the headings say it');

    final list = find.byType(CustomScrollView);
    await tester.drag(list, const Offset(0, -900));
    await tester.pumpAndSettle();
    final first = shown(tester);
    expect(first, isNotNull);
    expect(first, matches(RegExp(r'^(Mon|Tue|Wed|Thu|Fri|Sat|Sun), \d{4}/')));

    await tester.drag(list, const Offset(0, -3000));
    await tester.pumpAndSettle();
    expect(shown(tester), isNot(first), reason: 'an older day further down');

    await tester.drag(list, const Offset(0, 8000));
    await tester.pumpAndSettle();
    expect(shown(tester), isNull, reason: 'back at the top');
  });

  testWidgets('the grid view names the passing day too', (tester) async {
    await harness.preferences.setTimelineGrid(true);
    tester.view.physicalSize = const Size(1080, 2340);
    tester.view.devicePixelRatio = 2.75;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(harness.app());
    await tester.pumpAndSettle();
    expect(shown(tester), isNull);
    await tester.drag(find.byType(CustomScrollView), const Offset(0, -900));
    await tester.pumpAndSettle();
    expect(
      shown(tester),
      matches(RegExp(r'^(Mon|Tue|Wed|Thu|Fri|Sat|Sun), \d{4}/')),
    );
  });

  for (final reduced in [false, true]) {
    testWidgets('one logo tap returns to the top, reduced motion=$reduced', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      tester.platformDispatcher.accessibilityFeaturesTestValue =
          FakeAccessibilityFeatures(disableAnimations: reduced);
      addTearDown(
        tester.platformDispatcher.clearAccessibilityFeaturesTestValue,
      );
      await tester.pumpWidget(harness.app());
      await tester.pumpAndSettle();
      final list = find.byType(CustomScrollView);
      final position = tester
          .widget<CustomScrollView>(list)
          .controller!
          .position;
      await tester.drag(list, const Offset(0, -1100));
      await tester.pumpAndSettle();
      final oldOffset = position.pixels;
      expect(oldOffset, greaterThan(700));

      final logo = find.byType(NexLivingLogotype);
      final animation =
          tester
                  .widget<AnimatedBuilder>(
                    find.descendant(
                      of: logo,
                      matching: find.byType(AnimatedBuilder),
                    ),
                  )
                  .animation
              as Animation<double>;
      await tester.tap(logo);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 70));
      if (reduced) {
        expect(animation.value, 0);
        expect(position.pixels, position.minScrollExtent);
      } else {
        expect(animation.value, inExclusiveRange(0.0, 1.0));
        expect(
          position.pixels,
          inExclusiveRange(position.minScrollExtent, oldOffset),
        );
      }
      await tester.pumpAndSettle();
      expect(position.pixels, position.minScrollExtent);

      if (reduced) {
        await tester.drag(list, const Offset(0, -1100));
        await tester.pumpAndSettle();
        expect(position.pixels, greaterThan(position.minScrollExtent));
        expect(find.byTooltip('Scroll to top'), findsOneWidget);
        final logoArt = find.descendant(
          of: logo,
          matching: find.byType(AnimatedBuilder),
        );
        final focus = Focus.of(tester.element(logoArt))..requestFocus();
        await tester.pump();
        expect(focus.hasPrimaryFocus, isTrue);
        await tester.sendKeyEvent(LogicalKeyboardKey.enter);
        await tester.pump();
        expect(position.pixels, position.minScrollExtent);
      }
      expect(tester.takeException(), isNull);
    });
  }
}
