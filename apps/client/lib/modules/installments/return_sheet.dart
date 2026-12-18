import 'package:flutter/material.dart';
import 'package:nex_client/modules/module_api.dart';

import 'editor_widgets.dart';
import 'irr_unit.dart';
import 'model.dart';
import 'money_format.dart';
import 'strings.dart';
import 'widgets.dart';

typedef InstallmentReturnDraft = ({
  DateTime day,
  bool cancelOpen,
  String? rowId,
  BigInt? reduction,
  BigInt? received,
});

Future<InstallmentReturnDraft?> showInstallmentReturnSheet(
  BuildContext context, {
  required InstalmentRecord record,
  required DateTime today,
  required bool ownsDebt,
}) => nexShowSheet<InstallmentReturnDraft>(
  context: context,
  builder: (_) =>
      _ReturnSheet(record: record, today: today, ownsDebt: ownsDebt),
  dismissible: false,
  swipeToClose: true,
);

class _ReturnSheet extends StatefulWidget {
  const _ReturnSheet({
    required this.record,
    required this.today,
    required this.ownsDebt,
  });

  final InstalmentRecord record;
  final DateTime today;
  final bool ownsDebt;

  @override
  State<_ReturnSheet> createState() => _ReturnSheetState();
}

class _ReturnSheetState extends State<_ReturnSheet> {
  final _reduction = NexMoneyController();
  final _received = NexMoneyController();
  late final _day = TextEditingController(text: instalmentDayKey(widget.today));
  late final _standings = widget.record.standings(widget.today);
  late final _remaining = widget.record.remainingOn(widget.today);
  late final _reducible = [
    for (final (index, row) in _standings.indexed)
      if (row.reducible > BigInt.zero) index,
  ]..sort((a, b) => _standings[a].due.compareTo(_standings[b].due));
  late int _rowIndex = _reducible.first;
  String _effect = 'returnNoChange';
  String? _error;

  @override
  void dispose() {
    _reduction.dispose();
    _received.dispose();
    _day.dispose();
    super.dispose();
  }

  BigInt? _readAmount(NexMoneyController controller) {
    final amount = parseAmount(
      controller.text,
      'IRR',
      0,
      IrrUnit.fromKey(widget.record.unit),
    );
    return amount != null && amount > 0 ? BigInt.from(amount) : null;
  }

  void _save() {
    final day = instalmentTypedDay(_day.text);
    if (day == null) {
      setState(() => _error = 'validationDates');
      return;
    }
    final received = _readAmount(_received);
    if (_received.text.trim().isNotEmpty && received == null) {
      setState(() => _error = 'validationRowAmount');
      return;
    }
    String? rowId;
    BigInt? reduction;
    if (_effect == 'returnReduce') {
      final row = _standings[_rowIndex];
      rowId = row.row.id;
      reduction = _readAmount(_reduction);
      if (reduction == null || reduction > row.reducible) {
        setState(() => _error = 'returnInvalidReduction');
        return;
      }
    }
    Navigator.pop<InstallmentReturnDraft>(context, (
      day: day,
      cancelOpen: _effect == 'returnCancelOpen',
      rowId: rowId,
      reduction: reduction,
      received: received,
    ));
  }

  @override
  Widget build(BuildContext context) {
    final s = installmentsStrings;
    final theme = Theme.of(context);
    final unit = widget.record.unit;
    return ListView(
      key: const ValueKey('installments-return-form'),
      shrinkWrap: true,
      padding: const EdgeInsets.all(NexSpacing.md),
      children: [
        Text(s(context, 'recordReturn'), style: theme.textTheme.titleLarge),
        const SizedBox(height: NexSpacing.md),
        if (!widget.ownsDebt)
          Text(s(context, 'returnOnStatement'))
        else if (_remaining > BigInt.zero) ...[
          Text(
            s(context, 'returnDebtEffect'),
            style: theme.textTheme.labelLarge,
          ),
          const SizedBox(height: NexSpacing.xs),
          InstallmentChoices(
            values: [
              'returnNoChange',
              if (_reducible.isNotEmpty) 'returnReduce',
              'returnCancelOpen',
            ],
            value: _effect,
            onChanged: (effect) => setState(() {
              _effect = effect;
              _error = null;
            }),
          ),
          if (_effect == 'returnCancelOpen') ...[
            const SizedBox(height: NexSpacing.sm),
            Text(
              s(context, 'returnCancelSummary', {
                'amount': instalmentMoney(context, _remaining, unit),
              }),
            ),
          ],
          if (_effect == 'returnReduce') ...[
            const SizedBox(height: NexSpacing.sm),
            DropdownButtonFormField<int>(
              initialValue: _rowIndex,
              decoration: InputDecoration(labelText: s(context, 'returnRow')),
              borderRadius: nexDropdownRadius,
              dropdownColor: nexDropdownColor(context),
              isExpanded: true,
              items: [
                for (final index in _reducible)
                  DropdownMenuItem(
                    value: index,
                    child: Text(
                      '${s(context, 'rowNumber', {'n': index + 1})} · '
                      '${nexModuleDateLabel(context, _standings[index].due)}',
                    ),
                  ),
              ],
              onChanged: (index) => setState(() {
                _rowIndex = index!;
                _error = null;
              }),
            ),
            const SizedBox(height: NexSpacing.sm),
            InstallmentAmountField(
              fieldKey: const ValueKey('installments-return-reduction'),
              controller: _reduction,
              label: s(context, 'returnReduction'),
              unit: unit,
              onChanged: () => setState(() => _error = null),
            ),
            Text(
              s(context, 'returnReductionLimit', {
                'amount': instalmentMoney(
                  context,
                  _standings[_rowIndex].reducible,
                  unit,
                ),
              }),
              style: theme.textTheme.bodySmall,
            ),
          ],
        ],
        const SizedBox(height: NexSpacing.md),
        InstallmentAmountField(
          fieldKey: const ValueKey('installments-return-received'),
          controller: _received,
          label: s(context, 'returnReceived'),
          unit: unit,
          onChanged: () => setState(() => _error = null),
        ),
        Text(
          s(context, 'returnReceivedHint'),
          style: theme.textTheme.bodySmall,
        ),
        const SizedBox(height: NexSpacing.sm),
        InstallmentDateField(controller: _day, label: s(context, 'eventDate')),
        if (_error case final error?)
          Text(
            s(context, error),
            style: TextStyle(color: theme.colorScheme.error),
          ),
        const SizedBox(height: NexSpacing.md),
        FilledButton.icon(
          key: const ValueKey('installments-return-save'),
          onPressed: _save,
          icon: const Icon(Icons.check),
          label: Text(s(context, 'save')),
        ),
      ],
    );
  }
}
