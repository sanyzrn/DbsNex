import 'package:flutter/material.dart';
import 'package:nex_client/modules/module_api.dart';

import 'count_stepper.dart';
import 'editor_widgets.dart';
import 'strings.dart';
import 'widgets.dart';

/// The two questions a fresh schedule asks, each on its own labelled row:
/// how many instalments, and which monthly rule builds their dates.
class InstalmentScheduleControls extends StatelessWidget {
  const InstalmentScheduleControls({
    super.key,
    required this.count,
    required this.mode,
    required this.locked,
    required this.onCount,
    required this.onMode,
  });

  final int count;

  /// `monthly`, `monthEnd` — or `manual`, an existing hand-entered schedule
  /// that is kept exactly as saved and shows no rule selected.
  final String mode;
  final bool locked;
  final ValueChanged<int> onCount;
  final ValueChanged<String> onMode;

  @override
  Widget build(BuildContext context) {
    final s = installmentsStrings;
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(s(context, 'count'), style: theme.textTheme.titleSmall),
        const SizedBox(height: NexSpacing.xs),
        InstalmentCountStepper(
          value: count,
          enabled: !locked,
          onChanged: onCount,
        ),
        const SizedBox(height: NexSpacing.sm),
        Text(s(context, 'scheduleMode'), style: theme.textTheme.titleSmall),
        const SizedBox(height: NexSpacing.xs),
        InstallmentChoices(
          // "Manual table" is not a third automatic rule: it is what a
          // hand-edited schedule is *kept as*. An existing manual record
          // shows no rule selected and its rows are kept exactly as saved.
          values: const ['monthly', 'monthEnd'],
          value: mode,
          prefix: 'rule',
          onChanged: locked ? null : (String v) => onMode(v),
        ),
        const SizedBox(height: NexSpacing.xs),
        Text(
          s(
            context,
            mode == 'manual'
                ? 'ruleManualKept'
                : mode == 'monthEnd'
                ? 'ruleMonthEndHint'
                : 'ruleMonthlyHint',
          ),
          style: theme.textTheme.bodySmall?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
        if (locked) ...[
          const SizedBox(height: NexSpacing.xs),
          Text(
            s(context, 'scheduleLocked'),
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
        ],
      ],
    );
  }
}

/// The schedule preview as the editor shows it: a header with the one
/// regenerate action, the running total, and the rows themselves as
/// collapsible summaries that open into their editing fields.
class InstalmentSchedulePreview extends StatelessWidget {
  const InstalmentSchedulePreview({
    super.key,
    required this.rows,
    required this.total,
    required this.down,
    required this.unit,
    required this.locked,
    required this.invalidRowId,
    required this.keepsRows,
    required this.schedulePending,
    required this.rowKey,
    required this.onRegenerate,
    required this.onRowChanged,
    required this.onRowRemoved,
    required this.onRowAdded,
  });

  final List<InstallmentRowDraft> rows;
  final BigInt total, down;
  final String unit;
  final bool locked;
  final String? invalidRowId;
  final bool keepsRows, schedulePending;
  final GlobalKey Function(String id) rowKey;
  final VoidCallback onRegenerate;
  final ValueChanged<InstallmentRowDraft> onRowChanged;
  final ValueChanged<InstallmentRowDraft> onRowRemoved;
  final VoidCallback onRowAdded;

  @override
  Widget build(BuildContext context) {
    final s = installmentsStrings;
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                s(context, 'schedulePreview'),
                style: theme.textTheme.titleSmall,
              ),
            ),
            // The action yields its line to the title on a narrow phone
            // instead of overflowing it: the label wraps, the button stays.
            if (!locked)
              Flexible(
                child: TextButton(
                  key: const ValueKey('installments-rebuild'),
                  onPressed: onRegenerate,
                  child: Text(s(context, 'regenerate')),
                ),
              ),
          ],
        ),
        if ((keepsRows || schedulePending) && !locked)
          Text(
            s(context, schedulePending ? 'schedulePending' : 'scheduleKept'),
            style: theme.textTheme.bodySmall,
          ),
        ScheduleSummary(rows: rows, total: total, down: down, unit: unit),
        for (final (index, row) in rows.indexed)
          InstallmentRowCard(
            key: rowKey(row.id),
            index: index,
            row: row,
            unit: unit,
            initiallyExpanded: false,
            forceExpanded: row.id == invalidRowId,
            onChanged: () => onRowChanged(row),
            onRemove: rows.length > 1 && !locked
                ? () => onRowRemoved(row)
                : null,
          ),
        TextButton.icon(
          key: const ValueKey('installments-add-row'),
          onPressed: locked ? null : onRowAdded,
          icon: const Icon(Icons.add),
          label: Text(s(context, 'addRow')),
        ),
      ],
    );
  }
}

/// The optional tail of the purchase form — purchase date, seller, order
/// number, note and receipt reference — behind the one "more details"
/// button that says what they are for.
class InstalmentPurchaseDetails extends StatelessWidget {
  const InstalmentPurchaseDetails({
    super.key,
    required this.open,
    required this.onToggle,
    required this.purchaseDate,
    required this.seller,
    required this.order,
    required this.note,
    required this.receipt,
    required this.onFieldChanged,
    required this.onDateChanged,
  });

  final bool open;
  final ValueChanged<bool> onToggle;
  final TextEditingController purchaseDate, seller, order, note, receipt;
  final VoidCallback onFieldChanged, onDateChanged;

  @override
  Widget build(BuildContext context) {
    final s = installmentsStrings;
    return NexMoreDetails(
      open: open,
      toggleKey: const ValueKey('installments-purchase-details'),
      onChanged: onToggle,
      title: s(context, 'purchaseDate'),
      hint: s(context, 'optional'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          InstallmentDateField(
            fieldKey: const ValueKey('installments-purchase-date'),
            controller: purchaseDate,
            label: s(context, 'purchaseDate'),
            onChanged: onDateChanged,
          ),
          const SizedBox(height: NexSpacing.sm),
          NexTextField(
            controller: seller,
            decoration: InputDecoration(
              labelText: '${s(context, 'seller')} (${s(context, 'optional')})',
            ),
            onChanged: (_) => onFieldChanged(),
          ),
          const SizedBox(height: NexSpacing.sm),
          NexTextField(
            controller: order,
            decoration: InputDecoration(
              labelText:
                  '${s(context, 'orderNumber')} (${s(context, 'optional')})',
            ),
            onChanged: (_) => onFieldChanged(),
          ),
          const SizedBox(height: NexSpacing.sm),
          NexTextField(
            controller: note,
            minLines: 1,
            maxLines: 3,
            decoration: InputDecoration(
              labelText: '${s(context, 'note')} (${s(context, 'optional')})',
            ),
            onChanged: (_) => onFieldChanged(),
          ),
          const SizedBox(height: NexSpacing.sm),
          NexTextField(
            controller: receipt,
            minLines: 1,
            maxLines: 2,
            decoration: InputDecoration(
              labelText:
                  '${s(context, 'receiptRef')} (${s(context, 'optional')})',
              helperText: s(context, 'receiptHint'),
              helperMaxLines: 3,
            ),
            onChanged: (_) => onFieldChanged(),
          ),
        ],
      ),
    );
  }
}

Future<bool> confirmKeepingInstalmentPreview(BuildContext context) async {
  final s = installmentsStrings;
  return await nexShowDialog<bool>(
        context: context,
        builder: (dialogContext) => NexAlertDialog(
          title: Text(s(dialogContext, 'keepPreviewTitle')),
          content: NexDialogBody(
            child: Text(s(dialogContext, 'keepPreviewBody')),
          ),
          actions: [
            TextButton(
              key: const ValueKey('installments-back-to-schedule'),
              onPressed: () => Navigator.pop(dialogContext, false),
              child: Text(s(dialogContext, 'backToSchedule')),
            ),
            TextButton(
              key: const ValueKey('installments-keep-preview'),
              onPressed: () => Navigator.pop(dialogContext, true),
              child: Text(s(dialogContext, 'keepPreview')),
            ),
          ],
        ),
      ) ==
      true;
}
