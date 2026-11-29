import 'dart:async';

import 'package:flutter/material.dart';
import 'package:nex_client/modules/module_api.dart';

import 'prompt_model.dart';
import 'studio_guard.dart';
import 'studio_repository.dart';
import 'studio_strings.dart';

bool _insertAtCaret(TextEditingController controller, String text) {
  final selection = controller.selection;
  final start = selection.isValid
      ? selection.start.clamp(0, controller.text.length)
      : controller.text.length;
  final end = selection.isValid
      ? selection.end.clamp(start, controller.text.length)
      : start;
  final next = controller.text.replaceRange(start, end, text);
  if (next.length > 50000) return false;
  controller.value = TextEditingValue(
    text: next,
    selection: TextSelection.collapsed(offset: start + text.length),
  );
  return true;
}

String blankSyntax({
  required String name,
  required StudioSlotKind kind,
  bool optional = false,
  String defaultValue = '',
  List<String> choices = const [],
}) => switch (kind) {
  StudioSlotKind.multi =>
    '{{$name${optional ? '?' : ''}+=['
        '${choices.join('|')}]}}',
  StudioSlotKind.choice =>
    '{{$name${optional ? '?' : ''}=['
        '${choices.join('|')}]}}',
  StudioSlotKind.number when defaultValue.isNotEmpty =>
    '{{$name${optional ? '?' : ''}#=$defaultValue}}',
  StudioSlotKind.number => '{{$name${optional ? '?' : ''}#}}',
  StudioSlotKind.multiline when defaultValue.isNotEmpty =>
    '{{$name${optional ? '?' : ''}*=$defaultValue}}',
  StudioSlotKind.multiline => '{{$name${optional ? '?' : ''}*}}',
  StudioSlotKind.text when defaultValue.isNotEmpty =>
    '{{$name${optional ? '?' : ''}=$defaultValue}}',
  StudioSlotKind.text => '{{$name${optional ? '?' : ''}}}',
};

class StudioEditor extends StatefulWidget {
  const StudioEditor({
    super.key,
    required this.repo,
    this.entry,
    this.seed = const {},
    this.draftKey,
  });
  final StudioRepository repo;
  final PromptEntry? entry;
  final Map<String, Object?> seed;
  final String? draftKey;
  @override
  State<StudioEditor> createState() => _StudioEditorState();
}

class _StudioEditorState extends State<StudioEditor> {
  late final Map<String, TextEditingController> _fields;
  late final NexModuleFormDraft _draft;
  late final String _id = widget.entry?.id ?? widget.repo.store.newId();
  bool _loading = true, _failed = false, _saving = false;
  bool _block = false, _favorite = false;
  String? _error;
  bool _conflicted = false;
  late bool _details = widget.entry != null;
  late final _copyId = widget.repo.store.newId();
  Timer? _preview;

  PromptTemplate _template = PromptTemplate('');
  @override
  void initState() {
    super.initState();
    final initial = {...?widget.entry?.raw, ...widget.seed};
    _fields = {
      for (final key in ['title', 'body', 'category', 'notes'])
        key: TextEditingController(
          text: initial[key] is String ? initial[key] as String : '',
        ),
    };
    _block = initial['block'] == true;
    _favorite = initial['favorite'] == true;
    _draft = NexModuleFormDraft(
      widget.repo.store,
      widget.entry != null
          ? 'entry:${widget.entry!.id}'
          : 'entry:${widget.draftKey ?? (_block ? 'block' : 'prompt')}:new',
      widget.entry?.raw ??
          (widget.seed.containsKey('body') ? widget.seed : const {}),
      _fields,
      () => {
        'block': _block,
        'favorite': _favorite,
        'details': _details,
        'recordId': _id,
      },
    );
    _template = PromptTemplate(_fields['body']!.text);
    _fields['body']!.addListener(_bodyChanged);
    unawaited(_load());
  }

  void _bodyChanged() {
    _preview?.cancel();
    final body = _fields['body']!.text;
    if (body == _template.body) return;
    _preview = Timer(const Duration(milliseconds: 200), () {
      if (mounted) {
        setState(() => _template = PromptTemplate(body));
      }
    });
  }

  Future<void> _load() async {
    final saved = await _draft.load();
    if (!mounted) return;
    if (_draft.loadFailed) {
      setState(() {
        _loading = false;
        _failed = true;
      });
      return;
    }
    if (saved != null) {
      _draft.apply(saved);
      _block = saved['block'] == true;
      _favorite = saved['favorite'] == true;
      _details = widget.entry != null || saved['details'] == true;
    }
    _draft.start();
    if (widget.seed.isNotEmpty && saved == null) _draft.changed();
    setState(() {
      _loading = false;
      _failed = false;
      _template = PromptTemplate(_fields['body']!.text);
    });
  }

  @override
  void dispose() {
    _preview?.cancel();
    _draft.close();
    for (final field in _fields.values) {
      field.dispose();
    }
    super.dispose();
  }

  Future<void> _save({bool asCopy = false}) async {
    if (_loading || _saving || _failed) return;
    final data = {
      for (final e in _fields.entries)
        e.key: (e.key == 'title' || e.key == 'category')
            ? e.value.text.trim()
            : e.value.text,
      'block': _block,
      'favorite': _favorite,
      'v': 1,
    };
    final candidate = PromptEntry(_id, data);
    final slotCount = candidate.slotCount;
    if (!candidate.valid || slotCount > 24) {
      setState(
        () => _error = studioStrings(
          context,
          slotCount > 24 ? 'tooMany' : 'required',
        ),
      );
      return;
    }
    setState(() => _saving = true);
    try {
      await widget.repo.save(
        asCopy ? _copyId : _id,
        asCopy ? null : widget.entry?.raw,
        data,
      );
      await _draft.clear();
      if (mounted) Navigator.of(context).pop();
    } catch (e) {
      if (mounted) {
        setState(() {
          _saving = false;
          _conflicted = e is StudioConflict;
          _error = studioStrings(
            context,
            e is StudioConflict ? 'conflict' : 'saveError',
          );
        });
      }
    }
  }

  Future<void> _pickBlock() async {
    try {
      final records = await widget.repo.store.list('entry');
      if (!mounted) return;
      final blocks = records
          .map(PromptEntry.fromRecord)
          .where((e) => e.block && e.valid && e.id != _id)
          .toList();
      final chosen = await _blockSheet(blocks);
      if (chosen == null || !mounted) return;
      final controller = _fields['body']!;
      if (!_insertAtCaret(controller, chosen.body)) {
        setState(() => _error = studioStrings(context, 'required'));
      }
    } catch (_) {
      if (mounted) {
        nexShowBanner(
          context,
          message: studioStrings(context, 'loadError'),
          kind: NexBannerKind.failed,
        );
      }
    }
  }

  Future<PromptEntry?> _blockSheet(List<PromptEntry> blocks) =>
      nexShowSheet<PromptEntry>(
        context: context,
        builder: (c) => ListView(
          shrinkWrap: true,
          padding: const EdgeInsets.all(NexSpacing.md),
          children: [
            Text(
              studioStrings(c, 'insertBlock'),
              style: Theme.of(c).textTheme.titleLarge,
            ),
            const SizedBox(height: NexSpacing.sm),
            Text(
              studioStrings(c, 'blockHint'),
              style: Theme.of(c).textTheme.bodySmall,
            ),
            if (blocks.isEmpty) ...[
              const SizedBox(height: NexSpacing.md),
              Text(studioStrings(c, 'noBlocks')),
            ],
            for (final b in blocks)
              ListTile(
                contentPadding: EdgeInsets.zero,
                title: NexTextDirection(
                  text: b.title,
                  child: Text(
                    b.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                onTap: () => Navigator.pop(c, b),
              ),
          ],
        ),
      );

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
    if (!_insertAtCaret(_fields['body']!, syntax)) {
      setState(() => _error = studioStrings(context, 'required'));
    }
  }

  Future<void> _saveSelectionAsBlock() async {
    final controller = _fields['body']!;
    final selection = controller.selection;
    final text = selection.isValid && !selection.isCollapsed
        ? selection.textInside(controller.text)
        : '';
    if (text.trim().isEmpty) {
      setState(() => _error = studioStrings(context, 'required'));
      return;
    }
    final title = TextEditingController(
      text: _fields['title']!.text.trim().isEmpty
          ? ''
          : _fields['title']!.text.trim(),
    );
    final confirmed = await nexShowSheet<bool>(
      context: context,
      dismissible: false,
      swipeToClose: true,
      builder: (c) => SingleChildScrollView(
        padding: const EdgeInsets.all(NexSpacing.md),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              studioStrings(c, 'saveAsBlock'),
              style: Theme.of(c).textTheme.titleLarge,
            ),
            const SizedBox(height: NexSpacing.sm),
            Text(
              studioStrings(c, 'statsChars', {'n': text.characters.length}),
              style: Theme.of(c).textTheme.bodySmall,
            ),
            const SizedBox(height: NexSpacing.md),
            NexAutoDirection(
              controller: title,
              builder: (c, direction) => TextField(
                controller: title,
                autofocus: true,
                textDirection: direction,
                decoration: InputDecoration(
                  labelText: studioStrings(c, 'entryTitle'),
                ),
              ),
            ),
            const SizedBox(height: NexSpacing.md),
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                TextButton(
                  onPressed: () => Navigator.pop(c, false),
                  child: Text(AppLocalizations.of(c).cancel),
                ),
                const SizedBox(width: NexSpacing.sm),
                FilledButton(
                  onPressed: () => Navigator.pop(c, true),
                  child: Text(studioStrings(c, 'save')),
                ),
              ],
            ),
          ],
        ),
      ),
    );
    final blockTitle = title.text.trim();
    title.dispose();
    if (confirmed != true || blockTitle.isEmpty || !mounted) return;
    try {
      await widget.repo.save(widget.repo.store.newId(), null, {
        'title': blockTitle,
        'body': text,
        'category': '',
        'notes': '',
        'block': true,
        'favorite': false,
        'v': 1,
      });
      if (!mounted) return;
      nexShowBanner(
        context,
        message: studioStrings(context, 'blockSaved'),
        kind: NexBannerKind.done,
      );
    } catch (_) {
      if (mounted) {
        nexShowBanner(
          context,
          message: studioStrings(context, 'saveError'),
          kind: NexBannerKind.failed,
        );
      }
    }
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
    for (final key in _fields.keys) {
      if (chosen[key] is String) _fields[key]!.text = chosen[key] as String;
    }
    _template = PromptTemplate(_fields['body']!.text);
    setState(() {});
  }

  Widget _field(String key, int limit, {int lines = 1}) => Padding(
    padding: const EdgeInsets.only(bottom: NexSpacing.md),
    child: NexTextField(
      key: ValueKey('studio-$key'),
      controller: _fields[key]!,
      minLines: lines,
      maxLines: key == 'body' ? 16 : lines,
      maxLength: limit,
      enableIMEPersonalizedLearning: false,
      decoration: InputDecoration(
        counterText: studioStrings(context, 'limit', {'n': limit}),
        labelText: studioStrings(context, key == 'title' ? 'entryTitle' : key),
      ),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final s = studioStrings;
    final bodyText = _fields['body']!.text;
    return StudioGuard(
      draft: _draft,
      busy: () => _loading || _saving,
      child: Scaffold(
        appBar: NexAppBar(
          title: Text(
            s(
              context,
              widget.entry != null
                  ? 'edit'
                  : _block
                  ? 'newBlock'
                  : 'new',
            ),
          ),
        ),
        body: _failed
            ? NexEmptyState(
                icon: Icons.refresh,
                message: s(context, 'loadError'),
                action: TextButton(
                  onPressed: _load,
                  child: Text(s(context, 'retry')),
                ),
              )
            : AbsorbPointer(
                absorbing: _loading || _saving,
                child: ListView(
                  padding: EdgeInsets.fromLTRB(
                    NexSpacing.md,
                    NexSpacing.md,
                    NexSpacing.md,
                    NexSpacing.xl + nexBottomInset(context),
                  ),
                  children: [
                    _field('title', 100),
                    Text(
                      s(context, 'syntax'),
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                    const SizedBox(height: NexSpacing.sm),
                    _field('body', 50000, lines: 6),
                    Text(
                      s(
                        context,
                        _template.slotCount == 1 ? 'slotOne' : 'slots',
                        {'n': _template.slotCount},
                      ),
                    ),
                    Wrap(
                      spacing: NexSpacing.sm,
                      children: [
                        TextButton.icon(
                          key: const ValueKey('studio-insert'),
                          onPressed: _pickBlock,
                          icon: const Icon(Icons.extension_outlined),
                          label: Text(s(context, 'insertBlock')),
                        ),
                        TextButton.icon(
                          key: const ValueKey('studio-blank'),
                          onPressed: _addBlank,
                          icon: const Icon(Icons.data_object_outlined),
                          label: Text(s(context, 'insertBlank')),
                        ),
                        if (widget.entry != null)
                          TextButton.icon(
                            onPressed: _history,
                            icon: const Icon(Icons.history),
                            label: Text(s(context, 'history')),
                          ),
                        TextButton.icon(
                          key: const ValueKey('studio-save-block'),
                          onPressed: _saveSelectionAsBlock,
                          icon: const Icon(Icons.bookmark_add_outlined),
                          label: Text(s(context, 'saveAsBlock')),
                        ),
                      ],
                    ),
                    if (_template.diagnostics.isNotEmpty) ...[
                      const SizedBox(height: NexSpacing.sm),
                      NexPanel(
                        title: s(context, 'diagnosticsTitle'),
                        icon: Icons.info_outline,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            for (final d in _template.diagnostics)
                              Text(
                                d.kind == StudioDiagnosticKind.conflict
                                    ? s(context, 'slotConflict', {
                                        'name': d.name,
                                      })
                                    : s(context, 'slotMalformed', {
                                        'snippet': d.snippet,
                                      }),
                                style: Theme.of(context).textTheme.bodySmall,
                              ),
                          ],
                        ),
                      ),
                    ],
                    const SizedBox(height: NexSpacing.md),
                    Text(
                      s(context, 'statsLabel', {
                        'chars': bodyText.characters.length,
                        'words': bodyText.trim().isEmpty
                            ? 0
                            : bodyText.trim().split(RegExp(r'\s+')).length,
                        'lines': bodyText.isEmpty
                            ? 0
                            : '\n'.allMatches(bodyText).length + 1,
                      }),
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                    const SizedBox(height: NexSpacing.md),
                    NexMoreDetails(
                      open: _details,
                      onChanged: (v) {
                        setState(() => _details = v);
                        _draft.changed();
                      },
                      title: s(context, 'details'),
                      child: Column(
                        children: [
                          _field('category', 40),
                          _field('notes', 2000, lines: 3),
                          SwitchListTile(
                            contentPadding: EdgeInsets.zero,
                            title: Text(s(context, 'blockLabel')),
                            value: _block,
                            onChanged: (v) {
                              setState(() => _block = v);
                              _draft.changed();
                            },
                          ),
                          SwitchListTile(
                            contentPadding: EdgeInsets.zero,
                            title: Text(s(context, 'favorite')),
                            value: _favorite,
                            onChanged: (v) {
                              setState(() => _favorite = v);
                              _draft.changed();
                            },
                          ),
                        ],
                      ),
                    ),
                    if (_error != null)
                      Text(
                        _error!,
                        style: TextStyle(
                          color: Theme.of(context).colorScheme.error,
                        ),
                      ),
                    FilledButton(
                      key: const ValueKey('studio-save'),
                      onPressed: _save,
                      child: Text(s(context, 'save')),
                    ),
                    if (_conflicted)
                      TextButton(
                        onPressed: () => _save(asCopy: true),
                        child: Text(s(context, 'duplicate')),
                      ),
                  ],
                ),
              ),
      ),
    );
  }
}
