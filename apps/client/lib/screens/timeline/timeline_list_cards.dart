part of '../timeline_screen.dart';

extension _TimelineListCards on TimelineScreenState {
  /// Reuse a row while the inputs to its card and wrappers match.
  Widget _rowWidget(
    Note note, {
    required _NoteGroup group,
    required bool primary,
    required AppLocalizations l10n,
    bool grid = false,
    required Widget Function(String label) build,
  }) {
    final prefs = widget.preferences;
    final density = NexCardDensity.of(context);
    final expanded = prefs.isNoteExpanded(note.id);
    final wide =
        density == NexCardDensity.readable &&
        (!expanded || _wideTileOnly(note));
    final age = nexRelativeTimeOf(
      grid || wide ? note.updatedAt : note.createdAt,
    );
    final due = note.dueAt;
    final inputs = _RowInputs(
      note: note,
      l10n: l10n,
      label: group.shelf != null ? group.label : _dayLabel(note, l10n),
      expanded: expanded,
      selected: _selecting ? _selected.contains(note.id) : null,
      ringing: widget.services.ringing.value.contains(note.id),
      primary: primary,
      anchored: _spotlightId == note.id && primary,
      spotlighted: _spotlightId == note.id && _spotlightReady,
      landed: landedId == note.id,
      density: density,
      appearance: NexCardAppearance.of(context),
      haptics: prefs.haptics,
      leading: prefs.leadingAction,
      trailing: prefs.trailingAction,
      age: (age.unit, age.count),
      dueLabel: due != null && note.dueRepeat == NoteRepeat.once
          ? nexDueCountdown(l10n, due)
          : null,
      clock24h: due != null && MediaQuery.alwaysUse24HourFormatOf(context),
    );
    return _rowWidgets.row((grid, group.key, note.id), inputs, build);
  }

  Widget _morphCard(
    _NoteGroup group,
    Note note,
    Widget child, {
    bool grid = false,
  }) => _MorphCard(
    motion: _cardMorph,
    identity: (group.key, note.id),
    primary: !group.echoes.contains(note.id),
    insets: grid ? EdgeInsets.zero : nexCardInsetsFor(context),
    radius: NexCardAppearance.of(context).radiusFor(NexRadius.lg),
    child: NexCardParts(wrap: _MorphPart.new, child: child),
  );

  bool _wideTileOnly(Note note) =>
      note.type == NoteType.link ||
      nexTileBackdropOf(note) != NexTileBackdrop.none;

  bool _usesWideListTile(Note note) =>
      NexCardDensity.of(context) == NexCardDensity.readable &&
      (!widget.preferences.isNoteExpanded(note.id) || _wideTileOnly(note));

  // The portion whose extent is guaranteed by NoteCard's tight layout.
  // Readable tiles, expanded previews and standard captions can grow.
  int _fixedListPrefix(_NoteGroup group, NexCardDensity density) {
    if (group.folders.isNotEmpty || density == NexCardDensity.readable) {
      return 0;
    }
    final prefs = widget.preferences;
    final firstVariable = group.notes.indexWhere(
      (note) =>
          prefs.isNoteExpanded(note.id) ||
          (density == NexCardDensity.standard &&
              note.caption?.trim().isNotEmpty == true),
    );
    return firstVariable < 0 ? group.notes.length : firstVariable;
  }

  double _listOffsetEstimate(int index) {
    final insets = nexCardInsetsFor(context).vertical;
    final listRow = nexCardHeightFor(context, timelinePreview: true) + insets;
    if (NexCardDensity.of(context) != NexCardDensity.readable ||
        NexDesktopScope.isDesktop(context)) {
      return index * listRow;
    }

    final metrics = NexGridMetrics.of(context);
    // A lower bound even if every row is a one-line note or a media
    // preview fails. Revealing a distant note never lays out its predecessors.
    return index * (metrics.disc + metrics.padding * 2 + insets);
  }

  Widget _listCard(
    Note note,
    NexCardStrings strings, {
    bool interactive = true,
    Widget? cardOutline,
    VoidCallback? folderOpen,
    VoidCallback? folderPick,
    bool? folderSelected,
  }) {
    final density = NexCardDensity.of(context);
    final expanded = widget.preferences.isNoteExpanded(note.id);
    final selected = folderOpen != null
        ? folderSelected
        : interactive && _selecting
        ? _selected.contains(note.id)
        : null;
    final ringing =
        interactive && widget.services.ringing.value.contains(note.id);
    final onTap = folderOpen ?? (interactive ? () => _tapNote(note) : null);
    final onPick = folderPick ?? (interactive ? () => _pickNote(note) : null);
    if (_usesWideListTile(note)) {
      return Padding(
        padding: nexCardInsetsFor(context),
        child: LayoutBuilder(
          builder: (_, constraints) => NexNoteGridCard(
            key: ValueKey('list-wide-${note.id}'),
            note: note,
            strings: strings,
            onTap: onTap,
            onLeadingTap: onPick,
            selected: selected,
            ringing: ringing,
            cardOutline: cardOutline,
            photos: _tilePhotos,
            previewWidth: constraints.maxWidth,
            listMarkers: true,
            onToggleItem:
                interactive &&
                    selected == null &&
                    note.type == NoteType.checklist
                ? (index) => unawaited(
                    widget.services.toggleChecklistItem(note.id, index),
                  )
                : null,
          ),
        ),
      );
    }

    final playable = NexCardVoicePreview.fits(note, density);
    return NoteCard(
      note: note,
      strings: strings,
      timelinePreview: true,
      cardOutline: cardOutline,
      expanded: expanded,
      selected: selected,
      previewOverride: playable
          ? expanded && note.mediaUri!.isNotEmpty
                ? NexListVoicePreview(
                    note: note,
                    strings: strings,
                    expanded: true,
                  )
                : NexCardVoicePreview(note: note, strings: strings)
          : NexCardLinkPreview.fits(note)
          ? NexCardLinkPreview(note: note)
          : null,
      onTap: onTap,
      onLeadingTap: onPick,
      ringing: ringing,
    );
  }
}
