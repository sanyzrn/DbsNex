part of 'notebook_screen.dart';

class _NotebookFieldView extends StatelessWidget {
  const _NotebookFieldView({
    super.key,
    required this.enabled,
    required this.field,
    required this.id,
    required this.controller,
    required this.value,
    required this.issues,
    required this.onChanged,
    this.store,
  });

  final bool enabled;
  final NotebookField field;
  final String id;
  final TextEditingController? controller;
  final Object? value;
  final Map<String, NotebookWords> issues;
  final ValueChanged<Object?> onChanged;

  /// The module's own store, for the photo fields: the picker and the
  /// thumbnail read the app's media through it. Null in the few places a
  /// field renders without one (a preview, a test), where a photo field
  /// still works as a plain reference.
  final NexModuleStore? store;

  @override
  Widget build(BuildContext context) {
    final words = notebookScreenStrings;
    final title = field.label.inContext(context);
    final fieldKey = ValueKey('notebook-field-$id');
    final label = field.required ? '$title *' : title;
    final error = issues[id]?.inContext(context);
    final input = field.input;
    if (input == NotebookInput.rows) {
      return _NotebookRows(
        key: fieldKey,
        field: field,
        id: id,
        value: value,
        issues: issues,
        enabled: enabled,
        store: store,
        onChanged: onChanged,
      );
    }
    if (input == NotebookInput.checks) {
      final selected = value is List ? (value as List).toSet() : <Object?>{};
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: Theme.of(context).textTheme.titleSmall),
          Wrap(
            spacing: NexSpacing.sm,
            children: [
              for (final option in field.options)
                FilterChip(
                  label: Text(option.label.inContext(context)),
                  selected: selected.contains(option.key),
                  onSelected: !enabled
                      ? null
                      : (active) {
                          if (active) {
                            selected.add(option.key);
                          } else {
                            selected.remove(option.key);
                          }
                          onChanged(selected.toList());
                        },
                ),
            ],
          ),
        ],
      );
    }
    if (input == NotebookInput.choice) {
      final current = notebookText(value);
      return InputDecorator(
        decoration: InputDecoration(labelText: label, errorText: error),
        child: DropdownButtonHideUnderline(
          child: DropdownButton<String>(
            key: fieldKey,
            value: current,
            isDense: true,
            isExpanded: true,
            items: [
              DropdownMenuItem(value: '', child: Text(words(context, 'unset'))),
              if (current.isNotEmpty &&
                  !field.options.any((option) => option.key == current))
                DropdownMenuItem(value: current, child: Text(current)),
              for (final option in field.options)
                DropdownMenuItem(
                  value: option.key,
                  child: Text(option.label.inContext(context)),
                ),
            ],
            onChanged: enabled ? onChanged : null,
          ),
        ),
      );
    }
    final text = controller!;
    final numeric = const {
      NotebookInput.count,
      NotebookInput.money,
      NotebookInput.time,
      NotebookInput.date,
      NotebookInput.photo,
    }.contains(input);
    final decoration = InputDecoration(
      labelText: label,
      errorText: error,
      errorMaxLines: 3,
      hintText: switch (input) {
        NotebookInput.date => 'YYYY-MM-DD',
        NotebookInput.time => 'HH:MM',
        NotebookInput.reference ||
        NotebookInput.photo => words(context, 'reference'),
        _ => null,
      },
      suffixText: input == NotebookInput.money
          ? (NexModuleStrings.persian(context) ? 'ریال' : 'IRR')
          : null,
    );
    final box = NexTextField(
      key: fieldKey,
      controller: text,
      enabled: enabled,
      minLines: input == NotebookInput.notes ? 2 : 1,
      maxLines: input == NotebookInput.notes ? 5 : 1,
      textDirection: numeric ? TextDirection.ltr : null,
      decoration: decoration,
      autocorrect: false,
      enableSuggestions: false,
      enableIMEPersonalizedLearning: false,
      keyboardType: switch (input) {
        NotebookInput.count || NotebookInput.money => TextInputType.number,
        NotebookInput.time || NotebookInput.date => TextInputType.datetime,
        NotebookInput.notes => TextInputType.multiline,
        _ => TextInputType.text,
      },
      onChanged: (_) => onChanged(text.text),
    );
    if (input == NotebookInput.photo || input == NotebookInput.reference) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          box,
          if (enabled && input == NotebookInput.photo)
            _NotebookPhotoActions(
              store: store,
              controller: text,
              onChanged: onChanged,
            ),
          // A reference can be a photo too — the picker writes the same
          // library path a photo field keeps, and the thumbnail reads it the
          // same way. A typed filename or a web address stays exactly what it
          // was: the actions below only ever appear for a real library photo.
          if (enabled && input == NotebookInput.reference)
            _NotebookReferenceActions(
              store: store,
              controller: text,
              onChanged: onChanged,
            ),
        ],
      );
    }
    if (input == NotebookInput.date && enabled) {
      return NexModuleDateEntry(controller: text, hyphenated: true, child: box);
    }
    if (input == NotebookInput.time && enabled) {
      return Row(
        children: [
          Expanded(child: box),
          IconButton(
            tooltip: MaterialLocalizations.of(context).timePickerHourLabel,
            icon: const Icon(Icons.schedule),
            onPressed: () async {
              final parts = notebookAscii(text.text)
                  .split(':')
                  .map(int.tryParse)
                  .toList();
              final hour = parts.firstOrNull, minute = parts.lastOrNull;
              final initial =
                  parts.length == 2 &&
                      hour != null &&
                      minute != null &&
                      hour >= 0 &&
                      hour < 24 &&
                      minute >= 0 &&
                      minute < 60
                  ? TimeOfDay(hour: hour, minute: minute)
                  : TimeOfDay.now();
              final picked = await nexPickModuleTime(context, initial: initial);
              if (picked != null && context.mounted) {
                text.text = '${nexPad2(picked.hour)}:${nexPad2(picked.minute)}';
              }
            },
          ),
        ],
      );
    }
    return box;
  }
}

/// The photo a notebook field carries: the actual picture behind the
/// reference, or the two ways of choosing one. The reference itself stays
/// plain text — a filename or a web address a person typed by hand still
/// reads exactly as it did — but a photo picked here is the app's own file:
/// kept under the media root, riding in every backup, openable offline.
class _NotebookPhotoActions extends StatelessWidget {
  const _NotebookPhotoActions({
    required this.store,
    required this.controller,
    required this.onChanged,
  });

  final NexModuleStore? store;
  final TextEditingController controller;
  final ValueChanged<Object?> onChanged;

  Future<void> pick(BuildContext context, {required bool camera}) async {
    final store = this.store;
    if (store == null) return;
    final reference = await store.pickModulePhoto(camera: camera);
    if (reference == null || !context.mounted) return;
    controller.text = reference;
    onChanged(reference);
  }

  Future<void> open(BuildContext context, String path) =>
      Navigator.of(context)
          .push(NexPageRoute<void>(builder: (_) => NexPhotoViewer.file(path)));

  @override
  Widget build(BuildContext context) {
    // Listens to the field: a reference that arrives from the picker (or
    // leaves with Remove) has to repaint these actions straight away — the
    // editor does not rebuild its whole form for one field.
    return ValueListenableBuilder<TextEditingValue>(
      valueListenable: controller,
      builder: (context, value, _) =>
          _PhotoActionsBody(actions: this, reference: value.text.trim()),
    );
  }
}

class _PhotoActionsBody extends StatelessWidget {
  const _PhotoActionsBody({required this.actions, required this.reference});

  final _NotebookPhotoActions actions;
  final String reference;

  @override
  Widget build(BuildContext context) {
    final words = notebookScreenStrings;
    final theme = Theme.of(context);
    final store = actions.store;
    final controller = actions.controller;
    final path = store?.modulePhotoPath(reference);
    if (path == null) {
      // No library photo here yet — a typed filename, a web address, or
      // nothing at all. Either way, the two ways of choosing one are the
      // same two the app's own camera and gallery open.
      return Padding(
        padding: const EdgeInsetsDirectional.only(top: NexSpacing.xs),
        child: Wrap(
          spacing: NexSpacing.sm,
          runSpacing: NexSpacing.xs,
          children: [
            if (store != null)
              ActionChip(
                key: const ValueKey('notebook-photo-gallery'),
                avatar: const Icon(Icons.photo_library_outlined),
                label: Text(words(context, 'gallery')),
                onPressed: () => actions.pick(context, camera: false),
              ),
            if (store?.hasCamera == true)
              ActionChip(
                key: const ValueKey('notebook-photo-camera'),
                avatar: const Icon(Icons.photo_camera_outlined),
                label: Text(words(context, 'camera')),
                onPressed: () => actions.pick(context, camera: true),
              ),
            if (store == null && reference.isNotEmpty)
              Padding(
                padding: const EdgeInsetsDirectional.only(top: NexSpacing.sm),
                child: Text(
                  words(context, 'photoMissing'),
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              ),
          ],
        ),
      );
    }
    return Padding(
      padding: const EdgeInsetsDirectional.only(top: NexSpacing.xs),
      child: Row(
        key: const ValueKey('notebook-photo-attached'),
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(NexRadius.sm),
            child: Image.file(
              File(path),
              key: const ValueKey('notebook-photo-thumb'),
              width: 44,
              height: 44,
              fit: BoxFit.cover,
              errorBuilder: (context, error, stack) => const SizedBox(
                width: 44,
                height: 44,
                child: Icon(Icons.broken_image_outlined),
              ),
            ),
          ),
          const SizedBox(width: NexSpacing.sm),
          Expanded(
            child: Text(
              reference,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ),
          IconButton(
            key: const ValueKey('notebook-photo-open'),
            tooltip: words(context, 'photoOpen'),
            onPressed: () => actions.open(context, path),
            icon: const Icon(Icons.open_in_new_outlined),
          ),
          if (store != null)
            IconButton(
              key: const ValueKey('notebook-photo-replace'),
              tooltip: words(context, 'photoReplace'),
              onPressed: () => actions.pick(context, camera: false),
              icon: const Icon(Icons.refresh),
            ),
          IconButton(
            key: const ValueKey('notebook-photo-remove'),
            tooltip: words(context, 'photoRemove'),
            onPressed: () {
              controller.text = '';
              actions.onChanged('');
            },
            icon: const Icon(Icons.delete_outline),
          ),
        ],
      ),
    );
  }
}

/// A reference that is a photo in this module's own library: the thumbnail
/// and the ways of choosing one, the same as a photo field. Shown only when
/// the reference resolves to a real library photo — a filename or a web
/// address a person typed stays a plain reference, never a broken preview.
class _NotebookReferenceActions extends StatelessWidget {
  const _NotebookReferenceActions({
    required this.store,
    required this.controller,
    required this.onChanged,
  });

  final NexModuleStore? store;
  final TextEditingController controller;
  final ValueChanged<Object?> onChanged;

  Future<void> pick(BuildContext context) async {
    final store = this.store;
    if (store == null) return;
    final reference = await store.pickModulePhoto(camera: false);
    if (reference == null || !context.mounted) return;
    controller.text = reference;
    onChanged(reference);
  }

  Future<void> open(BuildContext context, String path) =>
      Navigator.of(context)
          .push(NexPageRoute<void>(builder: (_) => NexPhotoViewer.file(path)));

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<TextEditingValue>(
      valueListenable: controller,
      builder: (context, value, _) {
        final reference = value.text.trim();
        final path = store?.modulePhotoPath(reference);
        if (path == null) {
          return store == null
              ? const SizedBox.shrink()
              : Padding(
                  padding: const EdgeInsetsDirectional.only(top: NexSpacing.xs),
                  child: Align(
                    alignment: AlignmentDirectional.centerStart,
                    child: ActionChip(
                      key: const ValueKey('notebook-reference-photo'),
                      avatar: const Icon(Icons.photo_library_outlined),
                      label: Text(
                        notebookScreenStrings(context, 'gallery'),
                      ),
                      onPressed: () => pick(context),
                    ),
                  ),
                );
        }
        return Padding(
          padding: const EdgeInsetsDirectional.only(top: NexSpacing.xs),
          child: Row(
            key: const ValueKey('notebook-reference-attached'),
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(NexRadius.sm),
                child: Image.file(
                  File(path),
                  key: const ValueKey('notebook-reference-thumb'),
                  width: 44,
                  height: 44,
                  fit: BoxFit.cover,
                  errorBuilder: (context, error, stack) => const SizedBox(
                    width: 44,
                    height: 44,
                    child: Icon(Icons.broken_image_outlined),
                  ),
                ),
              ),
              const SizedBox(width: NexSpacing.sm),
              Expanded(
                child: Text(
                  reference,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
                ),
              ),
              IconButton(
                key: const ValueKey('notebook-reference-open'),
                tooltip: notebookScreenStrings(context, 'photoOpen'),
                onPressed: () => open(context, path),
                icon: const Icon(Icons.open_in_new_outlined),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _NotebookRows extends StatefulWidget {
  const _NotebookRows({
    super.key,
    required this.field,
    required this.id,
    required this.value,
    required this.issues,
    required this.enabled,
    required this.onChanged,
    this.store,
  });

  final NotebookField field;
  final String id;
  final Object? value;
  final Map<String, NotebookWords> issues;
  final bool enabled;
  final ValueChanged<Object?> onChanged;
  final NexModuleStore? store;

  @override
  State<_NotebookRows> createState() => _NotebookRowsState();
}

class _NotebookRowsState extends State<_NotebookRows> {
  final _rows = <_NotebookRow>[];

  @override
  void initState() {
    super.initState();
    for (final row in notebookRows(widget.value)) {
      _rows.add(_NotebookRow(row, widget.field.columns, _changed));
    }
  }

  void _changed() => widget.onChanged([for (final row in _rows) row.raw]);

  @override
  void dispose() {
    for (final row in _rows) {
      row.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final words = notebookScreenStrings;
    final l10n = AppLocalizations.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          widget.field.label.inContext(context),
          style: Theme.of(context).textTheme.titleSmall,
        ),
        for (final (index, row) in _rows.indexed)
          NexPanel(
            key: ObjectKey(row),
            child: Padding(
              padding: const EdgeInsetsDirectional.all(NexSpacing.sm),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          nexDigits(
                            '${index + 1}',
                            persian: NexModuleStrings.persian(context),
                          ),
                        ),
                      ),
                      if (widget.field.key == 'sequence' && index > 0)
                        IconButton(
                          icon: const Icon(Icons.arrow_upward),
                          tooltip: words(context, 'moveEarlier'),
                          onPressed: widget.enabled
                              ? () {
                                  setState(
                                    () => _rows.insert(
                                      index - 1,
                                      _rows.removeAt(index),
                                    ),
                                  );
                                  _changed();
                                }
                              : null,
                        ),
                      IconButton(
                        tooltip: words(context, 'removeRow'),
                        icon: const Icon(Icons.close),
                        onPressed: !widget.enabled
                            ? null
                            : () {
                                final snapshot = row.raw;
                                setState(() => _rows.remove(row));
                                _changed();
                                final restoreAt = index;
                                nexShowBanner(
                                  context,
                                  message: words(context, 'removeRow'),
                                  actionLabel: l10n.undo,
                                  onAction: () {
                                    if (!mounted) return;
                                    setState(
                                      () => _rows.insert(
                                        restoreAt.clamp(0, _rows.length),
                                        _NotebookRow(
                                          snapshot,
                                          widget.field.columns,
                                          _changed,
                                        ),
                                      ),
                                    );
                                    _changed();
                                  },
                                );
                                WidgetsBinding.instance.addPostFrameCallback(
                                  (_) => row.dispose(),
                                );
                              },
                      ),
                    ],
                  ),
                  for (final column in widget.field.columns)
                    Padding(
                      padding: const EdgeInsetsDirectional.only(
                        bottom: NexSpacing.sm,
                      ),
                      child: _NotebookFieldView(
                        enabled: widget.enabled,
                        field: column,
                        id: '${widget.id}.$index.${column.key}',
                        controller: row.controllers[column.key],
                        value: row.values[column.key],
                        issues: widget.issues,
                        store: widget.store,
                        onChanged: (value) {
                          if (row.controllers.containsKey(column.key)) return;
                          setState(() => row.values[column.key] = value);
                          _changed();
                        },
                      ),
                    ),
                ],
              ),
            ),
          ),
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: TextButton.icon(
            key: ValueKey('notebook-add-${widget.id}'),
            onPressed: !widget.enabled
                ? null
                : () {
                    setState(
                      () => _rows.add(
                        _NotebookRow({}, widget.field.columns, _changed),
                      ),
                    );
                    _changed();
                  },
            icon: const Icon(Icons.add),
            label: Text(words(context, 'addRow')),
          ),
        ),
      ],
    );
  }
}

class _NotebookRow {
  _NotebookRow(
    this.values,
    List<NotebookField> columns,
    VoidCallback listener,
  ) {
    for (final field in columns) {
      if (field.input == NotebookInput.choice ||
          field.input == NotebookInput.checks) {
        continue;
      }
      final original = values[field.key];
      final day = field.input == NotebookInput.date
          ? notebookDay(original)
          : null;
      final text = day == null ? notebookText(original) : notebookDateText(day);
      final controller = field.input == NotebookInput.money
          ? NexMoneyController(text: text)
          : TextEditingController(text: text);
      controllers[field.key] = controller..addListener(listener);
    }
  }

  final Map<String, Object?> values;
  final controllers = <String, TextEditingController>{};
  Map<String, Object?> get raw => {
    ...values,
    for (final entry in controllers.entries) entry.key: entry.value.text,
  };

  void dispose() {
    for (final controller in controllers.values) {
      controller.dispose();
    }
  }
}
