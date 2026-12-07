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
  });

  final NexModuleStore store;
  final NotebookTemplate template;
  final String kind;
  final List<ModuleRecord> clients;
  final bool sharedClients;
  final ModuleRecord? record;
  final Map<String, Object?>? copy;
  final String? copyFrom;

  @override
  State<_NotebookEditor> createState() => _NotebookEditorState();
}

class _NotebookEditorState extends State<_NotebookEditor> {
  late final _seed = widget.record?.body ?? const <String, Object?>{};
  late final _initial = widget.copy ?? _seed;
  late final _fields = widget.template.fields;
  late final _draft = NexModuleFormDraft(
    widget.store,
    '${widget.kind}:${widget.record?.id ?? '${widget.template.key}:${widget.copyFrom == null ? '' : 'copy:${widget.copyFrom}:'}new'}',
    _seed,
    _controllers,
    () => {..._values, 'recordId': _id},
  );
  final _controllers = <String, TextEditingController>{};
  final _values = <String, Object?>{};
  late String _id = widget.record?.id ?? widget.store.newId();
  Map<String, NotebookWords> _issues = {};
  bool _busy = false;
  bool _loading = true;
  bool _details = false;
  String? _error;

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
    if (restored != null) {
      _draft.apply(restored);
      for (final key in _values.keys.toList()) {
        if (restored.containsKey(key)) _values[key] = restored[key];
      }
      if (restored['recordId'] case final String id) _id = id;
      _details = true;
    }
    _draft.start();
    if (widget.copy != null) _draft.changed();
    setState(() {
      _error = _draft.loadFailed ? 'loadError' : null;
      _loading = false;
    });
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
      return;
    }
    await _write(() async {
      final latest = widget.record == null
          ? _seed
          : await widget.store.get(widget.kind, _id);
      if (latest == null) throw StateError('Page disappeared');
      final saved = widget.template.encode(latest, raw);
      if (widget.sharedClients) {
        final person = notebookMap(saved['person']);
        final canonical = notebookClientId(notebookText(person));
        if (canonical.isNotEmpty) {
          await ensureNotebookClient(widget.store, person);
          saved['person'] = {...person, 'id': canonical};
        } else {
          saved.remove('person');
        }
      }
      await widget.store.put(widget.kind, _id, saved);
      await _draft.clear();
    });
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

  Future<void> _archive() => _write(() async {
    final body = await widget.store.get(widget.kind, _id);
    if (body == null) throw StateError('Page disappeared');
    await widget.store.put(widget.kind, _id, {
      ...body,
      'archived': body['archived'] != true,
    });
  });

  Future<void> _write(Future<void> Function() action) async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await action();
      if (mounted && ModalRoute.of(context)?.isCurrent == true) {
        Navigator.of(context).pop();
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
    final name = await nexShowSheet<String>(
      context: context,
      builder: (sheet) => ListView(
        shrinkWrap: true,
        padding: const EdgeInsetsDirectional.all(NexSpacing.md),
        children: [
          Text(
            notebookScreenStrings(sheet, 'client'),
            style: Theme.of(sheet).textTheme.titleLarge,
          ),
          for (final client in widget.clients)
            ListTile(
              title: Text(notebookText(client.body['person'])),
              onTap: () =>
                  Navigator.of(sheet).pop(notebookText(client.body['person'])),
            ),
        ],
      ),
    );
    if (mounted && name != null) controller.text = name;
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final words = notebookScreenStrings;
    final isArchived = _seed['archived'] == true;
    return Scaffold(
      appBar: NexAppBar(
        title: Text(widget.template.label.inContext(context)),
        actions: [
          if (widget.record != null && widget.template.key == 'housekeeping')
            IconButton(
              tooltip: words(context, 'copyWeek'),
              icon: const Icon(Icons.copy_outlined),
              onPressed: _busy || _loading ? null : _copyWeek,
            ),
          if (widget.record != null)
            IconButton(
              key: const ValueKey('notebook-archive'),
              tooltip: words(context, isArchived ? 'restore' : 'archive'),
              onPressed: _busy || _loading ? null : _archive,
              icon: Icon(
                isArchived ? Icons.unarchive_outlined : Icons.archive_outlined,
              ),
            ),
        ],
      ),
      bottomNavigationBar: _loading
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
                      Text(
                        _issues.values.first.inContext(context),
                        key: const ValueKey('notebook-invalid'),
                        style: TextStyle(
                          color: Theme.of(context).colorScheme.error,
                        ),
                      ),
                    if (_error case final error?)
                      Text(
                        words(context, error),
                        style: TextStyle(
                          color: Theme.of(context).colorScheme.error,
                        ),
                      ),
                    FilledButton.icon(
                      key: const ValueKey('notebook-save'),
                      onPressed: _busy ? null : _save,
                      icon: const Icon(Icons.check),
                      label: Text(l10n.save),
                    ),
                  ],
                ),
              ),
            ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              key: const ValueKey('notebook-editor-scroll'),
              padding: const EdgeInsetsDirectional.all(NexSpacing.md),
              children: [
                for (final field in _fields.where(
                  (field) => _primary(field) && _visible(field),
                ))
                  _field(field),
                if (_fields.any((field) => !_primary(field) && _visible(field)))
                  NexMoreDetails(
                    title: words(context, 'details'),
                    toggleKey: const ValueKey('notebook-details'),
                    open: _details,
                    onChanged: (value) => setState(() => _details = value),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        for (final field in _fields.where(
                          (field) => !_primary(field),
                        ))
                          _field(field),
                      ],
                    ),
                  ),
                if (widget.template.orderAmounts)
                  ListenableBuilder(
                    listenable: Listenable.merge(_controllers.values.toList()),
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
    );
  }

  Widget _field(NotebookField field) {
    final controller = _controllers[field.key];
    return Padding(
      padding: const EdgeInsetsDirectional.only(bottom: NexSpacing.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _NotebookFieldView(
            enabled: !_busy,
            field: field,
            id: field.key,
            controller: controller,
            value: _values[field.key],
            issues: _issues,
            onChanged: (value) {
              if (controller != null) return;
              setState(() {
                _values[field.key] = value;
                _draft.changed();
              });
            },
          ),
          if (widget.sharedClients &&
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
