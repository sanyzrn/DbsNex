part of 'notebook_screen.dart';

/// The pages of one notebook: a list the person can search, narrow by state,
/// month or week, and switch to the archive — and one obvious way to add.
class _NotebookPages extends StatefulWidget {
  const _NotebookPages({
    required this.template,
    required this.builtIn,
    required this.store,
    required this.kind,
    required this.sharedClients,
    this.openRecord,
    this.initialStatus,
    this.title,
    this.hero,
    this.hue = NexHue.slate,
  });

  final NotebookTemplate template;

  /// The module's built-in templates, so the pages screen can tell an
  /// arrangement (an override of a built-in) from a notebook of the
  /// person's own — the customizer edits the first and owns the second.
  final List<NotebookTemplate> builtIn;

  final NexModuleStore store;
  final String kind;
  final bool sharedClients;
  final String? title;

  /// The record this list opens on, once — its id, or the empty string for
  /// the editor of a page that does not exist yet — when a module's own
  /// home sends the person straight to a page. Nothing opens a second
  /// time: a page the person closed stays closed, and a save returns to
  /// the list like every save does.
  final String? openRecord;
  final String? initialStatus;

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
  late String? _status = widget.initialStatus;
  String? _metricFilter;

  /// The way this notebook's records are being read — the list the screens
  /// always had, or one of the grouped views the shared engine offers. Kept
  /// for the screen's life only: a view is a way of reading, not another
  /// thing to store.
  String _view = 'list';

  /// The notebook this list reads — the effective form, refreshed with every
  /// change, because a form arranged while this list is open is arranged
  /// *here*: the list is the screen the person is looking at, not a copy of
  /// what the landing page knew when they left it.
  late NotebookTemplate _template = widget.template;

  /// Whether the page a module's home sent the person to has opened —
  /// successfully or not, it opens once.
  bool _autoOpened = false;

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
    unawaited(_refreshTemplate());
    setState(() {
      _pages = _load();
    });
  }

  Future<void> _refreshTemplate() async {
    final templates = await notebookEffectiveTemplates(
      widget.builtIn,
      widget.store,
    );
    final mine = templates
        .where((template) => template.key == _template.key)
        .firstOrNull;
    if (mine == null || !mounted) return;
    setState(() {
      _template = mine;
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
      _metricFilter != null ||
      _month != null ||
      _week;

  void _resetFilters() => setState(() {
    _search.clear();
    _status = null;
    _metricFilter = null;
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
      final outcome = await _notebookPush<_NotebookSaveResult>(
        context,
        _NotebookEditor(
          store: widget.store,
          template: _template,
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

  /// Whether this notebook's form carries money — the privacy toggle is
  /// offered only where there is something to hide.
  bool get _hasMoney =>
      _template.fields.any((field) => field.input == NotebookInput.money);

  bool get _hasPhotos => _template.fields.any(
    (field) => !field.hidden && field.input == NotebookInput.photo,
  );

  Future<void> _openGallery() async {
    await _notebookPush<void>(
      context,
      _NotebookPhotoGallery(
        store: widget.store,
        templates: [_template],
        onOpenRecord: (record) {
          Navigator.of(context).pop();
          unawaited(_edit(record));
        },
      ),
    );
    if (mounted) _reload();
  }

  /// The views this notebook can be read in: the list, the timeline wherever
  /// the notebook keeps a day, and the module's own (2.9.18) — a grouper per
  /// view, so a new one is one function, never a new screen.
  List<_NotebookViewChoice> get _views => [
    (
      key: 'list',
      label: notebookWords('List', 'فهرست'),
      icon: Icons.view_agenda_outlined,
      grouper: null,
    ),
    if (_template.fields.any((field) => field.input == NotebookInput.date))
      (
        key: notebookTimelineView.key,
        label: notebookTimelineView.label,
        icon: notebookTimelineView.icon,
        grouper: notebookTimelineView.grouper,
      ),
    for (final view in _template.views)
      (
        key: view.key,
        label: view.label,
        icon: view.icon,
        grouper: view.grouper,
      ),
  ];

  Future<void> _openClients() async {
    await _notebookPush<void>(
      context,
      _NotebookClients(store: widget.store, templates: [_template]),
    );
    if (mounted) _reload();
  }

  Future<void> _openCustomizer() async {
    final base = widget.builtIn
        .where((template) => template.key == _template.key)
        .firstOrNull;
    await nexShowSheet<void>(
      context: context,
      builder: (context) => _NotebookTemplateSheet(
        store: widget.store,
        kind: widget.kind,
        template: _template,
        base: base,
        hue: widget.hue,
      ),
    );
    if (mounted) _reload();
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
      record.body['template'] == _template.key &&
      (record.body['archived'] == true) == _archive;

  bool _matches(ModuleRecord record) {
    if (!_inView(record)) return false;
    final body = record.body;
    final status = notebookText(body[_template.statusKey]);
    if (_status != null && status != _status) return false;
    if (_metricFilter case final metric?) {
      final now = DateTime.now();
      final today = DateTime(now.year, now.month, now.day);
      switch (metric) {
        case 'overdue':
          final due = notebookFirstDueDay(_template, body);
          if (due == null || !due.isBefore(today)) return false;
        case 'done':
          if (!notebookRecordDone(_template, body)) return false;
        case 'open':
          final settlement = notebookOrderSettlement(body);
          final outstanding = settlement.state == NotebookOrderState.unpaid
              ? settlement.total
              : settlement.balance;
          if (outstanding == null || outstanding <= BigInt.zero) return false;
      }
    }
    if (_month case final month?) {
      final date = notebookDay(body[_template.dateKey]);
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
        _template.dateKey,
        for (final field in _template.fields)
          if (field.due && !_template.complete(body)) field.key,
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
        title: Text(widget.title ?? _template.label.inContext(context)),
        actions: [
          // The form itself is the one thing a person can make theirs —
          // its place is with the title, where the arrangement of the whole
          // shelf already sits, and not among the filters that narrow the
          // list below it.
          if (widget.sharedClients && !_archive)
            IconButton(
              key: const ValueKey('notebook-client-history'),
              tooltip: words(context, 'history'),
              icon: const Icon(Icons.people_outline),
              onPressed: _openClients,
            ),
          if (!_archive)
            IconButton(
              key: const ValueKey('notebook-customize'),
              tooltip: words(context, 'customize'),
              icon: const Icon(Icons.tune_outlined),
              onPressed: _openCustomizer,
            ),
          if (_hasMoney) const _NotebookPrivacyButton(),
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
          : widget.store.notebookBookName == null
          ? _addButton(context)
          : FutureBuilder<(List<ModuleRecord>, List<ModuleRecord>)>(
              future: _pages,
              builder: (context, snapshot) =>
                  snapshot.data?.$1.any(_inView) == true
                  ? _addButton(context)
                  : const SizedBox.shrink(),
            ),
      body: FutureBuilder<(List<ModuleRecord>, List<ModuleRecord>)>(
        future: _pages,
        builder: (context, snapshot) {
          if (snapshot.hasError) return _NotebookFailure(onRetry: _reload);
          final loaded = snapshot.data;
          if (loaded == null) return const _NotebookLoading();
          final (pages, clients) = loaded;
          // The page a module's own home sent the person to, opened now that
          // the records it belongs among are here — once, and after this
          // frame, because the editor is a push and a push is not made from
          // inside a build.
          if (widget.openRecord case final open? when !_autoOpened) {
            _autoOpened = true;
            WidgetsBinding.instance.addPostFrameCallback((_) {
              if (!mounted) return;
              if (open.isEmpty) {
                unawaited(_edit());
                return;
              }
              final target = pages
                  .where(
                    (page) =>
                        page.id == open &&
                        page.body['template'] == _template.key,
                  )
                  .firstOrNull;
              if (target != null) {
                unawaited(_edit(target));
              } else {
                nexShowBanner(
                  context,
                  message: notebookScreenStrings(context, 'recordMissing'),
                );
              }
            });
          }
          final inView = pages.where(_inView).length;
          final rows = pages.where(_matches).toList()
            ..sort((a, b) {
              final left =
                  notebookDay(a.body[_template.dateKey]) ?? a.updatedAt;
              final right =
                  notebookDay(b.body[_template.dateKey]) ?? b.updatedAt;
              final byDay = right.compareTo(left);
              return byDay != 0 ? byDay : b.updatedAt.compareTo(a.updatedAt);
            });
          final family = notebookFamilyOf(widget.store.notebookFamilyModule);
          final solar = NexModuleCalendar.solarOf(context);
          final sessionNumbers = notebookSessionNumbers(pages, _template);
          // One index and one grouping for the whole list, not one per row:
          // a returning client's history used to be rebuilt for every visit
          // on screen, with a name alone deciding who it belonged to.
          final clientsByName = family == NotebookFamily.beauty
              ? notebookClientIdsByName(clients)
              : const <String, Set<String>>{};
          final visitsByClient = family == NotebookFamily.beauty
              ? notebookVisitsByClientIndex(
                  pages,
                  dateKey: _template.dateKey,
                  idsByName: clientsByName,
                )
              : null;
          // A home-care list reads week by week and a journal month by month;
          // the band is a place in time, so the rows in it keep their own
          // grouping corners. Other families keep the single continuous list.
          final items = <Object>[];
          final positions = <String, (int, int)>{};
          final view = _views.where((view) => view.key == _view).firstOrNull;
          final grouper = view?.grouper;
          final grouped = grouper == null
              ? null
              : notebookGroupedRows(grouper, _template, rows);
          final banded =
              grouper == null &&
              (family == NotebookFamily.homeCare ||
                  family == NotebookFamily.journals);
          if (grouped != null) {
            // The grouped views read as bands: each band's label, then its
            // rows exactly as the list shows them — a view is a way of
            // reading the same records, never a different rendering of them.
            for (final band in grouped) {
              items.add(band);
              items.addAll(band.rows);
              for (final (i, entry) in band.rows.indexed) {
                positions[entry.id] = (i, band.rows.length);
              }
            }
          } else if (banded) {
            var group = <ModuleRecord>[];
            void closeGroup() {
              for (final (i, entry) in group.indexed) {
                positions[entry.id] = (i, group.length);
              }
            }

            Object? band;
            for (final row in rows) {
              final day =
                  notebookDay(row.body[_template.dateKey]) ?? row.updatedAt;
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
          final emptyBook =
              !_archive && inView == 0 && widget.store.notebookBookName != null;
          final list = ListView.builder(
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
                if (emptyBook) {
                  return _hasPhotos
                      ? Align(
                          alignment: AlignmentDirectional.centerStart,
                          child: _photoGalleryAction(context),
                        )
                      : const SizedBox(height: NexSpacing.md);
                }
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
              if (item
                  is ({
                    NotebookGroup? group,
                    int count,
                    List<ModuleRecord> rows,
                  })) {
                return _NotebookViewBand(
                  label:
                      item.group?.label(context) ?? words(context, 'undated'),
                  count: item.count,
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
          return widget.store.notebookBookName == null
              ? list
              : NexScrollFrame(child: list);
        },
      ),
    );
  }

  Widget _addButton(BuildContext context) => FloatingActionButton.extended(
    key: const ValueKey('notebook-new'),
    heroTag: null,
    onPressed: _edit,
    icon: const Icon(Icons.add),
    label: Text(_template.noun.fresh.inContext(context)),
  );

  Widget _photoGalleryAction(BuildContext context) => ActionChip(
    key: const ValueKey('notebook-photo-gallery-btn'),
    avatar: const Icon(Icons.photo_library_outlined, size: 16),
    label: Text(notebookScreenStrings(context, 'photoGallery')),
    onPressed: _openGallery,
  );

  Widget _header(
    BuildContext context,
    int shown,
    int inView,
    List<ModuleRecord> rows,
    List<ModuleRecord> loaded,
  ) {
    final words = notebookScreenStrings;
    final theme = Theme.of(context);
    final status = _template.status;
    final month = _month;
    final family = notebookFamilyOf(widget.store.notebookFamilyModule);
    final views = _views;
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
              'noun': _template.noun.count.inContext(context),
            }),
            caption: hero.caption,
            chips: [
              ?notebookShelfNote(
                context,
                family,
                _template,
                loaded,
                DateTime.now(),
              ),
            ],
          ),
          const SizedBox(height: NexSpacing.md),
        ],
        // The strip of figures the list opens on — the same ones the
        // family's own screens state, one row above the list that reads
        // them, and out of the archive, which is a different list.
        if (!_archive && inView > 0)
          _NotebookSummaryStrip(
            metrics: notebookSummaryMetrics(_template, loaded, DateTime.now()),
            hue: widget.hue,
            selectedKey: _metricFilter,
            onSelect: (key) => setState(
              () => _metricFilter = _metricFilter == key ? null : key,
            ),
          ),
        // The way the records are read: list, timeline, a module's own.
        if (views.length > 1 && inView > 0)
          _NotebookViewSwitcher(
            views: views,
            selected: _view,
            onSelected: (key) => setState(() => _view = key),
          ),
        if (family == NotebookFamily.homeCare)
          _NotebookWeekStrip(
            records: rows,
            solar: NexModuleCalendar.solarOf(context),
            dateKey: _template.dateKey,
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
          enableSuggestions: true,
          onChanged: (_) => setState(() {}),
        ),
        const SizedBox(height: NexSpacing.xs),
        if (_template.dateKey != null ||
            _hasPhotos ||
            const {
              'study',
              'appointments',
              'housekeeping',
            }.contains(_template.key))
          Wrap(
            spacing: NexSpacing.sm,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              if (_template.dateKey != null)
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
              }.contains(_template.key))
                FilterChip(
                  key: const ValueKey('notebook-week-filter'),
                  label: Text(words(context, 'week')),
                  selected: _week,
                  onSelected: (value) => setState(() {
                    _week = value;
                    _month = null;
                  }),
                ),
              if (_hasPhotos && !_archive) _photoGalleryAction(context),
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
}
