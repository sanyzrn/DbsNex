import 'dart:async';

import 'package:flutter/foundation.dart' show mapEquals;
import 'package:flutter/material.dart';
import 'package:nex_client/modules/module_api.dart';

import 'prompt_model.dart';
import 'studio_editor.dart';
import 'studio_guard.dart';
import 'studio_lab.dart';
import 'studio_repository.dart';
import 'studio_strings.dart';

/// A saved set of workbench values for one prompt (`fill:<id>` presets).
/// Only what was typed is stored — never the prompt text itself.
class StudioPreset {
  const StudioPreset(this.id, this.name, this.values);
  final String id;
  final String name;
  final Map<String, String> values;

  factory StudioPreset.fromRecord(String id, Map<String, Object?> raw) =>
      StudioPreset(
        id,
        raw['name'] is String ? raw['name'] as String : '',
        <String, String>{
          for (final e
              in (raw['values'] is Map
                      ? raw['values'] as Map
                      : const <String, Object?>{})
                  .entries)
            if (e.key is String && e.value is String)
              e.key as String: e.value as String,
        },
      );
}

class StudioWorkbench extends StatefulWidget {
  const StudioWorkbench({super.key, required this.repo, required this.entry});
  final StudioRepository repo;
  final PromptEntry entry;
  @override
  State<StudioWorkbench> createState() => _StudioWorkbenchState();
}

class _StudioWorkbenchState extends State<StudioWorkbench> {
  late final _template = PromptTemplate(widget.entry.body);
  late final _fields = {
    // Defaults live in the field, not in the fill: clearing a default in the
    // workbench really clears it for this copy.
    for (final s in _template.slots.values.take(24))
      s.name: TextEditingController(text: s.defaultValue),
  };
  late final _focusNodes = {for (final name in _fields.keys) name: FocusNode()};
  late final _draft = NexModuleFormDraft(
    widget.repo.store,
    'fill:${widget.entry.id}',
    {'body': widget.entry.body},
    _fields,
    () => const {},
  );
  bool _loading = true, _failed = false, _busy = false;
  Timer? _refresh;

  Map<String, String> get _values => {
    for (final e in _fields.entries) e.key: e.value.text,
  };
  @override
  void initState() {
    super.initState();
    for (final f in _fields.values) {
      f.addListener(_changed);
    }
    unawaited(_load());
  }

  void _changed() {
    _refresh?.cancel();
    _refresh = Timer(const Duration(milliseconds: 120), () {
      if (mounted) setState(() {});
    });
  }

  Future<void> _load() async {
    final data = await _draft.load();
    if (!mounted) return;
    if (_draft.loadFailed) {
      setState(() {
        _loading = false;
        _failed = true;
      });
      return;
    }
    if (data != null) _draft.apply(data);
    // Focus and selection changes notify the controllers too. Store a new
    // checkpoint only after the loaded values have actually changed.
    _draft.resume(markCurrentAsClean: true);
    setState(() {
      _loading = false;
      _failed = false;
    });
  }

  @override
  void dispose() {
    _refresh?.cancel();
    _draft.close();
    for (final f in _fields.values) {
      f.dispose();
    }
    for (final node in _focusNodes.values) {
      node.dispose();
    }
    super.dispose();
  }

  Future<void> _copy() async {
    final values = _values;
    if (_busy ||
        _loading ||
        _failed ||
        _template.slotCount > 24 ||
        _template.missing(values).isNotEmpty ||
        _template.numericIssues(values).isNotEmpty) {
      return;
    }
    setState(() => _busy = true);
    try {
      await nexModuleCopyText(_template.fill(values));
      _recordUse();
      final cleared = await _draft.clear();
      if (!mounted) return;
      final changedWhileCopying = !mapEquals(values, _values);
      _draft.resume(markCurrentAsClean: cleared && !changedWhileCopying);
      if (changedWhileCopying) _draft.changed();
      nexShowBanner(
        context,
        message: studioStrings(context, cleared ? 'copied' : 'copyClearError'),
        kind: cleared ? NexBannerKind.done : NexBannerKind.failed,
      );
    } catch (_) {
      if (mounted) {
        nexShowBanner(
          context,
          message: studioStrings(context, 'copyError'),
          kind: NexBannerKind.failed,
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _share() async {
    final values = _values;
    if (_busy ||
        _loading ||
        _failed ||
        _template.slotCount > 24 ||
        _template.missing(values).isNotEmpty ||
        _template.numericIssues(values).isNotEmpty) {
      return;
    }
    setState(() => _busy = true);
    try {
      await nexModuleShareText(_template.fill(values));
      _recordUse();
    } catch (_) {
      if (mounted) {
        nexShowBanner(
          context,
          message: studioStrings(context, 'shareError'),
          kind: NexBannerKind.failed,
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _recordUse() {
    // A failed usage update does not change a successful clipboard or share action.
    unawaited(widget.repo.markUsed(widget.entry.id).catchError((Object _) {}));
  }

  Future<void> _clear() async {
    final yes = await nexShowDialog<bool>(
      context: context,
      builder: (c) => NexAlertDialog(
        title: Text(studioStrings(c, 'clearAsk')),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(c),
            child: Text(AppLocalizations.of(c).cancel),
          ),
          TextButton(
            onPressed: () => Navigator.pop(c, true),
            child: Text(studioStrings(c, 'clear')),
          ),
        ],
      ),
    );
    if (yes != true || !mounted) return;
    for (final f in _fields.values) {
      f.clear();
    }
  }

  Future<void> _edit() async {
    if (_busy || _loading) return;
    setState(() => _busy = true);
    if (!await _draft.finish()) {
      _draft.resume();
      if (mounted) {
        setState(() => _busy = false);
        nexShowBanner(
          context,
          message: studioStrings(context, 'saveError'),
          kind: NexBannerKind.failed,
        );
      }
      return;
    }
    if (!mounted) return;
    unawaited(
      Navigator.of(context).pushReplacement<void, void>(
        NexPageRoute(
          builder: (_) => StudioEditor(repo: widget.repo, entry: widget.entry),
        ),
      ),
    );
  }

  // --- Saved value sets (presets) -------------------------------------

  Future<List<StudioPreset>> _loadPresets() async {
    final rows = await widget.repo.presets(widget.entry.id);
    return [
      for (final row in rows.entries.toList().reversed)
        if (row.value case final Map<String, Object?> raw)
          if (raw['name'] is String) StudioPreset.fromRecord(row.key, raw),
    ];
  }

  Future<void> _savePreset() async {
    final values = <String, String>{
      for (final e in _fields.entries)
        if (e.value.text.trim().isNotEmpty) e.key: e.value.text,
    };
    if (values.isEmpty) {
      nexShowBanner(
        context,
        message: studioStrings(context, 'presetEmpty'),
        kind: NexBannerKind.failed,
      );
      return;
    }
    final name = TextEditingController();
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
              studioStrings(c, 'presetSave'),
              style: Theme.of(c).textTheme.titleLarge,
            ),
            const SizedBox(height: NexSpacing.sm),
            Text(
              studioStrings(c, 'presetsHint'),
              style: Theme.of(c).textTheme.bodySmall,
            ),
            const SizedBox(height: NexSpacing.md),
            NexAutoDirection(
              controller: name,
              builder: (c, direction) => TextField(
                controller: name,
                autofocus: true,
                textDirection: direction,
                maxLength: 100,
                textInputAction: TextInputAction.done,
                decoration: InputDecoration(
                  labelText: studioStrings(c, 'presetName'),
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
    final presetName = name.text.trim();
    name.dispose();
    if (confirmed != true || presetName.isEmpty || !mounted) return;
    try {
      final id = widget.repo.store.newId();
      await widget.repo.putPreset(widget.entry.id, id, {
        'name': presetName,
        'values': values,
      });
      if (mounted) {
        nexShowBanner(
          context,
          message: studioStrings(context, 'presetSaved'),
          kind: NexBannerKind.done,
        );
        setState(() {});
      }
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

  Future<void> _applyPreset(StudioPreset preset) async {
    for (final e in _fields.entries) {
      final value = preset.values[e.key];
      e.value.text = value ?? '';
    }
    if (mounted) Navigator.of(context).pop();
  }

  Future<void> _deletePreset(StudioPreset preset) async {
    try {
      await widget.repo.putPreset(widget.entry.id, preset.id, null);
      if (!mounted) return;
      Navigator.of(context).pop();
      nexShowBanner(
        context,
        message: studioStrings(context, 'presetDeleted'),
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

  Future<void> _showPresets() async {
    if (_busy || _loading || _failed) return;
    List<StudioPreset> presets;
    try {
      presets = await _loadPresets();
    } catch (_) {
      if (!mounted) return;
      nexShowBanner(
        context,
        message: studioStrings(context, 'loadError'),
        kind: NexBannerKind.failed,
      );
      return;
    }
    if (!mounted) return;
    await nexShowSheet<void>(
      context: context,
      builder: (c) => ListView(
        shrinkWrap: true,
        padding: const EdgeInsets.all(NexSpacing.md),
        children: [
          Text(
            studioStrings(c, 'presetsTitle'),
            style: Theme.of(c).textTheme.titleLarge,
          ),
          const SizedBox(height: NexSpacing.sm),
          if (presets.isEmpty)
            Text(studioStrings(c, 'presetsEmpty'))
          else
            for (final preset in presets)
              ListTile(
                contentPadding: EdgeInsets.zero,
                title: NexTextDirection(
                  text: preset.name,
                  child: Text(preset.name),
                ),
                subtitle: Text(
                  '${preset.values.length}',
                  style: Theme.of(c).textTheme.bodySmall,
                ),
                trailing: NexPopupMenuButton<String>(
                  tooltip: studioStrings(c, 'more'),
                  icon: const Icon(Icons.more_horiz),
                  onSelected: (v) {
                    if (v == 'delete') unawaited(_deletePreset(preset));
                  },
                  itemBuilder: (c) => [
                    nexMenuItem(
                      value: 'delete',
                      icon: Icons.delete_outline,
                      label: studioStrings(c, 'presetDelete'),
                      destructive: true,
                    ),
                  ],
                ),
                onTap: () => unawaited(_applyPreset(preset)),
              ),
        ],
      ),
    );
  }

  // --- The next-blank flow ---------------------------------------------

  void _advance([String? from]) {
    final values = _values;
    final remaining = {
      ..._template.missing(values),
      ..._template.numericIssues(values),
    };
    final names = _fields.keys.toList();
    final start = from == null
        ? names.indexWhere((name) => _focusNodes[name]!.hasFocus)
        : names.indexOf(from);
    for (var i = 1; i <= names.length; i++) {
      final name = names[(start + i) % names.length];
      if (!remaining.contains(name)) continue;
      final node = _focusNodes[name]!;
      node.requestFocus();
      final field = node.context;
      if (field != null) {
        unawaited(Scrollable.ensureVisible(field, alignment: 0.25));
      }
      return;
    }
    FocusScope.of(context).unfocus();
  }

  @override
  Widget build(BuildContext context) {
    final s = studioStrings;
    final values = _values;
    final missing = _template.missing(values);
    final numberIssues = _template.numericIssues(values);
    final ready =
        missing.isEmpty && numberIssues.isEmpty && _template.slotCount <= 24;
    final result = _template.fill(values);
    final needsInput = missing.isNotEmpty || numberIssues.isNotEmpty;
    return StudioGuard(
      draft: _draft,
      busy: () => _loading || _busy,
      child: Scaffold(
        appBar: NexAppBar(
          title: Text(widget.entry.title),
          actions: [
            IconButton(
              key: const ValueKey('studio-lab-open'),
              onPressed: _busy || _failed
                  ? null
                  : () => unawaited(
                      Navigator.of(context).push<void>(
                        NexPageRoute(
                          builder: (_) =>
                              StudioLab(repo: widget.repo, entry: widget.entry),
                        ),
                      ),
                    ),
              tooltip: s(context, 'lab'),
              icon: const Icon(Icons.science_outlined),
            ),
            IconButton(
              key: const ValueKey('studio-preset-save'),
              onPressed: _busy || _failed ? null : _savePreset,
              tooltip: s(context, 'presetSave'),
              icon: const Icon(Icons.bookmark_add_outlined),
            ),
            IconButton(
              onPressed: _busy || _failed ? null : _showPresets,
              tooltip: s(context, 'presetsTitle'),
              icon: const Icon(Icons.bookmarks_outlined),
            ),
            IconButton(
              onPressed: _busy || _failed ? null : _edit,
              tooltip: s(context, 'edit'),
              icon: const Icon(Icons.edit_outlined),
            ),
          ],
        ),
        bottomNavigationBar: _failed
            ? null
            : SafeArea(
                child: Padding(
                  padding: const EdgeInsets.all(NexSpacing.md),
                  child: FilledButton.icon(
                    key: const ValueKey('studio-copy'),
                    onPressed: ready && !_loading && !_busy ? _copy : null,
                    icon: const Icon(Icons.copy_outlined),
                    label: Text(s(context, 'copy')),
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
                absorbing: _loading || _busy,
                child: SingleChildScrollView(
                  padding: const EdgeInsets.all(NexSpacing.md),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      NexModuleHero(
                        moduleId: 'prompt_studio',
                        icon: Icons.tune_outlined,
                        eyebrow: s(context, 'fill'),
                        headline: s(
                          context,
                          ready
                              ? 'ready'
                              : missing.length + numberIssues.length == 1
                              ? 'remainingOne'
                              : 'remaining',
                          {'n': missing.length + numberIssues.length},
                        ),
                        caption: s(context, 'syntax'),
                      ),
                      const SizedBox(height: NexSpacing.md),
                      if (_template.slotCount > 24) Text(s(context, 'tooMany')),
                      if (_fields.isEmpty) Text(s(context, 'noSlots')),
                      for (final e in _fields.entries)
                        Padding(
                          padding: const EdgeInsets.only(bottom: NexSpacing.md),
                          child: _fieldFor(
                            context,
                            _template.slots[e.key]!,
                            e.value,
                          ),
                        ),
                      for (final issue in numberIssues)
                        Text(
                          s(context, 'numberIssue', {'name': issue}),
                          style: TextStyle(
                            color: Theme.of(context).colorScheme.error,
                          ),
                        ),
                      if (_fields.isNotEmpty) ...[
                        if (needsInput && _template.slotCount <= 24)
                          Align(
                            alignment: AlignmentDirectional.centerStart,
                            child: TextButton.icon(
                              key: const ValueKey('studio-next'),
                              onPressed: _advance,
                              icon: const Icon(Icons.arrow_downward_outlined),
                              label: Text(s(context, 'nextBlank')),
                            ),
                          ),
                        Align(
                          alignment: AlignmentDirectional.centerStart,
                          child: TextButton(
                            onPressed: _clear,
                            child: Text(s(context, 'clear')),
                          ),
                        ),
                      ],
                      const SizedBox(height: NexSpacing.md),
                      NexPanel(
                        title: s(context, 'preview'),
                        icon: Icons.visibility_outlined,
                        child: NexTextDirection(
                          text: result,
                          child: SelectableText(
                            result,
                            key: const ValueKey('studio-preview'),
                          ),
                        ),
                      ),
                      const SizedBox(height: NexSpacing.md),
                      Align(
                        alignment: AlignmentDirectional.centerStart,
                        child: TextButton.icon(
                          key: const ValueKey('studio-share'),
                          onPressed: ready && !_loading && !_busy
                              ? _share
                              : null,
                          icon: const Icon(Icons.ios_share_outlined),
                          label: Text(s(context, 'share')),
                        ),
                      ),
                      const SizedBox(height: NexSpacing.md),
                    ],
                  ),
                ),
              ),
      ),
    );
  }

  /// One blank, drawn for the kind it asks for: a taller box for long
  /// answers, a numeric keyboard for numbers, a compact row of choices.
  Widget _fieldFor(
    BuildContext context,
    StudioSlot slot,
    TextEditingController controller,
  ) {
    final s = studioStrings;
    final label = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Flexible(child: Text(slot.name, overflow: TextOverflow.ellipsis)),
        if (slot.optional) ...[
          const SizedBox(width: NexSpacing.xs),
          Text(
            s(context, 'optionalTag'),
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
          ),
        ],
      ],
    );
    if (slot.kind == StudioSlotKind.choice && slot.choices.isNotEmpty) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          label,
          const SizedBox(height: NexSpacing.sm),
          Wrap(
            spacing: NexSpacing.sm,
            runSpacing: NexSpacing.sm,
            children: [
              for (final choice in slot.choices)
                ChoiceChip(
                  focusNode: choice == slot.choices.first
                      ? _focusNodes[slot.name]
                      : null,
                  label: Text(choice),
                  selected: controller.text == choice,
                  onSelected: _busy || _loading
                      ? null
                      : (v) =>
                            setState(() => controller.text = v ? choice : ''),
                ),
            ],
          ),
        ],
      );
    }
    if (slot.kind == StudioSlotKind.multi && slot.choices.isNotEmpty) {
      final picked = controller.text
          .split(', ')
          .where((c) => c.isNotEmpty)
          .toSet();
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          label,
          const SizedBox(height: NexSpacing.sm),
          Wrap(
            spacing: NexSpacing.sm,
            runSpacing: NexSpacing.sm,
            children: [
              for (final choice in slot.choices)
                FilterChip(
                  focusNode: choice == slot.choices.first
                      ? _focusNodes[slot.name]
                      : null,
                  label: Text(choice),
                  selected: picked.contains(choice),
                  onSelected: _busy || _loading
                      ? null
                      : (v) => setState(() {
                          final next = {...picked};
                          v ? next.add(choice) : next.remove(choice);
                          controller.text = next.join(', ');
                        }),
                ),
            ],
          ),
        ],
      );
    }
    return NexTextField(
      key: ValueKey('fill-${slot.name}'),
      controller: controller,
      focusNode: _focusNodes[slot.name],
      minLines: slot.kind == StudioSlotKind.multiline ? 3 : 1,
      maxLines: slot.kind == StudioSlotKind.multiline ? 8 : 4,
      maxLength: 4000,
      enableIMEPersonalizedLearning: false,
      keyboardType: slot.kind == StudioSlotKind.number
          ? const TextInputType.numberWithOptions(decimal: true, signed: true)
          : TextInputType.multiline,
      textInputAction: slot.kind == StudioSlotKind.multiline
          ? TextInputAction.newline
          : TextInputAction.next,
      onSubmitted: slot.kind == StudioSlotKind.multiline
          ? null
          : (_) => _advance(slot.name),
      decoration: InputDecoration(
        labelText: slot.name,
        counterText: s(context, 'limit', {'n': 4000}),
      ),
    );
  }
}
