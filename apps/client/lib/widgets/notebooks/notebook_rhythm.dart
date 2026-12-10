part of 'notebook_screen.dart';

/// The rhythm story of a maintenance record, on its own card (2.9.19): how
/// often it recurs, the next due day — said the way a person reads a date,
/// in red when it has passed — the completions its history has logged, and
/// the one tap that completes it. Always the form's own live values, never
/// a second copy of the last save, so a due day the person is correcting
/// in the fields below never disagrees with the card above them.
///
/// The warranty and service lines are part of the same story — a
/// maintenance record's own links, said here first — and only where the
/// template keeps the fields for them.
class _NotebookRhythmCard extends StatelessWidget {
  const _NotebookRhythmCard({
    required this.template,
    required this.body,
    required this.onDone,
  });

  final NotebookTemplate template;

  /// The form's own values, the same contract the order settlement card
  /// reads under: what the card says is what the person is looking at.
  final Map<String, Object?> body;

  /// Writes the completion through the form's own values — the "done
  /// today" quick action. Null when saving is already in flight.
  final VoidCallback? onDone;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final words = notebookScreenStrings;
    final persian = NexModuleStrings.persian(context);
    final l10n = AppLocalizations.of(context);
    final rhythm = template.rhythm!;
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final every = notebookWholeRial(
      notebookText(body[rhythm.every]),
      money: false,
    );
    final unitField = template.fields
        .where((field) => field.key == rhythm.unit)
        .firstOrNull;
    final unitOption = unitField?.options
        .where((option) => option.key == notebookText(body[rhythm.unit]))
        .firstOrNull;
    final due = notebookDay(body[rhythm.due]);
    final rows = notebookRows(body[rhythm.log]);
    final has = template.fields.map((field) => field.key).toSet();
    final muted = scheme.onSurfaceVariant;

    Widget line(
      IconData icon,
      String text, {
      bool strong = false,
      Color? color,
    }) => Padding(
      padding: const EdgeInsetsDirectional.only(bottom: 2),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            icon,
            size: 16,
            color: color ?? (strong ? scheme.primary : muted),
          ),
          const SizedBox(width: NexSpacing.xs),
          Expanded(
            child: Text(
              text,
              style: strong
                  ? theme.textTheme.bodyMedium?.copyWith(color: color)
                  : theme.textTheme.bodySmall?.copyWith(color: color ?? muted),
            ),
          ),
        ],
      ),
    );

    final children = <Widget>[
      Row(
        children: [
          Icon(Icons.event_repeat_outlined, size: 20, color: scheme.primary),
          const SizedBox(width: NexSpacing.sm),
          Expanded(
            child: Text(
              words(context, 'rhythmTitle'),
              style: theme.textTheme.titleSmall,
            ),
          ),
        ],
      ),
      const SizedBox(height: NexSpacing.sm),
      if (due != null)
        line(
          due.isBefore(today)
              ? Icons.warning_amber_outlined
              : Icons.flag_outlined,
          '${words(context, 'rhythmNext', {'date': nexModuleDateLabel(context, due)})} · ${nexDueWhen(l10n, due, today)}',
          strong: true,
          color: due.isBefore(today) ? scheme.error : null,
        )
      else
        line(Icons.flag_outlined, words(context, 'rhythmNoDue')),
      if (every != null && every >= 1 && unitOption != null)
        line(
          Icons.update,
          words(context, 'rhythmEvery', {
            'n': nexDigits('$every', persian: persian),
            'unit': unitOption.label.inContext(context),
          }),
        )
      else
        line(Icons.update, words(context, 'rhythmUnset')),
      if (rows.isNotEmpty)
        line(
          Icons.history,
          words(context, 'rhythmTimes', {
            'n': nexDigits('${rows.length}', persian: persian),
          }),
        ),
      if (has.contains('warrantyUntil'))
        if (notebookDay(body['warrantyUntil']) case final until?)
          line(
            Icons.verified_outlined,
            words(context, 'rhythmWarranty', {
              'date': nexModuleDateLabel(context, until),
            }),
            color: until.isBefore(today) ? scheme.error : null,
          ),
      if (has.contains('serviceContact'))
        if (notebookText(body['serviceContact']) case final contact
            when contact.isNotEmpty)
          line(Icons.support_agent_outlined, contact),
      if (has.contains('warrantyDoc'))
        if (notebookText(body['warrantyDoc']) case final doc
            when doc.isNotEmpty)
          line(Icons.description_outlined, notebookExcerpt(doc, max: 64)),
    ];

    return Padding(
      key: const ValueKey('notebook-rhythm-card'),
      padding: const EdgeInsetsDirectional.only(bottom: NexSpacing.md),
      child: Material(
        color: scheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(NexRadius.lg),
        clipBehavior: Clip.antiAlias,
        child: Padding(
          padding: const EdgeInsetsDirectional.all(NexSpacing.md),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              ...children,
              if (onDone != null)
                Padding(
                  padding: const EdgeInsetsDirectional.only(top: NexSpacing.xs),
                  child: Align(
                    alignment: AlignmentDirectional.centerStart,
                    child: TextButton.icon(
                      key: const ValueKey('notebook-rhythm-done'),
                      onPressed: onDone,
                      icon: const Icon(Icons.task_alt_outlined),
                      label: Text(words(context, 'rhythmDoneToday')),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
