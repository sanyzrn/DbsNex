import 'package:flutter/material.dart';
import 'package:nex_client/modules/module_api.dart';

import 'expenses_fields.dart';
import 'models.dart';
import 'strings.dart';

class ExpenseRecentCategories extends StatelessWidget {
  const ExpenseRecentCategories({
    super.key,
    required this.categories,
    required this.customCategories,
    required this.selected,
    required this.onSelect,
  });

  final List<String> categories;
  final List<ExpenseCategory> customCategories;
  final String? selected;
  final ValueChanged<String> onSelect;

  @override
  Widget build(BuildContext context) {
    if (categories.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: NexSpacing.sm),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            expenseStrings(context, 'recentCategories'),
            style: Theme.of(context).textTheme.labelMedium,
          ),
          const SizedBox(height: NexSpacing.xs),
          Wrap(
            spacing: NexSpacing.xs,
            runSpacing: NexSpacing.xs,
            children: [
              for (final id in categories)
                ChoiceChip(
                  key: ValueKey('expenses-quick-category-$id'),
                  label: Text(categoryNameOf(context, id, customCategories)),
                  selected: selected == id,
                  onSelected: (_) => onSelect(id),
                ),
            ],
          ),
        ],
      ),
    );
  }
}
