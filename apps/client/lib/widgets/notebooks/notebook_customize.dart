part of 'notebook_screen.dart';

/// The person's own version of one notebook's form: every field on a row —
/// drag to order, switch to hide, and for one they added themselves, edit or
/// remove — with the built-in form one button away if they change their mind,
/// and the whole arrangement one button away from being a notebook of their
/// own that leaves the built-in untouched. Every change is written straight
/// away, like the arrangement of the landing page is: an interrupted
/// customization is still a customization, and nothing here waits for a save.
class _NotebookTemplateSheet extends StatefulWidget {
  const _NotebookTemplateSheet({
    required this.store,
    required this.kind,
    required this.template,
    required this.base,
    required this.hue,
  });

  final NexModuleStore store;
  final String kind;

  /// The notebook as it is now — the effective form, overrides applied.
  final NotebookTemplate template;

  /// The built-in the override belongs to, or null when [template] is the
  /// person's own notebook: the same key means the sheet is editing an
  /// arrangement; null means it is editing a notebook.
  final NotebookTemplate? base;

  final NexHue hue;

  @override
  State<_NotebookTemplateSheet> createState() => _NotebookTemplateSheetState();
}

class _NotebookTemplateSheetState extends State<_NotebookTemplateSheet> {
  late List<NotebookField> _fields = List<NotebookField>.of(
    widget.template.fields,
  );
  late final _baseKeys = {
    for (final field in widget.base?.fields ?? const <NotebookField>[])
      field.key,
  };
  bool _hasOverride = false;
  bool _busy = false;
  bool _persisting = false;
  bool _needsPersist = false;
  Completer<void>? _persistIdle;

  bool get _personal => widget.base == null;
  bool get _scopedBook => widget.store is NotebookFamilyScopedStore;

  /// A field the record's own rules lean on: the title, the date, the state
  /// — the keys a page is filed under. Hiding it changes what a record *is*,
  /// not how it reads, and removing it from a personal notebook strands the
  /// pages already filed under it.
  bool _locked(NotebookField field) =>
      field.key == widget.template.titleKey ||
      field.key == widget.template.dateKey ||
      field.key == widget.template.statusKey;

  bool _hideable(NotebookField field) => !field.required && !_locked(field);

  bool _own(NotebookField field) => !_baseKeys.contains(field.key);

  @override
  void initState() {
    super.initState();
    if (!_personal) {
      // Whether the built-in has been arranged yet is the only thing the
      // sheet has to read: the arrangement itself is already in the fields.
      unawaited(
        widget.store
            .get(notebookTemplateKind, 'custom:${widget.base!.key}')
            .then((stored) {
              if (mounted) setState(() => _hasOverride = stored != null);
            }),
      );
    }
  }

  /// Writes every customization in order without ever dropping a rapid
  /// second edit: while one store write is in flight, later edits coalesce
  /// into a follow-up pass that always persists the latest [_fields].
  Future<void> _persist() async {
    _needsPersist = true;
    if (_persisting) {
      await _persistIdle?.future;
      return;
    }
    _persisting = true;
    final idle = Completer<void>();
    _persistIdle = idle;
    try {
      while (_needsPersist) {
        _needsPersist = false;
        final snapshot = List<NotebookField>.of(_fields);
        if (_personal) {
          final stored =
              await widget.store.get(
                notebookTemplateKind,
                widget.template.key,
              ) ??
              const <String, Object?>{};
          await widget.store.put(notebookTemplateKind, widget.template.key, {
            ...stored,
            'fields': [for (final field in snapshot) notebookFieldToMap(field)],
          });
        } else {
          await putNotebookOverride(widget.store, widget.base!, snapshot);
          if (mounted && !_hasOverride) {
            setState(() => _hasOverride = true);
          }
        }
      }
    } catch (_) {
      if (mounted) {
        nexShowBanner(
          context,
          message: notebookScreenStrings(context, 'saveError'),
          kind: NexBannerKind.failed,
        );
      }
    } finally {
      _persisting = false;
      if (!idle.isCompleted) idle.complete();
      if (identical(_persistIdle, idle)) _persistIdle = null;
    }
  }

  Future<void> _flushPersist() async {
    if (_persisting) await _persistIdle?.future;
  }

  void _reorder(int from, int to) {
    final next = List<NotebookField>.of(_fields);
    next.insert(to, next.removeAt(from));
    setState(() => _fields = next);
    unawaited(_persist());
  }

  void _toggleHidden(NotebookField field) {
    if (!_hideable(field)) return;
    setState(() {
      _fields = [
        for (final entry in _fields)
          entry.key == field.key
              ? NotebookField(
                  entry.key,
                  entry.en,
                  entry.fa,
                  input: entry.input,
                  required: entry.required,
                  featured: entry.featured,
                  visibleForStatus: entry.visibleForStatus,
                  requiredForStatus: entry.requiredForStatus,
                  options: entry.options,
                  columns: entry.columns,
                  due: entry.due,
                  hidden: !entry.hidden,
                )
              : entry,
      ];
    });
    unawaited(_persist());
  }

  Future<void> _addField() async {
    final field = await nexShowSheet<NotebookField>(
      context: context,
      builder: (context) => _NotebookFieldEditorSheet(
        taken: {for (final entry in _fields) entry.key, ..._baseKeys},
      ),
    );
    if (field == null || !mounted) return;
    setState(() {
      _fields = [..._fields, field];
    });
    unawaited(_persist());
  }

  Future<void> _editField(NotebookField field) async {
    final edited = await nexShowSheet<NotebookField>(
      context: context,
      builder: (context) => _NotebookFieldEditorSheet(
        existing: field,
        taken: {
          for (final entry in _fields)
            if (entry.key != field.key) entry.key,
          ..._baseKeys,
        },
      ),
    );
    if (edited == null || !mounted) return;
    setState(() {
      _fields = [
        for (final entry in _fields) entry.key == field.key ? edited : entry,
      ];
    });
    unawaited(_persist());
  }

  Future<void> _removeField(NotebookField field) async {
    setState(() {
      _fields = _fields.where((entry) => entry.key != field.key).toList();
    });
    unawaited(_persist());
  }

  Future<void> _reset() async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await _flushPersist();
      await clearNotebookOverride(widget.store, widget.base!);
      if (!mounted) return;
      Navigator.pop(context);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  /// Saves this arrangement as a notebook of the person's own — the
  /// built-in keeps its form, and the copy is editable outright, its every
  /// field the person's to hide, order, change and remove.
  Future<void> _savePersonal() async {
    if (_busy) return;
    final name = await nexShowSheet<(String, String)>(
      context: context,
      builder: (context) => const _NotebookNameSheet(),
    );
    if (name == null || !mounted) return;
    setState(() => _busy = true);
    try {
      await _flushPersist();
      final base = widget.base;
      await putNotebookPersonal(
        widget.store,
        name: name.$1,
        nameFa: name.$2,
        fields: _fields,
        titleKey: widget.template.titleKey,
        dateKey: widget.template.dateKey,
        statusKey: widget.template.statusKey,
        base: base,
      );
      if (!mounted) return;
      Navigator.pop(context);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _done() async {
    await _flushPersist();
    if (mounted) Navigator.pop(context);
  }

  /// Removing a notebook of the person's own takes its pages with it, in one
  /// transaction — the same honesty a module's own removal keeps: nothing
  /// half-gone, and the person told what is going before it does.
  Future<void> _deletePersonal() async {
    final words = notebookScreenStrings;
    final l10n = AppLocalizations.of(context);
    final pages = await widget.store.list(widget.kind);
    if (!mounted) return;
    final mine = pages
        .where((page) => page.body['template'] == widget.template.key)
        .toList();
    final done = await nexShowDialog<bool>(
      context: context,
      builder: (dialogContext) => NexAlertDialog(
        title: Text(words(dialogContext, 'deleteNotebook')),
        content: NexDialogBody(
          child: Text(
            words(dialogContext, 'deleteNotebookBody', {'n': mine.length}),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: Text(l10n.cancel),
          ),
          TextButton(
            key: const ValueKey('notebook-notebook-delete'),
            onPressed: () => Navigator.pop(dialogContext, true),
            style: TextButton.styleFrom(
              foregroundColor: Theme.of(dialogContext).colorScheme.error,
            ),
            child: Text(l10n.moduleRemoveDelete),
          ),
        ],
      ),
    );
    if (done != true || !mounted) return;
    try {
      await widget.store.deleteRecords([
        (kind: notebookTemplateKind, id: widget.template.key),
        for (final page in mine) (kind: widget.kind, id: page.id),
      ]);
    } catch (_) {
      if (mounted) {
        nexShowBanner(
          context,
          message: words(context, 'saveError'),
          kind: NexBannerKind.failed,
        );
      }
      return;
    }
    if (mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final words = notebookScreenStrings;
    final l10n = AppLocalizations.of(context);
    return SafeArea(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsetsDirectional.fromSTEB(
              NexSpacing.md,
              NexSpacing.md,
              NexSpacing.md,
              0,
            ),
            child: NexShelfHeading(
              icon: Icons.tune_outlined,
              title: words(context, 'customizeTitle'),
              note: words(context, 'customizeNote'),
            ),
          ),
          if (_personal)
            Padding(
              padding: const EdgeInsetsDirectional.fromSTEB(
                NexSpacing.md,
                NexSpacing.sm,
                NexSpacing.md,
                0,
              ),
              child: Row(
                children: [
                  Icon(
                    Icons.bookmark_added_outlined,
                    size: 16,
                    color: widget.hue.of(theme.brightness),
                  ),
                  const SizedBox(width: NexSpacing.xs),
                  Text(
                    words(context, 'personalMark'),
                    style: theme.textTheme.labelMedium?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                  const Spacer(),
                  TextButton(
                    key: const ValueKey('notebook-notebook-delete-ask'),
                    onPressed: _busy ? null : _deletePersonal,
                    style: TextButton.styleFrom(
                      foregroundColor: theme.colorScheme.error,
                    ),
                    child: Text(words(context, 'deleteNotebook')),
                  ),
                ],
              ),
            ),
          Flexible(
            child: ReorderableListView(
              key: const ValueKey('notebook-customize-list'),
              shrinkWrap: true,
              buildDefaultDragHandles: false,
              padding: const EdgeInsets.fromLTRB(
                NexSpacing.md,
                NexSpacing.sm,
                NexSpacing.md,
                NexSpacing.md,
              ),
              proxyDecorator: (child, index, animation) => Material(
                type: MaterialType.transparency,
                child: ScaleTransition(
                  scale: animation.drive(Tween(begin: 1, end: 1.02)),
                  child: child,
                ),
              ),
              onReorderItem: _reorder,
              children: [
                for (final (index, field) in _fields.indexed)
                  NexGroupedRow(
                    key: ValueKey('notebook-customize-${field.key}'),
                    index: index,
                    count: _fields.length,
                    child: Padding(
                      padding: const EdgeInsetsDirectional.only(
                        start: NexSpacing.md,
                        top: NexSpacing.xs,
                        bottom: NexSpacing.xs,
                      ),
                      child: Row(
                        children: [
                          Opacity(
                            opacity: field.hidden ? 0.5 : 1,
                            child: NexIconTile(
                              _iconOf(field.input),
                              color: widget.hue.of(theme.brightness),
                            ),
                          ),
                          const SizedBox(width: NexSpacing.md),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  field.label.inContext(context),
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: theme.textTheme.bodyLarge?.copyWith(
                                    color: field.hidden
                                        ? theme.colorScheme.onSurfaceVariant
                                        : null,
                                  ),
                                ),
                                Text(
                                  '${_inputName(context, field.input)} · '
                                  '${words(context, _own(field) ? 'ownField' : 'builtInField')}',
                                  style: theme.textTheme.bodySmall?.copyWith(
                                    color: theme.colorScheme.onSurfaceVariant,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          if (_own(field)) ...[
                            IconButton(
                              key: ValueKey('notebook-field-edit-${field.key}'),
                              tooltip: words(context, 'editField'),
                              visualDensity: VisualDensity.compact,
                              icon: const Icon(Icons.edit_outlined),
                              onPressed: _locked(field)
                                  ? null
                                  : () => unawaited(_editField(field)),
                            ),
                            IconButton(
                              key: ValueKey(
                                'notebook-field-remove-${field.key}',
                              ),
                              tooltip: words(context, 'removeField'),
                              visualDensity: VisualDensity.compact,
                              icon: const Icon(Icons.delete_outline),
                              onPressed: _locked(field)
                                  ? null
                                  : () => unawaited(_removeField(field)),
                            ),
                          ],
                          // On means it shows on the form: the state is what
                          // the control looks like, not a verb to decode. A
                          // field the records lean on says why it cannot be
                          // switched off, in words, in its own tooltip.
                          Semantics(
                            label: _hideable(field)
                                ? words(context, 'showOnPage')
                                : words(context, 'fieldLocked'),
                            child: Tooltip(
                              message: _hideable(field)
                                  ? words(context, 'showOnPage')
                                  : words(context, 'fieldLocked'),
                              child: Switch(
                                key: ValueKey(
                                  'notebook-customize-hide-${field.key}',
                                ),
                                value: !field.hidden,
                                onChanged: _hideable(field)
                                    ? (_) => _toggleHidden(field)
                                    : null,
                              ),
                            ),
                          ),
                          ReorderableDragStartListener(
                            key: ValueKey(
                              'notebook-customize-drag-${field.key}',
                            ),
                            index: index,
                            child: Tooltip(
                              message: words(context, 'arrangeDrag'),
                              child: const SizedBox(
                                width: 44,
                                height: 48,
                                child: Icon(Icons.drag_indicator),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsetsDirectional.fromSTEB(
              NexSpacing.md,
              0,
              NexSpacing.md,
              NexSpacing.md,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                OutlinedButton.icon(
                  key: const ValueKey('notebook-add-field'),
                  onPressed: _busy ? null : () => unawaited(_addField()),
                  icon: const Icon(Icons.add),
                  label: Text(words(context, 'addField')),
                ),
                const SizedBox(height: NexSpacing.sm),
                if (!_personal) ...[
                  if (_hasOverride)
                    TextButton(
                      key: const ValueKey('notebook-reset-form'),
                      onPressed: _busy ? null : _reset,
                      child: Text(words(context, 'resetForm')),
                    ),
                  if (!_scopedBook)
                    TextButton.icon(
                      key: const ValueKey('notebook-save-personal'),
                      onPressed: _busy
                          ? null
                          : () => unawaited(_savePersonal()),
                      icon: const Icon(Icons.bookmark_add_outlined),
                      label: Text(words(context, 'savePersonal')),
                    ),
                ],
                const SizedBox(height: NexSpacing.xs),
                // Done, because every change is already saved: the button
                // says what actually happened — nothing is waiting on it.
                FilledButton.tonal(
                  key: const ValueKey('notebook-customize-done'),
                  onPressed: () => unawaited(_done()),
                  child: Text(l10n.closeLabel),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
