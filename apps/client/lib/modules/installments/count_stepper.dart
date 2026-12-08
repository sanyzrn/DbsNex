import 'package:flutter/material.dart';

import 'strings.dart';

/// A labelled − value + stepper for the number of instalments: no keyboard,
/// no typed digits to parse, no Persian-digit traps — one tap moves the
/// count by one and the limits are the rule, not a validation message.
class InstalmentCountStepper extends StatelessWidget {
  const InstalmentCountStepper({
    super.key,
    required this.value,
    required this.onChanged,
    this.enabled = true,
  });

  /// The current count; clamped to 1–120, the schedule's own limits.
  final int value;
  final ValueChanged<int> onChanged;
  final bool enabled;

  static const minimum = 1, maximum = 120;

  void _step(int delta) {
    final next = (value + delta).clamp(minimum, maximum);
    if (next != value) onChanged(next);
  }

  @override
  Widget build(BuildContext context) {
    final s = installmentsStrings;
    final theme = Theme.of(context);
    return Semantics(
      label: s(context, 'count'),
      value: '$value',
      increasedValue: s(context, 'countMore'),
      decreasedValue: s(context, 'countFewer'),
      child: Row(
        children: [
          IconButton(
            key: const ValueKey('installments-count-minus'),
            tooltip: s(context, 'countFewer'),
            onPressed: enabled && value > minimum ? () => _step(-1) : null,
            icon: const Icon(Icons.remove_circle_outline),
          ),
          Expanded(
            child: Center(
              child: Text(
                '$value',
                key: const ValueKey('installments-count'),
                style: theme.textTheme.titleLarge,
              ),
            ),
          ),
          IconButton(
            key: const ValueKey('installments-count-plus'),
            tooltip: s(context, 'countMore'),
            onPressed: enabled && value < maximum ? () => _step(1) : null,
            icon: const Icon(Icons.add_circle_outline),
          ),
        ],
      ),
    );
  }
}
