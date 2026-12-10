part of 'notebook_screen.dart';

/// A notebook's own settings: the fields it asks for, and the ones its
/// owner adds. Opened from a template's tile (a long press) or the pages it
/// opens (the tune in the app bar).
///
/// Hiding a field stops it asking — a stored value is kept, never erased —
/// and a made field is kept to a line of text, a number, a day or an amount.
/// "Save as my own notebook" takes the state on screen and makes it a
/// notebook of its own on the shelf, its records separate from the built-in
/// it came from.
class _NotebookTemplateSheet extends StatefulWidget {
  const _NotebookTemplateSheet({
    required this.store,
    required this.template,
    required this.settingsId,
    required this.title,
  });

  final NexModuleStore store;

  /// The built-in the fields belong to — always the original, never an
  /// already-customized copy of it.
  final NotebookTemplate template;

  /// Which settings record the sheet reads and writes: the built-in's own
  /// key for a tweak, or the id a duplicate was born from for its own
  /// settings.
  final String settingsId;
  final String title;

  @override
  State<_NotebookTemplateSheet> createState() => _NotebookTemplateSheetState();
}

class _NotebookTemplateSheetState extends State<_NotebookTemplateSheet> {
  static const _kind = 'template';

  late final Set<String> _hidden;
  late final List<Map<String, Object?>> _extra;
  final _nameEn = TextEditingController();
  final _nameFa = TextEditingController();
  var _input = 'text';
  var _busy = false;

  @override
  void initState() {
    super.initState();
    _hidden = {};
    _extra = [];
    _load();
  }

  List<NotebookField> get _builtIns => _base.fields;

  NotebookTemplate get _base => widget.template;
  Future<void> _load() async {
    final body = await widget.store.get(_kind, widget.settingsId);
    if (!mounted || body == null) return;
    final settings = NotebookTemplateSettings.of(widget.settingsId, body);
    setState(() {
      _hidden
        ..clear()
        ..addAll(settings.hidden);
      _extra
        ..clear()
        ..addAll(settings.extra);
    });
  }

  @override
  void dispose() {
    _nameEn.dispose();
    _nameFa.dispose();
    super.dispose();
  }

  NotebookTemplateSettings get _settings {
    // A made field's key is its own: `my-<slug>` from the English label, so
    // the same name is the same field wherever it goes.
    final taken = {
      ..._base.fields.map((field) => field.key),
      for (final row in _extra) notebookText(row['key']),
    };
    return NotebookTemplateSettings(
      key: _key,
      base: _base.key,
      en: '',
      fa: '',
      hidden: {..._hidden},
      extra: [
        for (final row in _extra)
          {
            ...row,
            'key': notebookTemplateFieldKey(
              notebookText(row['en']),
              taken: taken,
            ),
          },
      ],
    );
  }

  /// The key this sheet's settings are stored under: the built-in's own for
  /// a tweak, or the duplicate's own id — never confused with the base it
  /// came from.
  String get _key => widget.settingsId;

  Future<void> _save() => _write(
    () => widget.store.put(_kind, _key, _settings.body),
    'templateSaved',
  );

  Future<void> _reset() => _write(
    () => widget.store.delete(_kind, _key),
    'templateResetDone',
  );

  Future<void> _duplicate() async {
    final words = notebookScreenStrings;
    final name = await nexShowDialog<String>(
      context: context,
      builder: (dialogContext) => _NotebookTemplateNameDialog(
        title: words(context, 'templateDuplicate'),
      ),
    );
    if (name == null || name.trim().isEmpty) return;
    final id = 'custom-${widget.store.newId()}';
    final settings = NotebookTemplateSettings(
      key: id,
      base: _base.key,
      en: name.trim(),
      fa: name.trim(),
      hidden: {..._hidden},
      extra: _settings.extra,
    );
    await _write(() async {
      await widget.store.put(_kind, id, settings.body);
    }, 'templateDuplicateDone');
  }

  Future<void> _write(Future<void> Function() action, String done) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await action();
      if (mounted) {
        nexShowBanner(
          context,
          message: notebookScreenStrings(context, done),
        );
        Navigator.of(context).pop();
      }
    } catch (_) {
      if (mounted) {
        setState(() => _busy = false);
        nexShowBanner(
          context,
          message: notebookScreenStrings(context, 'saveError'),
          kind: NexBannerKind.failed,
        );
      }
    }
  }

  void _addField() {
    setState(() {
      _extra.add({
        'key': '',
        'en': _nameEn.text.trim(),
        'fa': _nameFa.text.trim(),
        'input': _input,
      });
      _nameEn.clear();
      _nameFa.clear();
    });
  }

  @override
  Widget build(BuildContext context) {
    final words = notebookScreenStrings;
    final theme = Theme.of(context);
    final sheetTitle = words(context, 'templateSettings');
    return SafeArea(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsetsDirectional.all(NexSpacing.md),
            child: NexShelfHeading(
              icon: Icons.tune,
              title: sheetTitle,
              note: words(context, 'templateSettingsNote'),
            ),
          ),
          Flexible(
            child: ListView(
              key: const ValueKey('notebook-template-sheet-scroll'),
              shrinkWrap: true,
              padding: const EdgeInsetsDirectional.fromSTEB(
                NexSpacing.md,
                0,
                NexSpacing.md,
                NexSpacing.md,
              ),
              children: [
                Text(
                  words(context, 'templateFields'),
                  style: theme.textTheme.titleSmall,
                ),
                for (final field in _builtIns)
                  SwitchListTile(
                    key: ValueKey('notebook-template-toggle-${field.key}'),
                    value: !_hidden.contains(field.key),
                    title: Text(field.label.inContext(context)),
                    subtitle: field.required
                        ? Text(words(context, 'templateRequired'))
                        : null,
                    // A field the notebook needs to save is never optional:
                    // hiding it would make every page fail for a reason the
                    // person could not see.
                    onChanged: field.required
                        ? null
                        : (value) => setState(() {
                            value
                                ? _hidden.remove(field.key)
                                : _hidden.add(field.key);
                          }),
                  ),
                const SizedBox(height: NexSpacing.md),
                Text(
                  words(context, 'templateMyFields'),
                  style: theme.textTheme.titleSmall,
                ),
                for (final (index, row) in _extra.indexed)
                  Padding(
                    key: ValueKey('notebook-template-extra-$index'),
                    padding: const EdgeInsetsDirectional.only(
                      bottom: NexSpacing.sm,
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                notebookText(row['en']).isEmpty
                                    ? notebookText(row['fa'])
                                    : notebookText(row['en']),
                                style: theme.textTheme.bodyLarge,
                              ),
                              Text(
                                _customInputLabel(context, notebookText(row['input'])),
                                style: theme.textTheme.bodySmall?.copyWith(
                                  color: theme.colorScheme.onSurfaceVariant,
                                ),
                              ),
                            ],
                          ),
                        ),
                        IconButton(
                          key: ValueKey('notebook-template-remove-$index'),
                          tooltip: words(context, 'templateRemoveField'),
                          icon: const Icon(Icons.close),
                          onPressed: () => setState(
                            () => _extra.removeAt(index),
                          ),
                        ),
                      ],
                    ),
                  ),
                const SizedBox(height: NexSpacing.xs),
                // A person writes a field's name in either language:
                // the field follows the writing, not the app's direction.
                NexAutoDirection(
                  controller: _nameEn,
                  builder: (context, direction) => TextField(
                    key: const ValueKey('notebook-template-field-en'),
                    controller: _nameEn,
                    enabled: !_busy,
                    onChanged: (_) => setState(() {}),
                    decoration: InputDecoration(
                      labelText: words(context, 'templateFieldName'),
                    ),
                  ),
                ),
                const SizedBox(height: NexSpacing.sm),
                NexAutoDirection(
                  controller: _nameFa,
                  builder: (context, direction) => TextField(
                    key: const ValueKey('notebook-template-field-fa'),
                    controller: _nameFa,
                    enabled: !_busy,
                    onChanged: (_) => setState(() {}),
                    decoration: InputDecoration(
                      labelText: words(context, 'templateFieldNameFa'),
                    ),
                  ),
                ),
                const SizedBox(height: NexSpacing.sm),
                DropdownButtonFormField<String>(
                  key: const ValueKey('notebook-template-field-type'),
                  initialValue: _input,
                  borderRadius: nexDropdownRadius,
                  dropdownColor: nexDropdownColor(context),
                  items: [
                    for (final (key, en, fa) in notebookCustomInputs)
                      DropdownMenuItem(
                        value: key,
                        child: Text(_customLabel(context, en, fa)),
                      ),
                  ],
                  onChanged: _busy
                      ? null
                      : (value) => setState(() => _input = value ?? 'text'),
                  decoration: InputDecoration(
                    labelText: words(context, 'templateFieldType'),
                  ),
                ),
                const SizedBox(height: NexSpacing.sm),
                Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: TextButton.icon(
                    key: const ValueKey('notebook-template-add-field'),
                    onPressed:
                        _nameEn.text.trim().isEmpty && _nameFa.text.trim().isEmpty
                        ? null
                        : _addField,
                    icon: const Icon(Icons.add),
                    label: Text(words(context, 'templateAddField')),
                  ),
                ),
                const SizedBox(height: NexSpacing.md),
                FilledButton.icon(
                  key: const ValueKey('notebook-template-save'),
                  onPressed: _busy ? null : _save,
                  icon: const Icon(Icons.check),
                  label: Text(words(context, 'templateSave')),
                ),
                const SizedBox(height: NexSpacing.xs),
                TextButton(
                  key: const ValueKey('notebook-template-duplicate'),
                  onPressed: _busy ? null : _duplicate,
                  child: Text(words(context, 'templateDuplicate')),
                ),
                TextButton(
                  key: const ValueKey('notebook-template-reset'),
                  onPressed: _busy ? null : _reset,
                  child: Text(words(context, 'templateReset')),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  String _customInputLabel(BuildContext context, String key) {
    for (final (value, en, fa) in notebookCustomInputs) {
      if (value == key) return _customLabel(context, en, fa);
    }
    return key;
  }

  String _customLabel(BuildContext context, String en, String fa) =>
      NexModuleStrings.persian(context) ? fa : en;
}

/// One question before a notebook becomes its own: what it will be called.
/// The name is optional — leaving it empty keeps the built-in's own words
/// with "2" telling the two apart.
class _NotebookTemplateNameDialog extends StatefulWidget {
  const _NotebookTemplateNameDialog({required this.title});

  final String title;

  @override
  State<_NotebookTemplateNameDialog> createState() =>
      _NotebookTemplateNameDialogState();
}

class _NotebookTemplateNameDialogState
    extends State<_NotebookTemplateNameDialog> {
  final _controller = TextEditingController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final words = notebookScreenStrings;
    final l10n = AppLocalizations.of(context);
    return NexAlertDialog(
      title: Text(widget.title),
      content: NexDialogBody(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            NexAutoDirection(
              controller: _controller,
              builder: (context, direction) => TextField(
                key: const ValueKey('notebook-template-name'),
                controller: _controller,
                autofocus: true,
                decoration: InputDecoration(
                  labelText: words(context, 'templateDuplicateName'),
                ),
              ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(l10n.cancel),
        ),
        FilledButton(
          key: const ValueKey('notebook-template-name-confirm'),
          onPressed: () => Navigator.of(context).pop(_controller.text),
          child: Text(l10n.save),
        ),
      ],
    );
  }
}

/// The photos a notebook keeps on its pages, in one grid: every photo the
/// module's own library holds, found under the records it belongs to, with
/// the page it came from under it. Missing files fall back to a broken
/// image rather than a blank gap.
class _NotebookGallery extends StatelessWidget {
  const _NotebookGallery({
    required this.store,
    required this.template,
    required this.rows,
  });

  final NexModuleStore store;
  final NotebookTemplate template;
  final List<ModuleRecord> rows;

  @override
  Widget build(BuildContext context) {
    final words = notebookScreenStrings;
    final theme = Theme.of(context);
    final photos = _photos();
    return Scaffold(
      appBar: NexAppBar(title: Text(words(context, 'galleryTitle'))),
      body: photos.isEmpty
          ? NexEmptyState(
              icon: Icons.photo_library_outlined,
              message: words(context, 'galleryEmpty'),
            )
          : GridView.builder(
              key: const ValueKey('notebook-gallery'),
              padding: EdgeInsetsDirectional.fromSTEB(
                NexSpacing.md,
                NexSpacing.md,
                NexSpacing.md,
                NexSpacing.xl * 2 + nexBottomInset(context),
              ),
              gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
                maxCrossAxisExtent: 180,
                mainAxisSpacing: NexSpacing.sm,
                crossAxisSpacing: NexSpacing.sm,
                childAspectRatio: 0.82,
              ),
              itemCount: photos.length,
              itemBuilder: (context, index) {
                final (record, path) = photos[index];
                return InkWell(
                  key: ValueKey('notebook-gallery-${record.id}'),
                  onTap: () => Navigator.of(context).push(
                    NexPageRoute<void>(
                      builder: (_) => NexPhotoViewer.file(path),
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Expanded(
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(NexRadius.md),
                          child: Image.file(
                            File(path),
                            fit: BoxFit.cover,
                            errorBuilder: (context, error, stack) =>
                                const ColoredBox(
                                  color: Color(0x00000000),
                                  child: Center(
                                    child: Icon(Icons.broken_image_outlined),
                                  ),
                                ),
                          ),
                        ),
                      ),
                      const SizedBox(height: NexSpacing.xs),
                      Text(
                        template.title(record.body).isEmpty
                            ? template.label.inContext(context)
                            : template.title(record.body),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        textAlign: TextAlign.center,
                        style: theme.textTheme.labelSmall?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                );
              },
            ),
    );
  }

  /// Every page's photo and reference that resolves to a photo in this
  /// module's own library, in the list's own order.
  List<(ModuleRecord, String)> _photos() {
    final photos = <(ModuleRecord, String)>[];
    for (final record in rows) {
      for (final field in template.fields) {
        if (field.input != NotebookInput.photo &&
            field.input != NotebookInput.reference) {
          continue;
        }
        final reference = notebookText(record.body[field.key]);
        if (reference.isEmpty) continue;
        final path = store.modulePhotoPath(reference);
        if (path == null) continue;
        photos.add((record, path));
      }
    }
    return photos;
  }
}
