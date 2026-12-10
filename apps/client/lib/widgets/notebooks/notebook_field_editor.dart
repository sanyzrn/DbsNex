part of 'notebook_screen.dart';

IconData _iconOf(NotebookInput input) => switch (input) {
  NotebookInput.text => Icons.short_text_outlined,
  NotebookInput.notes => Icons.notes_outlined,
  NotebookInput.person => Icons.person_outline,
  NotebookInput.date => Icons.event_outlined,
  NotebookInput.time => Icons.schedule_outlined,
  NotebookInput.count => Icons.tag_outlined,
  NotebookInput.money => Icons.payments_outlined,
  NotebookInput.choice => Icons.arrow_drop_down_circle_outlined,
  NotebookInput.checks => Icons.checklist_outlined,
  NotebookInput.rows => Icons.table_rows_outlined,
  NotebookInput.reference => Icons.link_outlined,
  NotebookInput.photo => Icons.photo_outlined,
};

String _inputName(BuildContext context, NotebookInput input) {
  final persian = NexModuleStrings.persian(context);
  return switch (input) {
    NotebookInput.text => persian ? 'متن' : 'Text',
    NotebookInput.notes => persian ? 'یادداشت' : 'Notes',
    NotebookInput.person => persian ? 'شخص' : 'Person',
    NotebookInput.date => persian ? 'تاریخ' : 'Date',
    NotebookInput.time => persian ? 'ساعت' : 'Time',
    NotebookInput.count => persian ? 'عدد' : 'Count',
    NotebookInput.money => persian ? 'مبلغ' : 'Money',
    NotebookInput.choice => persian ? 'انتخاب' : 'Choice',
    NotebookInput.checks => persian ? 'چک‌لیست' : 'Checklist',
    NotebookInput.reference => persian ? 'مرجع' : 'Reference',
    NotebookInput.photo => persian ? 'عکس' : 'Photo',
    NotebookInput.rows => persian ? 'جدول' : 'Rows',
  };
}

/// A field of the person's own: two labels, a kind, whether it is required,
/// and the choices a kind of `choice` or `checks` offers. The key is never
/// asked for — it is made from the English label, so what a person calls a
/// field is what the records file it under, and a duplicate is quietly
/// numbered rather than rejected.
class _NotebookFieldEditorSheet extends StatefulWidget {
  const _NotebookFieldEditorSheet({this.existing, this.taken = const {}});

  final NotebookField? existing;

  /// The keys this notebook already holds, so a new field's own key cannot
  /// collide with one of them — two fields one key is a record's nightmare.
  final Set<String> taken;

  @override
  State<_NotebookFieldEditorSheet> createState() =>
      _NotebookFieldEditorSheetState();
}

class _NotebookFieldEditorSheetState extends State<_NotebookFieldEditorSheet> {
  late final TextEditingController _en = TextEditingController(
    text: widget.existing?.en ?? '',
  );
  late final TextEditingController _fa = TextEditingController(
    text: widget.existing?.fa ?? '',
  );
  late NotebookInput _input = widget.existing?.input ?? NotebookInput.text;
  late var _required = widget.existing?.required ?? false;
  late var _due = widget.existing?.due ?? false;
  int _nextOptionToken = 0;
  late final List<({int token, String key, String en, String fa})> _options = [
    for (final option in widget.existing?.options ?? const <NotebookOption>[])
      (
        token: _nextOptionToken++,
        key: option.key,
        en: option.en,
        fa: option.fa,
      ),
  ];
  bool _showErrors = false;

  @override
  void dispose() {
    _en.dispose();
    _fa.dispose();
    super.dispose();
  }

  bool get _choiced =>
      _input == NotebookInput.choice || _input == NotebookInput.checks;

  String _keyOf() => notebookCustomFieldKey(_en.text, taken: widget.taken);

  void _save() {
    final en = _en.text.trim();
    final fa = _fa.text.trim();
    final usableOptions = [
      for (final option in _options)
        if (option.en.trim().isNotEmpty || option.fa.trim().isNotEmpty) option,
    ];
    if (en.isEmpty || fa.isEmpty || (_choiced && usableOptions.isEmpty)) {
      setState(() => _showErrors = true);
      return;
    }
    final existing = widget.existing;
    final key = existing?.key ?? _keyOf();
    final usedOptionKeys = <String>{};
    final builtOptions = <NotebookOption>[];
    for (final (index, option) in usableOptions.indexed) {
      final optEn = option.en.trim().isEmpty
          ? option.fa.trim()
          : option.en.trim();
      final optFa = option.fa.trim().isEmpty
          ? option.en.trim()
          : option.fa.trim();
      final optKey =
          option.key.isNotEmpty && !usedOptionKeys.contains(option.key)
          ? option.key
          : notebookCustomOptionKey(optEn, taken: usedOptionKeys, index: index);
      usedOptionKeys.add(optKey);
      builtOptions.add(NotebookOption(optKey, optEn, optFa));
    }
    Navigator.pop(
      context,
      NotebookField(
        key,
        en,
        fa,
        input: _input,
        required: _required,
        featured: existing?.featured ?? false,
        visibleForStatus: existing?.visibleForStatus,
        requiredForStatus: existing?.requiredForStatus,
        columns: existing?.columns ?? const [],
        due: _due && _input == NotebookInput.date,
        hidden: existing?.hidden ?? false,
        options: builtOptions,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final words = notebookScreenStrings;
    return SafeArea(
      child: Padding(
        padding: const EdgeInsetsDirectional.all(NexSpacing.md),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              words(
                context,
                widget.existing == null ? 'addField' : 'editField',
              ),
              style: theme.textTheme.titleLarge,
            ),
            const SizedBox(height: NexSpacing.md),
            Flexible(
              child: SingleChildScrollView(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // Every label states its direction (ADR-037): a field's
                    // own words are written in whichever alphabet they come.
                    NexTextField(
                      key: const ValueKey('notebook-field-en'),
                      controller: _en,
                      maxLines: 1,
                      autocorrect: false,
                      enableSuggestions: true,
                      enableIMEPersonalizedLearning: false,
                      decoration: InputDecoration(
                        labelText: words(context, 'fieldLabelEn'),
                        errorText: _en.text.trim().isEmpty && _showErrors
                            ? words(context, 'fillRequired')
                            : null,
                      ),
                    ),
                    const SizedBox(height: NexSpacing.md),
                    NexTextField(
                      key: const ValueKey('notebook-field-fa'),
                      controller: _fa,
                      maxLines: 1,
                      autocorrect: false,
                      enableSuggestions: true,
                      enableIMEPersonalizedLearning: false,
                      decoration: InputDecoration(
                        labelText: words(context, 'fieldLabelFa'),
                        errorText: _fa.text.trim().isEmpty && _showErrors
                            ? words(context, 'fillRequired')
                            : null,
                      ),
                    ),
                    const SizedBox(height: NexSpacing.md),
                    InputDecorator(
                      decoration: InputDecoration(
                        labelText: words(context, 'fieldKind'),
                      ),
                      child: DropdownButtonHideUnderline(
                        child: DropdownButton<NotebookInput>(
                          key: const ValueKey('notebook-field-kind'),
                          value: _input,
                          isDense: true,
                          isExpanded: true,
                          borderRadius: nexDropdownRadius,
                          dropdownColor: nexDropdownColor(context),
                          items: [
                            for (final input in NotebookInput.values)
                              if (notebookCustomFieldInputs.contains(input))
                                DropdownMenuItem(
                                  value: input,
                                  child: Text(_inputName(context, input)),
                                ),
                          ],
                          onChanged: (value) => setState(() {
                            _input = value ?? _input;
                          }),
                        ),
                      ),
                    ),
                    const SizedBox(height: NexSpacing.sm),
                    SwitchListTile(
                      key: const ValueKey('notebook-field-required'),
                      value: _required,
                      onChanged: (value) => setState(() => _required = value),
                      title: Text(words(context, 'fieldRequired')),
                    ),
                    if (_input == NotebookInput.date)
                      SwitchListTile(
                        key: const ValueKey('notebook-field-due'),
                        value: _due,
                        onChanged: (value) => setState(() => _due = value),
                        title: Text(words(context, 'fieldDue')),
                      ),
                    if (_choiced) ...[
                      Padding(
                        padding: const EdgeInsetsDirectional.only(
                          top: NexSpacing.sm,
                        ),
                        child: Text(
                          words(context, 'fieldChoices'),
                          style: theme.textTheme.titleSmall,
                        ),
                      ),
                      if (_options.isEmpty && _showErrors)
                        Text(
                          words(context, 'choiceEmpty'),
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: theme.colorScheme.error,
                          ),
                        ),
                      for (final (index, option) in _options.indexed)
                        _ChoiceRow(
                          key: ValueKey('notebook-choice-row-${option.token}'),
                          index: index,
                          initial: (option.key, option.en, option.fa),
                          onChange: (value) => _options[index] = (
                            token: option.token,
                            key: value.$1,
                            en: value.$2,
                            fa: value.$3,
                          ),
                          onRemove: () =>
                              setState(() => _options.removeAt(index)),
                        ),
                      Align(
                        alignment: AlignmentDirectional.centerStart,
                        child: TextButton.icon(
                          key: const ValueKey('notebook-add-choice'),
                          onPressed: () => setState(
                            () => _options.add((
                              token: _nextOptionToken++,
                              key: '',
                              en: '',
                              fa: '',
                            )),
                          ),
                          icon: const Icon(Icons.add),
                          label: Text(words(context, 'addChoice')),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
            const SizedBox(height: NexSpacing.sm),
            FilledButton(
              key: const ValueKey('notebook-field-save'),
              onPressed: _save,
              style: FilledButton.styleFrom(
                minimumSize: const Size.fromHeight(48),
              ),
              child: Text(words(context, 'save')),
            ),
          ],
        ),
      ),
    );
  }
}

/// One choice of a person's own list — two labels, kept whole: a choice is
/// a word in each language, not a word and its translation.
class _ChoiceRow extends StatefulWidget {
  const _ChoiceRow({
    super.key,
    required this.index,
    required this.initial,
    required this.onChange,
    required this.onRemove,
  });

  final int index;
  final (String, String, String) initial;
  final ValueChanged<(String, String, String)> onChange;
  final VoidCallback onRemove;

  @override
  State<_ChoiceRow> createState() => _ChoiceRowState();
}

class _ChoiceRowState extends State<_ChoiceRow> {
  late final TextEditingController _en = TextEditingController(
    text: widget.initial.$2,
  );
  late final TextEditingController _fa = TextEditingController(
    text: widget.initial.$3,
  );

  @override
  void dispose() {
    _en.dispose();
    _fa.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final words = notebookScreenStrings;
    return Padding(
      padding: const EdgeInsetsDirectional.only(bottom: NexSpacing.xs),
      child: Row(
        children: [
          Expanded(
            child: Column(
              children: [
                NexTextField(
                  key: ValueKey('notebook-choice-en-${widget.index}'),
                  controller: _en,
                  maxLines: 1,
                  autocorrect: false,
                  enableSuggestions: true,
                  enableIMEPersonalizedLearning: false,
                  decoration: InputDecoration(
                    labelText: words(context, 'fieldLabelEn'),
                  ),
                  onChanged: (value) =>
                      widget.onChange((widget.initial.$1, value, _fa.text)),
                ),
                const SizedBox(height: NexSpacing.xs),
                NexTextField(
                  key: ValueKey('notebook-choice-fa-${widget.index}'),
                  controller: _fa,
                  maxLines: 1,
                  autocorrect: false,
                  enableSuggestions: true,
                  enableIMEPersonalizedLearning: false,
                  decoration: InputDecoration(
                    labelText: words(context, 'fieldLabelFa'),
                  ),
                  onChanged: (value) =>
                      widget.onChange((widget.initial.$1, _en.text, value)),
                ),
              ],
            ),
          ),
          IconButton(
            tooltip: words(context, 'removeField'),
            icon: const Icon(Icons.close),
            onPressed: widget.onRemove,
          ),
        ],
      ),
    );
  }
}

/// The two names a notebook of one's own is called by, in the two languages
/// the app speaks — asked once, at the moment of the copy, because a
/// notebook nobody can name is a notebook nobody can find.
class _NotebookNameSheet extends StatefulWidget {
  const _NotebookNameSheet();

  @override
  State<_NotebookNameSheet> createState() => _NotebookNameSheetState();
}

class _NotebookNameSheetState extends State<_NotebookNameSheet> {
  final _en = TextEditingController();
  final _fa = TextEditingController();
  bool _showErrors = false;

  @override
  void dispose() {
    _en.dispose();
    _fa.dispose();
    super.dispose();
  }

  void _save() {
    if (_en.text.trim().isEmpty || _fa.text.trim().isEmpty) {
      setState(() => _showErrors = true);
      return;
    }
    Navigator.pop(context, (_en.text.trim(), _fa.text.trim()));
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final words = notebookScreenStrings;
    return SafeArea(
      child: Padding(
        padding: const EdgeInsetsDirectional.all(NexSpacing.md),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              words(context, 'savePersonal'),
              style: theme.textTheme.titleLarge,
            ),
            const SizedBox(height: NexSpacing.md),
            NexTextField(
              key: const ValueKey('notebook-name-en'),
              controller: _en,
              maxLines: 1,
              autocorrect: false,
              enableSuggestions: true,
              enableIMEPersonalizedLearning: false,
              decoration: InputDecoration(
                labelText: words(context, 'nameEn'),
                errorText: _en.text.trim().isEmpty && _showErrors
                    ? words(context, 'fillRequired')
                    : null,
              ),
            ),
            const SizedBox(height: NexSpacing.md),
            NexTextField(
              key: const ValueKey('notebook-name-fa'),
              controller: _fa,
              maxLines: 1,
              autocorrect: false,
              enableSuggestions: true,
              enableIMEPersonalizedLearning: false,
              decoration: InputDecoration(
                labelText: words(context, 'nameFa'),
                errorText: _fa.text.trim().isEmpty && _showErrors
                    ? words(context, 'fillRequired')
                    : null,
              ),
            ),
            const SizedBox(height: NexSpacing.md),
            FilledButton(
              key: const ValueKey('notebook-name-save'),
              onPressed: _save,
              style: FilledButton.styleFrom(
                minimumSize: const Size.fromHeight(48),
              ),
              child: Text(words(context, 'save')),
            ),
          ],
        ),
      ),
    );
  }
}
