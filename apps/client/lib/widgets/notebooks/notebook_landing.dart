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

  Future<(Map<String, int>, int, _NotebookLayout)>? _data;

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

  Future<(Map<String, int>, int, _NotebookLayout)> _load() async {
    final pages = await widget.store.list('page');
    final clients = widget.sharedClients
        ? await widget.store.list('client')
        : const <ModuleRecord>[];
    final layout = _NotebookLayout.of(
      await widget.store.get(_layoutKind, _layoutId),
      widget.templates,
    );
    final counts = <String, int>{};
    for (final page in pages) {
      final template = page.body['template'];
      if (template is String) counts[template] = (counts[template] ?? 0) + 1;
    }
    return (counts, clients.length, layout);
  }

  Future<void> _openArrange() async {
    final words = notebookScreenStrings;
    await nexShowSheet<void>(
      context: context,
      builder: (context) => _NotebookArrangeSheet(
        store: widget.store,
        templates: widget.templates,
        title: words(context, 'arrange'),
      ),
    );
    if (mounted) _reload();
  }

  /// The counts follow the person back: a visit saved or customers imported
  /// while away is what the landing shows on return, through the same reload
  /// the arrange sheet uses. The arrangement itself is a record of the
  /// module, so reading it back keeps the landing exactly as it was left.
  Future<void> _openPages(NotebookTemplate template) async {
    await _notebookPush<void>(
      context,
      _NotebookPages(
        template: template,
        store: widget.store,
        kind: widget.kind,
        sharedClients: widget.sharedClients,
      ),
    );
    if (mounted) _reload();
  }

  Future<void> _openClients() async {
    await _notebookPush<void>(
      context,
      _NotebookClients(store: widget.store, templates: widget.templates),
    );
    if (mounted) _reload();
  }

  @override
  Widget build(BuildContext context) {
    final words = notebookScreenStrings;
    final byKey = {
      for (final template in widget.templates) template.key: template,
    };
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
          ? const Center(child: CircularProgressIndicator())
          : FutureBuilder<(Map<String, int>, int, _NotebookLayout)>(
              future: data,
              builder: (context, snapshot) {
                if (snapshot.hasError) {
                  return Center(
                    child: TextButton(
                      onPressed: _reload,
                      child: Text(words(context, 'loadError')),
                    ),
                  );
                }
                final loaded = snapshot.data;
                if (loaded == null) {
                  return const Center(child: CircularProgressIndicator());
                }
                final (counts, clients, layout) = loaded;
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
                            onTap: () => _openClients(),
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
                            subtitle: words(context, 'pagesCount', {
                              'count': counts[template.key] ?? 0,
                            }),
                            icon: template.icon,
                            hue: widget.hue,
                            onTap: () => _openPages(template),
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
  });

  final NexModuleStore store;
  final List<NotebookTemplate> templates;
  final String title;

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

  void _move(int index, int by) {
    setState(() {
      final to = (index + by).clamp(0, _layout.order.length - 1);
      _layout.order.insert(to, _layout.order.removeAt(index));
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
            child: ListView(
              shrinkWrap: true,
              padding: const EdgeInsetsDirectional.only(bottom: NexSpacing.md),
              children: [
                for (final (index, key) in _layout.order.indexed)
                  if (byKey[key] case final template?)
                    Padding(
                      padding: const EdgeInsetsDirectional.symmetric(
                        horizontal: NexSpacing.md,
                      ),
                      child: Row(
                        key: ValueKey('notebook-arrange-$key'),
                        children: [
                          Icon(
                            template.icon,
                            color: theme.colorScheme.onSurfaceVariant,
                          ),
                          const SizedBox(width: NexSpacing.sm),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(template.label.inContext(context)),
                                if (_layout.hidden.contains(key))
                                  Text(
                                    words(context, 'hidden'),
                                    style: theme.textTheme.bodySmall?.copyWith(
                                      color: theme.colorScheme.onSurfaceVariant,
                                    ),
                                  ),
                              ],
                            ),
                          ),
                          IconButton(
                            key: ValueKey('notebook-arrange-up-$key'),
                            tooltip: words(context, 'moveEarlier'),
                            onPressed: index == 0
                                ? null
                                : () => _move(index, -1),
                            icon: const Icon(Icons.arrow_upward),
                          ),
                          IconButton(
                            key: ValueKey('notebook-arrange-down-$key'),
                            tooltip: words(context, 'moveLater'),
                            onPressed: index == _layout.order.length - 1
                                ? null
                                : () => _move(index, 1),
                            icon: const Icon(Icons.arrow_downward),
                          ),
                          IconButton(
                            key: ValueKey('notebook-arrange-hide-$key'),
                            tooltip: words(
                              context,
                              _layout.hidden.contains(key) ? 'show' : 'hide',
                            ),
                            onPressed: () => _toggleHidden(key),
                            icon: Icon(
                              _layout.hidden.contains(key)
                                  ? Icons.visibility_outlined
                                  : Icons.visibility_off_outlined,
                            ),
                          ),
                        ],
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
