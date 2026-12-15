import 'package:flutter/material.dart';
import 'package:nex_client/modules/module_api.dart';

import 'editor_widgets.dart';
import 'irr_unit.dart';
import 'model.dart';
import 'money_format.dart';
import 'strings.dart';
import 'widgets.dart';

/// The values a payment sheet opens with when a person corrects an entry
/// they already recorded. The entry itself stays in the history.
class PaymentPrefill {
  const PaymentPrefill({
    required this.amountRial,
    required this.day,
    this.note = '',
    this.receiptRef = '',
    this.pending = false,
  });

  final BigInt amountRial;
  final DateTime day;
  final String note, receiptRef;
  final bool pending;
}

class PaymentDraft {
  const PaymentDraft({
    required this.amountRial,
    required this.day,
    required this.note,
    required this.receiptRef,
    required this.pending,
    required this.unmatched,
  });
  final BigInt amountRial;
  final DateTime day;
  final String note, receiptRef;
  final bool pending, unmatched;
}

Future<PaymentDraft?> showPaymentSheet(
  BuildContext context, {
  required BigInt remaining,
  required BigInt available,
  required String unit,
  DateTime? today,
  String? title,
  int? index,
  int? count,
  DateTime? due,
  PaymentPrefill? prefill,
  bool correcting = false,
}) => nexShowSheet<PaymentDraft>(
  context: context,
  builder: (_) => PaymentSheet(
    remaining: remaining,
    available: available,
    unit: unit,
    today: today ?? DateTime.now(),
    title: title,
    index: index,
    count: count,
    due: due,
    prefill: prefill,
    correcting: correcting,
  ),
  dismissible: false,
  swipeToClose: true,
);

class PaymentSheet extends StatefulWidget {
  const PaymentSheet({
    super.key,
    required this.remaining,
    required this.available,
    required this.unit,
    required this.today,
    this.title,
    this.index,
    this.count,
    this.due,
    this.prefill,
    this.correcting = false,
  });
  final BigInt remaining, available;
  final String unit;
  final DateTime today;

  /// The instalment this payment is for: what it is, its place in the
  /// schedule and its due date. Shown above the amount so a person pays the
  /// row they mean, not the one they guessed.
  final String? title;
  final int? index, count;
  final DateTime? due;

  /// The entry being corrected, when [correcting] is true.
  final PaymentPrefill? prefill;
  final bool correcting;

  @override
  State<PaymentSheet> createState() => _PaymentSheetState();
}

class _PaymentSheetState extends State<PaymentSheet> {
  // What can be matched now, not the whole remaining: a pending payment
  // already holds part of it, and a default that cannot be saved is a
  // form that starts with an error. When nothing is left to match, the
  // field starts empty and the note below it says why.
  late final _amount = NexMoneyController(
    text: widget.prefill != null
        ? amountInput(
            int.tryParse(widget.prefill!.amountRial.toString()) ?? 0,
            'IRR',
            0,
            IrrUnit.fromKey(widget.unit),
          )
        : widget.available > BigInt.zero
        ? amountInput(
            int.tryParse(widget.available.toString()) ?? 0,
            'IRR',
            0,
            IrrUnit.fromKey(widget.unit),
          )
        : '',
  );
  late final _day = TextEditingController(
    text: instalmentDayKey(widget.prefill?.day ?? widget.today),
  );
  late final _note = TextEditingController(text: widget.prefill?.note ?? '');
  late final _receipt = TextEditingController(
    text: widget.prefill?.receiptRef ?? '',
  );
  late bool _pending = widget.prefill?.pending ?? false;
  bool _unmatched = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _amount.addListener(_refresh);
  }

  @override
  void dispose() {
    _amount.removeListener(_refresh);
    _amount.dispose();
    _day.dispose();
    _note.dispose();
    _receipt.dispose();
    super.dispose();
  }

  void _refresh() {
    if (mounted) setState(() => _error = null);
  }

  BigInt? get _parsed {
    final value = parseAmount(
      _amount.text,
      'IRR',
      0,
      IrrUnit.fromKey(widget.unit),
    );
    return value == null ? null : BigInt.from(value);
  }

  void _fill(BigInt amount) {
    final value = int.tryParse(amount.toString());
    if (value == null) return;
    setState(() {
      _amount.text = amountInput(value, 'IRR', 0, IrrUnit.fromKey(widget.unit));
    });
  }

  void _save() {
    final amount = _parsed;
    final day = instalmentTypedDay(_day.text);
    if (amount == null || amount <= BigInt.zero) {
      setState(
        () => _error = installmentsStrings(context, 'validationRowAmount'),
      );
      return;
    }
    if (!_unmatched && amount > widget.available) {
      setState(
        () => _error = installmentsStrings(context, 'paymentNeedsMatch'),
      );
      return;
    }
    if (day == null) {
      setState(() => _error = installmentsStrings(context, 'validationDates'));
      return;
    }
    Navigator.pop(
      context,
      PaymentDraft(
        amountRial: amount,
        day: day,
        note: _note.text.trim(),
        receiptRef: _receipt.text.trim(),
        pending: _pending && !_unmatched,
        unmatched: _unmatched,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final s = installmentsStrings;
    final theme = Theme.of(context);
    final amount = _parsed;
    // Pending payments reserve capacity but do not reduce the open balance.
    final balanceAfter =
        widget.remaining - (_pending ? BigInt.zero : amount ?? BigInt.zero);
    final after = balanceAfter < BigInt.zero ? BigInt.zero : balanceAfter;
    return SafeArea(
      child: ListView(
        shrinkWrap: true,
        padding: const EdgeInsets.all(NexSpacing.md),
        children: [
          Text(
            s(context, widget.correcting ? 'correctPayment' : 'recordPayment'),
            style: theme.textTheme.titleLarge,
          ),
          const SizedBox(height: NexSpacing.xs),
          Text(
            s(context, 'manualRecorded'),
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
          if (widget.title != null && widget.title!.trim().isNotEmpty) ...[
            const SizedBox(height: NexSpacing.md),
            _PaymentContext(
              title: widget.title!.trim(),
              index: widget.index,
              count: widget.count,
              due: widget.due,
              remaining: widget.remaining,
              unit: widget.unit,
            ),
          ],
          if (widget.correcting) ...[
            const SizedBox(height: NexSpacing.sm),
            Text(
              s(context, 'correctPaymentHint'),
              key: const ValueKey('payment-correct-hint'),
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ],
          if (widget.available <= BigInt.zero && !widget.correcting) ...[
            const SizedBox(height: NexSpacing.sm),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(
                  Icons.info_outline,
                  size: 16,
                  color: theme.colorScheme.onSurfaceVariant,
                ),
                const SizedBox(width: NexSpacing.xs),
                Expanded(
                  child: Text(
                    s(context, 'paymentNoMatchLeft'),
                    key: const ValueKey('payment-no-match-left'),
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                ),
              ],
            ),
          ],
          const SizedBox(height: NexSpacing.md),
          InstallmentAmountField(
            key: const ValueKey('payment-amount'),
            controller: _amount,
            label: s(context, 'paymentAmount'),
            unit: widget.unit,
          ),
          if (!widget.correcting)
            Wrap(
              spacing: NexSpacing.xs,
              children: [
                TextButton(
                  key: const ValueKey('payment-full'),
                  // «Full» fills what can be matched now. When a pending
                  // payment already holds the rest, there is nothing to fill.
                  onPressed: widget.available <= BigInt.zero
                      ? null
                      : () => _fill(widget.available),
                  child: Text(s(context, 'paymentFull')),
                ),
                if (widget.available > BigInt.from(2))
                  TextButton(
                    key: const ValueKey('payment-half'),
                    onPressed: () => _fill(widget.available ~/ BigInt.from(2)),
                    child: Text(s(context, 'paymentHalf')),
                  ),
              ],
            ),
          if (amount != null &&
              amount > BigInt.zero &&
              amount <= widget.available &&
              !_unmatched)
            Padding(
              padding: const EdgeInsetsDirectional.only(
                start: NexSpacing.xs,
                bottom: NexSpacing.xs,
              ),
              child: Text(
                s(context, 'paymentRemainingAfter', {
                  'amount': instalmentMoney(context, after, widget.unit),
                }),
                key: const ValueKey('payment-after'),
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ),
          const SizedBox(height: NexSpacing.sm),
          InstallmentDateField(
            controller: _day,
            label: s(context, 'paymentDate'),
          ),
          const SizedBox(height: NexSpacing.sm),
          NexTextField(
            controller: _note,
            minLines: 1,
            maxLines: 2,
            decoration: InputDecoration(
              labelText:
                  '${s(context, 'paymentNote')} (${s(context, 'optional')})',
            ),
          ),
          const SizedBox(height: NexSpacing.sm),
          NexTextField(
            controller: _receipt,
            minLines: 1,
            maxLines: 2,
            decoration: InputDecoration(
              labelText:
                  '${s(context, 'paymentReceipt')} (${s(context, 'optional')})',
              helperText: s(context, 'receiptHint'),
              helperMaxLines: 2,
            ),
          ),
          if (!_unmatched)
            SwitchListTile(
              key: const ValueKey('payment-pending'),
              contentPadding: EdgeInsets.zero,
              title: Text(s(context, 'pendingPayment')),
              subtitle: Text(
                s(context, 'pendingPaymentHint'),
                style: theme.textTheme.bodySmall,
              ),
              value: _pending,
              onChanged: (v) => setState(() => _pending = v),
            ),
          if (!widget.correcting)
            CheckboxListTile(
              key: const ValueKey('payment-unmatched'),
              contentPadding: EdgeInsets.zero,
              title: Text(s(context, 'unmatchedPayment')),
              subtitle: Text(s(context, 'unmatchedHint')),
              value: _unmatched,
              onChanged: (v) => setState(() {
                _unmatched = v ?? false;
                _error = null;
              }),
            ),
          if (_error != null)
            Text(
              _error!,
              key: const ValueKey('payment-error'),
              style: TextStyle(color: theme.colorScheme.error),
            ),
          const SizedBox(height: NexSpacing.md),
          FilledButton.icon(
            key: const ValueKey('payment-save'),
            onPressed: _save,
            icon: const Icon(Icons.check),
            label: Text(s(context, 'save')),
          ),
        ],
      ),
    );
  }
}

/// The instalment a payment sheet is for, stated once above the amount.
class _PaymentContext extends StatelessWidget {
  const _PaymentContext({
    required this.title,
    required this.index,
    required this.count,
    required this.due,
    required this.remaining,
    required this.unit,
  });

  final String title;
  final int? index, count;
  final DateTime? due;
  final BigInt remaining;
  final String unit;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final s = installmentsStrings;
    final place = index != null && count != null
        ? s(context, 'paymentRowOf', {'n': index! + 1, 'count': count})
        : null;
    return NexPanel(
      child: Padding(
        padding: const EdgeInsets.all(NexSpacing.sm),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(
                  Icons.credit_score_outlined,
                  size: 18,
                  color: theme.colorScheme.primary,
                ),
                const SizedBox(width: NexSpacing.xs),
                Expanded(
                  child: Text(
                    title,
                    style: theme.textTheme.titleSmall,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ),
            const SizedBox(height: NexSpacing.xs),
            Text(
              [
                ?place,
                if (due != null) nexModuleDateLabel(context, due!),
              ].join(' · '),
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: NexSpacing.xs),
            Text(
              '${s(context, 'remaining')}: ${instalmentMoney(context, remaining, unit)}',
              style: theme.textTheme.bodyMedium,
            ),
          ],
        ),
      ),
    );
  }
}
