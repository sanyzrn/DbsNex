part of 'notebook_screen.dart';

enum _NotebookClientSort { recent, name }

/// The shared client history: earlier records and upcoming appointments,
/// with a booking action for every customer.
///
/// The filters — a name, a service, a range of days on the calendar the app
/// is set to — combine, and when any of them is at work the counts and the
/// dates say so: the line above the cards names the subset the cards
/// below are speaking for.
class _NotebookClients extends StatefulWidget {
  const _NotebookClients({required this.store, required this.templates});

  final NexModuleStore store;
  final List<NotebookTemplate> templates;

  @override
  State<_NotebookClients> createState() => _NotebookClientsState();
}

class _NotebookClientsState extends State<_NotebookClients> {
  final _search = TextEditingController();
  late var _data = _load();
  bool _opening = false;
  _NotebookClientSort _sort = _NotebookClientSort.recent;
  String? _service;
  DateTime? _from, _until;

  /// The clients whose cards the person has opened, kept as real state
  /// (2.9.18): a reload — the round-trip through a booking, a save, an
  /// import — rebuilds the list, and a card a person had open survives it
  /// by design rather than by build order, so the rows they were reading
  /// are still there when they come back.
  final _expandedClients = <String>{};

  Future<(List<ModuleRecord>, List<ModuleRecord>)> _load() async =>
      (await widget.store.list('client'), await widget.store.list('page'));

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  bool get _filtering => _service != null || _from != null || _until != null;

  void _reload() {
    if (!mounted) return;
    setState(() {
      _data = _load();
    });
  }

  bool _pageMatchesFilters(ModuleRecord record) {
    if (_service != null && record.body['template'] != _service) {
      return false;
    }
    final from = _from, until = _until;
    if (from != null || until != null) {
      final day = notebookDay(record.body['visitDate']);
      if (day == null) return false;
      if (from != null &&
          day.isBefore(DateTime(from.year, from.month, from.day))) {
        return false;
      }
      // Until is the day itself included, the way a person reads "until".
      if (until != null &&
          day.isAfter(DateTime(until.year, until.month, until.day))) {
        return false;
      }
    }
    return true;
  }

  Future<void> _open(
    NotebookTemplate template,
    ModuleRecord record,
    List<ModuleRecord> clients,
  ) async {
    if (_opening) return;
    _opening = true;
    try {
      // The whole notebook travels with the page, so the returning client's
      // earlier visits are recalled at the top of the record itself.
      final siblings = await widget.store.list('page');
      if (!mounted) return;
      await _notebookPush<void>(
        context,
        _NotebookEditor(
          store: widget.store,
          template: template,
          kind: 'page',
          clients: clients,
          sharedClients: true,
          record: record,
          siblings: siblings,
        ),
      );
      _reload();
    } finally {
      _opening = false;
    }
  }

  /// The next appointment for a customer, on the service they last came
  /// for: a record of its own, the customer already selected, and nothing
  /// of the old visit carried over unless the person asks for it.
  Future<void> _book(
    ModuleRecord client,
    List<ModuleRecord> clients,
    List<ModuleRecord> visits,
    Map<String, NotebookTemplate> lookup,
  ) async {
    if (_opening) return;
    _opening = true;
    try {
      final now = DateTime.now();
      final previous = visits
          .where(
            (visit) =>
                !notebookVisitIsUpcoming(visit.body, now) &&
                notebookVisitNoService(visit.body) == null &&
                visit.body['status'] != 'booked',
          )
          .toList();
      final previousBody = previous.isEmpty ? null : previous.first.body;
      final template =
          (previousBody == null ? null : lookup[previousBody['template']]) ??
          widget.templates.first;
      await _notebookPush<void>(
        context,
        _NotebookEditor(
          store: widget.store,
          template: template,
          kind: 'page',
          clients: clients,
          sharedClients: true,
          bookingClient: client,
          previousVisit: previousBody,
          siblings: visits,
        ),
      );
      _reload();
    } finally {
      _opening = false;
    }
  }

  /// The last service again, in one tap (2.9.18): a new record of the
  /// same notebook, the customer already chosen and the repeatable craft
  /// of the last visit already in the form — the same copy the record's
  /// own page offers, offered where the last visit is read. Nothing is
  /// saved until the person saves the form.
  Future<void> _repeat(
    ModuleRecord visit,
    List<ModuleRecord> clients,
    Map<String, NotebookTemplate> lookup,
  ) async {
    if (_opening) return;
    _opening = true;
    try {
      final template = lookup[visit.body['template']];
      if (template == null) return;
      final clientId = notebookText(notebookMap(visit.body['person'])['id']);
      final client = clients.where((row) => row.id == clientId).firstOrNull;
      final siblings = await widget.store.list('page');
      if (!mounted) return;
      await _notebookPush<void>(
        context,
        _NotebookEditor(
          store: widget.store,
          template: template,
          kind: 'page',
          clients: clients,
          sharedClients: true,
          copy: notebookRepeatVisitCopy(template, visit.body),
          copyFrom: visit.id,
          bookingClient: client,
          siblings: siblings,
        ),
      );
      _reload();
    } finally {
      _opening = false;
    }
  }

  Future<void> _export() async {
    final words = notebookScreenStrings;
    final ok = await exportNotebookClients(
      widget.store,
      header: words(context, 'csvNameColumn'),
    );
    if (!ok && mounted) {
      nexShowBanner(context, message: words(context, 'exportEmpty'));
    }
  }

  Future<void> _import() async {
    final words = notebookScreenStrings;
    final file = await openFile(
      acceptedTypeGroups: const [
        XTypeGroup(label: 'CSV', extensions: ['csv', 'txt']),
      ],
    );
    if (file == null) return;
    String text;
    try {
      text = await File(file.path).readAsString(encoding: utf8);
    } on Exception {
      if (mounted) {
        nexShowBanner(context, message: words(context, 'importReadError'));
      }
      return;
    }
    final read = readNotebookClientsCsv(text);
    if (!read.headerOk) {
      if (mounted) {
        nexShowBanner(context, message: words(context, 'importInvalidHeader'));
      }
      return;
    }
    final clients = await widget.store.list('client');
    final preview = previewNotebookClientsCsv(read, {
      for (final client in clients) ...[
        client.id,
        notebookClientId(notebookText(client.body['person'])),
      ],
    });
    if (!mounted) return;
    final added = await nexShowSheet<int>(
      context: context,
      builder: (context) => _NotebookImportSheet(
        store: widget.store,
        preview: preview,
        title: words(context, 'importTitle'),
      ),
    );
    if (added != null && added > 0) _reload();
  }

  @override
  Widget build(BuildContext context) {
    final words = notebookScreenStrings;
    final theme = Theme.of(context);
    final lookup = {
      for (final template in widget.templates) template.key: template,
    };
    final now = DateTime.now();
    return Scaffold(
      appBar: NexAppBar(
        title: Text(words(context, 'history')),
        actions: [
          // The before-and-after gallery of the records this history reads
          // (2.9.18): the photos of every visit, as the pairs a comparison
          // reads. A salon keeps them; a notebook family that does not
          // never sees the door.
          if (notebookFamilyOf(widget.store.module) == NotebookFamily.beauty)
            IconButton(
              key: const ValueKey('notebook-clients-gallery'),
              tooltip: words(context, 'photoGallery'),
              icon: const Icon(Icons.photo_library_outlined),
              onPressed: () => _notebookPush<void>(
                context,
                _NotebookPhotoGallery(
                  store: widget.store,
                  templates: widget.templates,
                ),
              ),
            ),
          IconButton(
            key: const ValueKey('notebook-clients-sort'),
            tooltip: _sort == _NotebookClientSort.recent
                ? words(context, 'sortByVisit')
                : words(context, 'sortByName'),
            onPressed: () => setState(() {
              _sort = _sort == _NotebookClientSort.recent
                  ? _NotebookClientSort.name
                  : _NotebookClientSort.recent;
            }),
            icon: Icon(
              _sort == _NotebookClientSort.recent
                  ? Icons.schedule
                  : Icons.sort_by_alpha,
            ),
          ),
          // Taking the list out and bringing one in is not a way of looking
          // at it, so it does not sit among the filters.
          NexPopupMenuButton<String>(
            key: const ValueKey('notebook-clients-more'),
            tooltip: words(context, 'more'),
            icon: const Icon(Icons.more_vert),
            itemBuilder: (context) => [
              nexMenuItem(
                key: const ValueKey('notebook-clients-export'),
                value: 'export',
                icon: Icons.ios_share_outlined,
                label: words(context, 'exportCustomers'),
              ),
              nexMenuItem(
                key: const ValueKey('notebook-clients-import'),
                value: 'import',
                icon: Icons.file_open_outlined,
                label: words(context, 'importCustomers'),
              ),
            ],
            onSelected: (value) => value == 'export' ? _export() : _import(),
          ),
        ],
      ),
      body: FutureBuilder(
        future: _data,
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return _NotebookFailure(onRetry: _reload);
          }
          final data = snapshot.data;
          if (data == null) {
            return const _NotebookLoading();
          }
          final (clients, records) = data;

          // A history reads in visit order, not in "last edited" order:
          // correcting an old page must not move it to the top of the list.
          DateTime visitDay(ModuleRecord record) =>
              notebookDay(record.body['visitDate']) ?? record.updatedAt;
          // A visit saved before the shared client list existed carries a
          // name and no stable id. The shared grouping uses the stable id
          // first and falls back to the name only when one client has it.
          final known = [
            for (final record in records)
              if (record.body['archived'] != true &&
                  lookup.containsKey(record.body['template']))
                record,
          ];
          final services = <String>{
            for (final record in known) record.body['template'] as String,
          };
          final groups = notebookVisitsByClient(
            known,
            dateKey: 'visitDate',
            clients: clients,
          );

          if (_service case final selected?) services.add(selected);
          final filtering = _filtering || _search.text.trim().isNotEmpty;
          final totalVisits = groups.values.expand((visits) => visits).length;

          String visitSummary(int count, DateTime last) => words(
            context,
            'visitSummary',
            {'n': count, 'date': nexModuleDateLabel(context, last)},
          );

          // The history counts dated records. A past date says nothing
          // about whether the customer arrived.
          final cards = <Widget>[];
          final query = notebookClientId(_search.text);
          final sorted = clients.where((client) {
            final name = notebookClientId(notebookText(client.body['person']));
            return name.isNotEmpty && name.contains(query);
          }).toList();
          sorted.sort((a, b) {
            if (_sort == _NotebookClientSort.name) {
              return notebookNameSortKey(
                notebookText(a.body['person']),
              ).compareTo(notebookNameSortKey(notebookText(b.body['person'])));
            }
            DateTime? lastHistoryDay(ModuleRecord client) {
              for (final visit
                  in groups['id:${client.id}'] ?? const <ModuleRecord>[]) {
                if (!notebookVisitIsUpcoming(visit.body, now) &&
                    notebookVisitNoService(visit.body) == null) {
                  return visitDay(visit);
                }
              }
              return null;
            }

            final first = lastHistoryDay(a), second = lastHistoryDay(b);
            if (first == null) return second == null ? 0 : 1;
            return second == null ? -1 : second.compareTo(first);
          });
          var shownVisits = 0;
          for (final client in sorted) {
            final visits = groups['id:${client.id}'] ?? const <ModuleRecord>[];
            final numbered = visits
                .where((visit) => notebookVisitNoService(visit.body) == null)
                .toList();
            final numberById = {
              for (final (index, visit) in numbered.indexed)
                visit.id: numbered.length - index,
            };
            final matching = filtering
                ? visits.where(_pageMatchesFilters).toList()
                : visits;
            if (_filtering && matching.isEmpty) continue;
            shownVisits += matching.length;
            final upcoming = matching
                .where((visit) => notebookVisitIsUpcoming(visit.body, now))
                .toList();
            final earlier = matching.where(
              (visit) => !notebookVisitIsUpcoming(visit.body, now),
            );
            final countSource = earlier
                .where((visit) => notebookVisitNoService(visit.body) == null)
                .toList();
            final latest = countSource.isEmpty
                ? client.updatedAt
                : visitDay(countSource.first);
            final latestSource = countSource.isEmpty ? null : countSource.first;
            final nextDay = upcoming.isEmpty ? null : visitDay(upcoming.last);
            final summary = latestSource == null
                ? words(context, 'noHistoryRecords')
                : [
                    visitSummary(countSource.length, latest),
                    ?_serviceText(latestSource, lookup, context),
                  ].join(' · ');
            cards.add(
              Padding(
                padding: const EdgeInsetsDirectional.only(
                  bottom: NexSpacing.sm,
                ),
                child: ExpansionTile(
                  key: ValueKey('notebook-client-tile-${client.id}'),
                  initiallyExpanded: _expandedClients.contains(client.id),
                  onExpansionChanged: (open) => setState(
                    () => open
                        ? _expandedClients.add(client.id)
                        : _expandedClients.remove(client.id),
                  ),
                  // The same rounded card every other list in the app draws,
                  // rather than Material's own flat tile with its dividers.
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(NexRadius.lg),
                  ),
                  collapsedShape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(NexRadius.lg),
                  ),
                  backgroundColor: theme.colorScheme.surfaceContainerHighest,
                  collapsedBackgroundColor:
                      theme.colorScheme.surfaceContainerHighest,
                  tilePadding: const EdgeInsetsDirectional.symmetric(
                    horizontal: NexSpacing.md,
                    vertical: NexSpacing.xs,
                  ),
                  childrenPadding: const EdgeInsetsDirectional.only(
                    bottom: NexSpacing.sm,
                  ),
                  leading: CircleAvatar(
                    backgroundColor: theme.colorScheme.surfaceContainerHigh,
                    foregroundColor: theme.colorScheme.onSurfaceVariant,
                    child: Text(
                      nexDigits(
                        notebookText(client.body['person']).characters.first,
                        persian: NexModuleStrings.persian(context),
                      ),
                      style: theme.textTheme.titleSmall,
                    ),
                  ),
                  title: Row(
                    children: [
                      Expanded(
                        child: Text(notebookText(client.body['person'])),
                      ),
                      // The one thing to do from here, and it is always in
                      // reach: the same booking, offered twice, was two taps
                      // to learn and one to choose between.
                      IconButton(
                        key: ValueKey('notebook-client-book-${client.id}'),
                        tooltip: words(context, 'bookNew'),
                        onPressed: () => _book(client, clients, visits, lookup),
                        icon: const Icon(Icons.event_available_outlined),
                      ),
                    ],
                  ),
                  subtitle: nextDay == null
                      ? Text(summary, style: theme.textTheme.bodySmall)
                      : Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(summary, style: theme.textTheme.bodySmall),
                            Text(
                              words(context, 'nextAppointmentLine', {
                                'date': nexModuleDateLabel(context, nextDay),
                              }),
                              style: theme.textTheme.bodySmall,
                            ),
                          ],
                        ),
                  children: [
                    Padding(
                      padding: const EdgeInsetsDirectional.fromSTEB(
                        NexSpacing.md,
                        0,
                        NexSpacing.md,
                        NexSpacing.sm,
                      ),
                      child: FilledButton.tonalIcon(
                        key: ValueKey('notebook-client-book-cta-${client.id}'),
                        onPressed: () => _book(client, clients, visits, lookup),
                        icon: const Icon(Icons.event_available_outlined),
                        label: Text(words(context, 'bookNew')),
                      ),
                    ),
                    // The last service again, in one tap — offered where the
                    // last visit is read, and only where there is one.
                    if (latestSource != null)
                      Padding(
                        padding: const EdgeInsetsDirectional.fromSTEB(
                          NexSpacing.md,
                          0,
                          NexSpacing.md,
                          NexSpacing.sm,
                        ),
                        child: FilledButton.tonalIcon(
                          key: ValueKey('notebook-client-repeat-${client.id}'),
                          onPressed: () =>
                              _repeat(latestSource, clients, lookup),
                          icon: const Icon(Icons.repeat),
                          label: Text(words(context, 'repeatLast')),
                        ),
                      ),
                    if (earlier.isNotEmpty)
                      Padding(
                        padding: const EdgeInsetsDirectional.fromSTEB(
                          NexSpacing.lg,
                          NexSpacing.sm,
                          NexSpacing.md,
                          NexSpacing.xs,
                        ),
                        child: Text(
                          words(context, 'earlierVisits', {
                            'n': earlier.length,
                          }),
                          style: theme.textTheme.labelLarge?.copyWith(
                            color: theme.colorScheme.onSurfaceVariant,
                          ),
                        ),
                      ),
                    for (final visit in earlier)
                      _visitRow(
                        visit,
                        clients,
                        lookup,
                        number: numberById[visit.id],
                        last: visit.id == latestSource?.id,
                      ),
                    if (upcoming.isNotEmpty) ...[
                      Padding(
                        padding: const EdgeInsetsDirectional.fromSTEB(
                          NexSpacing.lg,
                          NexSpacing.sm,
                          NexSpacing.md,
                          NexSpacing.xs,
                        ),
                        child: Text(
                          words(context, 'upcoming'),
                          style: theme.textTheme.labelLarge?.copyWith(
                            color: theme.colorScheme.onSurfaceVariant,
                          ),
                        ),
                      ),
                      for (final visit in upcoming.reversed)
                        _visitRow(
                          visit,
                          clients,
                          lookup,
                          number: numberById[visit.id],
                          last: false,
                        ),
                    ],
                  ],
                ),
              ),
            );
          }

          return ListView(
            padding: const EdgeInsetsDirectional.all(NexSpacing.md),
            children: [
              NexSearchField(
                controller: _search,
                private: true,
                enableSuggestions: true,
                hintText: words(context, 'clientSearch'),
                onChanged: (_) => setState(() {}),
              ),
              const SizedBox(height: NexSpacing.sm),
              Wrap(
                spacing: NexSpacing.sm,
                runSpacing: NexSpacing.xs,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  ActionChip(
                    key: const ValueKey('notebook-clients-sort-chip'),
                    avatar: Icon(
                      _sort == _NotebookClientSort.recent
                          ? Icons.schedule
                          : Icons.sort_by_alpha,
                    ),
                    label: Text(
                      _sort == _NotebookClientSort.recent
                          ? words(context, 'sortByVisit')
                          : words(context, 'sortByName'),
                    ),
                    onPressed: () => setState(() {
                      _sort = _sort == _NotebookClientSort.recent
                          ? _NotebookClientSort.name
                          : _NotebookClientSort.recent;
                    }),
                  ),
                  if (services.length > 1)
                    DropdownButton<String?>(
                      key: const ValueKey('notebook-clients-service'),
                      isDense: true,
                      borderRadius: nexDropdownRadius,
                      dropdownColor: nexDropdownColor(context),
                      value: _service,
                      onChanged: (value) => setState(() => _service = value),
                      items: [
                        DropdownMenuItem(
                          value: null,
                          child: Text(words(context, 'allServices')),
                        ),
                        for (final key in services)
                          DropdownMenuItem(
                            value: key,
                            child: Text(lookup[key]!.label.inContext(context)),
                          ),
                      ],
                    ),
                  ActionChip(
                    key: const ValueKey('notebook-clients-date'),
                    avatar: const Icon(Icons.date_range_outlined),
                    label: Text(_rangeLabel(context, words)),
                    onPressed: () async {
                      await nexShowSheet<void>(
                        context: context,
                        builder: (context) => _NotebookDateRangeSheet(
                          title: words(context, 'dateFilter'),
                          from: _from,
                          until: _until,
                          onChanged: (from, until) => setState(() {
                            _from = from;
                            _until = until;
                          }),
                        ),
                      );
                    },
                  ),
                  if (filtering)
                    ActionChip(
                      key: const ValueKey('notebook-clients-reset'),
                      avatar: const Icon(Icons.filter_alt_off_outlined),
                      label: Text(words(context, 'resetFilters')),
                      onPressed: () => setState(() {
                        _search.clear();
                        _service = null;
                        _from = null;
                        _until = null;
                      }),
                    ),
                ],
              ),
              if (filtering)
                Padding(
                  padding: const EdgeInsetsDirectional.only(top: NexSpacing.xs),
                  child: Text(
                    key: const ValueKey('notebook-clients-filtered'),
                    words(context, 'filteredVisits', {
                      'n': shownVisits,
                      'm': totalVisits,
                    }),
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                ),
              if (cards.isEmpty)
                NexEmptyState(
                  icon: filtering ? Icons.search_off : Icons.people_outline,
                  message: filtering
                      ? words(context, 'clientsEmpty')
                      : words(context, 'clientEmpty'),
                  action: filtering
                      ? TextButton(
                          onPressed: () => setState(() {
                            _search.clear();
                            _service = null;
                            _from = null;
                            _until = null;
                          }),
                          child: Text(words(context, 'resetFilters')),
                        )
                      : null,
                )
              else
                ...cards,
            ],
          );
        },
      ),
    );
  }

  String? _serviceText(
    ModuleRecord visit,
    Map<String, NotebookTemplate> lookup,
    BuildContext context,
  ) {
    final service = notebookText(visit.body['service']);
    if (service.isNotEmpty) return service;
    final template = lookup[visit.body['template']];
    return template?.label.inContext(context);
  }

  String _rangeLabel(BuildContext context, NexModuleStrings words) =>
      switch ((_from, _until)) {
        (final from?, final until?) => words(context, 'dateRange', {
          'from': nexModuleDateLabel(context, from),
          'to': nexModuleDateLabel(context, until),
        }),
        (final from?, null) => words(context, 'fromDate', {
          'date': nexModuleDateLabel(context, from),
        }),
        (null, final until?) => words(context, 'untilDate', {
          'date': nexModuleDateLabel(context, until),
        }),
        (null, null) => words(context, 'anyDate'),
      };

  Widget _visitRow(
    ModuleRecord visit,
    List<ModuleRecord> clients,
    Map<String, NotebookTemplate> lookup, {
    required int? number,
    required bool last,
  }) {
    final template = lookup[visit.body['template']]!;
    final day = notebookDay(visit.body['visitDate']);
    final service = _serviceText(visit, lookup, context);
    final theme = Theme.of(context);
    final muted = theme.colorScheme.onSurfaceVariant;
    final photos = notebookPhotoCount(template, visit.body);
    final details = [
      if (day != null) nexModuleDateLabel(context, day),
      if (notebookVisitNoService(visit.body) case final state?)
        notebookScreenStrings(context, state),
      if (photos > 0)
        notebookScreenStrings(context, 'visitPhotos', {'n': photos}),
      if (last) notebookScreenStrings(context, 'lastVisitMark'),
    ];
    // The craft of the visit, said under it (2.9.18): the formula, the
    // colour code, the materials — so the person can read what was done
    // last time without opening the record.
    final craft = notebookVisitCraft(template, visit.body);
    final subtitle = details.isEmpty && craft.isEmpty
        ? null
        : Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (details.isNotEmpty) Text(details.join(' · ')),
              if (craft.isNotEmpty)
                Text(craft, maxLines: 1, overflow: TextOverflow.ellipsis),
            ],
          );
    return ListTile(
      key: ValueKey('notebook-client-visit-${visit.id}'),
      leading: CircleAvatar(
        radius: 14,
        backgroundColor: last
            ? theme.colorScheme.primaryContainer
            : theme.colorScheme.surfaceContainerHighest,
        foregroundColor: last ? theme.colorScheme.onPrimaryContainer : muted,
        child: number == null
            ? const Icon(Icons.event_busy_outlined, size: 16)
            : Semantics(
                label: notebookScreenStrings(context, 'visitNumber', {
                  'n': number,
                }),
                child: Text(
                  nexDigits(
                    '$number',
                    persian: NexModuleStrings.persian(context),
                  ),
                  style: theme.textTheme.labelSmall,
                ),
              ),
      ),
      dense: true,
      title: service == null
          ? Text(template.label.inContext(context))
          : Text(service),
      subtitle: subtitle,
      trailing: Icon(Icons.edit_outlined, size: 18, color: muted),
      onTap: () => _open(template, visit, clients),
    );
  }
}
