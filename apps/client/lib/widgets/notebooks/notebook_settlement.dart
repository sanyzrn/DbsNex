part of 'notebook_screen.dart';

/// The money story of an order on its own record: what was agreed, what has
/// actually been paid and by which pieces, and what is still open — one card,
/// always the form's own live numbers, never a second copy of the last save.
///
/// It replaced two things that said less and could disagree: the static
/// ledger recap, which kept showing the saved amounts while the person was
/// already editing, and the bare footnote at the end of the form, which
/// repeated the total and the balance as plain text. One card, one place,
/// and the tap takes the person to the payment fields it is talking about.
///
/// Only templates that mark `orderAmounts` render it; every other family
/// keeps exactly the recap it had.
class _NotebookOrderSettlement extends StatelessWidget {
  const _NotebookOrderSettlement({
    required this.body,
    required this.onEditPayments,
    this.onLogPayment,
    this.onLogCost,
  });

  /// The form's own values — the card is never shown the stored record
  /// instead, because a balance that lags behind the screen being edited is
  /// a misread waiting to happen.
  final Map<String, Object?> body;

  /// Opens the optional details and takes the form to the first of the
  /// money fields, so the number a person just read is one tap from being
  /// the number they are about to change. Null when there is nothing to
  /// reveal and the card is only telling.
  final VoidCallback? onEditPayments;

  /// Writes a payment through the form's own payments rows, in one tap —
  /// the quick log (2.9.18). Null when the form keeps no payments table.
  final VoidCallback? onLogPayment;

  /// Writes a cost through the form's own cost rows — a repair's parts, a
  /// project's expenses. Null when the form keeps no such table.
  final VoidCallback? onLogCost;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final words = notebookScreenStrings;
    final settlement = notebookOrderSettlement(body);
    final muted = scheme.onSurfaceVariant;
    return Padding(
      key: const ValueKey('notebook-order-settlement'),
      padding: const EdgeInsetsDirectional.only(bottom: NexSpacing.md),
      child: Material(
        color: scheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(NexRadius.lg),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onEditPayments,
          child: Semantics(
            button: onEditPayments != null,
            label: onEditPayments == null
                ? null
                : words(context, 'settlementEdit'),
            child: Padding(
              padding: const EdgeInsetsDirectional.all(NexSpacing.md),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Icon(
                        Icons.payments_outlined,
                        size: 20,
                        color: scheme.primary,
                      ),
                      const SizedBox(width: NexSpacing.sm),
                      Expanded(
                        child: Text(
                          words(context, 'settlementTitle'),
                          style: theme.textTheme.titleSmall,
                        ),
                      ),
                      const SizedBox(width: NexSpacing.xs),
                      Flexible(
                        fit: FlexFit.loose,
                        child: _stateMark(context, settlement.state),
                      ),
                    ],
                  ),
                  const SizedBox(height: NexSpacing.sm),
                  ..._ledger(context, settlement),
                  if (onLogPayment != null || onLogCost != null) ...[
                    Padding(
                      padding: const EdgeInsetsDirectional.only(
                        top: NexSpacing.xs,
                      ),
                      child: Wrap(
                        spacing: NexSpacing.sm,
                        children: [
                          if (onLogPayment != null)
                            TextButton.icon(
                              key: const ValueKey('notebook-log-payment'),
                              onPressed: onLogPayment,
                              icon: const Icon(Icons.south_west),
                              label: Text(words(context, 'logPayment')),
                            ),
                          if (onLogCost != null)
                            TextButton.icon(
                              key: const ValueKey('notebook-log-cost'),
                              onPressed: onLogCost,
                              icon: const Icon(Icons.shopping_cart_outlined),
                              label: Text(words(context, 'logCost')),
                            ),
                        ],
                      ),
                    ),
                  ],
                  if (onEditPayments != null) ...[
                    Padding(
                      padding: const EdgeInsetsDirectional.only(
                        top: NexSpacing.sm,
                      ),
                      child: Divider(height: 1, color: scheme.outlineVariant),
                    ),
                    Padding(
                      padding: const EdgeInsetsDirectional.only(
                        top: NexSpacing.sm,
                      ),
                      child: Row(
                        children: [
                          Icon(
                            Icons.edit_outlined,
                            size: 16,
                            color: scheme.primary,
                          ),
                          const SizedBox(width: NexSpacing.xs),
                          Expanded(
                            child: Text(
                              words(context, 'settlementEdit'),
                              style: theme.textTheme.labelMedium?.copyWith(
                                color: scheme.primary,
                              ),
                            ),
                          ),
                          Icon(Icons.chevron_right, size: 18, color: muted),
                        ],
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  /// The mark of the state, read before any number: the words, with an icon,
  /// on a tint — never colour alone.
  Widget _stateMark(BuildContext context, NotebookOrderState state) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final words = notebookScreenStrings;
    final (label, icon, background, foreground) = switch (state) {
      NotebookOrderState.noTotal => (
        words(context, 'settlementNoTotal'),
        Icons.layers_clear_outlined,
        scheme.surfaceContainerHigh,
        scheme.onSurfaceVariant,
      ),
      NotebookOrderState.itemsUnpriced => (
        words(context, 'settlementUnpriced'),
        Icons.rule_outlined,
        scheme.surfaceContainerHigh,
        scheme.onSurfaceVariant,
      ),
      NotebookOrderState.unpaid => (
        words(context, 'settlementNothingPaid'),
        Icons.radio_button_unchecked,
        scheme.surfaceContainerHigh,
        scheme.onSurfaceVariant,
      ),
      NotebookOrderState.awaitingAmount => (
        words(context, 'settlementAwaiting'),
        Icons.warning_amber_outlined,
        scheme.errorContainer,
        scheme.onErrorContainer,
      ),
      NotebookOrderState.partial => (
        words(context, 'settlementPartial'),
        Icons.schedule_outlined,
        scheme.secondaryContainer,
        scheme.onSecondaryContainer,
      ),
      NotebookOrderState.settled => (
        words(context, 'settlementSettled'),
        Icons.check_circle_outline,
        scheme.primaryContainer,
        scheme.onPrimaryContainer,
      ),
      NotebookOrderState.overpaid => (
        words(context, 'settlementOverpaid'),
        Icons.warning_amber_outlined,
        scheme.errorContainer,
        scheme.onErrorContainer,
      ),
    };
    return Container(
      padding: const EdgeInsetsDirectional.symmetric(
        horizontal: NexSpacing.xs,
        vertical: 2,
      ),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(NexRadius.sm),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: foreground),
          const SizedBox(width: 4),
          Flexible(
            child: Text(
              label,
              // Two lines, not one with an ellipsis: on a narrow phone at
              // large text the state word is the first thing read, and
              // cutting it off («مبلغ کل ثبت نشده» → «مبلغ کل…») loses it.
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.labelSmall?.copyWith(color: foreground),
            ),
          ),
        ],
      ),
    );
  }

  /// The ledger: total with where it came from, paid with the pieces it is
  /// made of, and the balance — or the words that say why a line is not
  /// there. Lines drop out rather than show a number that carries no
  /// meaning: a settled order says «Paid in full» instead of a zero.
  List<Widget> _ledger(
    BuildContext context,
    NotebookOrderSettlement settlement,
  ) {
    final theme = Theme.of(context);
    final words = notebookScreenStrings;
    final l10n = AppLocalizations.of(context);
    final muted = theme.colorScheme.onSurfaceVariant;
    final total = settlement.total;
    final paid = settlement.paid;
    final balance = settlement.balance;
    final state = settlement.state;
    if (total == null) {
      return [
        Padding(
          padding: const EdgeInsetsDirectional.only(bottom: 2),
          child: Text(
            words(
              context,
              state == NotebookOrderState.itemsUnpriced
                  ? 'settlementUnpricedHint'
                  : 'settlementNoTotalHint',
            ),
            style: theme.textTheme.bodySmall?.copyWith(color: muted),
          ),
        ),
      ];
    }
    String amountText(BigInt value) => nexTomanText(value, l10n);
    String counted(String one, String many, int n) =>
        words(context, n == 1 ? one : many, {'n': n});
    // The amounts hide together or show together — a hidden total beside
    // a visible balance would say less than either alone.
    final masked = notebookAmountsHidden(context);
    String shown(BigInt value) =>
        masked ? notebookMaskedAmount : amountText(value);
    // The count words carry their own singular: «۱ payment» against
    // «2 payments», and Persian needs neither.
    final paymentRows = settlement.paymentRows;
    final paymentsSum = settlement.paymentsSum;
    final paymentsPart = paymentsSum == null
        ? counted(
            'settlementPaymentsCountOne',
            'settlementPaymentsCount',
            paymentRows,
          )
        : words(
            context,
            paymentRows == 1 ? 'settlementPaymentsOne' : 'settlementPayments',
            {'n': paymentRows, 'amount': shown(paymentsSum)},
          );
    final parts = <String>[
      if (settlement.deposit != null && settlement.deposit != BigInt.zero)
        words(context, 'settlementDeposit', {
          'amount': shown(settlement.deposit!),
        }),
      if (paymentRows > 0) paymentsPart,
    ];
    final fill = state == NotebookOrderState.unpaid
        ? 0.0
        : paid != null && total > BigInt.zero
        ? (paid.toDouble() / total.toDouble()).clamp(0.0, 1.0).toDouble()
        : null;
    final basis = settlement.manualTotal
        ? words(context, 'settlementManualTotal')
        : settlement.amountTotal
        ? words(context, 'settlementAgreedAmount')
        : counted(
            'settlementFromItemsOne',
            'settlementFromItems',
            settlement.itemRows,
          );
    return [
      _amountRow(context, words(context, 'settlementTotalLabel'), shown(total)),
      Padding(
        padding: const EdgeInsetsDirectional.only(bottom: NexSpacing.xs),
        // The count is already Persian digits, through the string table.
        child: Text(
          basis,
          style: theme.textTheme.bodySmall?.copyWith(color: muted),
        ),
      ),
      if (paid != null)
        _amountRow(context, words(context, 'settlementPaidLabel'), shown(paid)),
      // The fill: how much of the total the paid pieces already cover,
      // pictured under the Paid line. An unpaid order shows the empty
      // track rather than nothing — «nothing paid yet» is a position on
      // this same scale — while an unfinished payment row hides it,
      // because no honest proportion exists yet. Clamped, so an
      // overpayment fills the track and still says so in the row below.
      if (fill != null)
        ExcludeSemantics(
          child: Padding(
            padding: const EdgeInsetsDirectional.only(bottom: NexSpacing.xs),
            child: LinearProgressIndicator(
              key: const ValueKey('notebook-order-settlement-progress'),
              value: fill,
              color: state == NotebookOrderState.overpaid
                  ? theme.colorScheme.error
                  : null,
            ),
          ),
        ),
      // The pieces of what was paid — also the ones a person must finish
      // counting when a payment row has no amount yet.
      if (parts.isNotEmpty)
        Padding(
          padding: const EdgeInsetsDirectional.only(bottom: NexSpacing.xs),
          child: Text(
            parts.join(' · '),
            semanticsLabel: masked
                ? parts
                      .join(' · ')
                      .replaceAll(
                        notebookMaskedAmount,
                        words(context, 'amountHidden'),
                      )
                : null,
            style: theme.textTheme.bodySmall?.copyWith(color: muted),
          ),
        ),
      if (balance != null && balance.isNegative)
        _amountRow(
          context,
          words(context, 'settlementOverpaidBy'),
          shown(balance.abs()),
          color: theme.colorScheme.error,
        )
      else if (balance != null && balance != BigInt.zero)
        _amountRow(
          context,
          words(context, 'settlementBalanceLabel'),
          shown(balance),
          strong: true,
        ),
    ];
  }

  /// One line of the ledger: the label where the sentence begins and the
  /// amount where it ends, in the reading direction — a mirror of itself in
  /// Persian, with no fixed width, so a large type size or a long amount
  /// wraps instead of clipping.
  Widget _amountRow(
    BuildContext context,
    String label,
    String amount, {
    bool strong = false,
    Color? color,
  }) {
    final theme = Theme.of(context);
    final muted = theme.colorScheme.onSurfaceVariant;
    return Padding(
      padding: const EdgeInsetsDirectional.only(bottom: 2),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            flex: 1,
            child: Text(
              label,
              style: theme.textTheme.bodySmall?.copyWith(color: color ?? muted),
            ),
          ),
          const SizedBox(width: NexSpacing.xs),
          Expanded(
            flex: 2,
            child: Text(
              amount,
              semanticsLabel: amount == notebookMaskedAmount
                  ? notebookScreenStrings(context, 'amountHidden')
                  : null,
              textAlign: TextAlign.end,
              style: strong
                  ? theme.textTheme.titleMedium?.copyWith(
                      color: color,
                      fontWeight: FontWeight.w600,
                    )
                  : theme.textTheme.labelLarge?.copyWith(color: color),
            ),
          ),
        ],
      ),
    );
  }
}
