import 'package:flutter/material.dart';
import 'package:nex_client/modules/module_api.dart';

import 'editor_widgets.dart';
import 'irr_unit.dart';
import 'model.dart';
import 'money_format.dart';
import 'strings.dart';
import 'widgets.dart';

class AdjustDraft {
  const AdjustDraft({
    required this.kind,
    required this.day,
    required this.note,
    required this.pending,
    this.amountRial,
    this.newDue,
    this.newDeadline,
  });
  final String kind;
  final DateTime day;
  final String note;
  final bool pending;
  final BigInt? amountRial;
  final DateTime? newDue;
  final DateTime? newDeadline;
}

Future<AdjustDraft?> showAdjustSheet(
  BuildContext context, {
  required String unit,
  required DateTime due,
  DateTime? deadline,
  DateTime? today,
}) => nexShowSheet<AdjustDraft>(
  context: context,
  builder: (_) => AdjustSheet(
    unit: unit,
    due: due,
    deadline: deadline,
    today: today ?? DateTime.now(),
  ),
  dismissible: false,
  swipeToClose: true,
);

class AdjustSheet extends StatefulWidget {
  const AdjustSheet({
    super.key,
    required this.unit,
    required this.due,
    required this.deadline,
    required this.today,
  });
  final String unit;
  final DateTime due, today;
  final DateTime? deadline;

  @override
  State<AdjustSheet> createState() => _AdjustSheetState();
}

class _AdjustSheetState extends State<AdjustSheet> {
  String _kind = 'refund';
  final _amount = NexMoneyController();
  late final _day = TextEditingController(text: instalmentDayKey(widget.today));
  late final _newDue = TextEditingController(
    text: instalmentDayKey(widget.due),
  );
  late final _newDeadline = TextEditingController(
    text: widget.deadline == null ? '' : instalmentDayKey(widget.deadline!),
  );
  final _note = TextEditingController();
  bool _pending = false;
  String? _error;

  @override
  void dispose() {
    _amount.dispose();
    _day.dispose();
    _newDue.dispose();
    _newDeadline.dispose();
    _note.dispose();
    super.dispose();
  }

  bool get _needsAmount =>
      _kind == 'refund' || _kind == 'reduction' || _kind == 'fee';

  void _save() {
    final day = instalmentTypedDay(_day.text);
    if (day == null) {
      setState(() => _error = installmentsStrings(context, 'validationDates'));
      return;
    }
    BigInt? amount;
    if (_needsAmount) {
      final value = parseAmount(
        _amount.text,
        'IRR',
        0,
        IrrUnit.fromKey(widget.unit),
      );
      if (value == null || value <= 0) {
        setState(
          () => _error = installmentsStrings(context, 'validationRowAmount'),
        );
        return;
      }
      amount = BigInt.from(value);
    }
    DateTime? newDue, newDeadline;
    if (_kind == 'reschedule') {
      newDue = instalmentTypedDay(_newDue.text);
      if (newDue == null) {
        setState(
          () => _error = installmentsStrings(context, 'validationDates'),
        );
        return;
      }
      if (_newDeadline.text.trim().isNotEmpty) {
        newDeadline = instalmentTypedDay(_newDeadline.text);
        if (newDeadline == null || newDeadline.isBefore(newDue)) {
          setState(
            () => _error = installmentsStrings(context, 'validationDeadline'),
          );
          return;
        }
      }
    }
    Navigator.pop(
      context,
      AdjustDraft(
        // The choice is labelled by its word-table key («cancelRow»); the
        // event the repository accepts is the model's own «cancel».
        kind: _kind == 'cancelRow' ? 'cancel' : _kind,
        day: day,
        note: _note.text.trim(),
        pending: _pending,
        amountRial: amount,
        newDue: newDue,
        newDeadline: newDeadline,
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
          Text(s(context, 'adjust'), style: theme.textTheme.titleLarge),
          const SizedBox(height: NexSpacing.md),
          Text(
            s(context, 'adjustmentKind'),
            style: theme.textTheme.labelMedium,
          ),
          const SizedBox(height: NexSpacing.xs),
          InstallmentChoices(
            values: const [
              'refund',
              'reduction',
              'fee',
              'cancelRow',
              'reschedule',
            ],
            value: _kind,
            onChanged: (v) => setState(() => _kind = v),
          ),
          const SizedBox(height: NexSpacing.md),
          if (_needsAmount) ...[
            InstallmentAmountField(
              key: const ValueKey('adjust-amount'),
              controller: _amount,
              label: s(context, 'adjustmentAmount'),
              unit: widget.unit,
            ),
            const SizedBox(height: NexSpacing.sm),
          ],
          if (_kind == 'reschedule') ...[
            InstallmentDateField(
              key: const ValueKey('adjust-due'),
              controller: _newDue,
              label: s(context, 'newDue'),
            ),
            const SizedBox(height: NexSpacing.sm),
            InstallmentDateField(
              key: const ValueKey('adjust-deadline'),
              controller: _newDeadline,
              label:
                  '${s(context, 'newDeadline')} (${s(context, 'deadlineOptional')})',
              helper: s(context, 'noDeadline'),
            ),
            const SizedBox(height: NexSpacing.sm),
          ],
          InstallmentDateField(
            controller: _day,
            label: s(context, 'eventDate'),
          ),
          const SizedBox(height: NexSpacing.sm),
          NexTextField(
            controller: _note,
            minLines: 1,
            maxLines: 3,
            decoration: InputDecoration(
              labelText:
                  '${s(context, 'adjustmentNote')} (${s(context, 'optional')})',
            ),
          ),
          if (_kind != 'reschedule')
            SwitchListTile(
              key: const ValueKey('adjust-pending'),
              contentPadding: EdgeInsets.zero,
              title: Text(s(context, 'pendingAdjustment')),
              subtitle: Text(
                s(context, 'pendingAdjustmentHint'),
                style: theme.textTheme.bodySmall,
              ),
              value: _pending,
              onChanged: (v) => setState(() => _pending = v),
            ),
          if (_error != null)
            Text(_error!, style: TextStyle(color: theme.colorScheme.error)),
          const SizedBox(height: NexSpacing.md),
          FilledButton.icon(
            key: const ValueKey('adjust-save'),
            onPressed: _save,
            icon: const Icon(Icons.check),
            label: Text(s(context, 'save')),
          ),
        ],
      ),
    );
  }
}
