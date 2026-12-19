import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nex_client/modules/lent_borrowed/loans_screen.dart';
import 'package:nex_client/modules/module_api.dart';

import '../../support/nex_harness.dart';

/// On the second tab a swipe returns to the first; the next swipe goes back.
void main() {
  late NexTestHarness h;
  setUp(() async => h = await NexTestHarness.create(name: 'loans_swipe_'));
  tearDown(() => h.dispose());

  for (final rtl in [false, true]) {
    testWidgets('swipe: tab two, tab one, then back (${rtl ? 'RTL' : 'LTR'})', (
      tester,
    ) async {
      final store = NexModuleStore(h.services, 'lent_borrowed');
      await tester.pumpWidget(
        MaterialApp(
          locale: Locale(rtl ? 'fa' : 'en'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          theme: nexLightTheme(),
          home: Builder(
            builder: (context) => Scaffold(
              body: TextButton(
                onPressed: () => Navigator.push(
                  context,
                  NexPageRoute<void>(builder: (_) => LoansScreen(store: store)),
                ),
                child: const Text('open'),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();
      expect(find.byType(LoansScreen), findsOneWidget);

      final tabs = DefaultTabController.maybeOf(
        tester.element(find.byType(TabBarView)),
      );
      final controller =
          tabs ??
          (tester.widget<TabBarView>(find.byType(TabBarView)).controller!);
      final bar = find.byKey(const ValueKey('loans-tabs'));
      final lent = find.byKey(const ValueKey('loans-tab-lent'));
      final borrowed = find.byKey(const ValueKey('loans-tab-borrowed'));
      final pill = find.descendant(
        of: bar,
        matching: find.byKey(const ValueKey('nex-module-tab-indicator')),
      );
      double x(Finder finder) => tester.getCenter(finder).dx;
      expect(x(pill), closeTo(x(lent), 0.1));
      await tester.tap(borrowed);
      await tester.pumpAndSettle();
      expect(controller.index, 1);
      expect(x(pill), closeTo(x(borrowed), 0.1));

      // Away from the edge: the strip should follow a real in-progress
      // swipe of the pages in both writing directions.
      final back = Offset(rtl ? -500 : 500, 0);
      final start = Offset(rtl ? 700 : 100, 300);
      final gesture = await tester.startGesture(start);
      await gesture.moveBy(back * 0.1);
      await gesture.moveBy(back * 0.25);
      await tester.pump();
      final from = x(borrowed);
      final to = x(lent);
      expect((x(pill) - from).sign, (to - from).sign);
      expect((x(pill) - from).abs(), lessThan((to - from).abs()));
      await gesture.moveBy(back * 0.65);
      await gesture.up();
      await tester.pumpAndSettle();
      expect(x(pill), closeTo(x(lent), 0.1));
      expect(
        find.byType(LoansScreen),
        findsOneWidget,
        reason: 'first swipe: tab one',
      );
      expect(controller.index, 0);

      await tester.dragFrom(start, back);
      await tester.pumpAndSettle();
      expect(
        find.byType(LoansScreen),
        findsNothing,
        reason: 'next swipe: back',
      );
    });
  }
}
