import 'package:flutter/material.dart';
import 'package:nex_client/modules/module_api.dart';

import 'home_outlook.dart';
import 'strings.dart';
import 'totals.dart';
import 'widgets.dart';

/// The one summary: total remaining, how many payments that is, and — only
/// when there is overdue money — what is overdue. No second card repeats
/// it.
Widget instalmentHomeSummary(
  BuildContext context,
  InstallmentTotals totals,
  String unit,
) {
  final s = installmentsStrings;
  final theme = Theme.of(context);
  final totalText = instalmentMoney(context, totals.total, unit);
  final summaryDetail = [
    s(context, 'nextOf', {'n': totals.lines.length}),
    if (totals.overdue > BigInt.zero)
      '${s(context, 'overdue')}: ${instalmentMoney(context, totals.overdue, unit)}',
  ].join(' · ');
  return NexPanel(
    child: Padding(
      padding: const EdgeInsets.all(NexSpacing.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: [
              Expanded(
                child: Text(
                  s(context, 'totalRemaining'),
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              ),
              // Large text scales the total down rather than pushing it
              // off a narrow phone: the number is the point, and money is
              // never ellipsized away.
              Flexible(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: AlignmentDirectional.centerEnd,
                  child: Text(
                    totalText,
                    semanticsLabel: instalmentMoneySemantics(
                      context,
                      totalText,
                    ),
                    style: theme.textTheme.titleMedium?.copyWith(
                      color: theme.colorScheme.primary,
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: NexSpacing.xs),
          Text(
            summaryDetail,
            semanticsLabel: instalmentMoneySemantics(context, summaryDetail),
            style: theme.textTheme.bodySmall,
          ),
          InstallmentHomeOutlook(totals: totals, unit: unit),
        ],
      ),
    ),
  );
}
