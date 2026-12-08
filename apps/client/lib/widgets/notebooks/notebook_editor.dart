part of 'notebook_screen.dart';

class _NotebookEditor extends StatefulWidget {
  const _NotebookEditor({
    required this.store,
    required this.template,
    required this.kind,
    required this.clients,
    required this.sharedClients,
    this.record,
    this.copy,
    this.copyFrom,
    this.bookingClient,
    this.previousVisit,
  });

  final NexModuleStore store;
  final NotebookTemplate template;
  final String kind;
  final List<ModuleRecord> clients;
  final bool sharedClients;
  final ModuleRecord? record;
  final Map<String, Object?>? copy;
  final String? copyFrom;

  /// Opened from a client's history as the next appointment: a separate
  /// record of its own, the customer already selected, and the words of a
  /// booking rather than of an edit.
  final ModuleRecord? bookingClient;
  bool get booking => bookingClient != null;

  /// The latest visit of the same customer, for the optional "use details
  /// from previous visit". Nothing of it is copied until the person asks.
  final Map<String, Object?>? previousVisit;

  @override
  State<_NotebookEditor> createState() => _NotebookEditorState();
}

class _NotebookEditorState extends State<_NotebookEditor> {
  late final _seed = widget.record?.body ?? const <String, Object?>{};
  late final _initial = () {
    final base = widget.copy ?? _seed;
    final person = widget.bookingClient?.body['person'];
    return person == null ? base : {...base, 'person': person};
  }();
  late final _fields = widget.template.fields;
  late final _draft = NexModuleFormDraft(
    widget.store,
    _draftKey,
    widget.bookingClient == null
        ? _seed
        : {
            'bookingClientId': widget.bookingClient!.id,
            'template': widget.template.key,
          },
    _controllers,
    () => {
      ..._draftValues(),
      'recordId': _id,
      if (widget.sharedClients) 'clientPerson': _clientPerson,
      'usedPreviousDetails': _usedPreviousDetails,
    },
    snapshotText: _draftDateText,
    ignoredBaseFields: widget.record == null ? const {} : const {'archived'},
  );

  /// The day a draft compares, not the way a field happens to spell it. The
  /// date field shows the same day on the app's calendar (2.9.14): opening a
  /// page on the Jalali calendar rewrites every seeded or saved date into
  /// «۱۴۰۵/۰۹/۱۷» on its first frame. That rewrite is not an edit, and a
  /// draft written for it would make an untouched visit come back as if the
  /// person had typed something.
  String _draftDateText(String key, String text) {
    if (!_fields.any(
      (field) => field.key == key && field.input == NotebookInput.date,
    )) {
      return text;
    }
    final day = notebookDay(text);
    return day == null ? text : notebookDateText(day);
  }

  Object? _draftDateValue(Object? value) {
    final day = notebookDay(value);
    return day == null ? value : notebookDateText(day);
  }

  /// The values a draft keeps, with every dated row column read as the day it
  /// is rather than the way the calendar currently spells it. [snapshotText]
  /// covers the fields with controllers; rows live in [_values].
  Map<String, Object?> _draftValues() {
    final values = <String, Object?>{..._values};
    for (final field in _fields) {
      if (!values.containsKey(field.key)) continue;
      if (field.input == NotebookInput.date) {
        values[field.key] = _draftDateValue(values[field.key]);
      } else if (field.input == NotebookInput.rows) {
        values[field.key] = [
          for (final row in notebookRows(values[field.key]))
            {
              ...row,
              for (final column in field.columns)
                if (column.input == NotebookInput.date &&
                    row.containsKey(column.key))
                  column.key: _draftDateValue(row[column.key]),
            },
        ];
      }
    }
    return values;
  }

  String get _draftKey {
    final kind = widget.kind;
    if (widget.record case final record?) return '$kind:${record.id}';
    final template = widget.template.key;
    if (widget.bookingClient case final client?) {
      return '$kind:$template:booking:${Uri.encodeComponent(client.id)}:new';
    }
    final from = widget.copyFrom;
    return '$kind:$template:${from == null ? '' : 'copy:$from:'}new';
  }

  final _controllers = <String, TextEditingController>{};
  final _values = <String, Object?>{};
  late var _clientPerson = notebookMap(_initial['person']);
  late String _id = widget.record?.id ?? widget.store.newId();
  Map<String, NotebookWords> _issues = {};
  bool _busy = false;
  bool _loading = true;
  bool _details = false;
  bool _usedPreviousDetails = false;
  String? _error;

  bool get _visitNotebook => widget.sharedClients;

  bool _hasController(NotebookField field) => !const {
    NotebookInput.choice,
    NotebookInput.rows,
    NotebookInput.checks,
  }.contains(field.input);

  Map<String, Object?> get _raw => {
    ..._values,
    for (final entry in _controllers.entries) entry.key: entry.value.text,
  };

  @override
  void initState() {
    super.initState();
    for (final field in _fields) {
      final value = _initial[field.key];
      if (_hasController(field)) {
        final day = notebookDay(value);
        final text = day != null && field.input == NotebookInput.date
            ? notebookDateText(day)
            : widget.record == null &&
                  field.required &&
                  field.input == NotebookInput.date
            ? notebookDateText(DateTime.now())
            : notebookText(value);
        _controllers[field.key] = field.input == NotebookInput.money
            ? NexMoneyController(text: text)
            : TextEditingController(text: text);
      } else {
        _values[field.key] = value;
      }
    }
    unawaited(_load());
  }

  Future<void> _load() async {
    final restored = await _draft.load();
    if (!mounted) return;
    if (_draft.loadFailed) {
      setState(() => _loading = false);
      return;
    }
    if (restored != null) {
      _draft.apply(
        widget.booking ? ({...restored}..remove('person')) : restored,
      );
      for (final key in _values.keys.toList()) {
        if (restored.containsKey(key)) _values[key] = restored[key];
      }
      if (restored['recordId'] case final String id
          when widget.record == null && id.isNotEmpty) {
        _id = id;
      }
      if (widget.sharedClients &&
          !widget.booking &&
          restored.containsKey('clientPerson')) {
        _clientPerson = notebookMap(restored['clientPerson']);
      }
      _usedPreviousDetails = restored['usedPreviousDetails'] == true;
      _details = true;
    }
    // The values on screen now are the baseline: the calendar settling a
    // date into its own spelling is not an edit. A copy is written once, on
    // purpose, because its values are not the ones any record already holds.
    _draft.resume(markCurrentAsClean: widget.copy == null);
    if (widget.copy != null) _draft.changed();
    setState(() => _loading = false);
  }

  void _retryDraft() {
    setState(() => _loading = true);
    unawaited(_load());
  }

  @override
  void dispose() {
    _draft.close();
    for (final controller in _controllers.values) {
      controller.dispose();
    }
    super.dispose();
  }

  bool _visible(NotebookField field) => widget.template.shows(field, _raw);

  bool _primary(NotebookField field) =>
      field.required ||
      field.featured ||
      field.key == widget.template.statusKey ||
      field.key == widget.template.titleKey;

  Future<void> _save() async {
    if (_busy) return;
    final raw = _raw;
    final issues = widget.template.validate(raw);
    if (issues.isNotEmpty) {
      setState(() {
        _issues = issues;
        _details = true;
      });
      _revealFirstIssue(issues);
      return;
    }
    await _write(() async {
      final latest = widget.record == null
          ? _seed
          : await widget.store.get(widget.kind, _id);
      if (latest == null) throw StateError('Page disappeared');
      final saved = widget.template.encode(
        widget.sharedClients ? ({...latest}..remove('person')) : latest,
        raw,
      );
      if (widget.bookingClient case final client?) {
        saved['person'] = {
          ...notebookMap(client.body['person']),
          'id': client.id,
        };
      } else if (widget.sharedClients) {
        final person = notebookMap(saved['person']);
        final canonical = notebookClientId(notebookText(person));
        if (canonical.isNotEmpty) {
          final selectedId = _clientPerson['id'];
          final sameName =
              notebookClientId(notebookText(_clientPerson)) == canonical;
          final id = selectedId is String && selectedId.isNotEmpty && sameName
              ? selectedId
              : canonical;
          final linked = {if (sameName) ..._clientPerson, ...person, 'id': id};
          await ensureNotebookClient(widget.store, linked, id: id);
          saved['person'] = linked;
        } else {
          saved.remove('person');
        }
      }
      await widget.store.put(widget.kind, _id, saved);
      await _draft.clear();
    }, _NotebookOutcome.saved);
  }

  final _anchors = <String, GlobalKey>{};

  /// Brings the first field that needs attention into view and gives it the
  /// keyboard's focus path, however far down the form or deep in the optional
  /// details it is. The message under the form names it; this takes the
  /// person there.
  void _revealFirstIssue(Map<String, NotebookWords> issues) {
    final first = _fields
        .map((field) => field.key)
        .firstWhere(
          (key) => issues.keys.any((issue) => issue.split('.').first == key),
          orElse: () => '',
        );
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final target = _anchors[first]?.currentContext;
      if (!mounted || target == null) return;
      unawaited(
        Scrollable.ensureVisible(
          target,
          alignment: 0.1,
          duration: const Duration(milliseconds: 250),
          curve: Curves.easeOut,
        ),
      );
    });
  }

  /// The first problem in the words of its field — «Phone: Required» —
  /// because a bare «Required» does not say where.
  String _issueLine(BuildContext context) {
    final words = notebookScreenStrings;
    final entry = _issues.entries.first;
    final top = entry.key.split('.').first;
    final field = _fields.where((field) => field.key == top).firstOrNull;
    final message = entry.value.inContext(context);
    final line = field == null
        ? message
        : '${field.label.inContext(context)}: $message';
    return _issues.length > 1
        ? '$line · ${words(context, 'fixIssues', {'n': _issues.length})}'
        : line;
  }

  /// The optional part of a booking: the suitable fields of the last visit,
  /// offered once and never forced. The date, the amounts, the photos, the
  /// reminder and the archive state of the old visit are never among them —
  /// a new appointment starts on its own day.
  Map<String, Object?> _repeatVisitDetails(Map<String, Object?> source) => {
    for (final field in _fields)
      if (widget.template.repeatVisitFields!.contains(field.key) &&
          source[field.key] != null)
        field.key: field.input == NotebookInput.rows
            ? [
                for (final row in notebookRows(source[field.key]))
                  {
                    for (final column in field.columns)
                      if (row.containsKey(column.key))
                        column.key: row[column.key],
                  },
              ]
            : source[field.key],
  };

  void _usePreviousDetails() {
    final previous = widget.previousVisit;
    if (previous == null || widget.template.repeatVisitFields == null) return;
    setState(() {
      _usedPreviousDetails = true;
      _details = true;
      for (final entry in _repeatVisitDetails(previous).entries) {
        if (_controllers[entry.key] case final controller?) {
          controller.text = notebookText(entry.value);
        } else {
          _values[entry.key] = entry.value;
        }
      }
      _draft.changed();
    });
  }

  Future<void> _copyVisit() async {
    final person = notebookMap(_seed['person']);
    final savedId = person['id'];
    final clientId = savedId is String && savedId.isNotEmpty
        ? savedId
        : notebookClientId(notebookText(_seed['person']));
    final client = widget.clients
        .where((row) => row.id == clientId)
        .firstOrNull;
    final copy = <String, Object?>{
      ..._repeatVisitDetails(_seed),
      'person': {
        ...person,
        ...notebookMap(client?.body['person']),
        'name': notebookText(client?.body['person'] ?? _seed['person']),
        'id': clientId,
      },
    };
    await _notebookPush<void>(
      context,
      _NotebookEditor(
        store: widget.store,
        template: widget.template,
        kind: widget.kind,
        clients: widget.clients,
        sharedClients: true,
        copy: copy,
        copyFrom: _id,
      ),
    );
  }

  Future<void> _copyWeek() async {
    final raw = _raw;
    final week = notebookDay(raw['week']) ?? DateTime.now();
    final next = DateTime(week.year, week.month, week.day + 7);
    final copy = {
      ...raw,
      'week': notebookDateText(next),
      'tasks': [
        for (final row in notebookRows(raw['tasks']))
          {
            ...row,
            'done': null,
            if (notebookDay(row['target']) case final day?)
              'target': notebookDateText(
                DateTime(day.year, day.month, day.day + 7),
              ),
            if (row['done'] is List && (row['done'] as List).contains('done'))
              'last': row['target'],
          },
      ],
    };
    await _notebookPush<void>(
      context,
      _NotebookEditor(
        store: widget.store,
        template: widget.template,
        kind: widget.kind,
        clients: widget.clients,
        sharedClients: widget.sharedClients,
        copy: copy,
        copyFrom: _id,
      ),
    );
  }

  Future<void> _archive() => _write(
    () async {
      if (!await _draft.flush()) throw StateError('Could not keep the draft');
      final body = await widget.store.get(widget.kind, _id);
      if (body == null) throw StateError('Page disappeared');
      await widget.store.put(widget.kind, _id, {
        ...body,
        'archived': body['archived'] != true,
      });
    },
    _seed['archived'] == true
        ? _NotebookOutcome.restored
        : _NotebookOutcome.archived,
  );

  Future<void> _write(
    Future<void> Function() action,
    _NotebookOutcome outcome,
  ) async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await action();
      if (mounted && ModalRoute.of(context)?.isCurrent == true) {
        Navigator.of(context).pop(outcome);
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _busy = false;
          _error = 'saveError';
        });
      }
    }
  }

  Future<void> _chooseClient(TextEditingController controller) async {
    final client = await nexShowSheet<ModuleRecord>(
      context: context,
      builder: (sheet) => _NotebookClientPicker(clients: widget.clients),
    );
    if (!mounted || client == null) return;
    _clientPerson = {...notebookMap(client.body['person']), 'id': client.id};
    controller.text = notebookText(client.body['person']);
    _draft.changed();
  }

  /// The words of the screen, so an existing visit never again reads as a
  /// form for a new one. A visit notebook says what a visit is for; the
  /// other notebooks keep the words they already had.
  String _title(BuildContext context) {
    final words = notebookScreenStrings;
    if (_visitNotebook && widget.record != null) {
      return words(context, 'editVisit');
    }
    if (_visitNotebook && widget.booking) {
      return words(context, 'bookAppointment');
    }
    return widget.template.label.inContext(context);
  }

  String _saveLabel(BuildContext context, AppLocalizations l10n) {
    final words = notebookScreenStrings;
    if (!_visitNotebook) return l10n.save;
    if (widget.record != null) return words(context, 'updateVisit');
    return widget.booking
        ? words(context, 'bookAppointment')
        : words(context, 'saveNewVisit');
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final words = notebookScreenStrings;
    final isArchived = _seed['archived'] == true;
    final previous = widget.previousVisit;
    final ready = !_loading && !_draft.loadFailed;
    return Scaffold(
      appBar: NexAppBar(
        title: Text(_title(context)),
        actions: [
          if (widget.record != null && widget.template.key == 'housekeeping')
            IconButton(
              tooltip: words(context, 'copyWeek'),
              icon: const Icon(Icons.copy_outlined),
              onPressed: _busy || !ready ? null : _copyWeek,
            ),
          if (widget.record != null)
            IconButton(
              key: const ValueKey('notebook-archive'),
              tooltip: words(context, isArchived ? 'restore' : 'archive'),
              onPressed: _busy || !ready ? null : _archive,
              icon: Icon(
                isArchived ? Icons.unarchive_outlined : Icons.archive_outlined,
              ),
            ),
        ],
      ),
      bottomNavigationBar: !ready
          ? null
          : SafeArea(
              child: Padding(
                padding: const EdgeInsetsDirectional.fromSTEB(
                  NexSpacing.md,
                  NexSpacing.xs,
                  NexSpacing.md,
                  NexSpacing.sm,
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (_issues.isNotEmpty)
                      _Notice(
                        key: const ValueKey('notebook-invalid'),
                        message: _issueLine(context),
                      ),
                    if (_error case final error?)
                      _Notice(
                        key: const ValueKey('notebook-save-error'),
                        message: words(context, error),
                      ),
                    FilledButton.icon(
                      key: const ValueKey('notebook-save'),
                      onPressed: _busy ? null : _save,
                      icon: _busy
                          ? const SizedBox.square(
                              dimension: 18,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Icon(Icons.check),
                      label: Text(
                        _busy
                            ? words(context, 'working')
                            : _saveLabel(context, l10n),
                      ),
                    ),
                  ],
                ),
              ),
            ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _draft.loadFailed
          ? NexEmptyState(
              icon: Icons.refresh,
              message: words(context, 'draftReadError'),
              action: TextButton(
                onPressed: _retryDraft,
                child: Text(words(context, 'retry')),
              ),
            )
          : SingleChildScrollView(
              key: const ValueKey('notebook-editor-scroll'),
              padding: const EdgeInsetsDirectional.all(NexSpacing.md),
              keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (widget.record != null &&
                      widget.template.repeatVisitFields != null &&
                      _visitNotebook)
                    Align(
                      alignment: AlignmentDirectional.centerStart,
                      child: TextButton.icon(
                        key: const ValueKey('notebook-copy-visit'),
                        onPressed: _busy ? null : _copyVisit,
                        icon: const Icon(Icons.content_copy_outlined),
                        label: Text(words(context, 'copyVisit')),
                      ),
                    ),
                  if (widget.booking &&
                      previous != null &&
                      widget.template.repeatVisitFields != null &&
                      !_usedPreviousDetails)
                    Align(
                      alignment: AlignmentDirectional.centerStart,
                      child: TextButton.icon(
                        key: const ValueKey('notebook-use-previous'),
                        onPressed: _busy ? null : _usePreviousDetails,
                        icon: const Icon(Icons.library_books_outlined),
                        label: Text(words(context, 'usePreviousDetails')),
                      ),
                    ),
                  for (final field in _fields.where(
                    (field) => _primary(field) && _visible(field),
                  ))
                    _field(field),
                  if (_fields.any(
                    (field) => !_primary(field) && _visible(field),
                  ))
                    NexMoreDetails(
                      title: words(context, 'details'),
                      toggleKey: const ValueKey('notebook-details'),
                      open: _details,
                      onChanged: (value) => setState(() => _details = value),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          for (final field in _fields.where(
                            (field) => !_primary(field) && _visible(field),
                          ))
                            _field(field),
                        ],
                      ),
                    ),
                  if (widget.template.orderAmounts)
                    ListenableBuilder(
                      listenable: Listenable.merge(
                        _controllers.values.toList(),
                      ),
                      builder: (context, _) {
                        final amounts = notebookOrderAmounts(_raw);
                        final total = amounts.total, balance = amounts.balance;
                        return Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            if (total != null)
                              Text(
                                '${words(context, 'total')} · ${nexTomanText(total, l10n)}',
                              ),
                            if (balance != null)
                              Text(
                                '${words(context, 'balance')} · ${nexTomanText(balance, l10n)}',
                              ),
                          ],
                        );
                      },
                    ),
                ],
              ),
            ),
    );
  }

  Widget _field(NotebookField field) {
    final controller = _controllers[field.key];
    return Padding(
      key: _anchors.putIfAbsent(field.key, GlobalKey.new),
      padding: const EdgeInsetsDirectional.only(bottom: NexSpacing.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _NotebookFieldView(
            key: field.input == NotebookInput.rows
                ? ValueKey((field.key, _usedPreviousDetails))
                : null,
            enabled: !_busy && !(widget.booking && field.key == 'person'),
            field: field,
            id: field.key,
            controller: controller,
            value: _values[field.key],
            issues: _issues,
            store: widget.store,
            onChanged: (value) {
              if (controller != null) return;
              setState(() {
                _values[field.key] = value;
                _draft.changed();
              });
            },
          ),
          if (widget.sharedClients &&
              !widget.booking &&
              field.key == 'person' &&
              controller != null &&
              widget.clients.isNotEmpty)
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: TextButton.icon(
                icon: const Icon(Icons.person_search_outlined),
                onPressed: _busy ? null : () => _chooseClient(controller),
                label: Text(notebookScreenStrings(context, 'client')),
              ),
            ),
        ],
      ),
    );
  }
}

/// A line under the form that has to be read: the reason a save did not
/// happen. Announced when it appears, with an icon so colour is not the only
/// signal.
class _Notice extends StatelessWidget {
  const _Notice({super.key, required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    final color = Theme.of(context).colorScheme.error;
    return Semantics(
      liveRegion: true,
      child: Padding(
        padding: const EdgeInsetsDirectional.only(bottom: NexSpacing.xs),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(Icons.error_outline, size: 18, color: color),
            const SizedBox(width: NexSpacing.xs),
            Expanded(
              child: Text(message, style: TextStyle(color: color)),
            ),
          ],
        ),
      ),
    );
  }
}

/// The shared-clients picker: the whole client list behind one search field,
/// because a busy book has more names than a sheet can show. Only modules
/// with shared clients (Beauty services) ever open it.
class _NotebookClientPicker extends StatefulWidget {
  const _NotebookClientPicker({required this.clients});

  final List<ModuleRecord> clients;

  @override
  State<_NotebookClientPicker> createState() => _NotebookClientPickerState();
}

class _NotebookClientPickerState extends State<_NotebookClientPicker> {
  final _search = TextEditingController();

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final words = notebookScreenStrings;
    final query = notebookClientId(_search.text);
    final shown = [
      for (final client in widget.clients)
        if (query.isEmpty ||
            notebookClientId(notebookText(client.body['person']))
                .contains(query))
          client,
    ];
    return SafeArea(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsetsDirectional.all(NexSpacing.md),
            child: Text(
              words(context, 'client'),
              style: Theme.of(context).textTheme.titleLarge,
            ),
          ),
          Padding(
            padding: const EdgeInsetsDirectional.fromSTEB(
              NexSpacing.md,
              0,
              NexSpacing.md,
              NexSpacing.sm,
            ),
            child: NexSearchField(
              fieldKey: const ValueKey('notebook-client-search'),
              controller: _search,
              private: true,
              hintText: words(context, 'clientSearch'),
              onChanged: (_) => setState(() {}),
            ),
          ),
          if (shown.isEmpty)
            Padding(
              padding: const EdgeInsetsDirectional.all(NexSpacing.lg),
              child: Text(words(context, 'clientEmpty')),
            )
          else
            Flexible(
              child: ListView(
                shrinkWrap: true,
                padding: const EdgeInsetsDirectional.only(
                  bottom: NexSpacing.md,
                ),
                children: [
                  for (final client in shown)
                    ListTile(
                      key: ValueKey('notebook-client-pick-${client.id}'),
                      title: Text(notebookText(client.body['person'])),
                      onTap: () => Navigator.of(context).pop(client),
                    ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}
