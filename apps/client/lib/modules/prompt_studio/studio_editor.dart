import 'dart:async';

import 'package:flutter/material.dart';
import 'package:nex_client/modules/module_api.dart';

import 'prompt_model.dart';
import 'studio_guard.dart';
import 'studio_repository.dart';
import 'studio_strings.dart';

part 'studio_editor_sheets.dart';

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

/// The before/after values of the fields touched by one command.
class _Step {
  const _Step(this.label, this.before, this.after);

  final String label;
  final Map<String, TextEditingValue> before;
  final Map<String, TextEditingValue> after;
}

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

  /// The undo stack for structural changes, most recent last. Bounded so a
  /// long editing session cannot grow it without end.
  static const _stepLimit = 30;
  final List<_Step> _steps = [];
  final TextEditingController _find = TextEditingController();
  final TextEditingController _replaceWith = TextEditingController();
  final FocusNode _bodyFocus = FocusNode();

  /// Whether only the text and the actions that act on it are shown.
  bool _focus = false;

  /// Enters or leaves focus mode. Entering puts the caret in the body — the
  /// whole point is to write — and keeps it there; leaving rebuilds the form
  /// around what was written. The draft never knows the difference: only the
  /// controllers hold the text, and they are the same in both modes.
  void _setFocus(bool value) {
    if (_focus == value) return;
    setState(() => _focus = value);
    if (value) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _bodyFocus.requestFocus();
      });
    }
  }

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
    _find.dispose();
    _replaceWith.dispose();
    _bodyFocus.dispose();
    super.dispose();
  }

  bool get _canUndo =>
      _steps.isNotEmpty &&
      _steps.last.after.entries.every(
        (edit) => _fields[edit.key]!.text == edit.value.text,
      );

  void _undoStep() {
    // A structural snapshot is safe only while all the affected fields
    // still contain its result. Ordinary typing keeps its own undo history.
    if (!_canUndo) return;
    final step = _steps.removeLast();
    for (final field in step.before.entries) {
      _fields[field.key]!.value = field.value;
    }
    setState(() {});
    _bodyFocus.requestFocus();
  }

  bool _applyEdits(String label, Map<String, TextEditingValue> edits) {
    final after = {
      for (final field in edits.entries)
        if (field.value.text != _fields[field.key]!.text)
          field.key: field.value,
    };
    if (after.isEmpty) return false;
    if (!_canUndo) _steps.clear();
    _steps.add(
      _Step(label, {
        for (final name in after.keys)
          name: _fields[name]!.value.copyWith(composing: TextRange.empty),
      }, after),
    );
    if (_steps.length > _stepLimit) _steps.removeAt(0);
    for (final field in after.entries) {
      _fields[field.key]!.value = field.value;
    }
    setState(() {});
    return true;
  }

  bool _applyBody(String next, int caret, String label) {
    if (next.length > 50000) {
      _setEditorError('bodyTooLong');
      return false;
    }
    return _applyEdits(label, {
      'body': TextEditingValue(
        text: next,
        selection: TextSelection.collapsed(offset: caret.clamp(0, next.length)),
      ),
    });
  }

  void _setEditorError(String key) =>
      setState(() => _error = studioStrings(context, key));

  // --- Find & replace ----------------------------------------------------

  /// The literal, case-sensitive matches of [find] in the body. No regex, no
  /// folding: what the person sees is what is found, so Persian and English
  /// text — or the two mixed in one body — behave exactly the same.
  int _matchCount(String find) {
    if (find.isEmpty) return 0;
    final text = _fields['body']!.text;
    var count = 0;
    var index = text.indexOf(find);
    while (index >= 0) {
      count++;
      index = text.indexOf(find, index + find.length);
    }
    return count;
  }

  /// Replaces once (from the caret, wrapping round) or everywhere. Every
  /// outcome is exactly one undo step, whatever the count.
  void _applyReplace(String find, String replacement, bool all) {
    if (find.isEmpty) return;
    final controller = _fields['body']!;
    final text = controller.text;
    if (!text.contains(find)) {
      nexShowBanner(
        context,
        message: studioStrings(context, 'noMatch'),
        kind: NexBannerKind.failed,
      );
      return;
    }
    if (all) {
      final count = _matchCount(find);
      if (text.length + count * (replacement.length - find.length) > 50000) {
        _setEditorError('bodyTooLong');
        return;
      }
      final next = text.replaceAll(find, replacement);
      if (_applyBody(next, 0, studioStrings(context, 'replaceAll')) &&
          mounted) {
        nexShowBanner(
          context,
          message: studioStrings(context, 'replacedAll', {'n': count}),
        );
      }
      return;
    }
    final from = controller.selection.isValid ? controller.selection.end : 0;
    var index = text.indexOf(find, from);
    if (index < 0) index = text.indexOf(find); // round, like every editor
    if (index < 0) return;
    _applyBody(
      text.replaceRange(index, index + find.length, replacement),
      index + replacement.length,
      studioStrings(context, 'replaceOne'),
    );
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
      final selection = controller.selection;
      final start = selection.isValid
          ? selection.start.clamp(0, controller.text.length)
          : controller.text.length;
      final end = selection.isValid
          ? selection.end.clamp(start, controller.text.length)
          : start;
      _applyBody(
        controller.text.replaceRange(start, end, chosen.body),
        start + chosen.body.length,
        studioStrings(context, 'insertBlock'),
      );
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

  Widget _field(String key, int limit, {int lines = 1}) => Padding(
    padding: const EdgeInsets.only(bottom: NexSpacing.md),
    child: NexTextField(
      key: ValueKey('studio-$key'),
      controller: _fields[key]!,
      focusNode: key == 'body' ? _bodyFocus : null,
      minLines: key == 'body' && _focus ? null : lines,
      maxLines: key == 'body' ? (_focus ? null : 16) : lines,
      expands: key == 'body' && _focus,
      maxLength: limit,
      enableIMEPersonalizedLearning: false,
      onChanged: (_) {
        if (_steps.isNotEmpty && !_canUndo) setState(_steps.clear);
      },
      decoration: InputDecoration(
        counterText: _focus && key == 'body'
            ? null
            : studioStrings(context, 'limit', {'n': limit}),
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
          actions: [
            IconButton(
              key: const ValueKey('studio-undo'),
              tooltip: !_canUndo
                  ? s(context, 'undo')
                  : s(context, 'undoAction', {'action': _steps.last.label}),
              icon: const Icon(Icons.undo),
              onPressed: _canUndo ? _undoStep : null,
            ),
            IconButton(
              key: const ValueKey('studio-find'),
              tooltip: s(context, 'findReplace'),
              icon: const Icon(Icons.find_replace),
              onPressed: this._findAndReplace,
            ),
            if (_focus)
              IconButton(
                key: const ValueKey('studio-focus-exit'),
                tooltip: s(context, 'focusExit'),
                icon: const Icon(Icons.close_fullscreen),
                onPressed: () => _setFocus(false),
              ),
            TextButton(
              key: const ValueKey('studio-save-top'),
              onPressed: _saving ? null : _save,
              child: Text(s(context, 'save')),
            ),
          ],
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
                child: _focus
                    ? Padding(
                        padding: const EdgeInsets.all(NexSpacing.md),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Expanded(child: _field('body', 50000)),
                            ..._editorFeedback(context),
                          ],
                        ),
                      )
                    : ListView(
                        padding: EdgeInsets.fromLTRB(
                          NexSpacing.md,
                          NexSpacing.md,
                          NexSpacing.md,
                          NexSpacing.xl + nexBottomInset(context),
                        ),
                        children: [
                          if (!_focus) ...[
                            _field('title', 100),
                            Text(
                              s(context, 'syntax'),
                              style: Theme.of(context).textTheme.bodySmall,
                            ),
                            const SizedBox(height: NexSpacing.sm),
                          ],
                          Row(
                            children: [
                              Text(
                                s(context, 'body'),
                                style: Theme.of(context).textTheme.titleSmall,
                              ),
                              const Spacer(),
                              IconButton(
                                key: const ValueKey('studio-focus'),
                                tooltip: s(context, 'focusMode'),
                                icon: const Icon(Icons.open_in_full),
                                visualDensity: VisualDensity.compact,
                                onPressed: () => _setFocus(true),
                              ),
                            ],
                          ),
                          _field('body', 50000, lines: 6),
                          Text(
                            s(
                              context,
                              _template.slotCount == 1 ? 'slotOne' : 'slots',
                              {'n': _template.slotCount},
                            ),
                          ),
                          if (!_focus) ...[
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
                                  onPressed: this._addBlank,
                                  icon: const Icon(Icons.data_object_outlined),
                                  label: Text(s(context, 'insertBlank')),
                                ),
                                if (widget.entry != null)
                                  TextButton.icon(
                                    onPressed: this._history,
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
                          ],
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
                                      style: Theme.of(context)
                                          .textTheme
                                          .bodySmall,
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
                                  : bodyText
                                        .trim()
                                        .split(RegExp(r'\s+'))
                                        .length,
                              'lines': bodyText.isEmpty
                                  ? 0
                                  : '\n'.allMatches(bodyText).length + 1,
                            }),
                            style: Theme.of(context).textTheme.bodySmall,
                          ),
                          if (!_focus) ...[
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
                          ],
                          ..._editorFeedback(context),
                          if (!_focus) ...[
                            FilledButton(
                              key: const ValueKey('studio-save'),
                              onPressed: _save,
                              child: Text(s(context, 'save')),
                            ),
                          ],
                        ],
                      ),
              ),
      ),
    );
  }

  List<Widget> _editorFeedback(BuildContext context) => [
    if (_error case final String message)
      Text(
        message,
        style: TextStyle(color: Theme.of(context).colorScheme.error),
      ),
    if (_conflicted)
      TextButton(
        onPressed: () => _save(asCopy: true),
        child: Text(studioStrings(context, 'duplicate')),
      ),
  ];
}
