import 'package:flutter/material.dart';
import 'package:nex_client/modules/module_api.dart';

import 'model.dart';
import 'strings.dart';
import 'widgets.dart';

class DetailRowTile extends StatelessWidget {
  const DetailRowTile({
    super.key,
    required this.record,
    required this.standing,
    required this.index,
    required this.onPay,
    required this.onAdjust,
    required this.onConfirm,
    required this.onDiscard,
  });
  final InstalmentRecord record;
  final RowStanding standing;
  final int index;
  final VoidCallback onPay, onAdjust;
  final void Function(String eventId) onConfirm, onDiscard;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final s = installmentsStrings;
    final pending = record.events
        .where((e) => e.rowId == standing.row.id && e.pending && !e.voided)
        .toList();
    return Padding(
      padding: const EdgeInsets.only(bottom: NexSpacing.sm),
      child: NexPanel(
        child: Padding(
          padding: const EdgeInsets.all(NexSpacing.md),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      s(context, 'rowNumber', {'n': index + 1}),
                      style: theme.textTheme.titleSmall,
                    ),
                  ),
                  InstalmentStatusChip(standing: standing),
                ],
              ),
              const SizedBox(height: NexSpacing.sm),
              // What is left, what was paid and any fee are one amount said
              // in parts: on a narrow phone they flow onto their own line
              // instead of clipping, and no money is ever ellipsized away.
              // A refund or a reduction is not a payment: it keeps its own
              // line, never folded into «Paid».
              Wrap(
                spacing: NexSpacing.sm,
                runSpacing: NexSpacing.xs,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Text(
                    instalmentMoney(context, standing.remaining, record.unit),
                    style: theme.textTheme.titleLarge,
                  ),
                  if (standing.paid > BigInt.zero)
                    Text(
                      '${s(context, 'paidAmount')}: ${instalmentMoney(context, standing.paid, record.unit)}',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                  if (standing.adjusted > BigInt.zero)
                    Text(
                      '${s(context, 'rowReduced')}: ${instalmentMoney(context, standing.adjusted, record.unit)}',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                  if (standing.fees > BigInt.zero)
                    Text(
                      '${s(context, 'fee')}: ${instalmentMoney(context, standing.fees, record.unit)}',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                ],
              ),
              const SizedBox(height: NexSpacing.xs),
              Text(
                '${s(context, 'rowDue')}: ${nexModuleDateLabel(context, standing.due)}',
                style: theme.textTheme.bodySmall,
              ),
              if (standing.deadline != null)
                Text(
                  s(context, 'deadlineAt', {
                    'date': nexModuleDateLabel(context, standing.deadline!),
                  }),
                  style: theme.textTheme.bodySmall,
                ),
              if (standing.cancelled)
                Padding(
                  padding: const EdgeInsets.only(top: NexSpacing.xs),
                  child: Text(
                    s(context, 'cancelledHint'),
                    style: theme.textTheme.bodySmall,
                  ),
                ),
              if (pending.isNotEmpty) ...[
                const SizedBox(height: NexSpacing.sm),
                for (final event in pending)
                  Wrap(
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      Text(
                        '${s(context, event.kind == 'unmatchedPayment' ? 'unmatchedPayment' : 'statusPending')} · ${instalmentMoney(context, event.amountRial ?? BigInt.zero, record.unit)}',
                        style: theme.textTheme.bodySmall,
                      ),
                      TextButton(
                        key: ValueKey('installments-confirm-${event.id}'),
                        onPressed: () => onConfirm(event.id),
                        child: Text(
                          s(
                            context,
                            event.kind == 'unmatchedPayment'
                                ? 'matchPayment'
                                : 'confirmPending',
                          ),
                        ),
                      ),
                      TextButton(
                        key: ValueKey('installments-discard-${event.id}'),
                        onPressed: () => onDiscard(event.id),
                        child: Text(s(context, 'discardPending')),
                      ),
                    ],
                  ),
              ],
              if (!standing.isPaid && !standing.cancelled)
                Wrap(
                  spacing: NexSpacing.sm,
                  children: [
                    TextButton.icon(
                      key: ValueKey('installments-pay-${standing.row.id}'),
                      onPressed: onPay,
                      icon: const Icon(Icons.payments_outlined),
                      label: Text(s(context, 'recordPayment')),
                    ),
                    TextButton.icon(
                      key: ValueKey('installments-adjust-${standing.row.id}'),
                      onPressed: onAdjust,
                      icon: const Icon(Icons.tune_outlined),
                      label: Text(s(context, 'adjust')),
                    ),
                  ],
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class DetailEventTile extends StatelessWidget {
  const DetailEventTile({
    super.key,
    required this.record,
    required this.event,
    required this.onReverse,
  });
  final InstalmentRecord record;
  final InstalmentEvent event;
  final VoidCallback onReverse;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final s = installmentsStrings;
    String kind(String id) => switch (id) {
      'payment' => 'eventPayment',
      'unmatchedPayment' => 'unmatchedPayment',
      'refund' => 'eventRefund',
      'reduction' => 'eventReduction',
      'fee' => 'eventFee',
      'cancel' => 'eventCancel',
      'reschedule' => 'eventReschedule',
      _ => 'eventReversal',
    };
    final status = event.voided
        ? 'eventVoided'
        : event.pending
        ? 'eventPending'
        : 'eventConfirmed';
    final color = event.voided
        ? theme.colorScheme.outline
        : event.pending
        ? theme.colorScheme.tertiary
        : theme.colorScheme.primary;
    return Padding(
      padding: const EdgeInsets.only(bottom: NexSpacing.xs),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            event.voided ? Icons.undo : Icons.history,
            size: 18,
            color: color,
          ),
          const SizedBox(width: NexSpacing.sm),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  s(context, kind(event.kind)),
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: event.voided ? theme.colorScheme.outline : null,
                  ),
                ),
                Text(
                  '${nexModuleDateLabel(context, event.day!)} · ${s(context, status)}',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
                if (event.amountRial != null)
                  Text(
                    instalmentMoney(context, event.amountRial!, record.unit),
                    style: theme.textTheme.bodySmall,
                  ),
                if (event.note.isNotEmpty)
                  Text(
                    event.note,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                if (event.receiptRef.isNotEmpty)
                  Text(
                    '${s(context, 'paymentReceipt')}: ${event.receiptRef}',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                if (event.newDue != null || event.newDeadline != null)
                  Text(
                    [
                      if (event.newDue != null)
                        '${s(context, 'newDue')}: ${nexModuleDateLabel(context, event.newDue!)}',
                      if (event.newDeadline != null &&
                          event.newDeadline!.isNotEmpty)
                        '${s(context, 'newDeadline')}: ${nexModuleDateLabel(context, DateTime.tryParse(event.newDeadline!)!)}',
                    ].join(' · '),
                    style: theme.textTheme.bodySmall,
                  ),
              ],
            ),
          ),
          if (!event.voided && event.kind != 'reversal')
            IconButton(
              key: ValueKey('installments-reverse-${event.id}'),
              tooltip: s(context, 'reverse'),
              onPressed: onReverse,
              icon: const Icon(Icons.undo_outlined),
            ),
        ],
      ),
    );
  }
}
