part of 'notebook_screen.dart';

/// The order and the hidden entries of one group's landing page, saved as
/// the module's own `layout` record — a layout a person arranged stays put
/// across restarts, backups and restores like any other record.
class _NotebookLayout {
  _NotebookLayout(this.order, this.hidden);

  factory _NotebookLayout.of(
    Map<String, Object?>? body,
    List<NotebookTemplate> templates,
  ) {
    final known = {for (final template in templates) template.key};
    final ordered = [
      for (final key in body?['order'] is List ? body!['order'] as List : [])
        if (key is String && known.contains(key)) key,
    ];
    final order = [
      ...ordered,
      for (final template in templates)
        if (!ordered.contains(template.key)) template.key,
    ];
    final hidden = {
      for (final key in body?['hidden'] is List ? body!['hidden'] as List : [])
        if (key is String && known.contains(key)) key,
    };
    return _NotebookLayout(order, hidden);
  }

  final List<String> order;
  final Set<String> hidden;

  Map<String, Object?> get body => {'order': order, 'hidden': hidden.toList()};
}

/// A module's landing page: the shared client history where one exists, and
/// one compact tile a notebook — the arrangement is the person's own (see
/// `_NotebookArrangeSheet`). No banner: this page is a shelf of doors, and
/// every door says what it is.
class _NotebookLanding extends StatefulWidget {
  const _NotebookLanding({
    required this.store,
    required this.templates,
    required this.strings,
    required this.icon,
    required this.hue,
    required this.sharedClients,
    required this.kind,
    required this.title,
  });

  final NexModuleStore store;
  final List<NotebookTemplate> templates;
  final NexModuleStrings strings;
  final IconData icon;
  final NexHue hue;
  final bool sharedClients;
  final String kind;
  final String title;

  @override
  State<_NotebookLanding> createState() => _NotebookLandingState();
}

class _NotebookLandingState extends State<_NotebookLanding> {
  static const _layoutKind = 'layout';
  static const _layoutId = 'landing';

  Future<(Map<String, int>, int, _NotebookLayout, List<ModuleRecord>, List<ModuleRecord>)>?
  _data;

  @override
  void initState() {
    super.initState();
    _data = _load();
  }

  void _reload() {
    final data = _load();
    if (mounted) {
      setState(() {
        _data = data;
      });
    }
  }

  Future<(Map<String, int>, int, _NotebookLayout, List<ModuleRecord>, List<ModuleRecord>)>
  _load() async {
    final pages = await widget.store.list('page');
    final clients = widget.sharedClients
        ? await widget.store.list('client')
        : const <ModuleRecord>[];
    // The person's own notebooks, made from the built-ins: read with the
    // layout, because a duplicate is a tile like any other and a hidden
    // field changes what its tile opens onto.
    final stored = await widget.store.list('template');
    final templates = notebookEffectiveTemplates(widget.templates, stored);
    final layout = _NotebookLayout.of(
      await widget.store.get(_layoutKind, _layoutId),
      templates,
    );
    final counts = <String, int>{};
    for (final page in pages) {
      final template = page.body['template'];
      // An archived page is out of the list the tile opens: counting it here
      // made a tile say «3 pages» over a list of two.
      if (template is String && page.body['archived'] != true) {
        counts[template] = (counts[template] ?? 0) + 1;
      }
    }
    return (counts, clients.length, layout, pages, stored);
  }

  Future<void> _openArrange() async {
    final words = notebookScreenStrings;
    final stored = await widget.store.list('template');
    if (!mounted) return;
    await nexShowSheet<void>(
      context: context,
      builder: (context) => _NotebookArrangeSheet(
        store: widget.store,
        templates: notebookEffectiveTemplates(widget.templates, stored),
        title: words(context, 'arrange'),
        hue: widget.hue,
      ),
    );
    if (mounted) _reload();
  }

  /// The built-in a notebook on this shelf stands on, and the settings record
  /// that holds its own fields: a tweak of a built-in opens onto the built-in
  /// with its tweaks applied, and a made one opens onto the built-in it came
  /// from with its own settings.
  (NotebookTemplate, String) _baseOf(
    NotebookTemplate effective,
    List<ModuleRecord> stored,
  ) {
    for (final builtIn in widget.templates) {
      if (builtIn.key == effective.key) return (builtIn, builtIn.key);
    }
    for (final record in stored) {
      final settings = NotebookTemplateSettings.of(record.id, record.body);
      if (settings.key != effective.key) continue;
      for (final builtIn in widget.templates) {
        if (builtIn.key == settings.base) return (builtIn, record.id);
      }
    }
    return (effective, effective.key);
  }

  Future<void> _openTemplateSettings(
    NotebookTemplate effective,
    List<ModuleRecord> stored,
  ) async {
    final (base, settingsId) = _baseOf(effective, stored);
    await nexShowSheet<void>(
      context: context,
      builder: (sheetContext) => _NotebookTemplateSheet(
        store: widget.store,
        template: base,
        settingsId: settingsId,
        title: notebookScreenStrings(sheetContext, 'templateSettings'),
      ),
    );
    if (mounted) _reload();
  }

  /// The pages of one notebook, opened with the built-in it stands on and
  /// the settings that make it the person's own.
  Future<void> _openPages(
    NotebookTemplate effective,
    List<ModuleRecord> stored,
  ) async {
    final (base, settingsId) = _baseOf(effective, stored);
    await _notebookPush<void>(
      context,
      _NotebookPages(
        template: base,
        settingsId: settingsId,
        store: widget.store,
        kind: widget.kind,
        sharedClients: widget.sharedClients,
        hue: widget.hue,
      ),
    );
    if (mounted) _reload();
  }

  Future<void> _openClients(List<NotebookTemplate> effective) async {
    await _notebookPush<void>(
      context,
      _NotebookClients(store: widget.store, templates: effective),
    );
    if (mounted) _reload();
  }

  @override
  Widget build(BuildContext context) {
    final words = notebookScreenStrings;
    final data = _data;
    return Scaffold(
      appBar: NexAppBar(
        title: Text(widget.title),
        actions: [
          if (MediaQuery.sizeOf(context).width < 400)
            IconButton(
              key: const ValueKey('notebook-arrange'),
              tooltip: words(context, 'arrange'),
              onPressed: _openArrange,
              icon: const Icon(Icons.drag_indicator),
            )
          else
            Padding(
              padding: const EdgeInsetsDirectional.only(end: NexSpacing.xs),
              child: TextButton.icon(
                key: const ValueKey('notebook-arrange'),
                onPressed: _openArrange,
                icon: const Icon(Icons.drag_indicator),
                label: Text(words(context, 'arrange')),
              ),
            ),
        ],
      ),
      body: data == null
          ? const _NotebookLoading()
          : FutureBuilder<
              (
                Map<String, int>,
                int,
                _NotebookLayout,
                List<ModuleRecord>,
                List<ModuleRecord>,
              )
            >(
              future: data,
              builder: (context, snapshot) {
                if (snapshot.hasError) {
                  return _NotebookFailure(onRetry: _reload);
                }
                final loaded = snapshot.data;
                if (loaded == null) return const _NotebookLoading();
                final (counts, clients, layout, pages, stored) = loaded;
                final family = notebookFamilyOf(widget.store.module);
                final now = DateTime.now();
                final templates = notebookEffectiveTemplates(
                  widget.templates,
                  stored,
                );
                final byKey = {
                  for (final template in templates) template.key: template,
                };
                final visible = [
                  for (final key in layout.order)
                    if (byKey[key] case final template?)
                      if (!layout.hidden.contains(key)) template,
                ];
                return ListView(
                  padding: const EdgeInsetsDirectional.all(NexSpacing.md),
                  children: [
                    if (widget.sharedClients)
                      Padding(
                        padding: const EdgeInsetsDirectional.only(
                          bottom: NexSpacing.md,
                        ),
                        child: NexPanel(
                          child: InkWell(
                            key: const ValueKey('notebook-client-history'),
                            borderRadius: BorderRadius.circular(NexRadius.lg),
                            onTap: () => _openClients(templates),
                            child: Padding(
                              padding: const EdgeInsetsDirectional.all(
                                NexSpacing.sm,
                              ),
                              child: Row(
                                children: [
                                  Container(
                                    padding: const EdgeInsets.all(8),
                                    decoration: BoxDecoration(
                                      shape: BoxShape.circle,
                                      color: widget.hue
                                          .of(Theme.of(context).brightness)
                                          .withValues(alpha: 0.18),
                                    ),
                                    child: Icon(
                                      Icons.people_outline,
                                      size: 20,
                                      color: widget.hue.of(
                                        Theme.of(context).brightness,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: NexSpacing.sm),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          words(context, 'history'),
                                          style: Theme.of(context)
                                              .textTheme
                                              .titleSmall,
                                        ),
                                        Text(
                                          words(context, 'clientsCount', {
                                            'count': clients,
                                          }),
                                          style: Theme.of(context)
                                              .textTheme
                                              .bodySmall
                                              ?.copyWith(
                                                color: Theme.of(context)
                                                    .colorScheme
                                                    .onSurfaceVariant,
                                              ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  const Icon(Icons.chevron_right),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                    if (visible.isEmpty)
                      NexEmptyState(
                        icon: widget.icon,
                        message: words(context, 'allHidden'),
                        action: TextButton.icon(
                          key: const ValueKey('notebook-show-hidden'),
                          onPressed: _openArrange,
                          icon: const Icon(Icons.visibility_outlined),
                          label: Text(words(context, 'showHidden')),
                        ),
                      )
                    else
                      nexShelfPairs([
                        for (final template in visible)
                          NexShelfTile(
                            key: ValueKey('notebook-template-${template.key}'),
                            title: template.label.inContext(context),
                            // The count says how much is in there; the note
                            // says why to open it now. A shelf of doors that
                            // only counted was a shelf nobody could choose
                            // from without opening every door.
                            // The count says how much is in there; the note
                            // says why to open it now. Each takes its own
                            // line, so a tile never breaks «next» away from
                            // the day it belongs to.
                            subtitle: [
                              words(context, 'pagesCount', {
                                'count': counts[template.key] ?? 0,
                                'noun': template.noun.count.inContext(context),
                              }),
                              ?notebookShelfNote(
                                context,
                                family,
                                template,
                                pages,
                                now,
                              ),
                            ].join('\n'),
                            icon: template.icon,
                            hue: widget.hue,
                            onTap: () => _openPages(template, stored),
                            // A notebook's own fields are one long press
                            // away from the door itself — the place a person
                            // already is when the form asks one time too many.
                            onLongPress: () =>
                                _openTemplateSettings(template, stored),
                            longPressLabel: words(context, 'templateCustomize'),
                          ),
                      ]),
                  ],
                );
              },
            ),
    );
  }
}

/// The person's own arrangement of one group's landing page: rows moved
/// earlier or later, hidden and brought back. Every change is written
/// straight away, so an interrupted arrangement is still the arrangement.
/// Hiding is a matter of that one landing page alone — the pages, the
/// history and every due date stay exactly where they were.
class _NotebookArrangeSheet extends StatefulWidget {
  const _NotebookArrangeSheet({
    required this.store,
    required this.templates,
    required this.title,
    required this.hue,
  });

  final NexModuleStore store;
  final List<NotebookTemplate> templates;
  final String title;
  final NexHue hue;

  @override
  State<_NotebookArrangeSheet> createState() => _NotebookArrangeSheetState();
}

class _NotebookArrangeSheetState extends State<_NotebookArrangeSheet> {
  static const _layoutKind = 'layout';
  static const _layoutId = 'landing';

  late _NotebookLayout _layout;

  @override
  void initState() {
    super.initState();
    _layout = _NotebookLayout.of(null, widget.templates);
    _load();
  }

  Future<void> _load() async {
    final body = await widget.store.get(_layoutKind, _layoutId);
    if (mounted) {
      setState(() {
        _layout = _NotebookLayout.of(body, widget.templates);
      });
    }
  }

  Future<void> _save() =>
      widget.store.put(_layoutKind, _layoutId, _layout.body);

  /// A drop is written straight away, like every other change here.
  void _reorder(int from, int to) {
    setState(() {
      _layout.order.insert(to, _layout.order.removeAt(from));
    });
    _save();
  }

  void _toggleHidden(String key) {
    setState(() {
      if (!_layout.hidden.remove(key)) _layout.hidden.add(key);
    });
    _save();
  }

  @override
  Widget build(BuildContext context) {
    final words = notebookScreenStrings;
    final theme = Theme.of(context);
    final byKey = {
      for (final template in widget.templates) template.key: template,
    };
    return SafeArea(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsetsDirectional.all(NexSpacing.md),
            child: NexShelfHeading(
              icon: Icons.drag_indicator,
              title: widget.title,
              note: words(context, 'arrangeNote'),
            ),
          ),
          Flexible(
            child: ReorderableListView(
              key: const ValueKey('notebook-arrange-list'),
              shrinkWrap: true,
              buildDefaultDragHandles: false,
              padding: const EdgeInsets.fromLTRB(
                NexSpacing.md,
                0,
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
                for (final (index, key) in _layout.order.indexed)
                  if (byKey[key] case final template?)
                    NexGroupedRow(
                      key: ValueKey('notebook-arrange-$key'),
                      index: index,
                      count: _layout.order.length,
                      child: Padding(
                        padding: const EdgeInsetsDirectional.only(
                          start: NexSpacing.md,
                          top: NexSpacing.xs,
                          bottom: NexSpacing.xs,
                        ),
                        child: Row(
                          children: [
                            Opacity(
                              opacity: _layout.hidden.contains(key) ? 0.5 : 1,
                              child: NexIconTile(
                                template.icon,
                                color: widget.hue.of(theme.brightness),
                              ),
                            ),
                            const SizedBox(width: NexSpacing.md),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    template.label.inContext(context),
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                    style: theme.textTheme.bodyLarge?.copyWith(
                                      color: _layout.hidden.contains(key)
                                          ? theme.colorScheme.onSurfaceVariant
                                          : null,
                                    ),
                                  ),
                                  if (_layout.hidden.contains(key))
                                    Text(
                                      words(context, 'hidden'),
                                      style: theme.textTheme.bodySmall
                                          ?.copyWith(
                                            color: theme
                                                .colorScheme
                                                .onSurfaceVariant,
                                          ),
                                    ),
                                ],
                              ),
                            ),
                            // On means it shows on the landing page: the
                            // state is what the control looks like, not a
                            // verb to decode.
                            Semantics(
                              label: words(context, 'showOnPage'),
                              child: Switch(
                                key: ValueKey('notebook-arrange-hide-$key'),
                                value: !_layout.hidden.contains(key),
                                onChanged: (_) => _toggleHidden(key),
                              ),
                            ),
                            ReorderableDragStartListener(
                              key: ValueKey('notebook-arrange-drag-$key'),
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
        ],
      ),
    );
  }
}
