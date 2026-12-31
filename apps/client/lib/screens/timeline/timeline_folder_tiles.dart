part of '../timeline_screen.dart';

class _FolderCard extends StatelessWidget {
  const _FolderCard({
    super.key,
    required this.folder,
    required this.grid,
    required this.onTap,
    this.selected,
    this.ringing = false,
    this.onPick,
  });
  final HomeFolder folder;
  final bool grid;
  final VoidCallback? onTap, onPick;
  final bool? selected;
  final bool ringing;
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context), colors = theme.colorScheme;
    final appearance = NexCardAppearance.of(context);
    final radius = appearance.radiusFor(grid ? NexRadius.xl : NexRadius.lg);
    final metrics = NexGridMetrics.of(context);
    final density = NexCardDensity.of(context);
    final strings = nexCardStrings(context, solarCalendar: false);
    final label = _folderCount(context, folder.visible.length);
    final age = strings.relativeTime(
      nexRelativeTimeOf(folder.updatedAt ?? DateTime.now()),
    );
    final picked = selected == true;
    final wash = nexNoteWash(
      'folder',
      colors,
      picked: picked,
      appearance: appearance,
    );
    final edge = nexNoteCardEdge(
      colors,
      wash.tint,
      appearance,
      picked: picked,
      highContrast: MediaQuery.highContrastOf(context),
      ground: wash.from,
    );
    final mark = NexCardPickMark.folder(
      folderId: folder.id,
      size: grid ? metrics.disc : density.leading,
      selected: selected,
      ringing: ringing && selected == null,
      tint: wash.tint,
      label: strings.selectLabel,
      onTap: onPick,
    );
    Widget frame(Widget child) => Padding(
      padding: grid ? EdgeInsets.zero : nexCardInsetsFor(context),
      child: SizedBox(
        height: grid ? null : nexCardHeightFor(context, timelinePreview: true),
        child: Semantics(
          button: true,
          selected: selected,
          container: true,
          label: '${folder.name}, $label, $age',
          child: child,
        ),
      ),
    );

    if (folder.cover case final cover?) {
      final inset = grid ? metrics.padding : density.inset;
      final slot = inset + math.max(40.0, mark.size) + NexSpacing.xs;
      return frame(
        Stack(
          fit: StackFit.expand,
          children: [
            NexCardCoverFace(
              cover: cover,
              radius: radius,
              selected: selected,
              onTap: onTap,
              contentPadding: EdgeInsetsDirectional.only(
                start: grid ? NexSpacing.sm : slot,
                top: grid ? slot : NexSpacing.sm,
                end: NexSpacing.sm,
                bottom: NexSpacing.sm,
              ),
            ),
            PositionedDirectional(
              start: inset,
              top: grid ? inset : 0,
              bottom: grid ? null : 0,
              child: Center(child: mark),
            ),
          ],
        ),
      );
    }
    final art = IgnorePointer(child: FolderMiniatures(folder.preview));
    final titleStyle = theme.textTheme.titleSmall?.copyWith(
      fontWeight: FontWeight.w600,
      height: 1.25,
      color: wash.primaryInk,
    );
    Widget title(int lines) => Text(
      folder.name,
      maxLines: lines,
      overflow: TextOverflow.ellipsis,
      textDirection: nexDirectionOf(folder.name),
      style: titleStyle,
    );
    Widget caption(String text) => FittedBox(
      fit: BoxFit.scaleDown,
      alignment: AlignmentDirectional.centerStart,
      child: Text(
        text,
        style: theme.textTheme.labelSmall?.copyWith(color: wash.muted),
      ),
    );

    final content = grid
        ? LayoutBuilder(
            builder: (context, bounds) {
              // Share the mark's row with metadata. Leave two 20 dp rows
              // plus gutters for thumbnails, even in a short adaptive row.
              const header = 40.0;
              const preview = 56.0;
              final room =
                  bounds.maxHeight - header - 2 * NexSpacing.xs - preview;
              final line =
                  MediaQuery.textScalerOf(context)
                      .scale(titleStyle?.fontSize ?? 16) *
                  (titleStyle?.height ?? 1.25);
              final count = bounds.maxWidth < header + 48
                  ? nexDigits(
                      '${folder.visible.length}',
                      persian:
                          Localizations.localeOf(context).languageCode == 'fa',
                    )
                  : label;
              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SizedBox(
                    height: header,
                    child: Row(
                      children: [
                        mark,
                        const SizedBox(width: NexSpacing.xs),
                        Expanded(
                          child: metrics.showKind
                              ? Column(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Flexible(child: caption(count)),
                                    Flexible(child: caption(age)),
                                  ],
                                )
                              : caption(count),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: NexSpacing.xs),
                  Expanded(child: SizedBox.expand(child: art)),
                  const SizedBox(height: NexSpacing.xs),
                  title(room >= 2 * line.ceil() ? 2 : 1),
                ],
              );
            },
          )
        : Row(
            children: [
              mark,
              const SizedBox(width: NexSpacing.contentGap),
              Expanded(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Flexible(child: title(1)),
                    Flexible(child: caption(label)),
                    if (density == NexCardDensity.readable)
                      Flexible(child: caption(age)),
                  ],
                ),
              ),
              const SizedBox(width: NexSpacing.sm),
              SizedBox.square(dimension: density.leading, child: art),
            ],
          );
    return frame(
      Material(
        color: wash.from,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(radius),
          side: edge,
        ),
        clipBehavior: Clip.antiAlias,
        child: Ink(
          decoration: BoxDecoration(
            gradient: appearance.gradient
                ? LinearGradient(
                    begin: AlignmentDirectional.topStart,
                    end: AlignmentDirectional.bottomEnd,
                    colors: [wash.from, wash.to],
                  )
                : null,
          ),
          child: InkWell(
            onTap: onTap,
            child: Padding(
              padding: EdgeInsets.all(grid ? metrics.padding : density.inset),
              child: content,
            ),
          ),
        ),
      ),
    );
  }
}

extension _FolderTileActions on TimelineScreenState {
  List<HomeFolder> get _pickedFolders => [
    for (final id in _selected)
      if (id.startsWith('folder/')) ?_model.folders.find(id.substring(7)),
  ];

  Future<void> _deletePickedFolders() async {
    final result = await _deleteFolders(
      context,
      widget.services,
      _pickedFolders,
      loose: _selectedNotes.map((n) => n.id).toList(),
    );
    if (!mounted || result == null) return;
    _endSelection();
    _folderUndo(result);
  }

  Widget _folderTile(
    HomeFolder folder,
    _NoteGroup group, {
    required bool grid,
  }) {
    final id = 'folder/${folder.id}';
    final l = AppLocalizations.of(context);
    final prefs = widget.preferences;
    void pick() {
      if (prefs.haptics) HapticFeedback.selectionClick();
      _swipe.closeAll();
      _setDockAway(false);
      _rebuild(() {
        if (!_selected.add(id)) _selected.remove(id);
      });
    }

    void open() {
      if (_claimedByOverlay()) return;
      if (_selecting) {
        pick();
        return;
      }
      unawaited(_openFolder(folder));
    }

    Future<void> run(_FolderOption option) async {
      if (option == _FolderOption.delete) {
        final receipt = await _deleteFolders(context, widget.services, [
          folder,
        ]);
        if (mounted && receipt != null) _folderUndo(receipt);
      } else {
        await _editFolder(context, widget.services, folder, option);
      }
    }

    final ringing = widget.services.ringing.value;
    final card = _FolderCard(
      key: ValueKey('folder-${folder.id}'),
      folder: folder,
      grid: grid,
      onTap: open,
      onPick: pick,
      selected: _selecting ? _selected.contains(id) : null,
      ringing: ringing.isNotEmpty && folder.visible.any(ringing.contains),
    );
    final menu = NoteContextMenu(
      cardInsets: grid ? EdgeInsets.zero : nexCardInsetsFor(context),
      cardRadius: NexCardAppearance.of(context)
          .radiusFor(grid ? NexRadius.xl : NexRadius.lg),
      onHold: _selecting ? pick : null,
      entries: [
        NoteMenuEntry(NexHoldAction.select, pick),
        NoteMenuEntry(
          NexHoldAction.pin,
          () => unawaited(run(_FolderOption.pin)),
          label: folder.pinned ? l.unpin : l.pin,
          icon: folder.pinned ? Icons.push_pin : Icons.push_pin_outlined,
        ),
        NoteMenuEntry(
          NexHoldAction.edit,
          () => unawaited(run(_FolderOption.rename)),
          label: l.rename,
        ),
        NoteMenuEntry(
          NexHoldAction.cover,
          () => unawaited(run(_FolderOption.cover)),
        ),
        NoteMenuEntry(
          NexHoldAction.delete,
          () => unawaited(run(_FolderOption.delete)),
        ),
      ],
      child: _selecting
          ? _PickedCardBounds(selected: _selected.contains(id), child: card)
          : card,
    );
    // Guard taps on the face, leaving the exposed swipe action interactive.
    final face = NexTapGuarded(controller: _guard, child: menu);
    final tile = grid
        ? face
        : SwipeableNoteCard(
            haptics: prefs.haptics,
            controller: _swipe,
            resolveAction: ({required bool isLeading}) {
              if (_selecting) return null;
              final mode = isLeading
                  ? prefs.leadingAction
                  : prefs.trailingAction;
              if (mode != SwipeAction.pin && mode != SwipeAction.delete) {
                return null;
              }
              return nexSwipeSpec(l, mode, pinned: folder.pinned);
            },
            onAction: (a) => unawaited(
              run(
                a == NexSwipeAction.pin
                    ? _FolderOption.pin
                    : _FolderOption.delete,
              ),
            ),
            child: face,
          );
    return _DayMark(label: group.label, marks: _dayMarks, child: tile);
  }
}

Future<void> _editFolder(
  BuildContext context,
  NexServices services,
  HomeFolder f,
  _FolderOption option,
) async {
  HomeFolder next;
  switch (option) {
    case _FolderOption.rename:
      final name = await askHomeFolderName(context, initial: f.name);
      if (name == null || name == f.name) return;
      next = f.edit(name: name);
    case _FolderOption.pin:
      next = f.edit(pinned: !f.pinned);
    case _FolderOption.sort:
      next = f.edit(byType: !f.byType);
    case _FolderOption.cover:
      final choice = await showNoteCardCover(context, f.cover);
      if (choice == null) return;
      next = f.edit(cover: choice.cover, clearCover: choice.cover == null);
    case _FolderOption.delete:
      return;
  }
  if (context.mounted) {
    await saveHomeFolder(
      context,
      services,
      FolderChange(FolderAction.update, next),
    );
  }
}

Future<FolderChange?> _deleteFolders(
  BuildContext context,
  NexServices services,
  List<HomeFolder> folders, {
  List<String> loose = const [],
}) async {
  if (folders.isEmpty) return null;
  final l = AppLocalizations.of(context);
  final fa = Localizations.localeOf(context).languageCode == 'fa';
  String digit(int n) => nexDigits('$n', persian: fa);
  final single = folders.length == 1;
  final title = single
      ? folders.first.name
      : AppLocalizations.of(context).homeFolderMultiple(digit(folders.length));
  final total = folders.fold<int>(0, (n, f) => n + f.members.length);
  final archived = folders.fold<int>(0, (n, f) => n + f.archived);
  final scheduled = folders.fold<int>(0, (n, f) => n + f.scheduled);
  final count = _folderCount(context, total + loose.length);
  final detail = AppLocalizations.of(context)
      .homeFolderTrashSummary(count, digit(archived), digit(scheduled));
  final choice = await nexShowSheet<FolderAction>(
    context: context,
    builder: (ctx) => SingleChildScrollView(
      padding: const EdgeInsets.all(NexSpacing.md),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(title, style: Theme.of(ctx).textTheme.titleMedium),
          ListTile(
            leading: const Icon(Icons.folder_off_outlined),
            title: Text(
              loose.isNotEmpty
                  ? AppLocalizations.of(ctx).homeFolderKeep
                  : single
                  ? AppLocalizations.of(ctx).homeFolderDeleteOnly
                  : AppLocalizations.of(ctx).homeFolderDeleteOnlyMany,
            ),
            subtitle: Text(
              loose.isEmpty
                  ? AppLocalizations.of(ctx).homeFolderKeepPins
                  : AppLocalizations.of(ctx)
                        .homeFolderKeepLoose(digit(loose.length)),
            ),
            onTap: () => Navigator.pop(ctx, FolderAction.dissolve),
          ),
          if (total > 0)
            ListTile(
              leading: Icon(
                Icons.delete_outline,
                color: Theme.of(ctx).colorScheme.error,
              ),
              title: Text(
                single
                    ? AppLocalizations.of(ctx).homeFolderDeleteAll
                    : AppLocalizations.of(ctx).homeFolderDeleteAllMany,
              ),
              subtitle: Text(detail),
              onTap: () => Navigator.pop(ctx, FolderAction.trash),
            ),
        ],
      ),
    ),
  );
  if (choice == null || !context.mounted) return null;
  if (choice == FolderAction.trash || loose.isNotEmpty) {
    final message = choice == FolderAction.trash
        ? detail
        : AppLocalizations.of(context)
              .homeFolderConfirmLoose(digit(loose.length));
    final ok = await nexShowDialog<bool>(
      context: context,
      builder: (ctx) => NexAlertDialog(
        title: Text(title),
        content: NexDialogBody(child: Text(message)),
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
    if (!context.mounted || ok != true) return null;
  }
  return saveHomeFolder(
    context,
    services,
    FolderChange(
      choice,
      folders.first,
      others: folders.skip(1).toList(),
      loose: loose,
    ),
  );
}
