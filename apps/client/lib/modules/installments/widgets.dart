import 'package:flutter/material.dart';
import 'package:nex_client/modules/module_api.dart';

import 'dues.dart';
import 'irr_unit.dart';
import 'model.dart';
import 'money_format.dart';
import 'plans.dart';
import 'privacy.dart';
import 'strings.dart';

String instalmentProviderName(BuildContext context, String id) =>
    installmentsStrings(context, switch (id) {
      'snappay' => 'providerSnappay',
      'digipay' => 'providerDigipay',
      'torobpay' => 'providerTorobpay',
      _ => 'providerOther',
    });

/// The name a record's provider is shown by: the name the person gave it,
/// when they gave one, and the built-in provider's name otherwise. Old
/// generic "other" records keep reading "Other provider".
String instalmentProviderLabel(BuildContext context, InstalmentRecord record) {
  final own = record.provider == 'other' ? record.providerName.trim() : '';
  return own.isEmpty ? instalmentProviderName(context, record.provider) : own;
}

/// The same label without a context, for the reminder body.
String instalmentProviderText(InstalmentRecord record, AppLocalizations l10n) {
  final own = record.provider == 'other' ? record.providerName.trim() : '';
  return own.isEmpty
      ? installmentsStrings.text(l10n, switch (record.provider) {
          'snappay' => 'providerSnappay',
          'digipay' => 'providerDigipay',
          'torobpay' => 'providerTorobpay',
          _ => 'providerOther',
        })
      : own;
}

/// How far a due date is, in the words a person says: today, tomorrow, one
/// day late, or a count. A single day never reads «1 days».
String instalmentDueLabel(BuildContext context, DateTime today, DateTime due) {
  final delta = instalmentDaysBetween(today, due);
  if (delta == 0) return installmentsStrings(context, 'dueToday');
  if (delta == 1) return installmentsStrings(context, 'tomorrow');
  if (delta == -1) return installmentsStrings(context, 'oneDayLate');
  return installmentsStrings(context, delta < 0 ? 'late' : 'days', {
    'n': delta.abs(),
  });
}

String instalmentStatusName(BuildContext context, RowStanding standing) {
  if (standing.cancelled) {
    return installmentsStrings(context, 'statusCancelled');
  }
  if (standing.isPaid && standing.adjusted > BigInt.zero) {
    return installmentsStrings(
      context,
      standing.paid > BigInt.zero ? 'statusSettled' : 'rowReduced',
    );
  }
  // The word tables say statusFuture, statusDueToday, … — a raw
  // 'status_${…}' lookup shows the key itself, never the words.
  final status = standing.status;
  final key =
      'status${status.isEmpty ? '' : status[0].toUpperCase()}${status.substring(1)}';
  return installmentsStrings(context, key);
}

String instalmentMoney(BuildContext context, BigInt rial, String unit) {
  if (instalmentHidden(context)) return '••••';
  final persian = NexModuleStrings.persian(context);
  return formatIrrAmount(rial, persian, IrrUnit.fromKey(unit));
}

/// Replaces masked bullet placeholders with a spoken "Amount hidden" label so
/// TalkBack never reads raw bullets aloud.
String? instalmentMoneySemantics(BuildContext context, String rendered) =>
    rendered.contains('••••')
    ? rendered.replaceAll('••••', installmentsStrings(context, 'amountHidden'))
    : null;

Color instalmentStatusColor(BuildContext context, RowStanding standing) {
  final scheme = Theme.of(context).colorScheme;
  if (standing.cancelled) return scheme.outline;
  return switch (standing.status) {
    'overdue' => scheme.error,
    'dueToday' => scheme.primary,
    'inGrace' => scheme.tertiary,
    'paid' => scheme.primary,
    _ => scheme.onSurfaceVariant,
  };
}

/// A quiet bar for how much of a plan is cleared. It is drawn from the same
/// remaining figure the rows below it add up to.
class InstalmentProgressBar extends StatelessWidget {
  const InstalmentProgressBar({
    super.key,
    required this.value,
    this.height = 6,
  });
  final double value;
  final double height;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return ClipRRect(
      borderRadius: BorderRadius.circular(NexRadius.xl),
      child: LinearProgressIndicator(
        value: value.clamp(0, 1),
        minHeight: height,
        backgroundColor: scheme.surfaceContainerHighest,
        color: scheme.primary,
        semanticsLabel: installmentsStrings(context, 'progressLabel'),
      ),
    );
  }
}

class InstallmentChoices extends StatelessWidget {
  const InstallmentChoices({
    super.key,
    required this.values,
    required this.value,
    required this.onChanged,
    this.prefix = '',
  });
  final List<String> values;
  final String value, prefix;
  final ValueChanged<String>? onChanged;

  /// The label key for one choice: with a prefix it is camelCase
  /// (provider + snappay → providerSnappay, mode + debt → modeDebt);
  /// without one the value is the key itself (toman, refund, all).
  static String keyFor(String prefix, String v) => prefix.isEmpty
      ? v
      : '$prefix${v.isEmpty ? '' : v[0].toUpperCase()}${v.substring(1)}';

  @override
  Widget build(BuildContext context) => NexAdaptiveSegments<String>(
    segments: [
      for (final v in values)
        ButtonSegment(
          value: v,
          label: Text(installmentsStrings(context, keyFor(prefix, v))),
        ),
    ],
    selected: {value},
    onSelectionChanged: onChanged == null ? null : (v) => onChanged!(v.first),
  );
}

class InstalmentStatusChip extends StatelessWidget {
  const InstalmentStatusChip({super.key, required this.standing});
  final RowStanding standing;

  @override
  Widget build(BuildContext context) {
    final color = instalmentStatusColor(context, standing);
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: NexSpacing.sm,
        vertical: 2,
      ),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(NexRadius.xl),
      ),
      child: Text(
        instalmentStatusName(context, standing),
        style: Theme.of(context).textTheme.labelSmall?.copyWith(color: color),
      ),
    );
  }
}

/// One payment in the dashboard's scan list, as a compact row: what it is,
/// who provides it, how much is left or how much was actually paid, when it
/// is due, and whether the deadline is different — everything a decision
/// needs, without a second card saying the same thing again.
class InstalmentLineTile extends StatelessWidget {
  const InstalmentLineTile({
    super.key,
    required this.line,
    required this.today,
    required this.onTap,
    this.onPay,
  });

  final InstallmentLine line;
  final DateTime today;
  final VoidCallback onTap;

  /// Records a payment for this row without opening the record first.
  final VoidCallback? onPay;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final s = installmentsStrings;
    final standing = line.standing;
    final money = instalmentMoney(
      context,
      standing.remaining,
      line.record.unit,
    );
    // A closed row says what actually happened to it — an amount really
    // paid, or a reduction that settled it — never a bare zero that reads
    // like a mistake. The face value is never substituted for a payment
    // that was not recorded.
    final closedLine = standing.cancelled
        ? null
        : standing.paid > BigInt.zero
        ? '${s(context, 'paidAmount')}: ${instalmentMoney(context, standing.paid, line.record.unit)}'
        : standing.adjusted > BigInt.zero
        ? '${s(context, 'rowReduced')}: ${instalmentMoney(context, standing.adjusted, line.record.unit)}'
        : money;
    return Padding(
      padding: const EdgeInsets.only(bottom: NexSpacing.sm),
      child: NexPanel(
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(NexRadius.lg),
          child: Padding(
            padding: const EdgeInsets.all(NexSpacing.md),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(
                      Icons.credit_score_outlined,
                      size: 20,
                      color: instalmentStatusColor(context, standing),
                    ),
                    const SizedBox(width: NexSpacing.sm),
                    Expanded(
                      child: NexTextDirection(
                        text: line.title,
                        child: Text(
                          line.title,
                          style: theme.textTheme.titleSmall,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ),
                    InstalmentStatusChip(standing: standing),
                  ],
                ),
                const SizedBox(height: NexSpacing.xs),
                Text(
                  instalmentProviderLabel(context, line.record),
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: NexSpacing.xs),
                // A cancelled row has no amount to show: the status chip
                // already says what happened, and a bare zero reads like a
                // mistake.
                if (closedLine != null)
                  Text(
                    closedLine,
                    semanticsLabel: instalmentMoneySemantics(
                      context,
                      closedLine,
                    ),
                    style: theme.textTheme.titleMedium,
                  ),
                const SizedBox(height: 2),
                Text(
                  '${nexModuleDateLabel(context, standing.due)} · ${instalmentDueLabel(context, today, standing.due)}',
                  style: theme.textTheme.bodySmall,
                ),
                if (standing.deadline != null)
                  Text(
                    installmentsStrings(context, 'deadlineAt', {
                      'date': nexModuleDateLabel(context, standing.deadline!),
                    }),
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                if (standing.isPartial || standing.isPending)
                  Wrap(
                    spacing: NexSpacing.xs,
                    children: [
                      if (standing.isPartial)
                        Chip(
                          label: Text(installmentsStrings(context, 'partial')),
                          visualDensity: VisualDensity.compact,
                        ),
                      if (standing.isPending)
                        Chip(
                          label: Text(
                            installmentsStrings(context, 'statusPending'),
                          ),
                          visualDensity: VisualDensity.compact,
                        ),
                    ],
                  ),
                if (onPay != null &&
                    standing.remaining > BigInt.zero &&
                    !standing.cancelled)
                  Align(
                    alignment: AlignmentDirectional.centerEnd,
                    child: TextButton.icon(
                      key: ValueKey('installments-line-pay-${standing.row.id}'),
                      onPressed: onPay,
                      icon: const Icon(Icons.payments_outlined, size: 18),
                      label: Text(s(context, 'quickPay')),
                    ),
                  ),
                if (line.record.archived)
                  Text(
                    installmentsStrings(context, 'archivedBadge'),
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: theme.colorScheme.outline,
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Opens records that have no visible dashboard line.
class InstallmentRecordTile extends StatelessWidget {
  const InstallmentRecordTile({
    super.key,
    required this.record,
    required this.today,
    required this.onTap,
  });
  final InstalmentRecord record;
  final DateTime today;
  final VoidCallback onTap;

  String _status() {
    if (record.isStatement) {
      return record.mode == 'debt' ? 'debtStatement' : 'reconcileOnly';
    }
    if (!record.valid) return 'invalidRecord';
    final standings = record.standings(today);
    if (standings.any((row) => row.remaining > BigInt.zero)) {
      return 'openPurchase';
    }
    if (standings.every((row) => row.cancelled)) return 'statusCancelled';
    if (standings.every((row) => !row.cancelled && row.paid == BigInt.zero)) {
      return 'rowReduced';
    }
    if (standings.every(
      (row) => !row.cancelled && row.adjusted == BigInt.zero,
    )) {
      return 'statusPaid';
    }
    return 'statusSettled';
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final s = installmentsStrings;
    return Padding(
      padding: const EdgeInsets.only(bottom: NexSpacing.sm),
      child: NexPanel(
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(NexRadius.lg),
          child: Padding(
            padding: const EdgeInsets.all(NexSpacing.md),
            child: Row(
              children: [
                Icon(
                  record.isStatement
                      ? Icons.receipt_long_outlined
                      : Icons.shopping_bag_outlined,
                  size: 20,
                  color: theme.colorScheme.onSurfaceVariant,
                ),
                const SizedBox(width: NexSpacing.sm),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        record.title.isEmpty
                            ? instalmentProviderLabel(context, record)
                            : record.title,
                        style: theme.textTheme.titleSmall,
                      ),
                      Text(
                        '${instalmentProviderLabel(context, record)} · ${s(context, _status())}',
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
                if (record.archived)
                  Text(
                    s(context, 'archivedBadge'),
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: theme.colorScheme.outline,
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// A day with more than one payment says so once, at its heading.
class InstalmentDayHeading extends StatelessWidget {
  const InstalmentDayHeading({
    super.key,
    required this.day,
    required this.count,
    required this.amount,
  });
  final DateTime day;
  final int count;
  final String amount;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsetsDirectional.only(
        top: NexSpacing.sm,
        bottom: NexSpacing.xs,
      ),
      child: Row(
        children: [
          Expanded(
            child: Text(
              nexModuleDateLabel(context, day),
              style: theme.textTheme.labelLarge,
            ),
          ),
          // A day that carries several payments says the whole sum: large
          // text scales it down instead of clipping it off the row.
          Flexible(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: AlignmentDirectional.centerEnd,
              child: Builder(
                builder: (context) {
                  final text = installmentsStrings(context, 'dayPayments', {
                    'n': count,
                    'amount': amount,
                  });
                  return Text(
                    text,
                    semanticsLabel: instalmentMoneySemantics(context, text),
                    style: theme.textTheme.labelMedium?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  );
                },
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// A purchase read as a plan: its progress, what is left, which instalment
/// comes first and the one action that settles it. The dashboard's purchase
/// view and nothing else draws it, so the schedule rows stay the place for
/// row-by-row work.
class InstallmentPlanCard extends StatelessWidget {
  const InstallmentPlanCard({
    super.key,
    required this.plan,
    required this.onTap,
    this.onPay,
  });

  final InstallmentPlan plan;
  final VoidCallback onTap;
  final VoidCallback? onPay;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final s = installmentsStrings;
    final record = plan.record;
    final next = plan.next;
    final overdue = plan.overdueCount > 0;
    return Padding(
      padding: const EdgeInsets.only(bottom: NexSpacing.sm),
      child: NexPanel(
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(NexRadius.lg),
          child: Padding(
            padding: const EdgeInsets.all(NexSpacing.md),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(
                      record.isStatement
                          ? Icons.receipt_long_outlined
                          : Icons.shopping_bag_outlined,
                      size: 20,
                      color: overdue
                          ? theme.colorScheme.error
                          : theme.colorScheme.primary,
                    ),
                    const SizedBox(width: NexSpacing.sm),
                    Expanded(
                      child: NexTextDirection(
                        text: record.title.trim().isEmpty
                            ? instalmentProviderLabel(context, record)
                            : record.title,
                        child: Text(
                          record.title.trim().isEmpty
                              ? instalmentProviderLabel(context, record)
                              : record.title,
                          style: theme.textTheme.titleSmall,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ),
                    if (record.archived)
                      Text(
                        s(context, 'archivedBadge'),
                        style: theme.textTheme.labelSmall?.copyWith(
                          color: theme.colorScheme.outline,
                        ),
                      )
                    else if (overdue)
                      InstalmentStatusChip(
                        standing: plan.standings.firstWhere(
                          (row) => row.isOverdue,
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 2),
                Text(
                  instalmentProviderLabel(context, record),
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: NexSpacing.sm),
                Wrap(
                  spacing: NexSpacing.sm,
                  runSpacing: NexSpacing.xs,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Builder(
                      builder: (context) {
                        final text = instalmentMoney(
                          context,
                          plan.remaining,
                          record.unit,
                        );
                        return Text(
                          text,
                          semanticsLabel: instalmentMoneySemantics(
                            context,
                            text,
                          ),
                          style: theme.textTheme.titleMedium,
                        );
                      },
                    ),
                    Text(
                      s(context, 'planProgress', {
                        'paid': instalmentMoney(
                          context,
                          plan.paidTotal,
                          record.unit,
                        ),
                        'total': instalmentMoney(
                          context,
                          plan.agreedTotal,
                          record.unit,
                        ),
                      }),
                      semanticsLabel: instalmentMoneySemantics(
                        context,
                        s(context, 'planProgress', {
                          'paid': instalmentMoney(
                            context,
                            plan.paidTotal,
                            record.unit,
                          ),
                          'total': instalmentMoney(
                            context,
                            plan.agreedTotal,
                            record.unit,
                          ),
                        }),
                      ),
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: NexSpacing.xs),
                InstalmentProgressBar(value: plan.progress),
                const SizedBox(height: NexSpacing.xs),
                Text(
                  s(context, 'planCounts', {
                    'done': plan.doneCount,
                    'count': plan.totalCount,
                  }),
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
                if (next != null)
                  Padding(
                    padding: const EdgeInsets.only(top: NexSpacing.xs),
                    child: Text(
                      '${s(context, 'nextDue')}: ${nexModuleDateLabel(context, next.due)} · ${instalmentDueLabel(context, plan.today, next.due)}',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: next.isOverdue ? theme.colorScheme.error : null,
                      ),
                    ),
                  )
                else
                  Padding(
                    padding: const EdgeInsets.only(top: NexSpacing.xs),
                    child: Text(
                      s(context, 'planSettled'),
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: theme.colorScheme.primary,
                      ),
                    ),
                  ),
                if (onPay != null && next != null)
                  Align(
                    alignment: AlignmentDirectional.centerEnd,
                    child: TextButton.icon(
                      key: ValueKey('installments-plan-pay-${next.row.id}'),
                      onPressed: onPay,
                      icon: const Icon(Icons.payments_outlined, size: 18),
                      label: Text(s(context, 'quickPay')),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
