part of '../timeline_screen.dart';

/// The phone's grid view (2.6.27, reworked in 2.6.28): the same days, pins
/// and folds as the list, each day laid out as tiles — three to a row at the
/// compact card size, two at the others, more as the window widens
/// ([NexGridMetrics]).
///
/// Swiping a tile does nothing — tiles side by side leave no edge to swipe
/// from — so what a swipe does in the list is in the tile's hold menu, which
/// is the same menu the list's cards open.
extension _TimelineGrid on TimelineScreenState {
  /// Where a collage tile's other pictures come from.
  NexTilePhotos get _tilePhotos =>
      (note) => _tilePhotosOf(widget.services, note);

  /// How far down the grid the [index]th note starts, at least — the
  /// reveal's first jump, as `index * rowHeight` is the list's.
  double _gridOffsetEstimate(int index) {
    final metrics = NexGridMetrics.of(context);
    final width = MediaQuery.sizeOf(context).width - 2 * NexSpacing.md;
    final columns = metrics.columnsFor(width);
    final row = metrics.minimumHeightFor(context) + NexSpacing.sm;
    return (index ~/ columns) * row;
  }

  NexGridRows _adaptiveGridRows(_NoteGroup group, NexGridRowSizing sizing) {
    final known = _gridMotion.rowLayouts[group];
    if (known != null && known.matches(sizing)) return known;
    return _gridMotion.rowLayouts[group] = NexGridRows(
      group.folders.isEmpty
          ? group.notes
          : [
              for (final row in group.rows)
                if (row.moreOf == null) row.note,
            ],
      sizing,
    );
  }

  List<Widget> _gridSlivers(List<_NoteGroup> groups, AppLocalizations l10n) {
    final strings = nexCardStrings(
      context,
      solarCalendar: widget.preferences.solarCalendar,
    );
    final metrics = NexGridMetrics.of(context);
    final height = metrics.heightFor(context);
    final sizing = metrics.hasAdaptiveRows
        ? NexGridRowSizing.of(context, strings, previous: _gridMotion.rowSizing)
        : null;
    // Retain the measured height cache across Compact/Readable toggles.
    if (sizing != null) _gridMotion.rowSizing = sizing;
    NexGridRows? adaptiveRows(_NoteGroup group) =>
        sizing == null ? null : _adaptiveGridRows(group, sizing);
    const padding = EdgeInsets.fromLTRB(
      NexSpacing.md,
      NexSpacing.xs,
      NexSpacing.md,
      NexSpacing.sm,
    );
    return [
      for (final group in groups)
        _GroupSliver(
          key: ValueKey(group.key),
          screen: this,
          group: group,
          folds: _groupFoldPulse,
          heading: () => _GridMotionTile(
            motion: _gridMotion,
            identity: (group.key, '#heading'),
            tile: _groupHeading(group, groups, l10n),
          ),
          body: () => SliverMainAxisGroup(
            slivers: [
              if (group.notes.isNotEmpty || group.folders.isNotEmpty)
                SliverPadding(
                  padding: padding,
                  sliver: SliverGrid.builder(
                    gridDelegate: NexGridColumnsDelegate(
                      metrics: metrics,
                      mainAxisExtent: height,
                      rows: adaptiveRows(group),
                    ),
                    itemCount: group.notes.length + group.folders.length,
                    findChildIndexCallback: (key) => key is ValueKey<String>
                        ? group.noteIndices[key.value]
                        : null,
                    addRepaintBoundaries: false,
                    itemBuilder: (context, i) {
                      final row = group.rows[i];
                      if (row.folder case final f?) {
                        return _GridMotionTile(
                          motion: _gridMotion,
                          identity: (group.key, row.key),
                          tile: _folderTile(f, group, grid: true),
                        );
                      }
                      final note = row.note!;
                      return _GridMotionTile(
                        motion: _gridMotion,
                        identity: (group.key, note.id),
                        tile: _gridTile(note, strings, l10n, group),
                      );
                    },
                  ),
                ),
              if (!group.complete)
                SliverToBoxAdapter(
                  child: _GridMotionTile(
                    motion: _gridMotion,
                    identity: (group.key, '#more'),
                    tile: _shelfMore(group, l10n),
                  ),
                ),
            ],
          ),
        ),
    ];
  }

  Widget _gridTile(
    Note note,
    NexCardStrings strings,
    AppLocalizations l10n,
    _NoteGroup group,
  ) => _rowWidget(
    note,
    group: group,
    primary: !group.echoes.contains(note.id),
    l10n: l10n,
    grid: true,
    build: (label) {
      final radius = NexCardAppearance.of(context).radiusFor(NexRadius.xl);
      final card = NexNoteGridCard(
        key: ValueKey('grid-${note.id}'),
        note: note,
        strings: strings,
        cardOutline: group.echoes.contains(note.id)
            ? null
            : _viewedOutline(note, radius),
        onTap: () => _tapNote(note),
        onLeadingTap: () => _pickNote(note),
        selected: _selecting ? _selected.contains(note.id) : null,
        ringing: widget.services.ringing.value.contains(note.id),
        photos: _tilePhotos,
        onToggleItem: _selecting
            ? null
            : (index) => unawaited(
                widget.services.toggleChecklistItem(note.id, index),
              ),
      );
      return _DayMark(
        key: ValueKey(note.id),
        label: label,
        marks: _dayMarks,
        child: NexTapGuarded(
          controller: _guard,
          child: NoteContextMenu(
            emoji: note.emoji,
            onEmoji: (emoji) =>
                unawaited(widget.services.setNoteEmoji(note.id, emoji)),
            key: ValueKey('grid-menu-${note.id}'),
            cardRadius: radius,
            entriesBuilder: (menuContext, width) =>
                _holdEntries(note, menuContext, width),
            onHold: _selecting ? () => _pickNote(note) : null,
            // The same two moments the list marks: a note asked for from
            // outside (a reminder, a widget row) is found by this anchor and
            // lit, and a note just captured lands with its receipt.
            child: NoteSpotlight(
              key: _spotlightId == note.id && !group.echoes.contains(note.id)
                  ? _spotlightAnchor
                  : null,
              active: _spotlightId == note.id && _spotlightReady,
              insets: EdgeInsets.zero,
              radius: radius,
              onDone: () {
                if (mounted && _spotlightId == note.id) {
                  _rebuild(() => _spotlightId = null);
                }
              },
              child: CommitReceipt(
                key: ValueKey('grid-receipt-${note.id}'),
                active: landedId == note.id,
                // Off the rounded corners: the bar runs down the tile's
                // straight edge.
                insets: EdgeInsets.symmetric(vertical: radius),
                onDone: () {
                  if (mounted && landedId == note.id) {
                    _rebuild(() => landedId = null);
                  }
                },
                child: _morphCard(
                  group,
                  note,
                  _pickShield(note, card),
                  grid: true,
                ),
              ),
            ),
          ),
        ),
      );
    },
  );
}

/// A photo note's other pictures, for its collage tile: the photo
/// attachments' files, in their order (2.8.2).
Future<List<String>> _tilePhotosOf(NexServices services, Note note) async {
  final attached = await services.attachmentsFor(note.id);
  return [
    for (final a in attached)
      if (a.deletedAt == null &&
          (a.kind == AttachmentKind.photo ||
              (a.mimeType?.startsWith('image/') ?? false)))
        a.mediaUri,
  ];
}
