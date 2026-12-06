part of 'notebook_screen.dart';

class _NotebookFieldView extends StatelessWidget {
  const _NotebookFieldView({
    required this.enabled,
    required this.field,
    required this.id,
    required this.controller,
    required this.value,
    required this.issues,
    required this.onChanged,
  });

  final bool enabled;
  final NotebookField field;
  final String id;
  final TextEditingController? controller;
  final Object? value;
  final Map<String, NotebookWords> issues;
  final ValueChanged<Object?> onChanged;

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
    }.contains(input);
    final decoration = InputDecoration(
      labelText: label,
      errorText: error,
      errorMaxLines: 3,
      hintText: switch (input) {
        NotebookInput.date => 'YYYY-MM-DD',
        NotebookInput.time => 'HH:MM',
        NotebookInput.reference => words(context, 'reference'),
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

class _NotebookRows extends StatefulWidget {
  const _NotebookRows({
    super.key,
    required this.field,
    required this.id,
    required this.value,
    required this.issues,
    required this.enabled,
    required this.onChanged,
  });

  final NotebookField field;
  final String id;
  final Object? value;
  final Map<String, NotebookWords> issues;
  final bool enabled;
  final ValueChanged<Object?> onChanged;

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
