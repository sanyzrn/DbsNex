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
    hyphenated: true,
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

/// What the rows add up to against what was agreed. The total is on screen
/// before Save; the difference is shown only when there is one — a settled
/// schedule needs no arithmetic read back to the person who just built it.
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
    final rowsSum = _rowsSum;
    final difference = rowsSum + down - total;
    Widget line(String label, BigInt amount, {Color? color}) => Padding(
      padding: const EdgeInsets.symmetric(vertical: NexSpacing.xs / 2),
      child: Wrap(
        alignment: WrapAlignment.spaceBetween,
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: NexSpacing.sm,
        runSpacing: NexSpacing.xs,
        children: [
          Text(
            label,
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
          Builder(
            builder: (context) {
              final text = instalmentMoney(context, amount, unit);
              return Text(
                text,
                semanticsLabel: instalmentMoneySemantics(context, text),
                style: theme.textTheme.bodyMedium?.copyWith(color: color),
              );
            },
          ),
        ],
      ),
    );
    return NexPanel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          line(s(context, 'sumRows'), rowsSum),
          if (down > BigInt.zero) line(s(context, 'downPayment'), down),
          line(s(context, 'scheduleTotal'), rowsSum + down),
          // The difference appears only when it is not zero: an equal split
          // does not need its own zero pointed out.
          if (difference != BigInt.zero)
            line(
              s(context, 'difference'),
              difference,
              color: theme.colorScheme.error,
            ),
        ],
      ),
    );
  }
}

/// One instalment as a minimalist accordion row: collapsed, it says number,
/// amount and due date (and a deadline or a needs-attention mark when there
/// is one); expanded, it is the same editable fields as before. Expanding or
/// editing a row never rebuilds the schedule — only the fields above it do.
class InstallmentRowCard extends StatefulWidget {
  const InstallmentRowCard({
    super.key,
    required this.index,
    required this.row,
    required this.unit,
    required this.onChanged,
    this.onRemove,
    this.initiallyExpanded = true,
    this.forceExpanded = false,
  });

  final int index;
  final InstallmentRowDraft row;
  final String unit;
  final VoidCallback onChanged;
  final VoidCallback? onRemove;

  /// Whether this row starts open. A generated schedule previews collapsed;
  /// a row a person has just added starts open, ready for its values.
  final bool initiallyExpanded;

  /// Set by the editor when this row failed validation: the row opens and
  /// stays marked until the next attempt, so the error is never folded away.
  final bool forceExpanded;

  @override
  State<InstallmentRowCard> createState() => _InstallmentRowCardState();
}

class _InstallmentRowCardState extends State<InstallmentRowCard> {
  late bool _expanded = widget.initiallyExpanded;

  BigInt? get _amount {
    final value = parseAmount(
      widget.row.amount.text,
      'IRR',
      0,
      IrrUnit.fromKey(widget.unit),
    );
    return value == null ? null : BigInt.from(value);
  }

  DateTime? get _due => instalmentTypedDay(widget.row.due.text);

  DateTime? get _deadline => instalmentTypedDay(widget.row.deadline.text);

  /// Whether this row would not save as it stands: an amount that is not a
  /// positive number, a date that is not a day, or a deadline before the due
  /// date. Shown on the collapsed row as a mark, so nothing hides.
  bool get _invalid {
    final amount = _amount;
    final due = _due;
    if (amount == null || amount <= BigInt.zero) return true;
    if (due == null) return true;
    if (widget.row.deadline.text.trim().isNotEmpty) {
      final deadline = _deadline;
      if (deadline == null || deadline.isBefore(due)) return true;
    }
    return false;
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final s = installmentsStrings;
    final invalid = _invalid;
    final expanded = _expanded || widget.forceExpanded;
    final amount = _amount;
    final due = _due;
    final deadline = _deadline;
    final errorColor = theme.colorScheme.error;

    Widget header() => InkWell(
      onTap: () => setState(() => _expanded = !_expanded),
      borderRadius: BorderRadius.circular(NexRadius.lg),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: NexSpacing.xs),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    s(context, 'rowNumber', {'n': widget.index + 1}),
                    style: theme.textTheme.titleSmall,
                  ),
                ),
                if (invalid) ...[
                  Icon(Icons.error_outline, size: 18, color: errorColor),
                  const SizedBox(width: NexSpacing.xs),
                ],
                Icon(
                  expanded ? Icons.expand_less : Icons.expand_more,
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ],
            ),
            // The money and the day flow onto their own line on a narrow
            // phone instead of clipping — the same shape as the row on the
            // detail page, where no money is ever pushed off the screen.
            Wrap(
              spacing: NexSpacing.sm,
              runSpacing: NexSpacing.xs,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Builder(
                  builder: (context) {
                    final text = amount == null || amount <= BigInt.zero
                        ? s(context, 'rowNeedsAttention')
                        : instalmentMoney(context, amount, widget.unit);
                    return Text(
                      text,
                      semanticsLabel: instalmentMoneySemantics(context, text),
                      style: theme.textTheme.titleSmall?.copyWith(
                        color: invalid && amount == null ? errorColor : null,
                      ),
                    );
                  },
                ),
                if (due != null)
                  Text(
                    nexModuleDateLabel(context, due),
                    style: theme.textTheme.bodySmall,
                  ),
                if (widget.row.deadline.text.trim().isNotEmpty &&
                    deadline != null)
                  Icon(
                    Icons.schedule,
                    size: 14,
                    color: theme.colorScheme.tertiary,
                  ),
              ],
            ),
          ],
        ),
      ),
    );

    Widget fields() => Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        InstallmentAmountField(
          controller: widget.row.amount,
          label: s(context, 'rowAmount'),
          unit: widget.unit,
          onChanged: widget.onChanged,
        ),
        const SizedBox(height: NexSpacing.sm),
        InstallmentDateField(
          controller: widget.row.due,
          label: s(context, 'rowDue'),
          onChanged: widget.onChanged,
        ),
        const SizedBox(height: NexSpacing.sm),
        InstallmentDateField(
          controller: widget.row.deadline,
          label:
              '${s(context, 'rowDeadline')} (${s(context, 'deadlineOptional')})',
          helper: s(context, 'noDeadline'),
          onChanged: widget.onChanged,
        ),
        if (widget.row.deadline.text.trim().isNotEmpty)
          Align(
            alignment: AlignmentDirectional.centerEnd,
            child: TextButton(
              onPressed: () {
                widget.row.deadline.clear();
                widget.onChanged();
              },
              child: Text(s(context, 'clearRange')),
            ),
          ),
      ],
    );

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
                  Expanded(child: header()),
                  if (widget.onRemove != null)
                    IconButton(
                      tooltip: s(context, 'removeRow'),
                      onPressed: widget.onRemove,
                      icon: const Icon(Icons.remove_circle_outline),
                    ),
                ],
              ),
              AnimatedSize(
                duration: NexMotion.of(context, NexMotion.standard),
                curve: NexMotion.curve,
                alignment: AlignmentDirectional.topStart,
                child: expanded ? fields() : const SizedBox(width: 1),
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
