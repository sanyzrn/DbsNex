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

  /// What a single-notebook module opens with: its icon, its id and the two
  /// lines of words. The large line itself is read from the records here, so
  /// the hero always states a real number rather than repeating the title.
  final ({IconData icon, String moduleId, String eyebrow, String caption})?
  hero;
  final NexHue hue;

  @override
  State<_NotebookPages> createState() => _NotebookPagesState();
}

class _NotebookPagesState extends State<_NotebookPages> {
  final _search = TextEditingController();
  late final StreamSubscription<void> _changes;
  late Future<(List<ModuleRecord>, List<ModuleRecord>)> _pages;
  bool _archive = false;
  bool _opening = false;
  NexModuleMonth? _month;
  bool _week = false;
  String? _status;

  @override
  void initState() {
    super.initState();
    _pages = _load();
    _changes = widget.store.changes.listen((_) => _reload());
  }

  /// The pages of this notebook, and the shared client list that decides who
  /// a visit belongs to. Reading them together lets a row note and the client
  /// history resolve an identity the same way.
  Future<(List<ModuleRecord>, List<ModuleRecord>)> _load() async {
    final pages = await widget.store.list(widget.kind);
    final clients = widget.sharedClients
        ? await widget.store.list('client')
        : const <ModuleRecord>[];
    return (pages, clients);
  }

  void _reload() {
    if (!mounted) return;
    setState(() {
      _pages = _load();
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
    final words = notebookScreenStrings;
    return Scaffold(
      appBar: NexAppBar(
        title: Text(widget.title ?? widget.template.label.inContext(context)),
        actions: [
          // The archive is a different list, not a narrower one, so it sits
          // with the title rather than among the filters — and it keeps its
          // word, because a lone box-and-arrow icon here read as Download.
          Padding(
            padding: const EdgeInsetsDirectional.only(end: NexSpacing.xs),
            child: _archive
                ? FilledButton.tonal(
                    key: const ValueKey('notebook-archive-filter'),
                    onPressed: () => setState(() => _archive = false),
                    child: Text(words(context, 'archiveFilter')),
                  )
                : TextButton(
                    key: const ValueKey('notebook-archive-filter'),
                    onPressed: () => setState(() => _archive = true),
                    child: Text(words(context, 'archiveFilter')),
                  ),
          ),
        ],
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
      body: FutureBuilder<(List<ModuleRecord>, List<ModuleRecord>)>(
        future: _pages,
        builder: (context, snapshot) {
          if (snapshot.hasError) return _NotebookFailure(onRetry: _reload);
          final loaded = snapshot.data;
          if (loaded == null) return const _NotebookLoading();
          final (pages, clients) = loaded;
          final inView = pages.where(_inView).length;
          final rows = pages.where(_matches).toList()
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
          final sessionNumbers = notebookSessionNumbers(pages, widget.template);
          // One index and one grouping for the whole list, not one per row:
          // a returning client's history used to be rebuilt for every visit
          // on screen, with a name alone deciding who it belonged to.
          final clientsByName = family == NotebookFamily.beauty
              ? notebookClientIdsByName(clients)
              : const <String, Set<String>>{};
          final visitsByClient = family == NotebookFamily.beauty
              ? notebookVisitsByClientIndex(
                  pages,
                  dateKey: widget.template.dateKey,
                  idsByName: clientsByName,
                )
              : null;
          // A home-care list reads week by week and a journal month by month;
          // the band is a place in time, so the rows in it keep their own
          // grouping corners. Other families keep the single continuous list.
          final items = <Object>[];
          final positions = <String, (int, int)>{};
          final banded =
              family == NotebookFamily.homeCare ||
              family == NotebookFamily.journals;
          if (banded) {
            var group = <ModuleRecord>[];
            void closeGroup() {
              for (final (i, entry) in group.indexed) {
                positions[entry.id] = (i, group.length);
              }
            }

            Object? band;
            for (final row in rows) {
              final day =
                  notebookDay(row.body[widget.template.dateKey]) ??
                  row.updatedAt;
              final place = family == NotebookFamily.homeCare
                  ? notebookWeekStart(day, solar: solar)
                  : NexModuleMonth.of(day, solar: solar);
              if (band != place) {
                closeGroup();
                group = [];
                items.add(place);
                band = place;
              }
              group.add(row);
              items.add(row);
            }
            closeGroup();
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
                return _header(context, rows.length, inView, rows, pages);
              }
              if (rows.isEmpty) return _empty(context, inView);
              final item = items[index - 1];
              if (item is NexModuleMonth) {
                return _NotebookBand(label: item.title(context));
              }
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
                pages,
                visitsByClient,
                clientsByName,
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
    List<ModuleRecord> loaded,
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
          NexModuleHero(
            icon: hero.icon,
            moduleId: hero.moduleId,
            eyebrow: hero.eyebrow,
            headline: words(context, 'pagesCount', {
              'count': inView,
              'noun': widget.template.noun.count.inContext(context),
            }),
            caption: hero.caption,
            chips: [
              ?notebookShelfNote(
                context,
                family,
                widget.template,
                loaded,
                DateTime.now(),
              ),
            ],
          ),
          const SizedBox(height: NexSpacing.md),
        ],
        if (family == NotebookFamily.homeCare)
          _NotebookWeekStrip(
            records: rows,
            solar: NexModuleCalendar.solarOf(context),
            dateKey: widget.template.dateKey,
          ),
        // The word, not a lone box-and-arrow icon: that read as Download to
        // the people who live in this list.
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
        if (widget.template.dateKey != null ||
            const {
              'study',
              'appointments',
              'housekeeping',
            }.contains(widget.template.key))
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
      icon: widget.template.icon,
      message: widget.template.noun.none.inContext(context),
      action: Text(
        words(context, 'emptyHint', {
          'name': widget.template.noun.fresh.inContext(context),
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
    final template = widget.template;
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
    final due =
        note == null &&
            family != NotebookFamily.homeCare &&
            (status == null || family == NotebookFamily.orders)
        ? notebookRowDue(context, template, body, DateTime.now())
        : null;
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
