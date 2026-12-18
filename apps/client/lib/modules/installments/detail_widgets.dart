import 'package:flutter/material.dart';
import 'package:nex_client/modules/module_api.dart';

import 'model.dart';
import 'strings.dart';
import 'widgets.dart';

/// The card above a record's schedule: who the instalment is with, what is
/// still owed today, and the facts that change how the record is read — a
/// statement's mode, a purchase a statement already counts, the archive
/// state. It states the same numbers the schedule below it derives, from the
/// same record.
class DetailSummaryPanel extends StatelessWidget {
  const DetailSummaryPanel({
    super.key,
    required this.record,
    required this.remaining,
    required this.today,
    required this.ownsDebt,
  });

  final InstalmentRecord record;
  final BigInt remaining;

  /// The day the page shows facts for; a row settled by a payment is done
  /// whatever the calendar says.
  final DateTime today;

  /// Whether this purchase owns its debt; one a statement already carries is
  /// shown but not counted twice.
  final bool ownsDebt;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final s = installmentsStrings;
    final returned = record.returnedAmount;
    return NexPanel(
      child: Padding(
        padding: const EdgeInsets.all(NexSpacing.md),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(
                  Icons.credit_score_outlined,
                  color: theme.colorScheme.primary,
                ),
                const SizedBox(width: NexSpacing.sm),
                Expanded(
                  child: Text(
                    record.title.isEmpty
                        ? instalmentProviderLabel(context, record)
                        : record.title,
                    style: theme.textTheme.titleMedium,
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
            const SizedBox(height: NexSpacing.xs),
            Text(
              instalmentProviderLabel(context, record),
              style: theme.textTheme.bodySmall,
            ),
            const SizedBox(height: NexSpacing.sm),
            Text(s(context, 'remaining'), style: theme.textTheme.labelMedium),
            Builder(
              builder: (context) {
                final text = instalmentMoney(context, remaining, record.unit);
                return Text(
                  text,
                  semanticsLabel: instalmentMoneySemantics(context, text),
                  style: theme.textTheme.headlineSmall,
                );
              },
            ),
            const SizedBox(height: NexSpacing.xs),
            if (returned > BigInt.zero)
              Builder(
                builder: (context) {
                  final text = s(context, 'returnReceivedTotal', {
                    'amount': instalmentMoney(context, returned, record.unit),
                  });
                  return Text(
                    text,
                    semanticsLabel: instalmentMoneySemantics(context, text),
                    style: theme.textTheme.bodySmall,
                  );
                },
              ),
            Builder(
              builder: (context) {
                final total = record.total ?? BigInt.zero;
                final cleared = total - remaining;
                final value = total <= BigInt.zero
                    ? 0.0
                    : (cleared <= BigInt.zero
                          ? 0.0
                          : cleared >= total
                          ? 1.0
                          : cleared.toDouble() / total.toDouble());
                final rows = record.rows;
                final done = rows
                    .where(
                      (row) =>
                          !record.isCancelled(row.id) &&
                          record.standing(row.id, today).remaining ==
                              BigInt.zero,
                    )
                    .length;
                return Row(
                  children: [
                    Expanded(
                      child: InstalmentProgressBar(value: value, height: 4),
                    ),
                    const SizedBox(width: NexSpacing.xs),
                    Text(
                      s(context, 'progressCount', {
                        'done': done,
                        'count': rows.length,
                      }),
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                );
              },
            ),
            if (record.kind == 'purchase' && !ownsDebt)
              Padding(
                padding: const EdgeInsets.only(top: NexSpacing.sm),
                child: Text(
                  s(context, 'notCounted'),
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              ),
            if (record.isStatement)
              Padding(
                padding: const EdgeInsets.only(top: NexSpacing.sm),
                child: Text(
                  s(
                    context,
                    record.mode == 'debt' ? 'debtStatement' : 'reconcileOnly',
                  ),
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              ),
            if (record.text('receiptRef').trim().isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: NexSpacing.sm),
                child: Text(
                  '${s(context, 'receiptRef')}: ${record.text('receiptRef')}',
                  style: theme.textTheme.bodySmall,
                ),
              ),
            if (record.archived)
              Padding(
                padding: const EdgeInsets.only(top: NexSpacing.sm),
                child: Text(
                  s(context, 'archivedHint'),
                  style: theme.textTheme.bodySmall,
                ),
              ),
          ],
        ),
      ),
    );
  }
}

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
                  Builder(
                    builder: (context) {
                      final text = instalmentMoney(
                        context,
                        standing.remaining,
                        record.unit,
                      );
                      return Text(
                        text,
                        semanticsLabel: instalmentMoneySemantics(context, text),
                        style: theme.textTheme.titleLarge,
                      );
                    },
                  ),
                  if (standing.paid > BigInt.zero)
                    Builder(
                      builder: (context) {
                        final text =
                            '${s(context, 'paidAmount')}: ${instalmentMoney(context, standing.paid, record.unit)}';
                        return Text(
                          text,
                          semanticsLabel: instalmentMoneySemantics(
                            context,
                            text,
                          ),
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: theme.colorScheme.onSurfaceVariant,
                          ),
                        );
                      },
                    ),
                  if (standing.adjusted > BigInt.zero)
                    Builder(
                      builder: (context) {
                        final text =
                            '${s(context, 'rowReduced')}: ${instalmentMoney(context, standing.adjusted, record.unit)}';
                        return Text(
                          text,
                          semanticsLabel: instalmentMoneySemantics(
                            context,
                            text,
                          ),
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: theme.colorScheme.onSurfaceVariant,
                          ),
                        );
                      },
                    ),
                  if (standing.fees > BigInt.zero)
                    Builder(
                      builder: (context) {
                        final text =
                            '${s(context, 'fee')}: ${instalmentMoney(context, standing.fees, record.unit)}';
                        return Text(
                          text,
                          semanticsLabel: instalmentMoneySemantics(
                            context,
                            text,
                          ),
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: theme.colorScheme.onSurfaceVariant,
                          ),
                        );
                      },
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
                      Builder(
                        builder: (context) {
                          final text =
                              '${s(context, event.kind == 'unmatchedPayment' ? 'unmatchedPayment' : 'statusPending')} · ${instalmentMoney(context, event.amountRial ?? BigInt.zero, record.unit)}';
                          return Text(
                            text,
                            semanticsLabel: instalmentMoneySemantics(
                              context,
                              text,
                            ),
                            style: theme.textTheme.bodySmall,
                          );
                        },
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
    this.onCorrect,
  });
  final InstalmentRecord record;
  final InstalmentEvent event;
  final VoidCallback onReverse;

  /// Opens a corrected payment for a confirmed entry. The old entry stays
  /// in the history and is reversed beside the new one.
  final VoidCallback? onCorrect;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final s = installmentsStrings;
    String kind(String id) => switch (id) {
      'payment' => 'eventPayment',
      'unmatchedPayment' => 'unmatchedPayment',
      'refund' => 'eventRefund',
      'return' =>
        event.amountRial == null ? 'returnSaved' : 'eventRefundReceived',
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
    final rowIndex = event.kind == 'cancel' || event.kind == 'reduction'
        ? record.rows.indexWhere((row) => row.id == event.rowId)
        : -1;
    final returnEffect =
        rowIndex >= 0 &&
        event.targetId != null &&
        record.events.any(
          (other) => other.id == event.targetId && other.kind == 'return',
        );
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
                  [
                    if (rowIndex >= 0)
                      s(context, 'rowNumber', {'n': rowIndex + 1}),
                    nexModuleDateLabel(context, event.day!),
                    s(context, status),
                  ].join(' · '),
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
                if (event.amountRial != null)
                  Builder(
                    builder: (context) {
                      final text = instalmentMoney(
                        context,
                        event.amountRial!,
                        record.unit,
                      );
                      return Text(
                        text,
                        semanticsLabel: instalmentMoneySemantics(context, text),
                        style: theme.textTheme.bodySmall,
                      );
                    },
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
          if (!event.voided &&
              event.kind == 'payment' &&
              !event.pending &&
              onCorrect != null)
            IconButton(
              key: ValueKey('installments-correct-${event.id}'),
              tooltip: s(context, 'correctPayment'),
              onPressed: onCorrect,
              icon: const Icon(Icons.edit_outlined),
            ),
          if (!event.voided && event.kind != 'reversal' && !returnEffect)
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
