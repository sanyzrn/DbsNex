import 'dart:async';

import 'package:flutter/material.dart';
import 'package:nex_client/modules/module_api.dart';

import 'prompt_model.dart';
import 'studio_editor.dart';
import 'studio_lab.dart';
import 'studio_repository.dart';
import 'studio_strings.dart';
import 'studio_workbench.dart';

class StudioHome extends StatefulWidget {
  const StudioHome({super.key, required this.store});
  final NexModuleStore store;
  @override
  State<StudioHome> createState() => _StudioHomeState();
}

class _StudioHomeState extends State<StudioHome> {
  late final repo = StudioRepository(widget.store);
  final _search = TextEditingController();
  StreamSubscription<void>? _changes;
  VoidCallback? _hideUndo;
  List<PromptEntry> _items = [];

  /// Every tag in the library, collected while loading. What the filter row
  /// offers — never a second source of truth, just a view of the records.
  Set<String> _allTags = {};
  bool _loading = true, _failed = false, _busy = false;
  Timer? _searchDelay;
  int _filter = 0, _sort = 0, _generation = 0;

  /// The one tag the list is narrowed to, or null for every tag.
  String? _tag;

  /// The tag sheet's input — a state-level controller, so the sheet can finish
  /// its closing animation without the field it was attached to dying first.
  final TextEditingController _tagInput = TextEditingController();

  @override
  void initState() {
    super.initState();
    _changes = widget.store.changes.listen((_) => unawaited(_load()));
    unawaited(_load());
  }

  Future<void> _load() async {
    final token = ++_generation;
    try {
      final rows = await widget.store.list('entry');
      if (!mounted || token != _generation) return;
      final items = rows.map(PromptEntry.fromRecord).toList();
      setState(() {
        _items = items;
        _allTags = {for (final entry in items) ...entry.tags};
        // A filter for a tag that no longer exists filters nothing.
        if (_tag != null && !_allTags.contains(_tag)) _tag = null;
        _loading = false;
        _failed = false;
      });
    } catch (_) {
      if (mounted && token == _generation) {
        setState(() {
          _loading = false;
          _failed = true;
        });
      }
    }
  }

  @override
  void dispose() {
    _searchDelay?.cancel();
    _hideUndo?.call();
    unawaited(_changes?.cancel());
    _search.dispose();
    _tagInput.dispose();
    super.dispose();
  }

  Future<void> _edit({
    PromptEntry? entry,
    Map<String, Object?>? seed,
    String? draftKey,
  }) => Navigator.of(context).push<void>(
    NexPageRoute(
      builder: (_) => StudioEditor(
        repo: repo,
        entry: entry,
        draftKey: draftKey,
        seed: seed ?? {'block': _filter == 2},
      ),
    ),
  );

  Future<void> _action(Future<void> Function() action) async {
    if (_busy || !mounted) return;
    setState(() => _busy = true);
    try {
      await action();
    } catch (e) {
      if (mounted) {
        nexShowBanner(
          context,
          message: studioStrings(
            context,
            e is StudioConflict ? 'conflict' : 'saveError',
          ),
          kind: NexBannerKind.failed,
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _delete(PromptEntry entry) async {
    final confirm = await nexShowDialog<bool>(
      context: context,
      builder: (c) => NexAlertDialog(
        title: Text(studioStrings(c, 'deleteAsk')),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(c, false),
            child: Text(AppLocalizations.of(c).cancel),
          ),
          TextButton(
            onPressed: () => Navigator.pop(c, true),
            child: Text(studioStrings(c, 'delete')),
          ),
        ],
      ),
    );
    if (confirm != true || !mounted) return;
    await _action(() async {
      final raw = await repo.delete(entry);
      if (!mounted) return;
      final handle = nexShowBanner(
        context,
        message: studioStrings(context, 'deleted'),
        actionLabel: studioStrings(context, 'undo'),
        onAction: () => unawaited(_action(() => repo.undo(entry.id, raw))),
      );
      _hideUndo = handle?.hide;
    });
  }

  List<PromptEntry> _duplicates() {
    final byBody = <String, List<PromptEntry>>{};
    for (final e in _items) {
      if (e.block || !e.valid) continue;
      // The duplicate shelf honours the tag filter: narrowing to one tag
      // must not surface copies of bodies the filter excluded.
      if (_tag != null && !e.tags.contains(_tag)) continue;
      byBody.putIfAbsent(e.body, () => []).add(e);
    }
    return [for (final group in byBody.values) ...group.skip(1)];
  }

  /// The current view: text search, the tab, the tag filter, then one of the
  /// four orders. Every comparator ends in the id, so the same records always
  /// build the same list — an order that flickers between frames is a bug.
  List<PromptEntry> get _visible {
    final rows = [
      for (final entry in _items)
        if (entry.matches(_search.text) &&
            (_filter == 0
                ? !entry.block
                : _filter == 1
                ? entry.favorite
                : entry.block) &&
            (_tag == null || entry.tags.contains(_tag)))
          entry,
    ];
    int byTitle(PromptEntry a, PromptEntry b) =>
        studioFold(a.title).compareTo(studioFold(b.title));
    switch (_sort) {
      case 1:
        rows.sort(
          (a, b) => byTitle(a, b) == 0 ? a.id.compareTo(b.id) : byTitle(a, b),
        );
      case 2:
        rows.sort(
          (a, b) => b.uses != a.uses
              ? b.uses.compareTo(a.uses)
              : byTitle(a, b) == 0
              ? a.id.compareTo(b.id)
              : byTitle(a, b),
        );
      case 3:
        int lastUsed(PromptEntry e) =>
            e.lastUsedAt?.millisecondsSinceEpoch ?? 0;
        rows.sort(
          (a, b) => lastUsed(a) != lastUsed(b)
              ? lastUsed(b).compareTo(lastUsed(a))
              : byTitle(a, b) == 0
              ? a.id.compareTo(b.id)
              : byTitle(a, b),
        );
      default:
        rows.sort(
          (a, b) => a.lastChangedAt != b.lastChangedAt
              ? b.lastChangedAt.compareTo(a.lastChangedAt)
              : byTitle(a, b) == 0
              ? a.id.compareTo(b.id)
              : byTitle(a, b),
        );
    }
    return rows;
  }

  /// The library's four orders. 0 is the default and needs no memory: it is
  /// the store's own "most recently saved first", which is also what the
  /// record's `updatedAt` says, so the two never disagree.
  static const _sortKeys = [
    'sortUpdated',
    'sortAlpha',
    'sortUsed',
    'recentlyUsed',
  ];

  /// Tags, in the library's own order of first use — the same walk the list
  /// does, so a new tag appears without a reload.
  Iterable<String> get _tagsInView => _allTags;

  Future<void> _editTags(PromptEntry entry) async {
    final s = studioStrings;
    final draft = {...entry.tags};
    String? error;
    _tagInput.clear();
    final result = await nexShowSheet<List<String>>(
      context: context,
      dismissible: true,
      swipeToClose: true,
      builder: (sheet) => StatefulBuilder(
        builder: (c, setSheet) {
          final all = ({..._allTags, ...draft}.toList()..sort());
          void add() {
            final tag = studioFold(_tagInput.text);
            if (tag.isEmpty) return;
            if (tag.length > 40) {
              setSheet(() => error = s(c, 'tagTooLong', {'n': 40}));
              return;
            }
            if (draft.length >= 12) {
              setSheet(() => error = s(c, 'tagTooMany', {'n': 12}));
              return;
            }
            setSheet(() {
              error = null;
              draft.add(tag);
              _tagInput.clear();
            });
          }

          return SingleChildScrollView(
            padding: const EdgeInsets.all(NexSpacing.md),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(s(c, 'tagEdit'), style: Theme.of(c).textTheme.titleLarge),
                const SizedBox(height: NexSpacing.sm),
                Text(s(c, 'tagHint'), style: Theme.of(c).textTheme.bodySmall),
                const SizedBox(height: NexSpacing.md),
                if (all.isEmpty)
                  Text(s(c, 'tagNone'))
                else
                  Wrap(
                    spacing: NexSpacing.sm,
                    runSpacing: NexSpacing.sm,
                    children: [
                      for (final tag in all)
                        FilterChip(
                          label: Text(tag),
                          selected: draft.contains(tag),
                          onSelected: (on) => setSheet(() {
                            if (on && draft.length >= 12) {
                              error = s(c, 'tagTooMany', {'n': 12});
                              return;
                            }
                            error = null;
                            if (on) {
                              draft.add(tag);
                            } else {
                              draft.remove(tag);
                            }
                          }),
                        ),
                    ],
                  ),
                const SizedBox(height: NexSpacing.md),
                NexTextField(
                  key: const ValueKey('studio-tag-add'),
                  controller: _tagInput,
                  minLines: 1,
                  maxLines: 1,
                  maxLength: 40,
                  enableIMEPersonalizedLearning: false,
                  onSubmitted: (_) => add(),
                  decoration: InputDecoration(labelText: s(c, 'tagAdd')),
                ),
                if (error != null)
                  Text(
                    error!,
                    style: TextStyle(color: Theme.of(c).colorScheme.error),
                  ),
                Align(
                  alignment: AlignmentDirectional.centerEnd,
                  child: TextButton.icon(
                    onPressed: add,
                    icon: const Icon(Icons.add),
                    label: Text(s(c, 'tagAdd')),
                  ),
                ),
                const SizedBox(height: NexSpacing.sm),
                FilledButton(
                  key: const ValueKey('studio-tag-save'),
                  onPressed: () => Navigator.pop(sheet, draft.toList()),
                  child: Text(s(c, 'save')),
                ),
              ],
            ),
          );
        },
      ),
    );
    if (result == null || !mounted) return;
    final sorted = result.toSet().toList()..sort();
    final before = entry.tags.toSet();
    // Same set, different order: nothing to write.
    if (before.length == sorted.length && before.containsAll(sorted.toSet())) {
      return;
    }
    await _action(() async {
      await repo.save(entry.id, entry.raw, {'tags': sorted});
      if (!mounted) return;
      nexShowBanner(
        context,
        message: studioStrings(context, 'tagSaved'),
        kind: NexBannerKind.done,
      );
    });
  }

  void _openLab(PromptEntry entry) => unawaited(
    Navigator.of(context).push<void>(
      NexPageRoute(
        builder: (_) => StudioLab(repo: repo, entry: entry),
      ),
    ),
  );

  Widget _tile(PromptEntry entry) => Padding(
    padding: const EdgeInsets.only(bottom: NexSpacing.sm),
    child: NexPanel(
      child: ListTile(
        contentPadding: EdgeInsets.zero,
        leading: Icon(
          entry.favorite
              ? Icons.star
              : entry.block
              ? Icons.extension_outlined
              : Icons.notes_outlined,
        ),
        title: NexTextDirection(
          text: entry.title,
          child: Text(
            entry.title.isEmpty
                ? studioStrings(context, 'untitled')
                : entry.title,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
          ),
        ),
        subtitle: Text(
          !entry.valid
              ? studioStrings(context, 'invalid')
              : [
                  if (entry.category.isNotEmpty) entry.category,
                  studioStrings(
                    context,
                    entry.slotCount == 1 ? 'slotOne' : 'slots',
                    {'n': entry.slotCount},
                  ),
                  if (entry.tags.isNotEmpty) entry.tags.join(' · '),
                ].join(' · '),
        ),
        onTap: _busy
            ? null
            : () => !entry.valid || entry.block
                  ? _edit(entry: entry)
                  : Navigator.of(context).push<void>(
                      NexPageRoute(
                        builder: (_) =>
                            StudioWorkbench(repo: repo, entry: entry),
                      ),
                    ),
        trailing: NexPopupMenuButton<String>(
          tooltip: studioStrings(context, 'more'),
          enabled: !_busy,
          icon: const Icon(Icons.more_horiz),
          onSelected: (v) {
            if (_busy) return;
            if (v == 'edit') unawaited(_edit(entry: entry));
            if (v == 'tags') unawaited(_editTags(entry));
            if (v == 'lab') _openLab(entry);
            if (v == 'duplicate') {
              unawaited(
                _edit(
                  seed: promptRevision(entry.raw),
                  draftKey: 'copy:${entry.id}',
                ),
              );
            }
            if (v == 'delete') unawaited(_delete(entry));
          },
          itemBuilder: (c) => [
            for (final pair in [
              ('edit', 'edit', Icons.edit_outlined),
              ('tags', 'tagEdit', Icons.tag_outlined),
              ('lab', 'lab', Icons.science_outlined),
              ('duplicate', 'duplicate', Icons.copy_outlined),
              ('delete', 'delete', Icons.delete_outline),
            ])
              nexMenuItem(
                value: pair.$1,
                icon: pair.$3,
                label: studioStrings(c, pair.$2),
                destructive: pair.$1 == 'delete',
              ),
          ],
        ),
      ),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final s = studioStrings;
    final visible = _visible;
    final dupes = _filter == 0 && _search.text.isEmpty
        ? _duplicates()
        : const <PromptEntry>[];
    return Scaffold(
      appBar: NexAppBar(title: Text(s(context, 'title'))),
      floatingActionButton: _loading || _failed
          ? null
          : FloatingActionButton.extended(
              // No hero: a page's button never flies into another's (2.8.2).
              heroTag: null,
              key: const ValueKey('studio-add'),
              onPressed: _busy ? null : () => _edit(),
              icon: const Icon(Icons.add),
              label: Text(s(context, _filter == 2 ? 'newBlock' : 'new')),
            ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _failed
          ? NexEmptyState(
              icon: Icons.refresh,
              message: s(context, 'loadError'),
              action: TextButton(
                onPressed: _load,
                child: Text(s(context, 'retry')),
              ),
            )
          : NexScrollFrame(
              child: ListView(
                padding: EdgeInsets.fromLTRB(
                  NexSpacing.md,
                  NexSpacing.md,
                  NexSpacing.md,
                  NexSpacing.xl * 4 + nexBottomInset(context),
                ),
                children: [
                  NexModuleHero(
                    moduleId: 'prompt_studio',
                    icon: Icons.auto_fix_high_outlined,
                    eyebrow: s(context, 'library'),
                    headline: s(context, 'savedCount', {'n': _items.length}),
                    caption: s(context, 'heroCaption'),
                  ),
                  const SizedBox(height: NexSpacing.md),
                  NexSearchField(
                    controller: _search,
                    fieldKey: const ValueKey('studio-search'),
                    hintText: s(context, 'search'),
                    onChanged: (_) {
                      _searchDelay?.cancel();
                      _searchDelay = Timer(
                        const Duration(milliseconds: 160),
                        () {
                          if (mounted) setState(() {});
                        },
                      );
                    },
                  ),
                  const SizedBox(height: NexSpacing.md),
                  NexModuleTabs<int>(
                    tabs: [
                      for (final (i, key) in [
                        'library',
                        'favorites',
                        'blocks',
                      ].indexed)
                        ButtonSegment(value: i, label: Text(s(context, key))),
                    ],
                    selected: _filter,
                    onChanged: (value) => setState(() => _filter = value),
                  ),
                  if (_items.isNotEmpty) ...[
                    const SizedBox(height: NexSpacing.md),
                    Row(
                      children: [
                        NexPopupMenuButton<int>(
                          key: const ValueKey('studio-sort'),
                          tooltip: s(context, 'sortTitle'),
                          initialValue: _sort,
                          onSelected: (v) => setState(() => _sort = v),
                          itemBuilder: (c) => [
                            for (final (i, key) in _sortKeys.indexed)
                              nexMenuItem(
                                value: i,
                                icon: i == 0
                                    ? Icons.update
                                    : i == 1
                                    ? Icons.sort_by_alpha
                                    : i == 2
                                    ? Icons.trending_up
                                    : Icons.schedule,
                                label: s(c, key),
                              ),
                          ],
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(Icons.sort, size: 18),
                              const SizedBox(width: NexSpacing.xs),
                              Text(
                                '${s(context, 'sortTitle')}: '
                                '${s(context, _sortKeys[_sort])}',
                                style: Theme.of(context).textTheme.bodySmall,
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ],
                  if (_tagsInView.isNotEmpty && !_loading) ...[
                    const SizedBox(height: NexSpacing.sm),
                    SizedBox(
                      height: 40,
                      child: ListView(
                        scrollDirection: Axis.horizontal,
                        key: const ValueKey('studio-tag-row'),
                        children: [
                          Padding(
                            padding: const EdgeInsetsDirectional.only(
                              end: NexSpacing.sm,
                            ),
                            child: FilterChip(
                              key: const ValueKey('studio-tag-clear'),
                              label: Text(s(context, 'clearTags')),
                              selected: _tag == null,
                              onSelected: (_) => setState(() => _tag = null),
                            ),
                          ),
                          for (final tag in _tagsInView)
                            Padding(
                              padding: const EdgeInsetsDirectional.only(
                                end: NexSpacing.sm,
                              ),
                              child: FilterChip(
                                key: ValueKey('studio-tag-$tag'),
                                label: Text(tag),
                                selected: _tag == tag,
                                onSelected: (on) =>
                                    setState(() => _tag = on ? tag : null),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ],
                  const SizedBox(height: NexSpacing.md),
                  // Library, favourites or blocks: the list fades from one to
                  // the other (2.8.2).
                  NexSegmentSwap(
                    selection: _filter,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        if (visible.isEmpty)
                          NexEmptyState(
                            icon: Icons.edit_note,
                            message: s(
                              context,
                              _items.isEmpty ? 'empty' : 'noMatches',
                            ),
                          ),
                        for (final entry in visible) _tile(entry),
                        if (_filter != 2 && _search.text.isEmpty) ...[
                          if (dupes.isNotEmpty) ...[
                            const SizedBox(height: NexSpacing.md),
                            NexShelfHeading(
                              icon: Icons.content_copy_outlined,
                              title: s(context, 'dupesFound', {
                                'n': dupes.length,
                              }),
                            ),
                            const SizedBox(height: NexSpacing.sm),
                            for (final e in dupes) _tile(e),
                          ],
                          const SizedBox(height: NexSpacing.md),
                          NexShelfHeading(
                            icon: Icons.lightbulb_outline,
                            title: s(context, 'starters'),
                          ),
                          Wrap(
                            spacing: NexSpacing.sm,
                            runSpacing: NexSpacing.sm,
                            children: [
                              for (final (label, body) in [
                                ('starterBrief', 'briefBody'),
                                ('starterCode', 'codeBody'),
                                ('starterImage', 'imageBody'),
                              ])
                                ActionChip(
                                  label: Text(s(context, label)),
                                  avatar: const Icon(Icons.add),
                                  onPressed: () => _edit(
                                    draftKey:
                                        '$body:${NexModuleStrings.persian(context)}',
                                    seed: {
                                      'title': s(context, label),
                                      'body': s(context, body),
                                      'block': false,
                                    },
                                  ),
                                ),
                            ],
                          ),
                        ],
                      ],
                    ),
                  ),
                ],
              ),
            ),
    );
  }
}
