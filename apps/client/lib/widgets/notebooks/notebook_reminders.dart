part of 'notebook_screen.dart';

/// A page's reminder, in the editor: one switch and one choice of lead.
///
/// The lead says how far ahead of the page's own moment the alarm rings — at
/// the moment itself, an hour before it, a day before it — and the line under
/// the choice says when that is, in the page's own words, before anything is
/// saved. Turning the switch off takes the alarm down when the page is
/// saved; nothing about a reminder is ever armed from a page that is not.
class _NotebookReminderTile extends StatelessWidget {
  const _NotebookReminderTile({
    required this.template,
    required this.body,
    required this.lead,
    required this.onChanged,
  });

  final NotebookTemplate template;
  final Map<String, Object?> body;
  final String? lead;
  final ValueChanged<String?> onChanged;

  @override
  Widget build(BuildContext context) {
    final words = notebookScreenStrings;
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final persian = NexModuleStrings.persian(context);
    final moment = notebookReminderMoment(template, body);
    final rings = moment == null
        ? null
        : words(context, 'reminderRings', {
            'when':
                '${nexModuleDateLabel(context, moment)}'
                ' ${nexPad2(moment.hour)}:${nexPad2(moment.minute)}',
          });
    final labels = {
      'at': words(context, 'remindLeadAt'),
      'hour': words(context, 'remindLeadHour'),
      'day': words(context, 'remindLeadDay'),
    };
    return NexPanel(
      key: const ValueKey('notebook-reminder'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Icon(
                Icons.notifications_outlined,
                size: 20,
                color: scheme.primary,
              ),
              const SizedBox(width: NexSpacing.sm),
              Expanded(
                child: Text(
                  words(context, 'reminderOn'),
                  style: theme.textTheme.titleSmall,
                ),
              ),
              Semantics(
                label: words(context, 'reminderOn'),
                child: Switch(
                  key: const ValueKey('notebook-reminder-switch'),
                  value: lead != null,
                  onChanged: (value) => onChanged(value ? 'at' : null),
                ),
              ),
            ],
          ),
          if (lead != null) ...[
            const SizedBox(height: NexSpacing.xs),
            Wrap(
              spacing: NexSpacing.sm,
              runSpacing: NexSpacing.xs,
              children: [
                for (final key in const ['at', 'hour', 'day'])
                  ChoiceChip(
                    key: ValueKey('notebook-reminder-lead-$key'),
                    label: Text(labels[key]!),
                    selected: lead == key,
                    onSelected: (_) => onChanged(key),
                  ),
              ],
            ),
            if (rings case final line?)
              Padding(
                padding: const EdgeInsetsDirectional.only(top: NexSpacing.xs),
                child: Text(
                  line,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
                ),
              ),
            if (moment == null)
              Padding(
                padding: const EdgeInsetsDirectional.only(top: NexSpacing.xs),
                child: Text(
                  persian
                      ? 'برای یادآور، تاریخ برگه را بنویسید.'
                      : 'Add the page’s date to pick a moment.',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
                ),
              ),
          ],
        ],
      ),
    );
  }
}

/// A salon's next visit, offered where it is written: the touch-up cycles a
/// returning service asks for, one tap each, on the visit it belongs to. The
/// day it writes is the visit's own plus the cycle — a starting point the
/// person can still move, never a date that lands unasked.
class _NotebookFollowUpTile extends StatelessWidget {
  const _NotebookFollowUpTile({
    required this.visitDay,
    required this.onPick,
  });

  /// The visit's own day, when it has one; without it there is nothing to
  /// count a next visit from.
  final DateTime? visitDay;
  final ValueChanged<int> onPick;

  @override
  Widget build(BuildContext context) {
    final words = notebookScreenStrings;
    final theme = Theme.of(context);
    if (visitDay == null) return const SizedBox.shrink();
    return Padding(
      key: const ValueKey('notebook-follow-up'),
      padding: const EdgeInsetsDirectional.only(bottom: NexSpacing.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            words(context, 'followUpTitle'),
            style: theme.textTheme.titleSmall,
          ),
          const SizedBox(height: NexSpacing.xs),
          Wrap(
            spacing: NexSpacing.sm,
            runSpacing: NexSpacing.xs,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              for (final days in notebookFollowUpDays)
                ActionChip(
                  key: ValueKey('notebook-follow-up-$days'),
                  label: Text(
                    words(context, 'followUpWeeks', {'n': days ~/ 7}),
                  ),
                  onPressed: () => onPick(days),
                ),
              Text(
                words(context, 'followUpHint'),
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
