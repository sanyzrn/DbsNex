part of 'screen_test.dart';

void _captureReview() {
  testWidgets(
    'a recent category is one tap, and a duplicate needs confirmation',
    (tester) async {
      final now = DateTime(2026, 11, 10, 9);
      await store.put(
        'tx',
        'earlier',
        ExpenseTx(
          id: 'earlier',
          type: 'expense',
          amountRial: 12500,
          date: now,
          categoryId: 'cat-groceries',
        ).toBody(),
      );
      await pumpScreen(tester, now: now);
      await tester.tap(find.byKey(const ValueKey('expenses-add')));
      await tester.pumpAndSettle();
      final chip = find.byKey(
        const ValueKey('expenses-quick-category-cat-groceries'),
      );
      expect(tester.widget<ChoiceChip>(chip).selected, isFalse);
      await tester.ensureVisible(chip);
      await tester.tap(chip);
      await tester.pumpAndSettle();
      expect(tester.widget<ChoiceChip>(chip).selected, isTrue);
      final amount = find.byKey(const ValueKey('expenses-amount'));
      await tester.ensureVisible(amount);
      await tester.enterText(amount, '1250');
      await tester.pumpAndSettle();
      final save = find.byKey(const ValueKey('expenses-save'));
      await tester.tap(save);
      await tester.pumpAndSettle();
      expect(find.text('Possible duplicate'), findsOneWidget);
      expect(await store.list('tx'), hasLength(1));

      await tester.tap(find.widgetWithText(TextButton, 'Cancel'));
      await tester.pumpAndSettle();
      expect(tester.widget<TextField>(amount).controller!.text, '1,250');
      expect(tester.widget<ChoiceChip>(chip).selected, isTrue);
      expect(await store.list('tx'), hasLength(1));
      await tester.tap(save);
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('expenses-save-anyway')));
      await tester.pumpAndSettle();
      final rows = await store.list('tx');
      expect(rows, hasLength(2));
      expect(
        rows.every(
          (r) =>
              r.body['amountRial'] == 12500 &&
              r.body['category'] == 'cat-groceries',
        ),
        isTrue,
      );
    },
  );

  testWidgets(
    'month breakdown compares actual previous data and puts each budget beside the category',
    (tester) async {
      final month = DateTime(2026, 11, 10);
      await store.put(
        'tx',
        'nov-food',
        ExpenseTx(
          id: 'nov-food',
          type: 'expense',
          amountRial: 6000,
          date: month,
          categoryId: 'cat-food',
        ).toBody(),
      );
      await store.put(
        'tx',
        'oct-food',
        ExpenseTx(
          id: 'oct-food',
          type: 'expense',
          amountRial: 4000,
          date: DateTime(2026, 10, 31, 23, 59),
          categoryId: 'cat-food',
        ).toBody(),
      );
      const budget = ExpenseBudget(
        start: '2026-11-01',
        categoryId: 'cat-food',
        amountRial: 10000,
      );
      await store.put('budget', budget.id, budget.toBody());
      await pumpScreen(tester, now: month);
      final row = find.byKey(const ValueKey('expenses-breakdown-cat-food'));
      await tester.ensureVisible(row);
      expect(
        find.descendant(
          of: row,
          matching: find.text('50% more than last month'),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(of: row, matching: find.text('Biggest increase')),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: row,
          matching: find.text('Budget left: 400 tomans'),
        ),
        findsOneWidget,
      );
      await tester.tap(find.byTooltip('Hide amounts'));
      await tester.pumpAndSettle();
      expect(
        find.descendant(
          of: row,
          matching: find.byType(LinearProgressIndicator),
        ),
        findsNothing,
      );
      expect(
        find.descendant(of: row, matching: find.text('Biggest increase')),
        findsNothing,
      );
      expect(
        find.byKey(const ValueKey('expenses-category-budget-cat-food')),
        findsNothing,
      );
    },
  );
}
