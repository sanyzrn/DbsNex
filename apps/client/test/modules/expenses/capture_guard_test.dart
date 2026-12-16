import 'package:flutter_test/flutter_test.dart';
import 'package:nex_client/modules/expenses/controller.dart';
import 'package:nex_client/modules/expenses/expense_capture.dart';
import 'package:nex_client/modules/expenses/models.dart';
import 'package:nex_client/modules/expenses/money.dart';
import 'package:nex_client/modules/module_api.dart';

import '../../support/nex_harness.dart';

ExpenseTx _tx(
  String id,
  DateTime date, {
  String type = 'expense',
  String? note,
  String? account,
  String? category = 'cat-food',
  int amount = 1200,
}) => ExpenseTx(
  id: id,
  date: date,
  amountRial: amount,
  type: type,
  note: note,
  account: account,
  categoryId: category,
);

void main() {
  test('matches only likely manual duplicates and keeps the nearest', () {
    final date = DateTime(2026, 11, 27, 8);
    final proposed = _tx('new', date);
    final closest = _tx('close', date.add(const Duration(minutes: 2)));
    final later = _tx('late', date.add(const Duration(minutes: 16)));
    final yesterday = _tx('past', date.subtract(const Duration(days: 1)));
    final otherKind = _tx('income', date, type: 'income');
    final otherAccount = _tx('card', date, account: 'Card');
    final otherCategory = _tx('rent', date, category: 'cat-rent');
    expect(
      possibleExpenseDuplicate(proposed, [
        later,
        yesterday,
        otherKind,
        otherAccount,
        otherCategory,
      ]),
      isNull,
    );
    expect(possibleExpenseDuplicate(proposed, [later, closest]), closest);
    // Fold Persian/Arabic letter variants and whitespace without changing stored text.
    final note = _tx('note', date, note: 'خرید کیک');
    final same = _tx('same', later.date, note: '  خريد  كيك   ');
    expect(possibleExpenseDuplicate(note, [same]), same);
    expect(possibleExpenseDuplicate(note, [note]), isNull);
  });

  test(
    'recent categories are unique, scoped to type and skip removed categories',
    () {
      final date = DateTime(2026, 11, 27);
      expect(
        recentExpenseCategoryIds(
          [
            _tx('food', date),
            _tx('food-older', date.subtract(const Duration(days: 3))),
            _tx(
              'rent',
              date.subtract(const Duration(days: 1)),
              category: 'cat-rent',
            ),
            _tx('deleted-category', date, category: 'deleted'),
            _tx('salary', date, category: 'cat-salary', type: 'income'),
          ],
          type: 'expense',
          knownCategories: ['cat-rent', 'cat-food', 'cat-salary'],
        ),
        ['cat-food', 'cat-rent'],
      );
    },
  );

  test('aggregate format remains exact beyond a machine integer', () {
    expect(
      formatExpenseTotalAmount(
        BigInt.parse('100000000000000000001'),
        ExpenseUnit.toman,
        persian: false,
      ),
      '10,000,000,000,000,000,000.1 tomans',
    );
  });

  test(
    'concurrent taps can only log one occurrence of the same recurring entry',
    () async {
      final h = await NexTestHarness.create(name: 'expense_occurrence_');
      addTearDown(h.dispose);
      final store = NexModuleStore(h.services, 'expenses');
      final controller = ExpensesController(store);
      addTearDown(controller.dispose);
      const template = ExpenseTemplate(
        id: 'rent',
        label: 'Rent',
        type: 'expense',
        amountRial: 1200,
        day: 1,
      );
      final day = DateTime(2026, 11, 1);
      final result = await Future.wait([
        controller.logTemplate(template, dueDay: day),
        controller.logTemplate(template, dueDay: day),
      ]);
      expect(result.whereType<String>(), hasLength(1));
      expect(await store.list('tx'), hasLength(1));
      expect(controller.lastWriteError, isNull);
    },
  );
}
