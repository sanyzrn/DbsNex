part of 'studio_editor.dart';

extension _StudioEditorSheets on _StudioEditorState {
  Future<void> _findAndReplace() async {
    final s = studioStrings;
    final choice = await nexShowSheet<({String find, String with_, bool all})>(
      context: context,
      dismissible: true,
      swipeToClose: true,
      builder: (sheet) => StatefulBuilder(
        builder: (c, setSheet) => SingleChildScrollView(
          padding: const EdgeInsets.all(NexSpacing.md),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                s(c, 'findReplace'),
                style: Theme.of(c).textTheme.titleLarge,
              ),
              const SizedBox(height: NexSpacing.md),
              NexAutoDirection(
                controller: _find,
                builder: (c, direction) => TextField(
                  controller: _find,
                  key: const ValueKey('studio-find-field'),
                  autofocus: true,
                  textDirection: direction,
                  decoration: InputDecoration(labelText: s(c, 'find')),
                  onChanged: (_) => setSheet(() {}),
                ),
              ),
              const SizedBox(height: NexSpacing.sm),
              Padding(
                padding: const EdgeInsetsDirectional.only(start: NexSpacing.sm),
                child: Text(
                  _find.text.isEmpty
                      ? ''
                      : s(
                          c,
                          _matchCount(_find.text) == 1
                              ? 'matchOne'
                              : 'matchCount',
                          {'n': _matchCount(_find.text)},
                        ),
                  style: Theme.of(c).textTheme.bodySmall,
                ),
              ),
              const SizedBox(height: NexSpacing.md),
              NexAutoDirection(
                controller: _replaceWith,
                builder: (c, direction) => TextField(
                  controller: _replaceWith,
                  key: const ValueKey('studio-replace-field'),
                  textDirection: direction,
                  decoration: InputDecoration(labelText: s(c, 'replaceWith')),
                ),
              ),
              const SizedBox(height: NexSpacing.md),
              Row(
                children: [
                  Expanded(
                    child: FilledButton.tonal(
                      key: const ValueKey('studio-replace-one'),
                      onPressed: _find.text.isEmpty
                          ? null
                          : () => Navigator.pop(sheet, (
                              find: _find.text,
                              with_: _replaceWith.text,
                              all: false,
                            )),
                      child: Text(s(c, 'replaceOne')),
                    ),
                  ),
                  const SizedBox(width: NexSpacing.sm),
                  Expanded(
                    child: FilledButton(
                      key: const ValueKey('studio-replace-all'),
                      onPressed: _find.text.isEmpty
                          ? null
                          : () => Navigator.pop(sheet, (
                              find: _find.text,
                              with_: _replaceWith.text,
                              all: true,
                            )),
                      child: Text(s(c, 'replaceAll')),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
    if (choice == null || !mounted) return;
    _applyReplace(choice.find, choice.with_, choice.all);
    // The sheet had the keyboard; hand it back to the text being edited.
    _bodyFocus.requestFocus();
  }

  Future<void> _addBlank() async {
    final s = studioStrings;
    final name = TextEditingController();
    final defaultOrChoices = TextEditingController();
    var kind = StudioSlotKind.text;
    var optional = false;
    String? error;
    final syntax = await nexShowSheet<String>(
      context: context,
      dismissible: false,
      swipeToClose: true,
      builder: (sheet) => StatefulBuilder(
        builder: (c, setSheet) => SingleChildScrollView(
          padding: const EdgeInsets.all(NexSpacing.md),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                s(c, 'insertBlank'),
                style: Theme.of(c).textTheme.titleLarge,
              ),
              const SizedBox(height: NexSpacing.md),
              NexAutoDirection(
                controller: name,
                builder: (c, direction) => TextField(
                  controller: name,
                  autofocus: true,
                  textDirection: direction,
                  decoration: InputDecoration(
                    labelText: s(c, 'blankName'),
                    hintText: s(c, 'blankNameHint'),
                  ),
                ),
              ),
              const SizedBox(height: NexSpacing.md),
              Text(s(c, 'blankKind'), style: Theme.of(c).textTheme.titleSmall),
              const SizedBox(height: NexSpacing.sm),
              NexAdaptiveSegments<StudioSlotKind>(
                segments: [
                  for (final (value, key) in [
                    (StudioSlotKind.text, 'blankKindText'),
                    (StudioSlotKind.multiline, 'blankKindMultiline'),
                    (StudioSlotKind.number, 'blankKindNumber'),
                    (StudioSlotKind.choice, 'blankKindChoice'),
                    (StudioSlotKind.multi, 'blankKindMulti'),
                  ])
                    ButtonSegment(value: value, label: Text(s(c, key))),
                ],
                selected: {kind},
                onSelectionChanged: (v) => setSheet(() => kind = v.first),
              ),
              if (kind == StudioSlotKind.choice ||
                  kind == StudioSlotKind.multi) ...[
                const SizedBox(height: NexSpacing.md),
                NexAutoDirection(
                  controller: defaultOrChoices,
                  builder: (c, direction) => TextField(
                    controller: defaultOrChoices,
                    textDirection: direction,
                    decoration: InputDecoration(
                      labelText: s(c, 'blankChoices'),
                      hintText: s(c, 'blankChoicesHint'),
                    ),
                  ),
                ),
              ] else ...[
                const SizedBox(height: NexSpacing.md),
                NexAutoDirection(
                  controller: defaultOrChoices,
                  builder: (c, direction) => TextField(
                    controller: defaultOrChoices,
                    textDirection: direction,
                    decoration: InputDecoration(
                      labelText: s(c, 'blankDefault'),
                      hintText: s(c, 'blankDefaultHint'),
                    ),
                  ),
                ),
              ],
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(s(c, 'blankOptional')),
                value: optional,
                onChanged: (v) => setSheet(() => optional = v),
              ),
              const SizedBox(height: NexSpacing.sm),
              if (error != null)
                Text(
                  error!,
                  style: TextStyle(color: Theme.of(c).colorScheme.error),
                ),
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  TextButton(
                    onPressed: () => Navigator.pop(c),
                    child: Text(s(c, 'blankCancel')),
                  ),
                  const SizedBox(width: NexSpacing.sm),
                  FilledButton(
                    onPressed: () {
                      final blankName = name.text.trim();
                      final extra = defaultOrChoices.text.trim();
                      final candidate = blankSyntax(
                        name: blankName,
                        kind: kind,
                        optional: optional,
                        defaultValue: extra,
                        choices: extra
                            .split('|')
                            .map((part) => part.trim())
                            .toList(),
                      );
                      final template = PromptTemplate(candidate);
                      final slot = template.slots[blankName];
                      if (slot == null ||
                          slot.kind != kind ||
                          slot.optional != optional ||
                          template.matches.singleOrNull?.end !=
                              candidate.length ||
                          template.matches.singleOrNull?.start != 0) {
                        setSheet(() => error = s(c, 'blankInvalid'));
                        return;
                      }
                      if (template.numericIssues({
                        blankName: slot.defaultValue,
                      }).isNotEmpty) {
                        setSheet(
                          () =>
                              error = s(c, 'numberIssue', {'name': blankName}),
                        );
                        return;
                      }
                      Navigator.pop(c, candidate);
                    },
                    child: Text(s(c, 'blankAdd')),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
    name.dispose();
    defaultOrChoices.dispose();
    if (syntax == null || !mounted) return;
    final controller = _fields['body']!;
    final selection = controller.selection;
    final start = selection.isValid
        ? selection.start.clamp(0, controller.text.length)
        : controller.text.length;
    final end = selection.isValid
        ? selection.end.clamp(start, controller.text.length)
        : start;
    _applyBody(
      controller.text.replaceRange(start, end, syntax),
      start + syntax.length,
      studioStrings(context, 'insertBlank'),
    );
  }

  /// Preview an earlier body against the editor before loading it as a draft.
  Future<void> _history() async {
    final revisions = widget.entry?.history ?? [];
    final chosen = await nexShowSheet<Map<String, Object?>>(
      context: context,
      builder: (c) => ListView(
        shrinkWrap: true,
        padding: const EdgeInsets.all(NexSpacing.md),
        children: [
          Text(studioStrings(c, 'historyHint')),
          if (revisions.isEmpty) Text(studioStrings(c, 'historyEmpty')),
          for (final r in revisions)
            ListTile(
              title: Text(
                (r['name'] is String && (r['name'] as String).isNotEmpty)
                    ? studioStrings(c, 'versionNamed', {'name': r['name']})
                    : (r['title'] as String),
              ),
              subtitle: Text(
                r['body'] as String,
                maxLines: 3,
                overflow: TextOverflow.ellipsis,
              ),
              onTap: () => Navigator.pop(c, r),
            ),
        ],
      ),
    );
    if (chosen == null || !mounted) return;
    final changedLines = promptDiff(
      chosen['body'] as String,
      _fields['body']!.text,
    ).where((line) => line.kind != StudioDiffKind.equal).toList();
    final confirm = await nexShowDialog<bool>(
      context: context,
      builder: (c) => NexAlertDialog(
        title: Text(studioStrings(c, 'versionDiff')),
        scrollable: true,
        content: NexDialogBody(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(studioStrings(c, 'historyHint')),
              const SizedBox(height: NexSpacing.sm),
              if (changedLines.isEmpty)
                Text(studioStrings(c, 'versionSameBody')),
              for (final line in changedLines.take(40))
                Padding(
                  padding: const EdgeInsets.only(bottom: NexSpacing.xs),
                  child: NexTextDirection(
                    text: line.text,
                    child: Text(
                      '${line.kind == StudioDiffKind.added ? '+' : '−'} ${line.text}',
                      maxLines: 4,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ),
              if (changedLines.length > 40)
                Text(
                  studioStrings(c, 'versionMoreLines', {
                    'n': changedLines.length - 40,
                  }),
                ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(c),
            child: Text(AppLocalizations.of(c).cancel),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(c, true),
            child: Text(studioStrings(c, 'restore')),
          ),
        ],
      ),
    );
    if (confirm != true || !mounted) return;
    _applyEdits(studioStrings(context, 'history'), {
      for (final key in _fields.keys)
        if (chosen[key] case final String text)
          key: TextEditingValue(
            text: text,
            selection: TextSelection.collapsed(offset: text.length),
          ),
    });
    _bodyFocus.requestFocus();
  }
}
