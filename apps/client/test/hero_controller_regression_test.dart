import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nex_client/platform/nex_services.dart';
import 'package:nex_client/screens/library_screen.dart';
import 'package:nex_client/screens/settings_sheet.dart';
import 'package:nex_client/widgets/commitments_sheet.dart';
import 'package:nex_ui/nex_ui.dart';

import 'support/nex_harness.dart';

void main() {
  test('production code contains no Hero widgets', () {
    final pattern = RegExp(r'(?<![A-Za-z0-9_])Hero\s*\(');
    final matches = <String>[];
    for (final root in ['lib', '../../packages/ui/lib']) {
      for (final file in Directory(root).listSync(recursive: true)) {
        if (file is! File || !file.path.endsWith('.dart')) continue;
        final source = file.readAsStringSync();
        for (final match in pattern.allMatches(source)) {
          final line =
              '\n'.allMatches(source.substring(0, match.start)).length + 1;
          matches.add('${file.path}:$line');
        }
      }
    }
    expect(
      matches,
      isEmpty,
      reason:
          'Nex disables MaterialApp HeroController via HeroControllerScope.none '
          'to avoid an offstage Frame 1 on every page push.',
    );
  });

  testWidgets(
    'NexApp disables HeroController so NexPageRoute never paints offstage on Frame 1',
    (tester) async {
      tester.view.physicalSize = const Size(1080, 2400);
      tester.view.devicePixelRatio = 2.34375;
      addTearDown(tester.view.reset);

      final harness = await NexTestHarness.create(name: 'hero_regression_');
      addTearDown(harness.dispose);
      await harness.services.captureText('Baseline note');
      await harness.services.refreshTimeline();

      await tester.pumpWidget(harness.app());
      await tester.pumpAndSettle();

      final nav = tester.state<NavigatorState>(find.byType(Navigator));
      expect(
        HeroControllerScope.maybeOf(nav.context),
        isNull,
        reason: 'root Navigator must not attach MaterialApp HeroController',
      );

      for (final page in [
        () => SettingsSheet(
          services: harness.services,
          preferences: harness.preferences,
        ),
        () => LibraryScreen(
          services: harness.services,
          preferences: harness.preferences,
        ),
        () => RecurringScreen(
          services: harness.services,
          asPlan: true,
          diagnosticReadOnly: true,
        ),
      ]) {
        final route = NexPageRoute<void>(builder: (_) => page());
        unawaited(nav.push(route));
        expect(
          route.offstage,
          isFalse,
          reason: 'pushed page must never be moved offstage for Hero measuring',
        );
        expect(route.animation?.value, 0.0);

        await tester.pump();
        expect(route.offstage, isFalse);
        expect(route.animation?.value, 0.0);

        // Transition progresses smoothly without stalling on an offstage frame.
        await tester.pump(const Duration(milliseconds: 16));
        expect(route.animation!.value, greaterThan(0.0));
        expect(route.animation!.value, lessThan(1.0));

        for (var i = 0; i < 25; i++) {
          await tester.pump(const Duration(milliseconds: 20));
        }
        expect(route.animation?.isCompleted, isTrue);

        nav.pop();
        for (var i = 0; i < 20; i++) {
          await tester.pump(const Duration(milliseconds: 20));
        }
      }
    },
  );
}
