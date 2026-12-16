import 'package:flutter/material.dart';
import 'package:nex_client/modules/module_api.dart';

import 'logic.dart';
import 'money.dart';
import 'strings.dart';

/// Category totals, a true comparison against the preceding month, and the
/// selected month's own limits. Tapping the category still filters records.
class ExpensesBreakdownPanel extends StatelessWidget {
  const ExpensesBreakdownPanel({
    super.key,
    required this.slices,
    required this.budgets,
    required this.canCompare,
    required this.expenseTotal,
    required this.unit,
    required this.categoryName,
    required this.onCategory,
    this.hidden = false,
  });

  final List<ExpenseCategorySlice> slices;
  final List<ExpenseBudgetStatus> budgets;
  final bool canCompare;
  final BigInt expenseTotal;
  final ExpenseUnit unit;
  final String Function(String) categoryName;
  final ValueChanged<String> onCategory;
  final bool hidden;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context), s = expenseStrings;
    final persian = NexModuleStrings.persian(context);
    final largest = slices.isEmpty ? BigInt.zero : slices.first.total;
    final budgetByCategory = {
      for (final status in budgets) ?status.budget.categoryId: status,
    };
    var largestIncrease = BigInt.zero;
    for (final slice in slices) {
      final increase = slice.total - slice.previous;
      if (increase > largestIncrease) largestIncrease = increase;
    }
    String money(BigInt rials) =>
        formatExpenseTotalAmount(rials, unit, persian: persian);
    return NexPanel(
      title: s(context, 'spendingByCategory'),
      icon: Icons.donut_small_outlined,
      child: Column(
        children: [
          for (final slice in slices)
            Semantics(
              button: true,
              child: InkWell(
                key: ValueKey('expenses-breakdown-${slice.categoryId}'),
                onTap: () => onCategory(slice.categoryId),
                borderRadius: BorderRadius.circular(NexRadius.sm),
                child: Container(
                  constraints: const BoxConstraints(minHeight: 48),
                  padding: const EdgeInsets.symmetric(vertical: NexSpacing.sm),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        categoryName(slice.categoryId),
                        style: theme.textTheme.bodyLarge,
                      ),
                      if (hidden)
                        Text(s(context, 'hiddenAmount'))
                      else ...[
                        Wrap(
                          spacing: NexSpacing.sm,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            Text(
                              money(slice.total),
                              textDirection: TextDirection.ltr,
                            ),
                            Text(
                              s(context, 'percentSuffix', {
                                'p': expensePercentOf(
                                  slice.total,
                                  expenseTotal,
                                ),
                              }),
                              style: theme.textTheme.bodySmall,
                            ),
                          ],
                        ),
                        if (canCompare) ...[
                          Text(
                            slice.percent == null
                                ? s(context, 'categoryNewSpending')
                                : s(
                                    context,
                                    slice.direction == 0
                                        ? 'categorySame'
                                        : slice.direction > 0
                                        ? 'categoryMore'
                                        : 'categoryLess',
                                    {'pct': slice.percent!},
                                  ),
                            key: ValueKey(
                              'expenses-change-${slice.categoryId}',
                            ),
                            style: theme.textTheme.bodySmall,
                          ),
                          if (largestIncrease > BigInt.zero &&
                              slice.total - slice.previous == largestIncrease)
                            Text(
                              s(context, 'categoryBiggestIncrease'),
                              style: theme.textTheme.labelMedium?.copyWith(
                                color: theme.colorScheme.primary,
                              ),
                            ),
                        ],
                        if (budgetByCategory[slice.categoryId]
                            case final budget?)
                          Text(
                            s(
                              context,
                              budget.isOver
                                  ? 'categoryBudgetOver'
                                  : 'categoryBudgetLeft',
                              {'amount': money(budget.left.abs())},
                            ),
                            key: ValueKey(
                              'expenses-category-budget-${slice.categoryId}',
                            ),
                            style: theme.textTheme.bodySmall,
                          ),
                        const SizedBox(height: NexSpacing.xs),
                        ExcludeSemantics(
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(NexRadius.xs),
                            child: LinearProgressIndicator(
                              value: expenseProgress(slice.total, largest),
                              minHeight: 6,
                              backgroundColor:
                                  theme.colorScheme.surfaceContainerHighest,
                              valueColor: AlwaysStoppedAnimation(
                                NexHue.teal.of(theme.brightness),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
