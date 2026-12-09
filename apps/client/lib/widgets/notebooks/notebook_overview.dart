part of 'notebook_screen.dart';

/// The one line that says what a notebook on the module's shelf is worth
/// opening for, read from records it already holds — the next appointment,
/// the orders still owing, the plants past their day, the book being read.
/// Null leaves the tile with its count alone.
String? notebookShelfNote(
  BuildContext context,
  NotebookFamily family,
  NotebookTemplate template,
  List<ModuleRecord> pages,
  DateTime now,
) {
  final words = notebookScreenStrings;
  final today = DateTime(now.year, now.month, now.day);
  final mine = [
    for (final page in pages)
      if (page.body['archived'] != true &&
          page.body['template'] == template.key)
        page,
  ];
  if (mine.isEmpty) return null;
  DateTime? dayOf(ModuleRecord page) =>
      notebookDay(page.body[template.dateKey]);
  final days = [for (final page in mine) ?dayOf(page)];
  String? latest() {
    if (days.isEmpty) return null;
    return words(context, 'tileLatest', {
      'date': nexModuleDateLabel(
        context,
        days.reduce((a, b) => a.isAfter(b) ? a : b),
      ),
    });
  }

  switch (family) {
    case NotebookFamily.beauty:
      // A cancelled visit or a no-show is not the next appointment: the
      // client history already leaves it out of Upcoming, and the tile
      // must say the same thing.
      final next = [
        for (final page in mine)
          if (notebookVisitNoService(page.body) == null)
            if (dayOf(page) case final day? when !day.isBefore(today)) day,
      ];
      return next.isEmpty
          ? latest()
          : words(context, 'tileNext', {
              'date': nexModuleDateLabel(
                context,
                next.reduce((a, b) => a.isBefore(b) ? a : b),
              ),
            });
    case NotebookFamily.orders:
      final open = mine.where((page) {
        final settlement = notebookOrderSettlement(page.body);
        // An unpaid order owes its entire known total, even when the card
        // has no payment breakdown from which to derive a balance.
        final outstanding = settlement.state == NotebookOrderState.unpaid
            ? settlement.total
            : settlement.balance;
        return outstanding != null && outstanding > BigInt.zero;
      }).length;
      return open > 0 ? words(context, 'tileOpen', {'n': open}) : latest();
    case NotebookFamily.homeCare:
      final overdue = [
        for (final page in mine)
          if (!template.complete(page.body))
            for (final field in template.fields)
              if (field.due)
                if (notebookDay(page.body[field.key]) case final day?
                    when day.isBefore(today))
                  page,
      ].length;
      return overdue > 0
          ? words(context, 'tileOverdue', {'n': overdue})
          : latest();
    case NotebookFamily.library:
      // A book marked read is not still being read, even when its finish
      // date was never filled in. Older records without a state keep the
      // started-and-not-ended reading.
      final reading = [
        for (final page in mine)
          if (notebookText(page.body['state']) == 'reading' ||
              (notebookText(page.body['state']).isEmpty &&
                  notebookDay(page.body['started']) != null &&
                  notebookDay(page.body['ended']) == null))
            page,
      ].length;
      return reading > 0
          ? words(context, 'tileReading', {'n': reading})
          : latest();
    case NotebookFamily.sessions:
    case NotebookFamily.journals:
    case NotebookFamily.plain:
      return latest();
  }
}

/// A home-care week in seven marks, filled on the days that already have an
/// entry: the rhythm is visible before any row is read, and a gap is a
/// gentle question rather than an alarm. It names the week and says how many
/// of its days are filled, so the strip is a statement rather than a pattern
/// to work out.
class _NotebookWeekStrip extends StatelessWidget {
  const _NotebookWeekStrip({
    required this.records,
    required this.solar,
    required this.dateKey,
  });

  final List<ModuleRecord> records;
  final bool solar;
  final String? dateKey;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final words = notebookScreenStrings;
    final persian = NexModuleStrings.persian(context);
    final now = DateTime.now();
    final start = notebookWeekStart(now, solar: solar);
    final filled = <int>{};
    for (final record in records) {
      final day =
          notebookDay(dateKey == null ? null : record.body[dateKey]) ??
          record.updatedAt;
      if (notebookWeekStart(day, solar: solar) != start) continue;
      filled.add(
        DateTime(day.year, day.month, day.day).difference(start).inDays,
      );
    }
    final todayOffset = now.difference(start).inDays.clamp(0, 6);
    final count = nexDigits('${filled.length}/7', persian: persian);
    return Padding(
      key: const ValueKey('notebook-week-strip'),
      padding: const EdgeInsetsDirectional.only(bottom: NexSpacing.sm),
      child: Semantics(
        label: '${words(context, 'weekStripNote')}: $count',
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    words(context, 'week'),
                    style: theme.textTheme.labelLarge?.copyWith(
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                ),
                Text(
                  count,
                  style: theme.textTheme.labelMedium?.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
            const SizedBox(height: NexSpacing.xs),
            Row(
              children: [
                for (var offset = 0; offset < 7; offset++)
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsetsDirectional.only(
                        end: NexSpacing.xs,
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Container(
                            height: 6,
                            decoration: BoxDecoration(
                              color: filled.contains(offset)
                                  ? scheme.primary
                                  : scheme.surfaceContainerHighest,
                              borderRadius: BorderRadius.circular(NexRadius.sm),
                              border: offset == todayOffset
                                  ? Border.all(color: scheme.outline)
                                  : null,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            nexDigits(
                              '${start.add(Duration(days: offset)).day}',
                              persian: persian,
                            ),
                            textAlign: TextAlign.center,
                            style: theme.textTheme.labelSmall?.copyWith(
                              color: offset == todayOffset
                                  ? scheme.onSurface
                                  : scheme.onSurfaceVariant,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// The band that begins a place in time in a list that reads by it: a week in
/// home care, a month in a journal. The newest week says «This week»; older
/// ones say their day; a month says its own name.
class _NotebookWeekBand extends StatelessWidget {
  const _NotebookWeekBand({
    required this.week,
    required this.current,
    required this.solar,
  });

  final DateTime week;
  final DateTime current;
  final bool solar;

  @override
  Widget build(BuildContext context) {
    final words = notebookScreenStrings;
    final previous = notebookWeekStart(
      current.subtract(const Duration(days: 7)),
      solar: solar,
    );
    final label = week == current
        ? words(context, 'week')
        : week == previous
        ? words(context, 'lastWeek')
        : words(context, 'weekOf', {'date': nexModuleDateLabel(context, week)});
    return _NotebookBand(
      label: label,
      bandKey: ValueKey('notebook-week-${notebookDateText(week)}'),
    );
  }
}

class _NotebookBand extends StatelessWidget {
  const _NotebookBand({required this.label, this.bandKey});

  final String label;
  final Key? bandKey;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      key: bandKey,
      padding: const EdgeInsetsDirectional.only(
        top: NexSpacing.sm,
        bottom: NexSpacing.xs,
      ),
      child: Row(
        children: [
          Text(
            label,
            style: theme.textTheme.labelLarge?.copyWith(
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

/// The card above a record that is already saved: who this is, what came
/// before, and what the family's one number means. It replaces no field and
/// changes no value; it is the reason reopening a record feels like
/// returning to it rather than starting over.
