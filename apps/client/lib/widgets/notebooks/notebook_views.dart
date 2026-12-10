part of 'notebook_screen.dart';

/// The ways one notebook's records can be read: as a list, on a calendar, or
/// in the groups their own state or place names. A notebook offers the ones
/// its records can carry — a dated one has a calendar, one with states or
/// places has a board — and never a view that would show nothing.
enum _NotebookView { list, calendar, board }

/// Which views [template] can honestly offer. Every notebook offers the
/// list; the calendar needs a dated record, and the board needs a state to
/// group by — or, in a home notebook, the place its records name.
List<_NotebookView> _notebookViewsFor(
  NotebookTemplate template,
  NotebookFamily family,
) {
  final views = <_NotebookView>[_NotebookView.list];
  if (template.dateKey != null) views.add(_NotebookView.calendar);
  if (template.status != null ||
      (family == NotebookFamily.homeCare &&
          _notebookPlaceKey(template) != null)) {
    views.add(_NotebookView.board);
  }
  return views;
}

/// The place a home notebook's records are grouped by: the room a checklist
/// is for, or the spot a plant lives in. Null when the notebook names none.
String? _notebookPlaceKey(NotebookTemplate template) {
  for (final key in const ['area', 'location', 'place', 'room']) {
    if (template.fields.any((field) => field.key == key)) return key;
  }
  return null;
}

/// One count a list states first: its value as it is shown, the word it
/// belongs to, and whether it wants attention.
class _NotebookMetric {
  const _NotebookMetric(this.key, this.value, this.label, {this.alert = false});

  final String key;
  final String value;
  final String label;
  final bool alert;
}

/// The strip above a notebook's records: the few numbers the family acts on,
/// read from the rows on screen, each on its own pill. A notebook with
/// nothing worth counting — a plain one, or one with no records in the
/// states a family watches — shows none at all.
class _NotebookMetricsStrip extends StatelessWidget {
  const _NotebookMetricsStrip({
    required this.family,
    required this.template,
    required this.summary,
  });

  final NotebookFamily family;
  final NotebookTemplate template;
  final NotebookSummary summary;

  @override
  Widget build(BuildContext context) {
    final metrics = _metrics(context);
    if (metrics.isEmpty) return const SizedBox.shrink();
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Padding(
      key: const ValueKey('notebook-metrics'),
      padding: const EdgeInsetsDirectional.only(bottom: NexSpacing.sm),
      child: Wrap(
        spacing: NexSpacing.xs,
        runSpacing: NexSpacing.xs,
        children: [
          for (final metric in metrics)
            Container(
              key: ValueKey('notebook-metric-${metric.key}'),
              padding: const EdgeInsetsDirectional.symmetric(
                horizontal: NexSpacing.sm,
                vertical: NexSpacing.xs,
              ),
              decoration: BoxDecoration(
                color: scheme.surfaceContainerHighest,
                borderRadius: BorderRadius.circular(NexRadius.lg),
              ),
              // One text, two weights, wrapped as a whole: a long figure at
              // a large text size takes its own second line rather than a
              // clipped one.
              child: Text.rich(
                TextSpan(
                  children: [
                    TextSpan(
                      text: metric.value,
                      style: theme.textTheme.titleSmall?.copyWith(
                        color: metric.alert ? scheme.error : scheme.onSurface,
                      ),
                    ),
                    TextSpan(
                      text: ' ${metric.label}',
                      style: theme.textTheme.labelMedium?.copyWith(
                        color: metric.alert
                            ? scheme.error
                            : scheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
            ),
        ],
      ),
    );
  }

  List<_NotebookMetric> _metrics(BuildContext context) {
    final words = notebookScreenStrings;
    final persian = NexModuleStrings.persian(context);
    String digits(Object raw) => nexDigits('$raw', persian: persian);
    switch (family) {
      case NotebookFamily.beauty:
        return [
          if (summary.upcoming > 0)
            _NotebookMetric(
              'upcoming',
              digits(summary.upcoming),
              words(context, 'metricUpcoming'),
            ),
          if (summary.overdue > 0)
            _NotebookMetric(
              'overdue',
              digits(summary.overdue),
              words(context, 'metricOverdue'),
              alert: true,
            ),
          if (summary.dueSoon > 0)
            _NotebookMetric(
              'dueSoon',
              digits(summary.dueSoon),
              words(context, 'metricDueSoon'),
            ),
        ];
      case NotebookFamily.orders:
        return [
          if (summary.open > 0)
            _NotebookMetric(
              'open',
              digits(summary.open),
              words(context, 'metricOpen'),
            ),
          if (summary.overdue > 0)
            _NotebookMetric(
              'overdue',
              digits(summary.overdue),
              words(context, 'metricOverdue'),
              alert: true,
            ),
          if (summary.owing case final owing? when owing > BigInt.zero)
            _NotebookMetric(
              'owing',
              _notebookMoneyText(context, owing),
              words(context, 'metricOwing'),
              alert: true,
            ),
        ];
      case NotebookFamily.sessions:
      case NotebookFamily.homeCare:
        return [
          if (summary.open > 0)
            _NotebookMetric(
              'open',
              digits(summary.open),
              words(context, 'metricOpen'),
            ),
          if (summary.overdue > 0)
            _NotebookMetric(
              'overdue',
              digits(summary.overdue),
              words(context, 'metricOverdue'),
              alert: true,
            ),
          if (summary.dueSoon > 0)
            _NotebookMetric(
              'dueSoon',
              digits(summary.dueSoon),
              words(context, 'metricDueSoon'),
            ),
        ];
      case NotebookFamily.journals:
        return [
          if (summary.thisMonth > 0)
            _NotebookMetric(
              'thisMonth',
              digits(summary.thisMonth),
              words(context, 'metricThisMonth'),
            ),
          if (summary.streak > 1)
            _NotebookMetric(
              'streak',
              digits(summary.streak),
              words(context, 'metricStreak'),
            ),
        ];
      case NotebookFamily.library:
        return [
          if (summary.reading case final reading? when reading > 0)
            _NotebookMetric(
              'reading',
              digits(reading),
              words(context, 'metricReading'),
            ),
          if (summary.toRead case final toRead? when toRead > 0)
            _NotebookMetric(
              'toRead',
              digits(toRead),
              words(context, 'metricToRead'),
            ),
          if (summary.finished > 0)
            _NotebookMetric(
              'finished',
              digits(summary.finished),
              words(context, 'metricFinished'),
            ),
        ];
      case NotebookFamily.plain:
        return const [];
    }
  }
}

/// The calendar a dated notebook reads: one month at a time, its days
/// carrying the records dated on them, and the day a person taps laid out
/// underneath — the same rows the list shows, found by where they fall.
///
/// A journal's days carry their mood's colour instead of a plain mark: the
/// month reads back as a pattern before a single entry is opened.
class _NotebookCalendarView extends StatefulWidget {
  const _NotebookCalendarView({
    required this.template,
    required this.family,
    required this.rows,
    required this.solar,
    required this.rowBuilder,
  });

  final NotebookTemplate template;
  final NotebookFamily family;
  final List<ModuleRecord> rows;
  final bool solar;

  /// Builds the row of a record the way the list builds it — so a record is
  /// one shape wherever it is found.
  final Widget Function(ModuleRecord record, int index, int count) rowBuilder;

  @override
  State<_NotebookCalendarView> createState() => _NotebookCalendarViewState();
}

class _NotebookCalendarViewState extends State<_NotebookCalendarView> {
  late NexModuleMonth _month = NexModuleMonth.of(
    DateTime.now(),
    solar: widget.solar,
  );
  DateTime? _selected;

  Map<DateTime, List<ModuleRecord>> get _byDay {
    final byDay = <DateTime, List<ModuleRecord>>{};
    for (final record in widget.rows) {
      final day = notebookDay(record.body[widget.template.dateKey]);
      if (day == null) continue;
      byDay
          .putIfAbsent(DateTime(day.year, day.month, day.day), () => [])
          .add(record);
    }
    return byDay;
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final byDay = _byDay;
    final today = DateTime.now();
    // Today is where a person starts looking — and when today has nothing,
    // the month is still the month, with its own days to tap.
    final selected =
        _selected ??
        (byDay.containsKey(DateTime(today.year, today.month, today.day))
            ? DateTime(today.year, today.month, today.day)
            : null);
    final selectedRows = selected == null
        ? const <ModuleRecord>[]
        : byDay[selected] ?? const <ModuleRecord>[];
    return Column(
      key: const ValueKey('notebook-calendar'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsetsDirectional.only(bottom: NexSpacing.xs),
          child: Row(
            children: [
              IconButton(
                key: const ValueKey('notebook-calendar-previous'),
                tooltip: MaterialLocalizations.of(context).previousMonthTooltip,
                icon: const Icon(Icons.chevron_left),
                onPressed: () => setState(() => _month = _month.shift(-1)),
              ),
              Expanded(
                child: Text(
                  _month.title(context),
                  textAlign: TextAlign.center,
                  style: theme.textTheme.titleMedium,
                ),
              ),
              IconButton(
                key: const ValueKey('notebook-calendar-next'),
                tooltip: MaterialLocalizations.of(context).nextMonthTooltip,
                icon: const Icon(Icons.chevron_right),
                onPressed: () => setState(() => _month = _month.shift(1)),
              ),
            ],
          ),
        ),
        _weekdayHeader(context),
        for (
          var row = 0;
          row * 7 <
              _month.leadingBlanks(_notebookFirstDay(widget.solar)) +
                  _month.days;
          row++
        )
          Row(
            children: [
              for (var column = 0; column < 7; column++)
                Expanded(child: _cell(context, byDay, row, column)),
            ],
          ),
        if (widget.family == NotebookFamily.journals)
          _NotebookJournalReview(
            template: widget.template,
            rows: widget.rows,
            month: _month,
            solar: widget.solar,
          ),
        Padding(
          key: ValueKey(
            'notebook-calendar-day-${selected == null ? 'none' : notebookDateText(selected)}',
          ),
          padding: const EdgeInsetsDirectional.fromSTEB(
            NexSpacing.md,
            NexSpacing.md,
            NexSpacing.md,
            0,
          ),
          child: Text(
            selected == null
                ? notebookScreenStrings(context, 'calendarMore')
                : nexModuleDateLabel(context, selected),
            style: theme.textTheme.labelLarge?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
        ),
        if (selectedRows.isEmpty)
          Padding(
            key: const ValueKey('notebook-calendar-empty-day'),
            padding: const EdgeInsetsDirectional.fromSTEB(
              NexSpacing.md,
              NexSpacing.xs,
              NexSpacing.md,
              0,
            ),
            child: Text(
              notebookScreenStrings(context, 'calendarEmpty'),
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          )
        else
          for (final (index, record) in selectedRows.indexed)
            widget.rowBuilder(record, index, selectedRows.length),
      ],
    );
  }

  Widget _weekdayHeader(BuildContext context) {
    final theme = Theme.of(context);
    final first = _notebookFirstDay(widget.solar);
    return Row(
      children: [
        for (var i = 0; i < 7; i++)
          Expanded(
            child: Padding(
              padding: const EdgeInsetsDirectional.only(bottom: NexSpacing.xs),
              child: Text(
                notebookScreenStrings(
                  context,
                  'weekday${(first - 1 + i) % 7 + 1}',
                ),
                textAlign: TextAlign.center,
                style: theme.textTheme.labelSmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ),
          ),
      ],
    );
  }

  Widget _cell(
    BuildContext context,
    Map<DateTime, List<ModuleRecord>> byDay,
    int row,
    int column,
  ) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final persian = NexModuleStrings.persian(context);
    final blanks = _month.leadingBlanks(_notebookFirstDay(widget.solar));
    final index = row * 7 + column - blanks;
    if (index < 0 || index >= _month.days) {
      return const SizedBox(height: 42);
    }
    final plain = _month.dayAt(index);
    final records = byDay[plain] ?? const <ModuleRecord>[];
    final today = DateTime.now();
    final isToday = plain == DateTime(today.year, today.month, today.day);
    final isSelected = _selected == plain;
    // A journal's day carries its mood — the last one written that day —
    // instead of a plain filled mark.
    final mood = widget.family == NotebookFamily.journals && records.isNotEmpty
        ? notebookMoodOf(records.last.body)
        : null;
    return Padding(
      padding: const EdgeInsetsDirectional.all(NexSpacing.xs / 2),
      child: InkResponse(
        key: ValueKey('notebook-calendar-${notebookDateText(plain)}'),
        radius: 24,
        onTap: () => setState(() => _selected = plain),
        child: Semantics(
          button: true,
          selected: isSelected,
          label:
              '${nexModuleDateLabel(context, plain)}'
              '${records.isEmpty ? '' : ' · ${notebookScreenStrings(context, 'calendarCount', {'n': records.length})}'}',
          child: Container(
            height: 42,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              border: isSelected
                  ? Border.all(color: scheme.primary, width: 2)
                  : isToday
                  ? Border.all(color: scheme.outline)
                  : null,
              color: mood != null
                  ? _notebookMoodColor(context, mood)
                  : records.isNotEmpty
                  ? scheme.primary.withValues(alpha: 0.14)
                  : null,
            ),
            child: Text(
              nexDigits('${plain.day}', persian: persian),
              style: theme.textTheme.bodyMedium?.copyWith(
                color: mood != null || records.isNotEmpty
                    ? scheme.onSurface
                    : scheme.onSurfaceVariant,
                fontWeight: isToday ? FontWeight.w600 : null,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// The first weekday of a week on the reader's calendar: Saturday on the
/// solar calendar, Monday elsewhere — the same day the list's own "this
/// week" begins on.
int _notebookFirstDay(bool solar) =>
    solar ? DateTime.saturday : DateTime.monday;

/// A journal's month, read back: how much was written, the mood that ran
/// through it, and the words that kept coming back. Says nothing until the
/// month holds at least one entry.
class _NotebookJournalReview extends StatelessWidget {
  const _NotebookJournalReview({
    required this.template,
    required this.rows,
    required this.month,
    required this.solar,
  });

  final NotebookTemplate template;
  final List<ModuleRecord> rows;
  final NexModuleMonth month;
  final bool solar;

  @override
  Widget build(BuildContext context) {
    final words = notebookScreenStrings;
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final persian = NexModuleStrings.persian(context);
    final mine = [
      for (final record in rows)
        if (notebookDay(record.body[template.dateKey])
            case final day?
            when NexModuleMonth.of(day, solar: solar) == month)
          record,
    ];
    if (mine.isEmpty) return const SizedBox.shrink();
    final moods = <String, int>{};
    final tags = <String, int>{};
    for (final record in mine) {
      if (notebookMoodOf(record.body) case final mood?) {
        moods[mood] = (moods[mood] ?? 0) + 1;
      }
      for (final tag in notebookTagsOf(record.body)) {
        tags[tag] = (tags[tag] ?? 0) + 1;
      }
    }
    final topMood = moods.entries.isEmpty
        ? null
        : moods.entries.reduce((a, b) => a.value >= b.value ? a : b);
    final sortedTags = tags.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    return Padding(
      key: const ValueKey('notebook-journal-review'),
      padding: const EdgeInsetsDirectional.only(
        top: NexSpacing.md,
        bottom: NexSpacing.xs,
      ),
      child: NexPanel(
        title: words(context, 'reviewTitle'),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              words(context, 'reviewEntries', {'n': mine.length}),
              style: theme.textTheme.bodyMedium,
            ),
            if (topMood case final mood?)
              Padding(
                padding: const EdgeInsetsDirectional.only(top: NexSpacing.xs),
                child: Row(
                  children: [
                    Container(
                      width: 10,
                      height: 10,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: _notebookMoodColor(context, mood.key),
                      ),
                    ),
                    const SizedBox(width: NexSpacing.sm),
                    Expanded(
                      child: Text(
                        words(context, 'reviewMoodTop', {
                          'mood': _notebookMoodLabel(context, mood.key),
                        }),
                        style: theme.textTheme.bodyMedium,
                      ),
                    ),
                  ],
                ),
              )
            else
              Padding(
                padding: const EdgeInsetsDirectional.only(top: NexSpacing.xs),
                child: Text(
                  words(context, 'reviewMoodNone'),
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
                ),
              ),
            if (sortedTags.isNotEmpty)
              Padding(
                padding: const EdgeInsetsDirectional.only(top: NexSpacing.xs),
                child: Text(
                  '${words(context, 'reviewTags')}: '
                  '${[
                    for (final entry in sortedTags) entry.key,
                  ].take(3).join(persian ? '، ' : ', ')}',
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// The colour of a mood on this theme: a container of its own, so a mark
/// never relies on hue alone, and light and dark both carry it.
Color _notebookMoodColor(BuildContext context, String mood) {
  final scheme = Theme.of(context).colorScheme;
  return switch (mood) {
    'great' => scheme.primaryContainer,
    'good' => scheme.secondaryContainer,
    'okay' => scheme.surfaceContainerHigh,
    'low' => scheme.tertiaryContainer,
    _ => scheme.errorContainer,
  };
}

String _notebookMoodLabel(BuildContext context, String mood) {
  final persian = NexModuleStrings.persian(context);
  for (final (key, en, fa) in notebookMoods) {
    if (key == mood) return persian ? fa : en;
  }
  return mood;
}

/// The groups a board reads: the states a record's own notebook names, in
/// the order it names them — or, in a home notebook, the places its records
/// are in. One section per group, holding the same rows the list shows, so a
/// record moved between groups is a record whose state changed.
class _NotebookBoardView extends StatelessWidget {
  const _NotebookBoardView({
    required this.template,
    required this.family,
    required this.rows,
    required this.rowBuilder,
  });

  final NotebookTemplate template;
  final NotebookFamily family;
  final List<ModuleRecord> rows;
  final Widget Function(ModuleRecord record, int index, int count) rowBuilder;

  @override
  Widget build(BuildContext context) {
    final words = notebookScreenStrings;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final (key, label, group) in _groups(context))
          if (group.isNotEmpty) ...[
            _NotebookBand(
              bandKey: ValueKey('notebook-board-${key.isEmpty ? 'unset' : key}'),
              label: '$label · ${group.length}',
            ),
            for (final (index, record) in group.indexed)
              rowBuilder(record, index, group.length),
            const SizedBox(height: NexSpacing.xs),
          ],
        if (rows.isEmpty)
          Padding(
            key: const ValueKey('notebook-board-empty'),
            padding: const EdgeInsetsDirectional.all(NexSpacing.lg),
            child: Text(
              words(context, 'noMatch'),
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
            ),
          ),
      ],
    );
  }

  /// The board's groups, each with a readable label: the states in the
  /// notebook's own order (the unset ones last), or the places in the
  /// alphabet of their names.
  List<(String, String, List<ModuleRecord>)> _groups(BuildContext context) {
    if (template.status != null) {
      final status = template.status!;
      return [
        for (final option in status.options)
          (
            option.key,
            option.label.inContext(context),
            [
              for (final record in rows)
                if (notebookText(record.body[template.statusKey]) ==
                    option.key)
                  record,
            ],
          ),
        (
          '',
          notebookScreenStrings(context, 'unset'),
          [
            for (final record in rows)
              if (notebookText(record.body[template.statusKey]).isEmpty)
                record,
          ],
        ),
      ];
    }
    final placeKey = _notebookPlaceKey(template)!;
    final byPlace = <String, List<ModuleRecord>>{};
    for (final record in rows) {
      final place = notebookText(record.body[placeKey]);
      byPlace.putIfAbsent(place.isEmpty ? '' : place, () => []).add(record);
    }
    final named = byPlace.keys
        .where((place) => place.isNotEmpty)
        .toList()
      ..sort((a, b) => notebookNameSortKey(a).compareTo(notebookNameSortKey(b)));
    return [
      for (final place in [
        ...named,
        if (byPlace.containsKey('')) '',
      ])
        (
          place,
          place.isEmpty ? notebookScreenStrings(context, 'unset') : place,
          byPlace[place]!,
        ),
    ];
  }
}

Widget _notebookCalendarBody(
BuildContext context, {
required NotebookTemplate template,
required NotebookFamily family,
required List<ModuleRecord> rows,
required bool solar,
required Widget Function(ModuleRecord, int, int) rowFor,
}) => _NotebookCalendarView(
  template: template,
  family: family,
  rows: rows,
  solar: solar,
  rowBuilder: rowFor,
);

Widget _notebookBoardBody(
BuildContext context, {
required NotebookTemplate template,
required NotebookFamily family,
required List<ModuleRecord> rows,
required Widget Function(ModuleRecord, int, int) rowFor,
}) => _NotebookBoardView(
  template: template,
  family: family,
  rows: rows,
  rowBuilder: rowFor,
);

/// The tags a journal's own records carry, when this notebook is one.
List<String>? _notebookTagChips(
_NotebookPagesState state,
NotebookTemplate template,
) {
  if (state.family != NotebookFamily.journals) {
    return null;
  }
  if (!template.fields.any((field) => field.key == 'tags')) return null;
  final tags = <String>{};
  for (final record in state._rowsNow ?? const <ModuleRecord>[]) {
    tags.addAll(notebookTagsOf(record.body));
  }
  return tags.toList()
    ..sort((a, b) => notebookNameSortKey(a).compareTo(notebookNameSortKey(b)));
}
