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

  Future<void> _openFolder(HomeFolder folder, {String? spotlight}) async {
    // A second tap can arrive before the first route builds its GlobalKey.
    if (_openingFolder || _folderPanel.currentState != null) return;
    _openingFolder = true;
    try {
      final prefs = widget.preferences;
      final undo = await nexShowNoteDepthSheet<FolderChange>(
        context: context,
        source: _noteDepth.currentState,
        onRoute: (route) => _homeFolderRoute = route,
        customAccent:
            prefs.accentSeed != null || prefs.effectiveThemePreset != 'classic',
        builder: (_) => _FolderPanel(
          key: _folderPanel,
          screen: this,
          initial: folder,
          spotlight: spotlight,
        ),
      );
      if (!mounted || undo == null) return;
      _folderUndo(undo);
    } finally {
      _openingFolder = false;
      _homeFolderRoute = null;
      if (mounted) _nestedFolderScrim.value = null;
    }
  }

  void _folderUndo(FolderChange undo) {
    final services = widget.services;
    final l = AppLocalizations.of(context);
    nexShowBanner(
      context,
      message: undo.deleted.isEmpty
          ? AppLocalizations.of(context).homeFolderDeleted
          : l.groupDeleted(undo.deleted.length),
      actionLabel: l.undo,
      onAction: () async {
        final result = await saveHomeFolder(context, services, undo);
        if (mounted && result != null && result.skipped > 0) {
          nexShowBanner(
            context,
            message: AppLocalizations.of(context).homeFolderChanged(
              nexDigits(
                "${result.skipped}",
                persian: l.localeName.startsWith("fa"),
              ),
            ),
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
  final l = AppLocalizations.of(context);
  return count == 1 ? l.homeFolderItem : l.homeFolderItems(n);
}

enum _FolderOption { pin, rename, cover, sort, delete }

class _FolderPanel extends StatefulWidget {
  const _FolderPanel({
    super.key,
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
  static const _page = 48;
  bool loading = false, missing = false;
  final swipe = NexSwipeController();
  final scroll = ScrollController();
  void _next() {
    if (!busy &&
        !failed &&
        !loading &&
        scroll.hasClients &&
        scroll.position.extentAfter < 350 &&
        notes != null &&
        notes!.length < folder.visible.length) {
      unawaited(_load(append: true));
    }
  }

  void _closeStale() {
    if (!mounted || !missing) return;
    if (ModalRoute.of(context)?.isCurrent == true) Navigator.pop(context);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (missing) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _closeStale());
    }
  }

  List<Note>? notes;
  NexGridRowSizing? _rowSizing;
  NexGridRows? _rows;
  int generation = 0;
  bool failed = false, busy = false;
  @override
  void initState() {
    super.initState();
    scroll.addListener(_next);
    services.preferences.addListener(_ringingChanged);
    services.ringing.addListener(_ringingChanged);
    sub = services.libraryRefreshes.listen((_) {
      final current = services.homeFolders.find(folder.id);
      if (!busy &&
          (current == null ||
              current.revision != folder.revision ||
              current.contentVersion != folder.contentVersion ||
              current.members.length != folder.members.length ||
              current.scheduled != folder.scheduled ||
              current.archived != folder.archived)) {
        unawaited(_load());
      }
    });
    unawaited(_load());
  }

  void _ringingChanged() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    services.preferences.removeListener(_ringingChanged);
    scroll.dispose();
    swipe.dispose();
    services.ringing.removeListener(_ringingChanged);
    unawaited(sub.cancel());
    super.dispose();
  }

  Future<void> _load({bool append = false}) async {
    final stamp = ++generation;
    loading = true;
    try {
      final current = services.homeFolders.find(folder.id);
      if (current == null) {
        if (!mounted) return;
        setState(() => missing = true);
        _closeStale();
        return;
      }
      final offset = append ? (notes?.length ?? 0) : 0;
      final rows = await services.worker.folderContents(
        folder.id,
        limit: append ? _page : math.max(_page, notes?.length ?? 0),
        offset: offset,
        byType: current.byType,
        first: widget.spotlight,
      );
      if (stamp != generation || !mounted) return;
      setState(() {
        folder = current;
        selected.retainAll(current.visible);
        notes = append ? [...?notes, ...rows] : rows;
        _rows = null;
        failed = false;
      });
    } catch (_) {
      if (mounted && stamp == generation) setState(() => failed = true);
    } finally {
      if (stamp == generation) loading = false;
    }
  }

  void _select(Note note) {
    if (swipe.openCard != null) {
      swipe.closeAll();
      return;
    }
    if (services.preferences.haptics) HapticFeedback.selectionClick();
    setState(() {
      if (!selected.add(note.id)) selected.remove(note.id);
    });
  }

  Future<void> _remove() async {
    if (busy) return;
    setState(() => busy = true);
    final ok = await removeFromHomeFolder(
      context,
      services,
      folder.id,
      selected.toList(),
    );
    if (!mounted) return;
    setState(() => busy = false);
    if (ok) selected.clear();
    await _load();
  }

  Future<void> _option(_FolderOption option) async {
    if (busy) return;
    setState(() => busy = true);
    try {
      if (option == _FolderOption.delete) {
        final receipt = await _deleteFolders(context, services, [folder]);
        if (!mounted) return;
        if (receipt != null) {
          Navigator.pop(context, receipt);
          return;
        }
      } else {
        await _editFolder(context, services, folder, option);
      }
      if (mounted) await _load();
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final items = notes ?? const <Note>[];
    final moreKinds = folder.kinds > 1;
    final picking = selected.isNotEmpty;
    final fa = Localizations.localeOf(context).languageCode == 'fa';
    final media = MediaQuery.of(context);
    final maxHeight = media.size.height * .80;
    final shown = folder.visible.length;
    final count = picking
        ? l.homeFolderSelected(
            nexDigits('${selected.length}', persian: fa),
            nexDigits('$shown', persian: fa),
          )
        : _folderCount(context, shown);
    if (missing) {
      ModalRoute.isCurrentOf(context);
      return const SizedBox.shrink();
    }
    final grid = services.preferences.timelineGrid;
    final metrics = NexGridMetrics.of(context);
    final columns = metrics.columnsFor(media.size.width - 2 * NexSpacing.md);
    final estimated = shown == 0
        ? 100.0
        : grid
        ? (shown / columns).ceil() *
                  (metrics.heightFor(context) + NexSpacing.sm) +
              NexSpacing.lg
        : shown *
              (NexCardDensity.of(context) == NexCardDensity.readable
                  ? metrics.heightFor(context)
                  : nexCardHeightFor(context, timelinePreview: true) +
                        nexCardInsetsFor(context).vertical +
                        NexSpacing.sm);
    final height = math.min(
      maxHeight,
      estimated + NexSpacing.xl + media.textScaler.scale(58) + NexSpacing.md,
    );
    final strings = nexCardStrings(
      context,
      solarCalendar: services.preferences.solarCalendar,
    );
    final adaptive = grid && metrics.hasAdaptiveRows;
    if (adaptive && items.isNotEmpty) {
      final sizing = NexGridRowSizing.of(
        context,
        strings,
        previous: _rowSizing,
      );
      if (_rows == null || !_rows!.matches(sizing)) {
        _rowSizing = sizing;
        _rows = NexGridRows(items, sizing);
      }
    }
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
        if (swipe.openCard != null) {
          swipe.closeAll();
          return;
        }
        unawaited(services.answerRinging(note.id));
        unawaited(widget.screen._openNote(note, folderId: folder.id));
      }

      final active = picking ? selected.contains(note.id) : null;
      final ringing = services.ringing.value.contains(note.id);
      final outline = widget.screen._viewedOutline(
        note,
        NexCardAppearance.of(ctx).radiusFor(
          grid || widget.screen._usesWideListTile(note)
              ? NexRadius.xl
              : NexRadius.lg,
        ),
        folderSelected: active,
      );
      final card = grid
          ? NexNoteGridCard(
              note: note,
              strings: strings,
              onTap: open,
              onLeadingTap: pick,
              cardOutline: outline,
              selected: active,
              ringing: ringing,
              photos: widget.screen._tilePhotos,
              onToggleItem: picking
                  ? null
                  : (index) =>
                        unawaited(services.toggleChecklistItem(note.id, index)),
            )
          : widget.screen._listCard(
              note,
              strings,
              folderOpen: open,
              cardOutline: outline,
              folderPick: pick,
              folderSelected: active,
            );
      final menu = NoteContextMenu(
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
            ? _PickedCardBounds(
                selected: active == true,
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: pick,
                  child: IgnorePointer(child: card),
                ),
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
      return KeyedSubtree(
        key: ValueKey(note.id),
        child: grid
            ? menu
            : SwipeableNoteCard(
                controller: swipe,
                haptics: services.preferences.haptics,
                resolveAction: ({required bool isLeading}) => picking
                    ? null
                    : nexSwipeSpec(
                        l,
                        isLeading
                            ? services.preferences.leadingAction
                            : services.preferences.trailingAction,
                        pinned: note.pinnedAt != null,
                      ),
                onAction: (a) => unawaited(widget.screen._runSwipe(a, note)),
                child: menu,
              ),
      );
    }

    return PopScope(
      canPop: !picking && !busy,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && picking) setState(selected.clear);
      },
      child: AbsorbPointer(
        absorbing: busy,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTapUp: picking
              ? (details) {
                  if (!widget.screen._nearSelectedCard(details)) {
                    setState(selected.clear);
                  }
                }
              : null,
          child: AnimatedContainer(
            duration: NexMotion.of(context, NexMotion.fast),
            curve: NexMotion.moveCurve,
            key: const ValueKey('folder-panel'),
            height: height,
            child: Column(
              children: [
                Padding(
                  padding: const EdgeInsets.all(NexSpacing.md),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Tooltip(
                              message: folder.name,
                              child: Text(
                                folder.name,
                                style: theme.textTheme.titleLarge,
                                textDirection: nexDirectionOf(folder.name),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                            FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Text(
                                count,
                                style: theme.textTheme.labelMedium,
                              ),
                            ),
                          ],
                        ),
                      ),
                      if (picking) ...[
                        NexPopupMenuButton<String>(
                          tooltip: l.moreActions,
                          icon: const Icon(Icons.more_horiz),
                          itemBuilder: (_) => [
                            nexMenuItem(
                              value: 'tag',
                              icon: Icons.label_outline,
                              label: l.addTag,
                            ),
                            nexMenuItem(
                              value: 'thread',
                              icon: Icons.timeline_outlined,
                              label: l.threads,
                            ),
                            nexMenuItem(
                              value: 'archive',
                              icon: Icons.archive_outlined,
                              label: l.setAside,
                            ),
                            if (nexCanShare)
                              nexMenuItem(
                                value: 'share',
                                icon: Icons.ios_share,
                                label: l.share,
                              ),
                            nexMenuItem(
                              value: 'copy',
                              icon: Icons.copy_outlined,
                              label: l.copy,
                            ),
                            nexMenuItem(
                              value: 'delete',
                              icon: Icons.delete_outline,
                              label: l.delete,
                              destructive: true,
                            ),
                          ],
                          onSelected: (action) async {
                            final screen = widget.screen;
                            final targets = items
                                .where((n) => selected.contains(n.id))
                                .toList();
                            if (targets.isEmpty || busy) return;
                            void finish() {
                              if (!mounted) return;
                              setState(
                                () => selected.removeAll(
                                  targets.map((n) => n.id),
                                ),
                              );
                            }

                            setState(() => busy = true);
                            try {
                              await switch (action) {
                                'tag' => screen._tagSelected(targets, finish),
                                'thread' => screen._threadSelected(targets),
                                'archive' => screen._setAsideSelected(targets),
                                'share' => screen._shareSelected(
                                  targets,
                                  finish,
                                ),
                                'copy' => screen._copySelected(targets, finish),
                                'delete' => screen._deleteSelected(targets),
                                _ => Future<void>.value(),
                              };
                            } finally {
                              if (mounted) {
                                setState(() => busy = false);
                                await _load();
                              }
                            }
                          },
                        ),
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
                              enabled: folder.byType || moreKinds,
                              icon: Icons.sort,
                              label: folder.byType
                                  ? AppLocalizations.of(ctx).homeFolderTime
                                  : AppLocalizations.of(ctx).homeFolderType,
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
                          child: TextButton(
                            onPressed: _load,
                            child: Text(l.retry),
                          ),
                        )
                      : notes == null
                      ? const NexCardSkeleton()
                      : items.isEmpty
                      ? Center(
                          child: Text(
                            AppLocalizations.of(context).homeFolderEmpty,
                            style: theme.textTheme.bodyMedium,
                          ),
                        )
                      : grid
                      ? GridView.builder(
                          controller: scroll,
                          padding: const EdgeInsets.all(NexSpacing.md),
                          gridDelegate: NexGridColumnsDelegate(
                            metrics: metrics,
                            mainAxisExtent: metrics.heightFor(context),
                            rows: adaptive ? _rows : null,
                          ),
                          itemCount: items.length,
                          findChildIndexCallback: lookup,
                          itemBuilder: member,
                        )
                      : ListView.builder(
                          controller: scroll,
                          itemCount: items.length,
                          findChildIndexCallback: lookup,
                          itemBuilder: member,
                        ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
