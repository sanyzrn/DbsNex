part of '../timeline_screen.dart';

extension _HomeFolders on TimelineScreenState {
  Widget _searchFolderMenu(Note note, Widget card) {
    if (note.isSetAside() || NexDesktopScope.isDesktop(context)) return card;
    return NoteContextMenu(
      cardInsets: nexCardInsetsFor(context),
      entriesBuilder: (ctx, width) => [
        for (final action in _holdEntries(note, ctx, width))
          if (action.action != NexHoldAction.select &&
              action.action != NexHoldAction.expand)
            action,
      ],
      child: card,
    );
  }

  Widget _folderSliver() {
    final folders = _model.folders.folders;
    final grid = widget.preferences.timelineGrid;
    final metrics = NexGridMetrics.of(context);
    final indices = {for (final (i, f) in folders.indexed) 'folder-${f.id}': i};
    int? lookup(Key key) => key is ValueKey<String> ? indices[key.value] : null;
    Widget item(BuildContext ctx, int i) {
      final folder = folders[i];
      return _FolderCard(
        key: ValueKey('folder-${folder.id}'),
        folder: folder,
        grid: grid,
        onTap: _selecting ? null : () => unawaited(_openFolder(folder)),
      );
    }

    if (!grid) {
      return SliverList.builder(
        itemCount: folders.length,
        findChildIndexCallback: lookup,
        itemBuilder: item,
      );
    }
    return SliverPadding(
      padding: const EdgeInsets.symmetric(
        horizontal: NexSpacing.md,
        vertical: NexSpacing.sm,
      ),
      sliver: SliverGrid.builder(
        gridDelegate: NexGridColumnsDelegate(
          metrics: metrics,
          mainAxisExtent: metrics.heightFor(context),
        ),
        itemCount: folders.length,
        findChildIndexCallback: lookup,
        itemBuilder: item,
      ),
    );
  }

  Future<void> _openFolder(HomeFolder folder, {String? spotlight}) async {
    final undo = await nexShowSheet<FolderChange>(
      context: context,
      builder: (_) =>
          _FolderPanel(screen: this, initial: folder, spotlight: spotlight),
    );
    if (!mounted || undo == null) return;
    final services = widget.services;
    final l = AppLocalizations.of(context);
    nexShowBanner(
      context,
      message: undo.deleted.isEmpty
          ? nexLabel(context, 'Folder deleted', 'پوشه حذف شد')
          : l.groupDeleted(undo.deleted.length),
      actionLabel: l.undo,
      onAction: () async {
        final result = await saveHomeFolder(context, services, undo);
        if (mounted &&
            result != null &&
            result.deleted.length != undo.deleted.length) {
          nexShowBanner(
            context,
            message: l.plannerUndoUnavailable,
            kind: NexBannerKind.failed,
          );
        }
      },
    );
  }
}

String _folderCount(BuildContext context, int count) {
  final fa = Localizations.localeOf(context).languageCode == 'fa';
  final n = nexDigits('$count', persian: fa);
  return fa
      ? '$n مورد'
      : count == 1
      ? '1 item'
      : '$n items';
}

class _FolderCard extends StatelessWidget {
  const _FolderCard({
    super.key,
    required this.folder,
    required this.grid,
    required this.onTap,
  });
  final HomeFolder folder;
  final bool grid;
  final VoidCallback? onTap;
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context), colors = theme.colorScheme;
    final radius = NexCardAppearance.of(context)
        .radiusFor(grid ? NexRadius.xl : NexRadius.lg);
    final size = NexGridMetrics.of(context);
    final label = _folderCount(context, folder.visible.length);
    final art = folder.cover == null
        ? _FolderMiniatures(folder.preview)
        : NexCardCoverFace(cover: folder.cover!, radius: NexRadius.md);
    final title = Text(
      folder.name,
      maxLines: grid ? 2 : 1,
      overflow: TextOverflow.ellipsis,
      textDirection: nexDirectionOf(folder.name),
      style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700),
    );
    final caption = Row(
      children: [
        Icon(
          folder.pinned ? Icons.push_pin_rounded : Icons.folder_rounded,
          size: 16,
          color: colors.primary,
        ),
        const SizedBox(width: NexSpacing.xs),
        Flexible(
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              label,
              style: theme.textTheme.labelSmall?.copyWith(
                color: colors.onSurfaceVariant,
              ),
            ),
          ),
        ),
      ],
    );
    final content = grid
        ? Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Center(child: AspectRatio(aspectRatio: 1, child: art)),
              ),
              const SizedBox(height: NexSpacing.sm),
              title,
              caption,
            ],
          )
        : Row(
            children: [
              SizedBox.square(
                dimension: NexCardDensity.of(context).leading,
                child: art,
              ),
              const SizedBox(width: NexSpacing.md),
              Expanded(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Flexible(child: title),
                    Flexible(child: caption),
                  ],
                ),
              ),
              const Icon(Icons.chevron_right_rounded),
            ],
          );
    return Padding(
      padding: grid ? EdgeInsets.zero : nexCardInsetsFor(context),
      child: SizedBox(
        height: grid ? null : nexCardHeightFor(context, timelinePreview: true),
        child: Semantics(
          button: true,
          label: '${folder.name}, $label',
          onTap: onTap,
          excludeSemantics: true,
          child: Material(
            color: colors.surfaceContainerLow,
            borderRadius: BorderRadius.circular(radius),
            child: InkWell(
              onTap: onTap,
              borderRadius: BorderRadius.circular(radius),
              child: Padding(
                padding: grid
                    ? EdgeInsets.all(size.padding)
                    : const EdgeInsets.symmetric(horizontal: NexSpacing.md),
                child: content,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _FolderMiniatures extends StatelessWidget {
  const _FolderMiniatures(this.samples);
  final List<FolderPreview> samples;
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context), scheme = theme.colorScheme;
    Widget tile(int i) {
      final item = i < samples.length ? samples[i] : null;
      final icon = switch (item?.type) {
        NoteType.photo => Icons.photo_outlined,
        NoteType.file => Icons.description_outlined,
        NoteType.link => Icons.link,
        NoteType.video => Icons.play_arrow_rounded,
        NoteType.checklist => Icons.checklist,
        NoteType.voice => Icons.graphic_eq,
        _ => Icons.notes_rounded,
      };
      return Expanded(
        child: Padding(
          padding: const EdgeInsets.all(NexSpacing.xs / 2),
          child: DecoratedBox(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(NexRadius.sm),
              color: scheme.surface.withValues(alpha: item == null ? .32 : 1),
            ),
            child: item == null
                ? null
                : Center(
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: item.emoji != null
                          ? Text(item.emoji!)
                          : item.type == NoteType.text && item.label.isNotEmpty
                          ? SizedBox(
                              width: 44,
                              child: Text(
                                item.label,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: theme.textTheme.labelSmall,
                                textAlign: TextAlign.center,
                                textDirection: nexDirectionOf(item.label),
                              ),
                            )
                          : Icon(icon, color: scheme.primary),
                    ),
                  ),
          ),
        ),
      );
    }

    return DecoratedBox(
      decoration: BoxDecoration(
        color: scheme.primaryContainer.withValues(alpha: .62),
        borderRadius: BorderRadius.circular(NexRadius.md),
      ),
      child: Padding(
        padding: const EdgeInsets.all(NexSpacing.xs),
        child: samples.isEmpty
            ? Icon(Icons.folder_open_rounded, color: scheme.primary)
            : Column(
                children: [
                  for (final i in [0, 2])
                    Expanded(
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [tile(i), tile(i + 1)],
                      ),
                    ),
                ],
              ),
      ),
    );
  }
}

enum _FolderOption { pin, rename, cover, sort, delete }

class _FolderPanel extends StatefulWidget {
  const _FolderPanel({
    required this.screen,
    required this.initial,
    this.spotlight,
  });
  final TimelineScreenState screen;
  final HomeFolder initial;
  final String? spotlight;
  @override
  State<_FolderPanel> createState() => _FolderPanelState();
}

class _FolderPanelState extends State<_FolderPanel> {
  late final services = widget.screen.widget.services;
  late HomeFolder folder = widget.initial;
  late final StreamSubscription<List<Note>> sub;
  final selected = <String>{};
  bool highlighted = true;
  List<Note>? notes;
  int generation = 0;
  bool failed = false, busy = false;
  @override
  void initState() {
    super.initState();
    services.ringing.addListener(_ringingChanged);
    sub = services.libraryRefreshes.listen((_) {
      if (!busy) unawaited(_load());
    });
    unawaited(_load());
  }

  void _ringingChanged() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    services.ringing.removeListener(_ringingChanged);
    unawaited(sub.cancel());
    super.dispose();
  }

  Future<void> _load() async {
    final stamp = ++generation;
    try {
      final current = services.homeFolders.find(folder.id);
      if (current == null) {
        if (mounted && ModalRoute.of(context)?.isCurrent == true) {
          Navigator.pop(context);
        }
        return;
      }
      final rows = await services.worker.folderContents(folder.id);
      if (stamp != generation || !mounted) return;
      if (current.byType) {
        rows.sort((a, b) {
          final kind = a.type.index.compareTo(b.type.index);
          return kind == 0 ? b.updatedAt.compareTo(a.updatedAt) : kind;
        });
      }
      // A notification opens this instance with the target at the top.
      // Keep the saved sort and the order of every other member intact.
      if (widget.spotlight case final target?) {
        final i = rows.indexWhere((n) => n.id == target);
        if (i > 0) rows.insert(0, rows.removeAt(i));
      }
      setState(() {
        folder = current;
        selected.retainAll(current.visible);
        notes = rows;
        failed = false;
      });
    } catch (_) {
      if (mounted && stamp == generation) setState(() => failed = true);
    }
  }

  void _select(Note note) => setState(() {
    if (!selected.add(note.id)) selected.remove(note.id);
  });
  Future<void> _remove() async {
    if (busy) return;
    busy = true;
    final ok = await removeFromHomeFolder(
      context,
      services,
      folder.id,
      selected.toList(),
    );
    busy = false;
    if (!mounted) return;
    if (ok) selected.clear();
    await _load();
  }

  Future<void> _option(_FolderOption option) async {
    if (busy) return;
    final before = folder;
    HomeFolder next;
    switch (option) {
      case _FolderOption.pin:
        next = before.edit(pinned: !before.pinned);
      case _FolderOption.rename:
        final name = await askHomeFolderName(context, initial: before.name);
        if (name == null || name == before.name) return;
        next = before.edit(name: name);
      case _FolderOption.cover:
        final choice = await showNoteCardCover(context, before.cover);
        if (choice == null) return;
        next = before.edit(
          cover: choice.cover,
          clearCover: choice.cover == null,
        );
      case _FolderOption.sort:
        next = before.edit(byType: !before.byType);
      case _FolderOption.delete:
        return _delete(before);
    }
    if (!mounted) return;
    busy = true;
    await saveHomeFolder(
      context,
      services,
      FolderChange(FolderAction.update, next),
    );
    busy = false;
    if (mounted) await _load();
  }

  Future<void> _delete(HomeFolder before) async {
    final count = _folderCount(context, before.members.length);
    final l = AppLocalizations.of(context);
    final choice = await nexShowSheet<FolderAction>(
      context: context,
      builder: (ctx) => SingleChildScrollView(
        padding: const EdgeInsets.all(NexSpacing.md),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.folder_off_outlined),
              title: Text(nexLabel(ctx, 'Delete folder only', 'فقط حذف پوشه')),
              subtitle: Text(
                nexLabel(
                  ctx,
                  'Keep all items and their pins.',
                  'همهٔ موارد و سنجاق‌هایشان حفظ می‌شوند.',
                ),
              ),
              onTap: () => Navigator.pop(ctx, FolderAction.dissolve),
            ),
            if (before.members.isNotEmpty)
              ListTile(
                leading: Icon(
                  Icons.delete_outline,
                  color: Theme.of(ctx).colorScheme.error,
                ),
                title: Text(
                  nexLabel(
                    ctx,
                    'Delete folder and items',
                    'حذف پوشه و محتویات',
                  ),
                ),
                subtitle: Text(
                  nexLabel(
                    ctx,
                    'Move $count to Trash, including archived items.',
                    'انتقال $count به سطل زباله، شامل موارد بایگانی‌شده.',
                  ),
                ),
                onTap: () => Navigator.pop(ctx, FolderAction.trash),
              ),
          ],
        ),
      ),
    );
    if (!mounted || choice == null) return;
    if (choice == FolderAction.trash) {
      final ok = await nexShowDialog<bool>(
        context: context,
        builder: (ctx) => NexAlertDialog(
          title: Text(before.name),
          content: NexDialogBody(
            child: Text(
              nexLabel(
                ctx,
                'Delete this folder and move $count to Trash?',
                'این پوشه حذف و $count به سطل زباله منتقل شود؟',
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: Text(l.cancel),
            ),
            TextButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: Text(
                l.delete,
                style: TextStyle(color: Theme.of(ctx).colorScheme.error),
              ),
            ),
          ],
        ),
      );
      if (!mounted || ok != true) return;
    }
    busy = true;
    final receipt = await saveHomeFolder(
      context,
      services,
      FolderChange(choice, before),
    );
    busy = false;
    if (!mounted) return;
    if (receipt != null) {
      Navigator.pop(context, receipt);
    } else {
      await _load();
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final items = notes ?? const <Note>[];
    final moreKinds =
        items.isNotEmpty && items.any((n) => n.type != items.first.type);
    final picking = selected.isNotEmpty;
    final grid = services.preferences.timelineGrid;
    final metrics = NexGridMetrics.of(context);
    final strings = nexCardStrings(
      context,
      solarCalendar: services.preferences.solarCalendar,
    );
    final indices = {for (final (i, n) in items.indexed) n.id: i};
    int? lookup(Key key) => key is ValueKey<String> ? indices[key.value] : null;
    Widget member(BuildContext ctx, int i) {
      final note = items[i];
      void pick() => _select(note);
      void open() {
        if (picking) {
          pick();
          return;
        }
        unawaited(services.answerRinging(note.id));
        unawaited(widget.screen._openNote(note, folderId: folder.id));
      }

      final active = picking ? selected.contains(note.id) : null;
      final ringing = services.ringing.value.contains(note.id);
      final card = grid
          ? NexNoteGridCard(
              note: note,
              strings: strings,
              onTap: open,
              onLeadingTap: pick,
              selected: active,
              ringing: ringing,
              photos: widget.screen._tilePhotos,
              onToggleItem: picking
                  ? null
                  : (index) =>
                        unawaited(services.toggleChecklistItem(note.id, index)),
            )
          : NoteCard(
              note: note,
              strings: strings,
              onTap: open,
              onLeadingTap: pick,
              selected: active,
              ringing: ringing,
              timelinePreview: true,
            );
      return NoteContextMenu(
        key: ValueKey(note.id),
        emoji: note.emoji,
        cardInsets: grid ? EdgeInsets.zero : nexCardInsetsFor(context),
        onEmoji: (emoji) => unawaited(services.setNoteEmoji(note.id, emoji)),
        onHold: picking ? pick : null,
        entriesBuilder: (menu, width) => widget.screen._holdEntries(
          note,
          menu,
          width,
          folderId: folder.id,
          select: pick,
        ),
        child: picking
            ? GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: pick,
                child: IgnorePointer(child: card),
              )
            : widget.spotlight != note.id
            ? card
            : NoteSpotlight(
                active: highlighted,
                onDone: () {
                  if (mounted) setState(() => highlighted = false);
                },
                insets: grid ? EdgeInsets.zero : nexCardInsetsFor(context),
                radius: grid ? NexRadius.xl : NexRadius.lg,
                child: card,
              ),
      );
    }

    return PopScope(
      canPop: !picking && !busy,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && picking) setState(selected.clear);
      },
      child: SizedBox(
        key: const ValueKey('folder-panel'),
        height: MediaQuery.sizeOf(context).height * .76,
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.all(NexSpacing.md),
              child: Row(
                children: [
                  Icon(
                    picking ? Icons.check_circle_outline : Icons.folder_rounded,
                    color: theme.colorScheme.primary,
                  ),
                  const SizedBox(width: NexSpacing.sm),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          folder.name,
                          style: theme.textTheme.titleLarge,
                          textDirection: nexDirectionOf(folder.name),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        Text(
                          _folderCount(
                            context,
                            picking ? selected.length : folder.visible.length,
                          ),
                          style: theme.textTheme.labelMedium,
                        ),
                      ],
                    ),
                  ),
                  if (picking) ...[
                    IconButton(
                      tooltip: folderRemoveLabel(context),
                      onPressed: _remove,
                      icon: const Icon(Icons.drive_file_move_outline),
                    ),
                    IconButton(
                      tooltip: l.cancel,
                      onPressed: () => setState(selected.clear),
                      icon: const Icon(Icons.close),
                    ),
                  ] else
                    NexPopupMenuButton<_FolderOption>(
                      tooltip: l.moreActions,
                      icon: const Icon(Icons.more_horiz),
                      onSelected: _option,
                      itemBuilder: (ctx) => [
                        nexMenuItem(
                          value: _FolderOption.pin,
                          icon: folder.pinned
                              ? Icons.push_pin
                              : Icons.push_pin_outlined,
                          label: folder.pinned ? l.unpin : l.pin,
                        ),
                        nexMenuItem(
                          value: _FolderOption.rename,
                          icon: Icons.edit_outlined,
                          label: l.rename,
                        ),
                        nexMenuItem(
                          value: _FolderOption.cover,
                          icon: Icons.palette_outlined,
                          label: l.noteCardCover,
                        ),
                        nexMenuItem(
                          value: _FolderOption.sort,
                          enabled: moreKinds,
                          icon: Icons.sort,
                          label: folder.byType
                              ? nexLabel(
                                  ctx,
                                  'Sort by time',
                                  'مرتب‌سازی بر اساس زمان',
                                )
                              : nexLabel(
                                  ctx,
                                  'Sort by type',
                                  'مرتب‌سازی بر اساس نوع',
                                ),
                        ),
                        nexMenuItem(
                          value: _FolderOption.delete,
                          destructive: true,
                          icon: Icons.delete_outline,
                          label: l.delete,
                        ),
                      ],
                    ),
                ],
              ),
            ),
            Expanded(
              child: failed
                  ? Center(
                      child: TextButton(onPressed: _load, child: Text(l.retry)),
                    )
                  : notes == null
                  ? const Center(child: CircularProgressIndicator())
                  : items.isEmpty
                  ? Center(
                      child: Text(
                        nexLabel(
                          context,
                          'This folder is empty',
                          'پوشه خالی است',
                        ),
                        style: theme.textTheme.bodyMedium,
                      ),
                    )
                  : grid
                  ? GridView.builder(
                      padding: const EdgeInsets.all(NexSpacing.md),
                      gridDelegate: NexGridColumnsDelegate(
                        metrics: metrics,
                        mainAxisExtent: metrics.heightFor(context),
                      ),
                      itemCount: items.length,
                      findChildIndexCallback: lookup,
                      itemBuilder: member,
                    )
                  : ListView.builder(
                      itemCount: items.length,
                      findChildIndexCallback: lookup,
                      itemBuilder: member,
                    ),
            ),
          ],
        ),
      ),
    );
  }
}
