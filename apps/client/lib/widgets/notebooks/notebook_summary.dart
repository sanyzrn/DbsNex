part of 'notebook_screen.dart';

/// One view the switcher offers: its key, its words, its mark — and the
/// grouper that renders it, null for the plain list the screens always had.
typedef _NotebookViewChoice = ({
  String key,
  NotebookWords label,
  IconData icon,
  NotebookGrouper? grouper,
});

/// The compact figures a notebook's list opens on — the summary strip. Not a
/// dashboard: one row of small tiles, each the same figure the family's own
/// screens already state, so the strip can never contradict the list under it
/// or invent a way of counting that nothing else reads. The strip stays out
/// of the archive (a different list, its own words) and out of an empty
/// notebook (the empty state is the honest number).
class _NotebookSummaryStrip extends StatelessWidget {
  const _NotebookSummaryStrip({
    required this.metrics,
    required this.hue,
    this.selectedKey,
    this.onSelect,
  });

  final List<NotebookMetric> metrics;
  final NexHue hue;
  final String? selectedKey;
  final ValueChanged<String>? onSelect;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final persian = NexModuleStrings.persian(context);
    final l10n = AppLocalizations.of(context);
    final accent = hue.of(theme.brightness);
    // The count alone is the hero's own line — a strip that said it twice
    // said nothing. The strip begins at the second figure, which is the one
    // the person does not already know.
    final shown = metrics.skip(1).toList();
    if (shown.isEmpty) return const SizedBox.shrink();
    return Padding(
      key: const ValueKey('notebook-summary'),
      padding: const EdgeInsetsDirectional.only(bottom: NexSpacing.sm),
      child: Semantics(
        label: shown
            .map(
              (metric) =>
                  '${metric.label.inContext(context)} '
                  '${_semanticValueOf(context, metric, persian, l10n)}',
            )
            .join(', '),
        excludeSemantics: true,
        child: SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              for (final (index, metric) in shown.indexed) ...[
                if (index > 0)
                  Padding(
                    padding: const EdgeInsetsDirectional.symmetric(
                      horizontal: NexSpacing.xs,
                    ),
                    child: SizedBox(
                      height: 34,
                      child: VerticalDivider(
                        width: 1,
                        color: scheme.outlineVariant,
                      ),
                    ),
                  ),
                Material(
                  color: metric.alert
                      ? scheme.errorContainer
                      : selectedKey == metric.key
                      ? accent.withValues(alpha: 0.14)
                      : scheme.surfaceContainerHighest,
                  borderRadius: BorderRadius.circular(NexRadius.lg),
                  clipBehavior: Clip.antiAlias,
                  child: InkWell(
                    key: ValueKey('notebook-summary-${metric.key}'),
                    onTap: onSelect == null
                        ? null
                        : () => onSelect!(metric.key),
                    child: Container(
                      padding: const EdgeInsetsDirectional.symmetric(
                        horizontal: NexSpacing.sm,
                        vertical: NexSpacing.xs,
                      ),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(NexRadius.lg),
                        border: selectedKey == metric.key
                            ? Border.all(
                                color: metric.alert ? scheme.error : accent,
                              )
                            : null,
                      ),
                      child: Row(
                        children: [
                          Icon(
                            switch (metric.key) {
                              'overdue' => Icons.warning_amber_outlined,
                              'done' => Icons.task_alt_outlined,
                              'open' => Icons.receipt_long_outlined,
                              _ => Icons.layers_outlined,
                            },
                            size: 16,
                            color: metric.alert
                                ? scheme.onErrorContainer
                                : accent,
                          ),
                          const SizedBox(width: NexSpacing.xs),
                          Text(
                            _valueOf(context, metric, persian, l10n),
                            style: theme.textTheme.labelLarge?.copyWith(
                              color: metric.alert
                                  ? scheme.onErrorContainer
                                  : null,
                            ),
                          ),
                          const SizedBox(width: NexSpacing.xs),
                          Text(
                            metric.label.inContext(context),
                            style: theme.textTheme.labelSmall?.copyWith(
                              color: metric.alert
                                  ? scheme.onErrorContainer
                                  : scheme.onSurfaceVariant,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  String _valueOf(
    BuildContext context,
    NotebookMetric metric,
    bool persian,
    AppLocalizations l10n,
  ) {
    final count = nexDigits('${metric.value}', persian: persian);
    final total = metric.total;
    if (total != null) {
      return '$count/${nexDigits('$total', persian: persian)}';
    }
    final amount = metric.amountRial;
    if (amount != null) {
      return notebookAmountsHidden(context)
          ? notebookMaskedAmount
          : nexTomanText(amount, l10n);
    }
    return count;
  }

  String _semanticValueOf(
    BuildContext context,
    NotebookMetric metric,
    bool persian,
    AppLocalizations l10n,
  ) {
    if (metric.amountRial != null && notebookAmountsHidden(context)) {
      return notebookScreenStrings(context, 'amountHidden');
    }
    return _valueOf(context, metric, persian, l10n);
  }
}

/// The way a notebook's records are being read: list, timeline, a module's
/// own. Segments, not a menu — two or three choices are read at a glance or
/// not at all, and the wrapped form of [NexAdaptiveSegments] keeps the words
/// whole when the type is large.
class _NotebookViewSwitcher extends StatelessWidget {
  const _NotebookViewSwitcher({
    required this.views,
    required this.selected,
    required this.onSelected,
  });

  final List<_NotebookViewChoice> views;
  final String selected;
  final ValueChanged<String> onSelected;

  @override
  Widget build(BuildContext context) {
    return Padding(
      key: const ValueKey('notebook-view-switcher'),
      padding: const EdgeInsetsDirectional.only(bottom: NexSpacing.sm),
      child: NexAdaptiveSegments<String>(
        segments: [
          for (final view in views)
            ButtonSegment(
              value: view.key,
              icon: Icon(view.icon),
              label: Text(view.label.inContext(context)),
            ),
        ],
        selected: {selected},
        onSelectionChanged: (choice) => onSelected(choice.first),
      ),
    );
  }
}

/// The band a grouped view begins each group with — the timeline's day, a
/// module's own group — with the count the group holds, because a band that
/// names a day nobody can count is a label, not a place in time.
class _NotebookViewBand extends StatelessWidget {
  const _NotebookViewBand({required this.label, required this.count});

  final String label;
  final int count;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final persian = NexModuleStrings.persian(context);
    return Padding(
      key: const ValueKey('notebook-view-band'),
      padding: const EdgeInsetsDirectional.only(
        top: NexSpacing.sm,
        bottom: NexSpacing.xs,
      ),
      child: Row(
        children: [
          Padding(
            padding: const EdgeInsetsDirectional.only(end: NexSpacing.xs),
            child: Text(
              label,
              style: theme.textTheme.labelLarge?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ),
          Text(
            nexDigits('$count', persian: persian),
            style: theme.textTheme.labelMedium?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(width: NexSpacing.sm),
          Expanded(
            child: Divider(color: theme.colorScheme.outlineVariant, height: 1),
          ),
        ],
      ),
    );
  }
}
