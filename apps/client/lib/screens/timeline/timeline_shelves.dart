part of '../timeline_screen.dart';

/// The home arranged by kind or by tag (2.7.0): shelves instead of days.
///
/// Each shelf shows its newest few and ends in "See all", which narrows the
/// home to that shelf with the same filter the chips use — so the way back
/// is the way back from any filter: its chip, or Back. The headings carry a
/// mark of what they hold and the order is the reader's: a shelf's menu
/// moves it a step up or down, and the move is remembered.
extension _TimelineShelves on TimelineScreenState {
  /// What the rows are arranged by right now; null by day.
  _Arrange? _arrangeNow() {
    final by = widget.preferences.timelineArrangement;
    if (_model.foldersOnly || by == NexTimelineArrangement.time) return null;
    _model.ensureShelfCounts();
    return _Arrange(
      by: by,
      counts: _model.shelfCounts,
      tags: _model.filterTags,
      selectedTagIds: _model.selectedTagIds,
      onlyUntagged: _model.onlyUntagged,
      filtering: _model.filtering,
      order: widget.preferences.timelineShelfOrder(by),
    );
  }

  Widget _listMotion(String group, String id, Widget child) =>
      _GridMotionTile(motion: _gridMotion, identity: (group, id), tile: child);

  /// Filtering moves surviving cards. Layout changes are still handled by
  /// [_CardMorph]; desktop keeps its previous transition.
  void _fadeOnViewChange() {
    final view = _homeFilterKey;
    final before = _rowsCache.view;
    _rowsCache.view = view;
    final folders = _model.groupedHome
        ? _model.folders.folders
        : const <HomeFolder>[];
    final old = _rowsCache._folders;
    if (before == view &&
        old != null &&
        !_searching &&
        !identical(folders, old) &&
        (old.length != folders.length ||
            old.indexed.any(
              (e) =>
                  e.$2.id != folders[e.$1].id ||
                  e.$2.revision != folders[e.$1].revision,
            ))) {
      _gridMotion.reflowFilter(
        _rowsCache._groups,
        _model.homeNotes,
        folders: folders,
      );
      return;
    }
    if (before != null && before != view && !_searching) {
      _cardMorph.reset();
      if (_gridMotion.reflowFilter(
        _rowsCache._groups,
        _model.homeNotes,
        folders: folders,
      )) {
        return;
      }
      _gridMotion.reset();
      // Desktop keeps its original whole-view transition.
      _dissolve.capture(context, _stickyLine);
      _fadeInBody();
    }
  }

  /// One heading, the same in the list, the grid and the desktop.
  Widget _groupHeading(
    _NoteGroup group,
    List<_NoteGroup> groups,
    AppLocalizations l10n, {
    bool compact = false,
  }) {
    final shelf = group.shelf;
    final movable = [
      for (final other in groups)
        if (other.shelf?.movable ?? false) other.key,
    ];
    final at = movable.indexOf(group.key);
    return _DayMark(
      // Known to the sticky day, so it does not repeat a heading that is
      // on screen beside it.
      heading: true,
      label: group.label,
      marks: _dayMarks,
      child: NexTapGuarded(
        controller: _guard,
        child: _GroupHeader(
          compact: compact,
          label: group.label,
          count: group.count,
          hasFolders: group.folders.isNotEmpty,
          leading: _shelfMark(group),
          alwaysCount: shelf?.kind != NexShelfKind.pinned,
          collapsed: _model.collapsedGroups.contains(group.key),
          onToggle: () => unawaited(_toggleGroup(group.key)),
          picking: _selecting,
          onAsk:
              group.notes.isNotEmpty &&
                  AiChatSheet.availableFor(widget.preferences)
              ? () => unawaited(_askAboutGroup(group))
              : null,
          onDelete: group.complete && group.count > 0
              ? () => unawaited(_deleteGroup(group, l10n))
              : null,
          onMoveUp: at > 0 ? () => _moveShelf(group, movable, -1) : null,
          onMoveDown: at >= 0 && at < movable.length - 1
              ? () => _moveShelf(group, movable, 1)
              : null,
        ),
      ),
    );
  }

  /// A shelf's mark: the kind's own icon in its own colour — the colour its
  /// cards are washed in — or the tag's dot, as the tag row draws it.
  Widget? _shelfMark(_NoteGroup group) {
    final shelf = group.shelf;
    if (shelf == null) return null;
    final scheme = Theme.of(context).colorScheme;
    return ExcludeSemantics(
      child: switch (shelf.kind) {
        NexShelfKind.pinned => Icon(
          Icons.push_pin_outlined,
          size: 18,
          color: scheme.onSurfaceVariant,
        ),
        NexShelfKind.type => Icon(
          nexNoteTypeIcon(
            shelf.type == NoteType.photo ? 'media' : shelf.type!.wireName,
          ),
          size: 18,
          color: nexNoteTypeTint(shelf.type!.wireName, scheme),
        ),
        NexShelfKind.code => Icon(
          Icons.code_rounded,
          size: 18,
          color: nexNoteTypeTint('text', scheme),
        ),
        NexShelfKind.tag => Container(
          width: 10,
          height: 10,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: nexParseTagColor(shelf.tag?.color) ?? scheme.primary,
          ),
        ),
        NexShelfKind.untagged => Icon(
          Icons.label_off_outlined,
          size: 18,
          color: scheme.onSurfaceVariant,
        ),
      },
    );
  }

  /// The end of a shelf that holds more than it shows.
  Widget _shelfMore(_NoteGroup group, AppLocalizations l10n) {
    final shelf = group.shelf!;
    final theme = Theme.of(context);
    final label = shelf.exact
        ? l10n.shelfSeeAll(shelf.total)
        : l10n.shelfSeeAllUncounted;
    return NexTapGuarded(
      controller: _guard,
      child: Padding(
        padding: const EdgeInsetsDirectional.fromSTEB(
          NexSpacing.sm,
          NexSpacing.xs,
          NexSpacing.md,
          NexSpacing.xs,
        ),
        child: Align(
          alignment: AlignmentDirectional.centerStart,
          child: TextButton.icon(
            key: ValueKey('shelf-more-${group.key}'),
            onPressed: () => unawaited(_openShelf(shelf)),
            // Forward in the reading direction: the icon turns round in
            // Persian by itself.
            icon: const Icon(Icons.arrow_forward_rounded, size: 18),
            iconAlignment: IconAlignment.end,
            label: Text(label),
            style: TextButton.styleFrom(
              foregroundColor: theme.colorScheme.primary,
              minimumSize: const Size(0, 48),
              padding: const EdgeInsets.symmetric(horizontal: NexSpacing.sm),
            ),
          ),
        ),
      ),
    );
  }

  /// "See all": the home narrowed to [shelf], with the chips' own filter.
  Future<void> _openShelf(NexShelf shelf) async {
    switch (shelf.kind) {
      case NexShelfKind.type:
        await _selectType(shelf.type);
      case NexShelfKind.code:
        await _selectType(NoteType.text, code: true);
      case NexShelfKind.tag:
        if (shelf.tag case final tag?) await _selectTags({tag.id});
      case NexShelfKind.untagged:
        _tick();
        await _model.selectUntagged(true);
      case NexShelfKind.pinned:
        return;
    }
  }

  /// Moves [group] a step among the [movable] shelves on screen.
  void _moveShelf(_NoteGroup group, List<String> movable, int step) {
    final by = widget.preferences.timelineArrangement;
    final next = nexMoveShelf(
      movable,
      widget.preferences.timelineShelfOrder(by),
      group.key,
      step,
    );
    nexBump();
    unawaited(widget.preferences.setTimelineShelfOrder(by, next));
  }

  /// The heading a revealed note sits under on an arranged home, narrowing
  /// to its shelf first when the shelf shows only its newest few and the
  /// note is not among them. Null by day.
  Future<String?> _revealShelf(Note note) async {
    final arrange = _arrangeNow();
    if (arrange == null) return null;
    if (note.pinnedAt != null) return 'pinned';
    final shelves = nexArrangeShelves(
      _model.notes,
      by: arrange.by,
      counts: arrange.counts,
      tags: arrange.tags,
      selectedTagIds: arrange.selectedTagIds,
      onlyUntagged: arrange.onlyUntagged,
      filtering: arrange.filtering,
      order: arrange.order,
    );
    for (final shelf in shelves) {
      if (shelf.notes.any((n) => n.id == note.id)) return shelf.key;
    }
    if (arrange.by == NexTimelineArrangement.type) {
      await _model.selectType(note.type, code: note.snippetPreview != null);
      return nexTypeShelfKey(note);
    }
    final known = {for (final tag in _model.filterTags) tag.id};
    final tag =
        note.tags.where((t) => known.contains(t.id)).firstOrNull ??
        note.tags.firstOrNull;
    if (tag == null) {
      await _model.selectUntagged(true);
      return 'untagged';
    }
    await _model.selectTags({tag.id});
    return 'tag:${tag.id}';
  }
}
