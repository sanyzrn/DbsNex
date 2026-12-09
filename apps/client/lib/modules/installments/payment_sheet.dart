import 'package:flutter/material.dart';
import 'package:nex_client/modules/module_api.dart';

import 'editor_widgets.dart';
import 'irr_unit.dart';
import 'model.dart';
import 'money_format.dart';
import 'strings.dart';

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
}) => nexShowSheet<PaymentDraft>(
  context: context,
  builder: (_) => PaymentSheet(
    remaining: remaining,
    available: available,
    unit: unit,
    today: today ?? DateTime.now(),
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
  });
  final BigInt remaining, available;
  final String unit;
  final DateTime today;

  @override
  State<PaymentSheet> createState() => _PaymentSheetState();
}

class _PaymentSheetState extends State<PaymentSheet> {
  // What can be matched now, not the whole remaining: a pending payment
  // already holds part of it, and a default that cannot be saved is a
  // form that starts with an error. When nothing is left to match, the
  // field starts empty and the note below it says why.
  late final _amount = NexMoneyController(
    text: widget.available > BigInt.zero
        ? amountInput(
            int.tryParse(widget.available.toString()) ?? 0,
            'IRR',
            0,
            IrrUnit.fromKey(widget.unit),
          )
        : '',
  );
  late final _day = TextEditingController(text: instalmentDayKey(widget.today));
  final _note = TextEditingController();
  final _receipt = TextEditingController();
  bool _pending = false, _unmatched = false;
  String? _error;

  @override
  void dispose() {
    _amount.dispose();
    _day.dispose();
    _note.dispose();
    _receipt.dispose();
    super.dispose();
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
    return SafeArea(
      child: ListView(
        shrinkWrap: true,
        padding: const EdgeInsets.all(NexSpacing.md),
        children: [
          Text(s(context, 'recordPayment'), style: theme.textTheme.titleLarge),
          const SizedBox(height: NexSpacing.xs),
          Text(
            s(context, 'manualRecorded'),
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
          if (widget.available <= BigInt.zero) ...[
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
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: TextButton(
              key: const ValueKey('payment-full'),
              // «Full» fills what can be matched now. When a pending
              // payment already holds the rest, there is nothing to fill.
              onPressed: widget.available <= BigInt.zero
                  ? null
                  : () {
                      final value = int.tryParse(
                        widget.available.toString(),
                      );
                      if (value == null) return;
                      setState(() {
                        _amount.text = amountInput(
                          value,
                          'IRR',
                          0,
                          IrrUnit.fromKey(widget.unit),
                        );
                      });
                    },
              child: Text(s(context, 'paymentFull')),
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
            Text(_error!, style: TextStyle(color: theme.colorScheme.error)),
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
