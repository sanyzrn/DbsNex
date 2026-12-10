part of 'notebook_screen.dart';

/// The pages of one notebook: a list the person can search, narrow by state,
/// month, week or tag, read on a calendar or in groups, and switch to the
/// archive — and one obvious way to add.
class _NotebookPages extends StatefulWidget {
  const _NotebookPages({
    required this.template,
    required this.store,
    required this.kind,
    required this.sharedClients,
    this.settingsId,
    this.title,
    this.hero,
    this.hue = NexHue.slate,
  });

  /// The built-in this notebook is: its own tweaks, and the ones the person
  /// made, are read from the store and applied onto it.
  final NotebookTemplate template;
  final NexModuleStore store;
  final String kind;
  final bool sharedClients;

  /// Which settings record holds this notebook's own fields: the built-in's
  /// key, or the id a duplicate was born from.
  final String? settingsId;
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
  late Future<(List<ModuleRecord>, List<ModuleRecord>, NotebookTemplate)> _pages;
  bool _archive = false;
  bool _opening = false;
  NexModuleMonth? _month;
  bool _week = false;
  String? _status;
  String? _tag;
  _NotebookView _view = _NotebookView.list;

  @override
  void initState() {
    super.initState();
    _pages = _load();
    _changes = widget.store.changes.listen((_) => _reload());
  }

  /// The pages of this notebook, the shared client list that decides who a
  /// visit belongs to, and this person's own fields for it — read together,
  /// so a row note, a client history and a made field all resolve an
  /// identity the same way.
  Future<(List<ModuleRecord>, List<ModuleRecord>, NotebookTemplate)>
  _load() async {
    final pages = await widget.store.list(widget.kind);
    final clients = widget.sharedClients
        ? await widget.store.list('client')
        : const <ModuleRecord>[];
    final id = widget.settingsId ?? widget.template.key;
    final stored = await widget.store.get('template', id);
    final template = stored == null
        ? widget.template
        : notebookEffectiveTemplate(
            widget.template,
            NotebookTemplateSettings.of(id, stored),
          );
    return (pages, clients, template);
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
      _week ||
      _tag != null;

  void _resetFilters() => setState(() {
    _search.clear();
    _status = null;
    _month = null;
    _week = false;
    _tag = null;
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
      final stored = await widget.store.get(
        'template',
        widget.settingsId ?? widget.template.key,
      );
      final template = stored == null
          ? widget.template
          : notebookEffectiveTemplate(
              widget.template,
              NotebookTemplateSettings.of(
                widget.settingsId ?? widget.template.key,
                stored,
              ),
            );
      if (!mounted) return;
      final outcome = await _notebookPush<_NotebookOutcome>(
        context,
        _NotebookEditor(
          store: widget.store,
          template: template,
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

  /// One tap on a recurring care row: the day is logged into its history and
  /// the next one is scheduled from today by the interval the record keeps,
  /// with the reminder it carries re-armed for the new day.
  Future<void> _completeCycle(
    NotebookTemplate template,
    ModuleRecord record,
  ) async {
    final recurrence = notebookRecurrence(template);
    if (recurrence == null) return;
    final every = int.tryParse(
      notebookAscii(notebookText(record.body[recurrence.everyKey])),
    );
    if (every == null || every <= 0) {
      nexShowBanner(
        context,
        message: notebookScreenStrings(context, 'cycleNeedsInterval'),
      );
      return;
    }
    final persian = NexModuleStrings.persian(context);
    final unit = notebookText(record.body[recurrence.unitKey]);
    final today = DateTime.now();
    final next = notebookAdvanceDate(
      today,
      every,
      unit.isEmpty ? 'day' : unit,
    );
    final history = [
      ...notebookRows(record.body[recurrence.historyKey]),
      {
        'date': notebookDateText(today),
        if (notebookText(record.body['nextAction'])
            case final action
            when action.isNotEmpty)
          'observation': action,
      },
    ];
    final saved = {
      ...record.body,
      recurrence.historyKey: history,
      recurrence.nextKey: notebookDateText(next),
    };
    try {
      await widget.store.put(widget.kind, record.id, saved);
      await armNotebookReminder(
        widget.store,
        template,
        saved,
        record.id,
        kind: widget.kind,
        persian: persian,
      );
      if (mounted) {
        nexShowBanner(
          context,
          message: notebookScreenStrings(context, 'cycleDone', {
            'date': nexModuleDateLabel(context, next),
          }),
        );
      }
    } catch (_) {
      if (mounted) {
        nexShowBanner(
          context,
          message: notebookScreenStrings(context, 'saveError'),
          kind: NexBannerKind.failed,
        );
      }
    }
  }

  Future<void> _openTemplateSettings(NotebookTemplate template) async {
    await nexShowSheet<void>(
      context: context,
      builder: (sheetContext) => _NotebookTemplateSheet(
        store: widget.store,
        template: widget.template,
        settingsId: widget.settingsId ?? widget.template.key,
        title: notebookScreenStrings(sheetContext, 'templateSettings'),
      ),
    );
    if (mounted) _reload();
  }

  Future<void> _openGallery() async {
    final pages = await widget.store.list(widget.kind);
    if (!mounted) return;
    final rows = pages.where(_inView).toList();
    await _notebookPush<void>(
      context,
      _NotebookGallery(
        store: widget.store,
        template: _galleryTemplate(rows),
        rows: rows,
      ),
    );
  }

  /// The template the gallery labels its photos with: the person's own
  /// fields, when the notebook has any.
  NotebookTemplate _galleryTemplate(List<ModuleRecord> rows) {
    final loaded = _loadedTemplate;
    return loaded ?? widget.template;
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

  bool _matches(NotebookTemplate template, ModuleRecord record) {
    if (!_inView(record)) return false;
    final body = record.body;
    final status = notebookText(body[template.statusKey]);
    if (_status != null && status != _status) return false;
    if (_tag != null && !notebookTagsOf(body).contains(_tag)) return false;
    if (_month case final month?) {
      final date = notebookDay(body[template.dateKey]);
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
        template.dateKey,
        for (final field in template.fields)
          if (field.due && !template.complete(body)) field.key,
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
          if (_hasMoney) _notebookPrivacyButton(context),
          NexPopupMenuButton<String>(
            key: const ValueKey('notebook-pages-menu'),
            tooltip: words(context, 'more'),
            icon: const Icon(Icons.more_vert),
            itemBuilder: (menuContext) => [
              nexMenuItem(
                value: 'settings',
                icon: Icons.tune,
                label: words(menuContext, 'templateCustomize'),
              ),
              nexMenuItem(
                value: 'gallery',
                icon: Icons.photo_library_outlined,
                label: words(menuContext, 'galleryTitle'),
              ),
            ],
            onSelected: (choice) {
              if (choice == 'gallery') {
                unawaited(_openGallery());
              } else {
                unawaited(_openTemplateSettings(widget.template));
              }
            },
          ),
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
      body: FutureBuilder<
        (List<ModuleRecord>, List<ModuleRecord>, NotebookTemplate)
      >(
        future: _pages,
        builder: (context, snapshot) {
          if (snapshot.hasError) return _NotebookFailure(onRetry: _reload);
          final loaded = snapshot.data;
          if (loaded == null) return const _NotebookLoading();
          final (pages, clients, template) = loaded;
          final family = notebookFamilyOf(widget.store.module);
          final inView = pages.where(_inView).length;
          final rows = pages.where((row) => _matches(template, row)).toList()
            ..sort((a, b) {
              final left = notebookDay(a.body[template.dateKey]) ?? a.updatedAt;
              final right = notebookDay(b.body[template.dateKey]) ?? b.updatedAt;
              final byDay = right.compareTo(left);
              return byDay != 0 ? byDay : b.updatedAt.compareTo(a.updatedAt);
            });
          _rowsNow = rows;
          _loadedTemplate = template;
          final solar = NexModuleCalendar.solarOf(context);
          final sessionNumbers = notebookSessionNumbers(pages, template);
          // One index and one grouping for the whole list, not one per row:
          // a returning client's history used to be rebuilt for every visit
          // on screen, with a name alone deciding who it belonged to.
          final clientsByName = family == NotebookFamily.beauty
              ? notebookClientIdsByName(clients)
              : const <String, Set<String>>{};
          final visitsByClient = family == NotebookFamily.beauty
              ? notebookVisitsByClientIndex(
                  pages,
                  dateKey: template.dateKey,
                  idsByName: clientsByName,
                )
              : null;
          Widget rowFor(ModuleRecord record, int i, int count) =>
              _notebookRecordRow(
                context,
                this,
                template: template,
                record: record,
                i: i,
                count: count,
                family: family,
                sessionNumbers: sessionNumbers,
                siblings: pages,
                visitsByClient: visitsByClient,
                clientsByName: clientsByName,
              );
          final views = _notebookViewsFor(template, family);
          if (!views.contains(_view)) _view = _NotebookView.list;
          return ListView.builder(
            padding: EdgeInsetsDirectional.fromSTEB(
              NexSpacing.md,
              NexSpacing.sm,
              NexSpacing.md,
              // Clear of the extended button and the system bars.
              NexSpacing.xl * 3 + nexBottomInset(context),
            ),
            itemCount: 1 +
                (rows.isEmpty
                    ? 1
                    : _itemCount(template, rows, family, solar)),
            itemBuilder: (context, index) {
              if (index == 0) {
                return _header(
                  context,
                  template,
                  family,
                  views,
                  rows,
                  inView,
                  pages,
                );
              }
              if (rows.isEmpty) {
                return _notebookEmpty(this, context, template, family, inView);
              }
              return switch (_view) {
                _NotebookView.calendar => _notebookCalendarBody(
                  context,
                  template: template,
                  family: family,
                  rows: rows,
                  solar: solar,
                  rowFor: rowFor,
                ),
                _NotebookView.board => _notebookBoardBody(
                  context,
                  template: template,
                  family: family,
                  rows: rows,
                  rowFor: rowFor,
                ),
                _NotebookView.list => _notebookListBody(
                  context,
                  this,
                  template: template,
                  family: family,
                  rows: rows,
                  solar: solar,
                  sessionNumbers: sessionNumbers,
                  pages: pages,
                  visitsByClient: visitsByClient,
                  clientsByName: clientsByName,
                  itemIndex: index - 1,
                ),
              };
            },
          );
        },
      ),
    );
  }

  List<ModuleRecord>? _rowsNow;
  NotebookTemplate? _loadedTemplate;

  /// The family this notebook reads as, for the helpers split out of the
  /// screen (its views and its tag chips).
  NotebookFamily get family =>
      notebookFamilyOf(widget.store.module);

  bool get _hasMoney =>
      widget.template.orderAmounts ||
      widget.template.fields.any(
        (field) => field.input == NotebookInput.money,
      );

  int _itemCount(
    NotebookTemplate template,
    List<ModuleRecord> rows,
    NotebookFamily family,
    bool solar,
  ) => switch (_view) {
        _NotebookView.list =>
          _notebookListItems(template, rows, family, solar).length,
        _NotebookView.calendar => 1,
        _NotebookView.board => 1,
      };

  Widget _header(
    BuildContext context,
    NotebookTemplate template,
    NotebookFamily family,
    List<_NotebookView> views,
    List<ModuleRecord> rows,
    int inView,
    List<ModuleRecord> loaded,
  ) {
    final words = notebookScreenStrings;
    final theme = Theme.of(context);
    final status = template.status;
    final month = _month;
    final solar = NexModuleCalendar.solarOf(context);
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
              'noun': template.noun.count.inContext(context),
            }),
            caption: hero.caption,
            chips: [
              ?notebookShelfNote(
                context,
                family,
                template,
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
            solar: solar,
            dateKey: template.dateKey,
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
        if (!_archive && rows.isNotEmpty)
          _NotebookMetricsStrip(
            family: family,
            template: template,
            summary: notebookSummaryOf(
              rows,
              template,
              solar: solar,
            ),
          ),
        if (views.length > 1 && !_archive)
          Padding(
            padding: const EdgeInsetsDirectional.only(bottom: NexSpacing.sm),
            child: NexAdaptiveSegments<_NotebookView>(
              key: const ValueKey('notebook-views'),
              segments: [
                for (final view in views)
                  ButtonSegment(
                    value: view,
                    icon: Icon(switch (view) {
                      _NotebookView.list => Icons.view_list_outlined,
                      _NotebookView.calendar => Icons.calendar_month_outlined,
                      _NotebookView.board => Icons.view_week_outlined,
                    }),
                    label: Text(
                      words(
                        context,
                        switch (view) {
                          _NotebookView.list => 'viewList',
                          _NotebookView.calendar => 'viewCalendar',
                          _NotebookView.board =>
                            family == NotebookFamily.homeCare &&
                                template.status == null
                            ? 'viewPlaces'
                            : 'viewBoard',
                        },
                      ),
                    ),
                  ),
              ],
              selected: {_view},
              onSelectionChanged: (selection) => setState(
                () => _view = selection.first,
              ),
            ),
          ),
        NexSearchField(
          controller: _search,
          hintText: words(context, 'search'),
          private: true,
          onChanged: (_) => setState(() {}),
        ),
        const SizedBox(height: NexSpacing.xs),
        if (template.dateKey != null ||
            const {'study', 'appointments', 'housekeeping'}.contains(
              template.key,
            ))
          Wrap(
            spacing: NexSpacing.sm,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              if (template.dateKey != null)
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
              }.contains(template.key))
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
        if (_notebookTagChips(this, template) case final tags? when tags.isNotEmpty)
          SingleChildScrollView(
            key: const ValueKey('notebook-tag-filter'),
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsetsDirectional.symmetric(
              vertical: NexSpacing.xs,
            ),
            child: Row(
              children: [
                for (final (key, label) in [
                  (null, words(context, 'tagAll')),
                  for (final tag in tags) (tag, tag),
                ])
                  Padding(
                    padding: const EdgeInsetsDirectional.only(
                      end: NexSpacing.sm,
                    ),
                    child: ChoiceChip(
                      key: ValueKey('notebook-tag-${key ?? 'all'}'),
                      label: Text(label),
                      selected: _tag == key,
                      onSelected: (_) => setState(() => _tag = key),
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
                    words(context, 'filteredVisits', {'n': rows.length, 'm': inView}),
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
