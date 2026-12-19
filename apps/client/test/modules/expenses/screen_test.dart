import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nex_client/modules/expenses/expenses_screen.dart';
import 'package:nex_client/modules/expenses/expenses_share.dart';
import 'package:nex_client/modules/expenses/expenses_widgets.dart';
import 'package:nex_client/modules/expenses/models.dart';
import 'package:nex_client/modules/expenses/money.dart';
import 'package:nex_client/modules/expenses/strings.dart';
import 'package:nex_client/modules/module_api.dart';
import 'package:nex_client/platform/nex_services.dart';

import '../../support/nex_harness.dart';
import '../../support/text_input.dart';

/// The Expenses screen end to end over a real store: a payment in seconds,
/// Persian digits, the month the person reads, income and what is left,
/// correcting and deleting with Undo, filters by words and amount,
/// budgets, the recurring offer, hiding amounts, templates, sharing and
/// the states a failed read leaves.
part 'screen_flows.dart';
part 'screen_states.dart';
part 'screen_capture_review.dart';

late NexTestHarness harness;
late NexModuleStore store;

Future<void> pumpScreen(
  WidgetTester tester, {
  Locale locale = const Locale('en'),
  double textScale = 1.0,
  Size size = const Size(800, 1600),
  bool dark = false,
  DateTime? now,
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      locale: locale,
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      theme: dark ? nexDarkTheme() : nexLightTheme(),
      home: MediaQuery(
        data: MediaQueryData(
          textScaler: TextScaler.linear(textScale),
          platformBrightness: dark ? Brightness.dark : Brightness.light,
        ),
        child: ExpensesScreen(store: store, now: now),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

/// Adds a payment the short way: amount, a category, Save. Today is already
/// the answer to "when".
Future<void> addPayment(
  WidgetTester tester, {
  String amount = '1250',
  String? category,
  bool income = false,
  String? note,
  String? day,
}) async {
  await tester.tap(find.byKey(const ValueKey('expenses-add')));
  await tester.pumpAndSettle();
  if (income) {
    await tester.tap(find.text('Income'));
    await tester.pumpAndSettle();
  }
  await tester.enterText(find.byKey(const ValueKey('expenses-amount')), amount);
  await tester.pumpAndSettle();
  if (category != null) {
    await tester.tap(find.byKey(const ValueKey('expenses-category')));
    await tester.pumpAndSettle();
    await tester.tap(find.text(category));
    await tester.pumpAndSettle();
  }
  if (note != null) {
    await tester.tap(find.byKey(const ValueKey('expenses-more')));
    await tester.pumpAndSettle();
    await enterNexText(
      tester,
      find.byKey(const ValueKey('expenses-note')),
      note,
    );
    await tester.pumpAndSettle();
  }
  if (day != null) {
    await tester.tap(find.byKey(const ValueKey('expenses-more')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const ValueKey('expenses-date')), day);
    await tester.pumpAndSettle();
  }
  await tester.tap(find.byKey(const ValueKey('expenses-save')));
  await tester.pumpAndSettle();
}

void main() {
  setUp(() async {
    harness = await NexTestHarness.create(name: 'nex_exscreen_');
    store = NexModuleStore(harness.services, 'expenses');
  });
  tearDown(() async => harness.dispose());

  for (final language in ['fa', 'en']) {
    testWidgets('calendar arrows point outward and navigate in $language', (
      tester,
    ) async {
      final persian = language == 'fa';
      await pumpScreen(
        tester,
        locale: Locale(language),
        size: const Size(390, 844),
        now: DateTime(2026, 12, 19),
      );
      final monthNav = find.byType(ExpensesMonthNav);
      NexModuleMonth month() => tester.widget<ExpensesMonthNav>(monthNav).month;
      final context = tester.element(monthNav);
      Finder label(String key) => find.byTooltip(expenseStrings(context, key));
      void expectOutward(Finder previous, Finder next) {
        final px = tester.getCenter(previous).dx;
        final nx = tester.getCenter(next).dx;
        expect(px, persian ? greaterThan(nx) : lessThan(nx));
        final previousIcon = tester.widget<Icon>(
          find.descendant(of: previous, matching: find.byType(Icon)),
        );
        final nextIcon = tester.widget<Icon>(
          find.descendant(of: next, matching: find.byType(Icon)),
        );
        expect(previousIcon.icon, Icons.chevron_left);
        expect(nextIcon.icon, Icons.chevron_right);
        expect(previousIcon.icon!.matchTextDirection, isTrue);
        expect(nextIcon.icon!.matchTextDirection, isTrue);
      }

      final initial = month();
      expect(initial.solar, persian);
      final previous = label('previousMonth');
      final next = label('nextMonth');
      expectOutward(previous, next);
      await tester.tap(previous);
      await tester.pumpAndSettle();
      expect(month(), initial.shift(-1));
      await tester.tap(next);
      await tester.pumpAndSettle();
      expect(month(), initial);

      await tester.tap(find.text(initial.title(context)));
      await tester.pumpAndSettle();
      final previousYear = label('previousYear');
      final nextYear = label('nextYear');
      expectOutward(previousYear, nextYear);
      String yearText(int year) => nexDigits('$year', persian: persian);
      await tester.tap(previousYear);
      await tester.pumpAndSettle();
      expect(find.text(yearText(initial.year - 1)), findsOneWidget);
      await tester.tap(nextYear);
      await tester.pumpAndSettle();
      expect(find.text(yearText(initial.year)), findsOneWidget);
    });
  }

  _flows();
  _states();
  _captureReview();
}
