import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nex_client/l10n/app_localizations.dart';
import 'package:nex_client/modules/habits/habit_tabs.dart';
import 'package:nex_ui/nex_ui.dart';

Finder _tab(HabitTab tab) => find.byKey(ValueKey('habits-tab-${tab.name}'));
final _indicator = find.byKey(const ValueKey('nex-module-tab-indicator'));

Future<void> _pump(
  WidgetTester tester,
  String language, {
  bool reduceMotion = false,
}) async {
  var selected = HabitTab.today;
  await tester.pumpWidget(
    MaterialApp(
      locale: Locale(language),
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(disableAnimations: reduceMotion),
        child: child!,
      ),
      home: Scaffold(
        body: Center(
          child: SizedBox(
            width: 280,
            child: StatefulBuilder(
              builder: (_, setState) => HabitTabBar(
                tab: selected,
                onChanged: (tab) => setState(() => selected = tab),
              ),
            ),
          ),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('tabs have no default hover, touch highlight, or splash', (
    tester,
  ) async {
    await _pump(tester, 'en');
    for (final tab in HabitTab.values) {
      final ink = tester.widget<InkWell>(_tab(tab));
      expect(ink.splashFactory, NoSplash.splashFactory);
      expect(ink.highlightColor, Colors.transparent);
      expect(ink.hoverColor, Colors.transparent);
      expect(ink.focusColor, isNot(Colors.transparent));
    }
  });

  for (final language in ['fa', 'en']) {
    testWidgets('one pill slides to the next tab in $language', (tester) async {
      await _pump(tester, language);
      double x(Finder finder) => tester.getCenter(finder).dx;
      final start = x(_tab(HabitTab.today));
      final end = x(_tab(HabitTab.manage));
      expect(x(_indicator), closeTo(start, 0.1));
      expect(end, language == 'fa' ? lessThan(start) : greaterThan(start));

      await tester.tap(_tab(HabitTab.manage));
      await tester.pump();
      await tester.pump(NexMotion.standard * 0.5);
      expect(_indicator, findsOneWidget);
      final midway = x(_indicator);
      expect(midway, isNot(closeTo(start, 0.1)));
      expect(midway, isNot(closeTo(end, 0.1)));
      expect((midway - start).sign, (end - start).sign);

      // Reverse direction mid-flight without teleporting between tabs.
      await tester.tap(_tab(HabitTab.today));
      await tester.pump();
      expect(x(_indicator), closeTo(midway, 0.1));
      await tester.pumpAndSettle();
      expect(x(_indicator), closeTo(start, 0.1));
      await tester.tap(_tab(HabitTab.insights));
      await tester.pumpAndSettle();
      expect(x(_indicator), closeTo(x(_tab(HabitTab.insights)), 0.1));
    });
  }

  testWidgets('reduce motion moves the pill immediately', (tester) async {
    await _pump(tester, 'fa', reduceMotion: true);
    await tester.tap(_tab(HabitTab.insights));
    await tester.pump();
    expect(
      tester.getCenter(_indicator).dx,
      closeTo(tester.getCenter(_tab(HabitTab.insights)).dx, 0.1),
    );
  });
}
