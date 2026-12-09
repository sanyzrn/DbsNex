part of 'notebook_screen.dart';

/// The pages of one notebook: a list the person can search, narrow by state,
/// month or week, and switch to the archive — and one obvious way to add.
class _NotebookPages extends StatefulWidget {
  const _NotebookPages({
    required this.template,
    required this.store,
    required this.kind,
    required this.sharedClients,
    this.title,
    this.hero,
    this.hue = NexHue.slate,
  });

  final NotebookTemplate template;
  final NexModuleStore store;
  final String kind;
  final bool sharedClients;
  final String? title;
  final Widget? hero;
  final NexHue hue;

  @override
  State<_NotebookPages> createState() => _NotebookPagesState();
}

class _NotebookPagesState extends State<_NotebookPages> {
  final _search = TextEditingController();
  late final StreamSubscription<void> _changes;
  late Future<List<ModuleRecord>> _pages;
  bool _archive = false;
  bool _opening = false;
  NexModuleMonth? _month;
  bool _week = false;
  String? _status;

  @override
  void initState() {
    super.initState();
    _pages = widget.store.list(widget.kind);
    _changes = widget.store.changes.listen((_) => _reload());
  }

  void _reload() {
    if (!mounted) return;
    setState(() {
      _pages = widget.store.list(widget.kind);
    });
  }

  @override
  void dispose() {
    unawaited(_changes.cancel());
    _search.dispose();
    super.dispose();
  }

  bool get _narrowed =>
      _search.text.trim().isNotEmpty ||
      _status != null ||
      _month != null ||
      _week;

  void _resetFilters() => setState(() {
    _search.clear();
    _status = null;
    _month = null;
    _week = false;
  });

  Future<void> _edit([ModuleRecord? record]) async {
    if (_opening) return;
    _opening = true;
    try {
      final clients = widget.sharedClients
          ? await widget.store.list('client')
          : <ModuleRecord>[];
      // The record's own notebook, so the editor can say what came before
      // without reading the store again: the recap of a returning client or
      // the previous session belongs to this family, not to a new query.
      final siblings = await widget.store.list(widget.kind);
      if (!mounted) return;
      final outcome = await _notebookPush<_NotebookOutcome>(
        context,
        _NotebookEditor(
          store: widget.store,
          template: widget.template,
          kind: widget.kind,
          clients: clients,
          sharedClients: widget.sharedClients,
          record: record,
          siblings: siblings,
        ),
      );
      _reload();
      if (mounted && outcome != null) _notebookAnnounce(context, outcome);
    } catch (_) {
      if (mounted) {
        nexShowBanner(
          context,
          message: notebookScreenStrings(context, 'loadError'),
          kind: NexBannerKind.failed,
        );
      }
    } finally {
      _opening = false;
    }
  }

  Future<void> _pickMonth() async {
    final solar = NexModuleCalendar.solarOf(context);
    final day = await nexPickModuleDate(
      context,
      initial: _month?.first ?? DateTime.now(),
      first: DateTime(1900),
      last: DateTime(2100, 12, 31),
    );
    if (mounted && day != null) {
      setState(() {
        _week = false;
        _month = NexModuleMonth.of(day, solar: solar);
      });
    }
  }

  /// Whether a record belongs to this notebook and the view being looked at
  /// (active or archive) — before any search or filter narrows it.
  bool _inView(ModuleRecord record) =>
      record.body['template'] == widget.template.key &&
      (record.body['archived'] == true) == _archive;

  bool _matches(ModuleRecord record) {
    if (!_inView(record)) return false;
    final body = record.body;
    final status = notebookText(body[widget.template.statusKey]);
    if (_status != null && status != _status) return false;
    if (_month case final month?) {
      final date = notebookDay(body[widget.template.dateKey]);
      if (date == null ||
          NexModuleMonth.of(date, solar: month.solar) != month) {
        return false;
      }
    }
    if (_week) {
      final today = DateTime.now();
      final startDay = NexModuleCalendar.solarOf(context)
          ? DateTime.saturday
          : DateTime.monday;
      final start = DateTime(
        today.year,
        today.month,
        today.day - (today.weekday - startDay) % 7,
      );
      final end = DateTime(start.year, start.month, start.day + 7);
      final keys = [
        widget.template.dateKey,
        for (final field in widget.template.fields)
          if (field.due && !widget.template.complete(body)) field.key,
      ];
      if (!keys.any((key) {
        final day = notebookDay(body[key]);
        return day != null && !day.isBefore(start) && day.isBefore(end);
      })) {
        return false;
      }
    }
    final query = nexSearchFold(_search.text.trim()).toLowerCase();
    return query.isEmpty ||
        _searchable(body)
            .any((part) => nexSearchFold(part).toLowerCase().contains(query));
  }

  Iterable<String> _searchable(Object? value) sync* {
    if (value is String) yield value;
    if (value is List) {
      for (final entry in value) {
        yield* _searchable(entry);
      }
    }
    if (value is Map) {
      for (final entry in value.entries) {
        if (!const {'template', 'id'}.contains(entry.key)) {
          yield* _searchable(entry.value);
        }
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: NexAppBar(
        title: Text(widget.title ?? widget.template.label.inContext(context)),
      ),
      floatingActionButton: _archive
          ? null
          : FloatingActionButton.extended(
              key: const ValueKey('notebook-new'),
              heroTag: null,
              onPressed: _edit,
              icon: const Icon(Icons.add),
              // The family's own word, not «برگه»: a library says «کتاب تازه»
              // and a salon says «مراجعهٔ تازه» on the button a person taps
              // to record the thing they actually did.
              label: Text(widget.template.noun.fresh.inContext(context)),
            ),
      body: FutureBuilder<List<ModuleRecord>>(
        future: _pages,
        builder: (context, snapshot) {
          if (snapshot.hasError) return _NotebookFailure(onRetry: _reload);
          final loaded = snapshot.data;
          if (loaded == null) return const _NotebookLoading();
          final inView = loaded.where(_inView).length;
          final rows = loaded.where(_matches).toList()
            ..sort((a, b) {
              final left =
                  notebookDay(a.body[widget.template.dateKey]) ?? a.updatedAt;
              final right =
                  notebookDay(b.body[widget.template.dateKey]) ?? b.updatedAt;
              final byDay = right.compareTo(left);
              return byDay != 0 ? byDay : b.updatedAt.compareTo(a.updatedAt);
            });
          final family = notebookFamilyOf(widget.store.module);
          final solar = NexModuleCalendar.solarOf(context);
          final sessionNumbers = notebookSessionNumbers(
            loaded,
            widget.template,
          );
          // A home-care list reads week by week; the band is a place in
          // time, so the rows in it keep their own grouping corners. Other
          // families keep the single continuous list.
          final items = <Object>[];
          final positions = <String, (int, int)>{};
          if (family == NotebookFamily.homeCare) {
            var week = <ModuleRecord>[];
            void closeWeek() {
              for (final (i, entry) in week.indexed) {
                positions[entry.id] = (i, week.length);
              }
            }

            DateTime? band;
            for (final row in rows) {
              final day =
                  notebookDay(row.body[widget.template.dateKey]) ??
                  row.updatedAt;
              final start = notebookWeekStart(day, solar: solar);
              if (band != start) {
                closeWeek();
                week = [];
                items.add(start);
                band = start;
              }
              week.add(row);
              items.add(row);
            }
            closeWeek();
          } else {
            items.addAll(rows);
            for (final (i, row) in rows.indexed) {
              positions[row.id] = (i, rows.length);
            }
          }
          final currentWeek = notebookWeekStart(DateTime.now(), solar: solar);
          return ListView.builder(
            padding: EdgeInsetsDirectional.fromSTEB(
              NexSpacing.md,
              NexSpacing.sm,
              NexSpacing.md,
              // Clear of the extended button and the system bars.
              NexSpacing.xl * 3 + nexBottomInset(context),
            ),
            itemCount: 1 + (rows.isEmpty ? 1 : items.length),
            itemBuilder: (context, index) {
              if (index == 0) {
                return _header(context, rows.length, inView, rows);
              }
              if (rows.isEmpty) return _empty(context, inView);
              final item = items[index - 1];
              if (item is DateTime) {
                return _NotebookWeekBand(
                  week: item,
                  current: currentWeek,
                  solar: solar,
                );
              }
              final entry = item as ModuleRecord;
              final position = positions[entry.id] ?? (0, 1);
              return _row(
                context,
                entry,
                position.$1,
                position.$2,
                family,
                sessionNumbers,
                loaded,
              );
            },
          );
        },
      ),
    );
  }

  Widget _header(
    BuildContext context,
    int shown,
    int inView,
    List<ModuleRecord> rows,
  ) {
    final words = notebookScreenStrings;
    final theme = Theme.of(context);
    final status = widget.template.status;
    final month = _month;
    final family = notebookFamilyOf(widget.store.module);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (widget.hero case final hero?) ...[
          hero,
          const SizedBox(height: NexSpacing.md),
        ],
        if (family == NotebookFamily.homeCare)
          _NotebookWeekStrip(
            records: rows,
            solar: NexModuleCalendar.solarOf(context),
            dateKey: widget.template.dateKey,
          ),
        // The word, not a lone box-and-arrow icon: that read as Download to
        // the people who live in this list. Selected is the archived view;
        // the row below is the way back.
        if (_archive)
          Padding(
            padding: const EdgeInsetsDirectional.only(bottom: NexSpacing.sm),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    key: const ValueKey('notebook-archived-view'),
                    words(context, 'archived'),
                    style: theme.textTheme.titleMedium,
                  ),
                ),
                TextButton(
                  key: const ValueKey('notebook-back-to-active'),
                  onPressed: () => setState(() => _archive = false),
                  child: Text(words(context, 'active')),
                ),
              ],
            ),
          ),
        NexSearchField(
          controller: _search,
          hintText: words(context, 'search'),
          private: true,
          onChanged: (_) => setState(() {}),
        ),
        const SizedBox(height: NexSpacing.xs),
        Wrap(
          spacing: NexSpacing.sm,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            if (widget.template.dateKey != null)
              InputChip(
                key: const ValueKey('notebook-month-filter'),
                avatar: const Icon(Icons.calendar_month_outlined),
                label: Text(month?.title(context) ?? words(context, 'month')),
                selected: month != null,
                showCheckmark: false,
                onPressed: _pickMonth,
                // Clearing is on the chip itself, where the filter is.
                onDeleted: month == null
                    ? null
                    : () => setState(() => _month = null),
                deleteButtonTooltipMessage: MaterialLocalizations.of(context)
                    .deleteButtonTooltip,
              ),
            if (const {
              'study',
              'appointments',
              'housekeeping',
            }.contains(widget.template.key))
              FilterChip(
                key: const ValueKey('notebook-week-filter'),
                label: Text(words(context, 'week')),
                selected: _week,
                onSelected: (value) => setState(() {
                  _week = value;
                  _month = null;
                }),
              ),
            // Beside the month filter, where a person is already choosing
            // what this list shows.
            FilterChip(
              key: const ValueKey('notebook-archive-filter'),
              avatar: const Icon(Icons.archive_outlined),
              label: Text(words(context, 'archiveFilter')),
              selected: _archive,
              onSelected: (value) => setState(() => _archive = value),
            ),
          ],
        ),
        if (status != null)
          // Every state is one tap away instead of behind a drop-down.
          SingleChildScrollView(
            key: const ValueKey('notebook-status-filter'),
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsetsDirectional.symmetric(
              vertical: NexSpacing.xs,
            ),
            child: Row(
              children: [
                for (final (key, label) in [
                  (null, words(context, 'all')),
                  for (final option in status.options)
                    (option.key, option.label.inContext(context)),
                  ('', words(context, 'unset')),
                ])
                  Padding(
                    padding: const EdgeInsetsDirectional.only(
                      end: NexSpacing.sm,
                    ),
                    child: ChoiceChip(
                      key: ValueKey('notebook-status-${key ?? 'all'}'),
                      label: Text(label),
                      selected: _status == key,
                      onSelected: (_) => setState(() => _status = key),
                    ),
                  ),
              ],
            ),
          ),
        if (inView > 0 && _narrowed)
          Padding(
            padding: const EdgeInsetsDirectional.only(
              top: NexSpacing.xs,
              bottom: NexSpacing.sm,
            ),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    words(context, 'filteredVisits', {'n': shown, 'm': inView}),
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                ),
                TextButton(
                  key: const ValueKey('notebook-reset-filters'),
                  onPressed: _resetFilters,
                  child: Text(words(context, 'resetFilters')),
                ),
              ],
            ),
          )
        else
          const SizedBox(height: NexSpacing.sm),
      ],
    );
  }

  Widget _empty(BuildContext context, int inView) {
    final words = notebookScreenStrings;
    final theme = Theme.of(context);
    final filtered = inView > 0;
    return Padding(
      padding: const EdgeInsetsDirectional.only(top: NexSpacing.lg),
      child: Column(
        children: [
          Icon(
            filtered ? Icons.search_off : widget.template.icon,
            size: NexEmptyState.iconSize,
            color: theme.colorScheme.outline,
          ),
          const SizedBox(height: NexSpacing.md),
          Text(
            filtered
                ? words(context, 'noMatch')
                : _archive
                ? words(context, 'noArchived')
                : widget.template.noun.none.inContext(context),
            textAlign: TextAlign.center,
            style: theme.textTheme.bodyMedium,
          ),
          if (!filtered && !_archive) ...[
            const SizedBox(height: NexSpacing.xs),
            Text(
              words(context, 'emptyHint', {
                'name': widget.template.noun.fresh.inContext(context),
              }),
              textAlign: TextAlign.center,
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ],
        ],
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
  ) {
    final theme = Theme.of(context);
    final template = widget.template;
    final body = record.body;
    final title = template.title(body);
    final date = notebookDay(body[template.dateKey]);
    final status = template.status?.options
        .where((option) => option.key == body[template.statusKey])
        .firstOrNull;
    final done = template.complete(body);
    final detail = [
      if (date != null && template.titleKey != template.dateKey)
        nexModuleDateLabel(context, date),
      if (status != null) status.label.inContext(context),
    ];
    final heading = template.titleKey == template.dateKey && date != null
        ? nexModuleDateLabel(context, date)
        : title.isEmpty
        ? template.label.inContext(context)
        : title;
    final muted = theme.colorScheme.onSurfaceVariant;
    final note = notebookRowNote(
      context,
      family,
      template,
      record,
      siblings,
      sessionNumbers,
    );
    final leading = notebookRowLeading(
      context,
      family,
      template,
      record,
      sessionNumbers[record.id],
      done ? Icons.check : template.icon,
      done ? null : widget.hue.of(theme.brightness),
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
                          if (detail.isNotEmpty)
                            Text(
                              detail.join(' · '),
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: theme.textTheme.bodySmall?.copyWith(
                                color: muted,
                              ),
                            ),
                          if (note != null)
                            Padding(
                              padding: const EdgeInsetsDirectional.only(top: 2),
                              child: Text(
                                note,
                                key: ValueKey('notebook-note-${record.id}'),
                                maxLines: family == NotebookFamily.journals
                                    ? 2
                                    : 1,
                                overflow: TextOverflow.ellipsis,
                                style: theme.textTheme.bodySmall?.copyWith(
                                  color: family == NotebookFamily.beauty
                                      ? theme.colorScheme.primary
                                      : muted,
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                    if (!stackMoney) ?trailing,
                    Icon(
                      Icons.chevron_right,
                      color: muted,
                      size: family == NotebookFamily.journals ? 18 : null,
                    ),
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
