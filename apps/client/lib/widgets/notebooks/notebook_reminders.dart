part of 'notebook_screen.dart';

/// The reminder a record's own date and time stand for, as the person chose
/// to hear about it: off, at its moment, an hour before, a day before. The
/// choice is part of the record — it is written on save and armed with the
/// same save, so the reminder is always what the record now says, never a
/// memory of what it used to. The line under the segments says when the ring
/// would land, read as «3 days», «today» — the same words a due date is said
/// in, so a person sets a reminder knowing when it will arrive.
class _NotebookReminderSection extends StatelessWidget {
  const _NotebookReminderSection({
    required this.template,
    required this.raw,
    required this.choice,
    required this.onChoice,
    this.store,
    this.kind = 'page',
    this.recordId,
    this.initial,
  });

  final NotebookTemplate template;
  final Map<String, Object?> raw;
  final String choice;
  final ValueChanged<String> onChoice;

  /// The record's own store, id and day: present only on a record that
  /// exists, where the generic reminder control can offer a reminder of
  /// the record's own choosing — a moment of its own, beside the leads.
  final NexModuleStore? store;
  final String kind;
  final String? recordId;
  final DateTime? initial;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final words = notebookScreenStrings;
    final l10n = AppLocalizations.of(context);
    final leads = [
      for (final lead in NotebookReminderLead.values)
        (key: lead.key, label: lead.label.inContext(context)),
    ];
    final plan = notebookReminderPlan(
      template,
      {...raw, 'remind': true, 'reminderLead': choice == 'off' ? 'at' : choice},
    );
    final when = plan.isEmpty ? null : plan.single.at;
    return Padding(
      key: const ValueKey('notebook-reminder'),
      padding: const EdgeInsetsDirectional.only(bottom: NexSpacing.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Icon(
                Icons.notifications_outlined,
                size: 18,
                color: theme.colorScheme.onSurfaceVariant,
              ),
              const SizedBox(width: NexSpacing.xs),
              Text(
                words(context, 'reminder'),
                style: theme.textTheme.titleSmall,
              ),
            ],
          ),
          const SizedBox(height: NexSpacing.xs),
          NexAdaptiveSegments<String>(
            segments: [
              ButtonSegment(
                value: 'off',
                icon: const Icon(Icons.notifications_off_outlined),
                label: Text(words(context, 'reminderOff')),
              ),
              for (final lead in leads)
                ButtonSegment(
                  value: lead.key,
                  label: Text(lead.label),
                ),
            ],
            selected: {choice},
            onSelectionChanged: (selection) => onChoice(selection.first),
          ),
          if (choice != 'off' && when != null)
            Padding(
              padding: const EdgeInsetsDirectional.only(top: NexSpacing.xs),
              child: Text(
                words(context, 'reminderRings', {
                  'when': nexDueWhen(l10n, when, DateTime.now()),
                }),
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ),
          // A record that exists can ask for a reminder of its own, at a
          // moment of its own choosing — the generic control every module
          // shares, opened on the record's own day, saying what the record
          // is. Its key (`page:{id}`) is its own; the leads above
          // (`page:{id}:{lead}`) never touch it.
          if (store != null && recordId != null) ...[
            Padding(
              padding: const EdgeInsetsDirectional.only(top: NexSpacing.xs),
              child: Divider(
                height: 1,
                color: theme.colorScheme.outlineVariant,
              ),
            ),
            Padding(
              padding: const EdgeInsetsDirectional.only(top: NexSpacing.xs),
              child: Align(
                alignment: AlignmentDirectional.centerStart,
                child: NexModuleReminderControl(
                  store: store!,
                  sourceKind: kind,
                  sourceId: recordId!,
                  body: notebookReminderText(
                    template,
                    raw,
                    persian: NexModuleStrings.persian(context),
                    solar: NexModuleCalendar.solarOf(context),
                  ),
                  initial: initial,
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
