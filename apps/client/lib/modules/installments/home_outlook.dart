import 'package:flutter/material.dart';
import 'package:nex_client/modules/module_api.dart';

import 'outlook.dart';
import 'privacy.dart';
import 'strings.dart';
import 'totals.dart';
import 'widgets.dart';

/// Kept collapsed inside the existing dashboard summary so the upcoming
/// payment and the purchase/date controls remain the first things people see.
class InstallmentHomeOutlook extends StatefulWidget {
  const InstallmentHomeOutlook({
    super.key,
    required this.totals,
    required this.unit,
  });

  final InstallmentTotals totals;
  final String unit;

  @override
  State<InstallmentHomeOutlook> createState() => _InstallmentHomeOutlookState();
}

class _InstallmentHomeOutlookState extends State<InstallmentHomeOutlook> {
  bool _expanded = false;

  @override
  Widget build(BuildContext context) {
    final s = installmentsStrings;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: Semantics(
            expanded: _expanded,
            child: TextButton.icon(
              key: const ValueKey('installments-outlook'),
              onPressed: () => setState(() => _expanded = !_expanded),
              icon: Icon(_expanded ? Icons.expand_less : Icons.expand_more),
              label: Text(s(context, 'outlookTitle')),
            ),
          ),
        ),
        AnimatedSize(
          duration: NexMotion.of(context, NexMotion.standard),
          curve: NexMotion.curve,
          alignment: Alignment.topCenter,
          child: _expanded
              ? _OutlookMonths(
                  months: installmentOutlook(widget.totals),
                  unit: widget.unit,
                )
              : const SizedBox.shrink(),
        ),
      ],
    );
  }
}

class _OutlookMonths extends StatelessWidget {
  const _OutlookMonths({required this.months, required this.unit});

  final List<InstallmentOutlookMonth> months;
  final String unit;

  @override
  Widget build(BuildContext context) {
    final s = installmentsStrings;
    final theme = Theme.of(context);
    final hidden = instalmentHidden(context);
    final peak = months.fold(
      BigInt.zero,
      (a, month) => month.remaining > a ? month.remaining : a,
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(s(context, 'outlookScope'), style: theme.textTheme.bodySmall),
        const SizedBox(height: NexSpacing.sm),
        if (peak == BigInt.zero)
          Text(s(context, 'outlookEmpty'), style: theme.textTheme.bodyMedium)
        else
          for (final month in months)
            _OutlookRow(month: month, peak: peak, unit: unit, hidden: hidden),
      ],
    );
  }
}

class _OutlookRow extends StatelessWidget {
  const _OutlookRow({
    required this.month,
    required this.peak,
    required this.unit,
    required this.hidden,
  });

  final InstallmentOutlookMonth month;
  final BigInt peak;
  final String unit;
  final bool hidden;

  @override
  Widget build(BuildContext context) {
    final s = installmentsStrings;
    final theme = Theme.of(context);
    final highest = !hidden && month.remaining == peak;
    final amount = instalmentMoney(context, month.remaining, unit);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: NexSpacing.sm),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: NexSpacing.sm,
            runSpacing: NexSpacing.xs,
            children: [
              Text(
                month.month.title(context),
                style: theme.textTheme.titleSmall,
              ),
              if (month.count > 0)
                Text(
                  amount,
                  key: ValueKey(
                    'installments-outlook-amount-${month.month.year}-${month.month.month}',
                  ),
                  semanticsLabel: instalmentMoneySemantics(context, amount),
                  style: theme.textTheme.titleSmall?.copyWith(
                    color: highest ? theme.colorScheme.primary : null,
                  ),
                ),
            ],
          ),
          Text(
            month.count == 0
                ? s(context, 'outlookNoDues')
                : [
                    s(context, 'outlookCount', {'n': month.count}),
                    if (highest) s(context, 'outlookPeak'),
                  ].join(' · '),
            style: theme.textTheme.bodySmall,
          ),
          // A hidden amount must not leak indirectly as a bar or peak badge.
          if (!hidden && month.count > 0) ...[
            const SizedBox(height: NexSpacing.xs),
            ExcludeSemantics(
              child: ClipRRect(
                borderRadius: BorderRadius.circular(NexRadius.xl),
                child: LinearProgressIndicator(
                  key: const ValueKey('installments-outlook-bar'),
                  value:
                      (month.remaining * BigInt.from(1000) ~/ peak).toInt() /
                      1000,
                  minHeight: NexSpacing.xs,
                  backgroundColor: theme.colorScheme.surfaceContainerHighest,
                  color: highest
                      ? theme.colorScheme.primary
                      : theme.colorScheme.outlineVariant,
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
