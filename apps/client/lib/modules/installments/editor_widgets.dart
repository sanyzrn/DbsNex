import 'package:flutter/material.dart';
import 'package:nex_client/modules/module_api.dart';

import 'irr_unit.dart';
import 'model.dart';
import 'money_format.dart';
import 'strings.dart';
import 'widgets.dart';

/// One editable row of the schedule preview.
class InstallmentRowDraft {
  InstallmentRowDraft(this.id, String amount, String due, String deadline)
    : amount = NexMoneyController(text: amount),
      due = TextEditingController(text: due),
      deadline = TextEditingController(text: deadline);
  final String id;
  final NexMoneyController amount;
  final TextEditingController due, deadline;
  void dispose() {
    amount.dispose();
    due.dispose();
    deadline.dispose();
  }
}

/// A money field in the record's own unit. The controller is the kit's
/// grouping controller; the parser is the reference's exact one, so a pasted
/// or Persian-digit amount never turns into a different number.
class InstallmentAmountField extends StatelessWidget {
  const InstallmentAmountField({
    super.key,
    this.fieldKey,
    required this.controller,
    required this.label,
    required this.unit,
    this.onChanged,
    this.enabled = true,
  });

  final Key? fieldKey;
  final TextEditingController controller;
  final String label, unit;
  final VoidCallback? onChanged;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final persian = NexModuleStrings.persian(context);
    final parsed = parseAmount(
      controller.text,
      'IRR',
      0,
      IrrUnit.fromKey(unit),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TextField(
          key: fieldKey,
          controller: controller,
          enabled: enabled,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          textDirection: TextDirection.ltr,
          textAlign: TextAlign.start,
          decoration: InputDecoration(
            labelText: label,
            suffixText: installmentsStrings(context, unit),
          ),
          onChanged: (_) => onChanged?.call(),
        ),
        if (parsed != null && parsed > 0)
          Padding(
            padding: const EdgeInsetsDirectional.only(
              start: NexSpacing.xs,
              top: NexSpacing.xs,
            ),
            child: Text(
              formatAmountWords(
                parsed,
                'IRR',
                0,
                persian,
                IrrUnit.fromKey(unit),
              ),
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ),
      ],
    );
  }
}

/// A civil date field with the shared calendar button. The stored text is
/// always Gregorian `YYYY-MM-DD`; the Jalali reader sees the same day under
/// the field through the kit's own helper.
class InstallmentDateField extends StatelessWidget {
  const InstallmentDateField({
    super.key,
    this.fieldKey,
    required this.controller,
    required this.label,
    this.onChanged,
    this.helper,
  });
  final Key? fieldKey;
  final TextEditingController controller;
  final String label;
  final VoidCallback? onChanged;
  final String? helper;

  @override
  Widget build(BuildContext context) => NexModuleDateEntry(
    controller: controller,
    parseDay: instalmentTypedDay,
    onPicked: onChanged,
    child: TextField(
      key: fieldKey,
      controller: controller,
      keyboardType: TextInputType.datetime,
      textDirection: TextDirection.ltr,
      decoration: InputDecoration(
        labelText: label,
        helperText: helper,
        helperMaxLines: 2,
      ),
      onChanged: (_) => onChanged?.call(),
    ),
  );
}

/// What the rows add up to against what was agreed. The difference is on
/// screen before Save, never discovered as a rejected record.
class ScheduleSummary extends StatelessWidget {
  const ScheduleSummary({
    super.key,
    required this.rows,
    required this.total,
    required this.down,
    required this.unit,
  });
  final List<InstallmentRowDraft> rows;
  final BigInt total, down;
  final String unit;

  BigInt get _rowsSum => rows.fold(
    BigInt.zero,
    (sum, row) =>
        sum +
        BigInt.from(
          parseAmount(row.amount.text, 'IRR', 0, IrrUnit.fromKey(unit)) ?? 0,
        ),
  );

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final s = installmentsStrings;
    final expected = total - down;
    final difference = _rowsSum - expected;
    Widget line(String label, BigInt amount, {Color? color}) => Padding(
      padding: const EdgeInsets.symmetric(vertical: NexSpacing.xs / 2),
      child: Row(
        children: [
          Expanded(
            child: Text(
              label,
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ),
          Text(
            instalmentMoney(context, amount, unit),
            style: theme.textTheme.bodyMedium?.copyWith(color: color),
          ),
        ],
      ),
    );
    return NexPanel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          line(s(context, 'sumRows'), _rowsSum),
          if (down > BigInt.zero) line(s(context, 'downPayment'), down),
          line(
            s(context, 'difference'),
            difference,
            color: difference == BigInt.zero
                ? theme.colorScheme.primary
                : theme.colorScheme.error,
          ),
        ],
      ),
    );
  }
}

class InstallmentRowCard extends StatelessWidget {
  const InstallmentRowCard({
    super.key,
    required this.index,
    required this.row,
    required this.unit,
    required this.onChanged,
    this.onRemove,
  });
  final int index;
  final InstallmentRowDraft row;
  final String unit;
  final VoidCallback onChanged;
  final VoidCallback? onRemove;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final s = installmentsStrings;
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
                  if (onRemove != null)
                    IconButton(
                      tooltip: s(context, 'removeRow'),
                      onPressed: onRemove,
                      icon: const Icon(Icons.remove_circle_outline),
                    ),
                ],
              ),
              const SizedBox(height: NexSpacing.sm),
              InstallmentAmountField(
                controller: row.amount,
                label: s(context, 'rowAmount'),
                unit: unit,
                onChanged: onChanged,
              ),
              const SizedBox(height: NexSpacing.sm),
              InstallmentDateField(
                controller: row.due,
                label: s(context, 'rowDue'),
                onChanged: onChanged,
              ),
              const SizedBox(height: NexSpacing.sm),
              InstallmentDateField(
                controller: row.deadline,
                label:
                    '${s(context, 'rowDeadline')} (${s(context, 'deadlineOptional')})',
                helper: s(context, 'noDeadline'),
                onChanged: onChanged,
              ),
              if (row.deadline.text.trim().isNotEmpty)
                Align(
                  alignment: AlignmentDirectional.centerEnd,
                  child: TextButton(
                    onPressed: () {
                      row.deadline.clear();
                      onChanged();
                    },
                    child: Text(s(context, 'clearRange')),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class InstallmentReminderFields extends StatelessWidget {
  const InstallmentReminderFields({
    super.key,
    required this.remind,
    required this.days,
    required this.remindDeadline,
    required this.privateAlert,
    required this.onChanged,
    required this.onRemind,
    required this.onDays,
    required this.onDeadline,
    required this.onPrivate,
  });
  final bool remind, remindDeadline, privateAlert;
  final Set<int> days;
  final VoidCallback onChanged;
  final ValueChanged<bool> onRemind, onDeadline, onPrivate;
  final ValueChanged<Set<int>> onDays;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final s = installmentsStrings;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        NexShelfHeading(
          icon: Icons.notifications_none,
          title: s(context, 'reminders'),
        ),
        SwitchListTile(
          key: const ValueKey('installments-remind'),
          contentPadding: EdgeInsets.zero,
          title: Text(s(context, 'reminderLead')),
          subtitle: Text(s(context, 'remindersHint')),
          value: remind,
          onChanged: (v) {
            onRemind(v);
            onChanged();
          },
        ),
        if (remind) ...[
          Wrap(
            spacing: NexSpacing.sm,
            children: [
              for (final day in const [0, 1, 2, 3, 7, 14, 30])
                FilterChip(
                  key: ValueKey('installments-day-$day'),
                  label: Text(
                    day == 0
                        ? s(context, 'reminderToday')
                        : s(context, 'reminderDays', {'n': day}),
                  ),
                  selected: days.contains(day),
                  onSelected: (selected) {
                    final next = {...days};
                    if (selected) {
                      next.add(day);
                    } else {
                      next.remove(day);
                    }
                    onDays(next);
                    onChanged();
                  },
                ),
            ],
          ),
          SwitchListTile(
            key: const ValueKey('installments-remind-deadline'),
            contentPadding: EdgeInsets.zero,
            title: Text(s(context, 'reminderDeadline')),
            value: remindDeadline,
            onChanged: (v) {
              onDeadline(v);
              onChanged();
            },
          ),
          SwitchListTile(
            key: const ValueKey('installments-remind-private'),
            contentPadding: EdgeInsets.zero,
            title: Text(s(context, 'reminderPrivate')),
            subtitle: Text(
              s(context, 'reminderPrivateHint'),
              style: theme.textTheme.bodySmall,
            ),
            value: privateAlert,
            onChanged: (v) {
              onPrivate(v);
              onChanged();
            },
          ),
        ],
      ],
    );
  }
}
