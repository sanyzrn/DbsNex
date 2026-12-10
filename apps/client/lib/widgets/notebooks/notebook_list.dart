part of 'notebook_screen.dart';

/// The list itself: the row a record reads as, and the emptiness a notebook
/// without records says. An extension on the pages state, so the row and the
/// list share one build and one family — the row is the list's own reading,
/// not a second screen beside it.
extension _NotebookPagesList on _NotebookPagesState {
  Widget _empty(BuildContext context, int inView) {
    final words = notebookScreenStrings;
    final filtered = inView > 0;
    if (filtered) {
      return NexEmptyState(
        icon: Icons.search_off,
        message: words(context, 'noMatch'),
        action: TextButton(
          key: const ValueKey('notebook-reset-empty'),
          onPressed: _resetFilters,
          child: Text(words(context, 'resetFilters')),
        ),
      );
    }
    if (_archive) {
      return NexEmptyState(
        icon: Icons.inventory_2_outlined,
        message: words(context, 'noArchived'),
      );
    }
    return NexEmptyState(
      icon: _template.icon,
      message: _template.noun.none.inContext(context),
      action: Text(
        words(context, 'emptyHint', {
          'name': _template.noun.fresh.inContext(context),
        }),
        textAlign: TextAlign.center,
        style: Theme.of(context).textTheme.bodySmall
            ?.copyWith(color: Theme.of(context).colorScheme.onSurfaceVariant),
      ),
    );
  }

  Widget _row(
    BuildContext context,
    ModuleRecord record,
    int i,
    int count,
    NotebookFamily family,
    Map<String, int> sessionNumbers,
    List<ModuleRecord> siblings,
    Map<String, List<ModuleRecord>>? visitsByClient,
    Map<String, Set<String>> clientsByName,
  ) {
    final theme = Theme.of(context);
    final template = _template;
    final body = record.body;
    final title = template.title(body);
    final date = notebookDay(body[template.dateKey]);
    final status = template.status?.options
        .where((option) => option.key == body[template.statusKey])
        .firstOrNull;
    final done = template.complete(body);
    final muted = theme.colorScheme.onSurfaceVariant;
    final note = notebookRowNote(
      context,
      family,
      template,
      record,
      siblings,
      visitsByClient: visitsByClient,
      clientsByName: clientsByName,
    );
    // A journal row leads with its day and sits under a band that names its
    // month, so the numeric date beside it would say the same thing twice —
    // and the writing, which is the page itself, is what a person came back
    // to read.
    final stamped = family == NotebookFamily.journals && date != null;
    final journalPage =
        stamped && template.titleKey == template.dateKey && note != null;
    final heading = switch ((
      template.titleKey == template.dateKey,
      date,
      journalPage,
    )) {
      (true, _, true) => note!.text,
      (true, final day?, false) => nexModuleDateLabel(context, day),
      _ => title.isEmpty ? template.label.inContext(context) : title,
    };
    final leading = notebookRowLeading(
      context,
      family,
      template,
      record,
      sessionNumbers[record.id],
      done ? Icons.check : template.icon,
      done ? null : widget.hue.of(theme.brightness),
      // The heading already names the month when the row's own title is its
      // date; the stamp then carries the day alone.
      stampMonth: template.titleKey != template.dateKey,
    );
    // Give amounts the whole row on compact or accessibility-sized layouts.
    final stackMoney =
        family == NotebookFamily.orders &&
        (MediaQuery.sizeOf(context).width <= 360 ||
            MediaQuery.textScalerOf(context).scale(14) >= 18);
    final trailing = notebookRowTrailing(
      context,
      family,
      body,
      fullWidth: stackMoney,
    );
    // A row with nothing but its own day says what it is waiting for
    // instead — unless it already says what stage it is in. An order is
    // the exception: its stage says how far the work is, not when it is
    // owed, so its due date stays beside it. Home care says neither,
    // because its note is the day's own distance from today.
    final computed =
        family != NotebookFamily.homeCare &&
            (status == null || family == NotebookFamily.orders)
        ? notebookRowDue(context, template, body, DateTime.now())
        : null;
    // A salon row keeps its client note even when a follow-up is past —
    // the two say different things — but the day that has gone by is the
    // thing that wants acting on, so it rides in red beside the note
    // (2.9.18) instead of being dropped for it. Everything else keeps the
    // note alone.
    final due = note == null || computed?.alert == true ? computed : null;
    final alert = note?.alert ?? due?.alert ?? false;
    // The date is the record's own time; the state is a tag on its name.
    // Putting both on one grey line left three facts competing at the same
    // weight, and the one a person scans for was the hardest to find.
    final meta = [
      if (date != null && template.titleKey != template.dateKey && !stamped)
        nexModuleDateLabel(context, date),
      // An order's due date comes before its stage: the deadline is the
      // fact a person acts on, and the stage is the one they read after.
      if (family == NotebookFamily.orders) ...[
        ?due?.text,
        if (status != null) status.label.inContext(context),
      ] else ...[
        if (status != null) status.label.inContext(context),
        ?due?.text,
      ],
      if (note != null && !journalPage) note.text,
    ];
    final journals = family == NotebookFamily.journals;
    // The state lives at the end of the row, where an order's money does:
    // one place to look for «how is this doing», and it can never squeeze the
    // name it belongs to, however large the type.
    final state = notebookRowState(context, family, template, body, done);
    final end =
        trailing ??
        (state == null
            ? null
            : Padding(
                padding: const EdgeInsetsDirectional.only(start: NexSpacing.sm),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 132),
                  child: state,
                ),
              ));
    return NexGroupedRow(
      index: i,
      count: count,
      child: InkWell(
        key: ValueKey('notebook-page-${record.id}'),
        onTap: () => _edit(record),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 64),
          child: Padding(
            padding: const EdgeInsetsDirectional.symmetric(
              horizontal: NexSpacing.md,
              vertical: NexSpacing.sm,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  children: [
                    if (leading case final mark?) ...[
                      mark,
                      const SizedBox(width: NexSpacing.md),
                    ],
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            heading,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.bodyLarge?.copyWith(
                              color: done ? muted : null,
                            ),
                          ),
                          if (meta.isNotEmpty)
                            Padding(
                              padding: const EdgeInsetsDirectional.only(top: 2),
                              child: Text(
                                meta.join(' · '),
                                key: ValueKey('notebook-note-${record.id}'),
                                maxLines: journals ? 2 : 1,
                                overflow: TextOverflow.ellipsis,
                                style: theme.textTheme.bodySmall?.copyWith(
                                  color: alert
                                      ? theme.colorScheme.error
                                      : muted,
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                    if (!stackMoney) ?end,
                  ],
                ),
                if (stackMoney) ?trailing,
              ],
            ),
          ),
        ),
      ),
    );
  }
}
