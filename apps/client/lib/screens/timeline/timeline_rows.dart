part of '../timeline_screen.dart';

/// What an arranged home is sorted by, and everything that shapes its
/// shelves (2.7.0) — compared as a whole by [_TimelineRowsCache.assemble].
///
/// [counts] and [tags] are compared by identity: the model replaces each
/// whenever its contents change, as it does the notes.
class _Arrange {
  const _Arrange({
    required this.by,
    required this.counts,
    required this.tags,
    required this.selectedTagIds,
    required this.onlyUntagged,
    required this.filtering,
    required this.order,
  });

  final NexTimelineArrangement by;
  final Map<String, int>? counts;
  final List<Tag> tags;
  final Set<String> selectedTagIds;
  final bool onlyUntagged;
  final bool filtering;
  final List<String> order;

  @override
  bool operator ==(Object other) =>
      other is _Arrange &&
      other.by == by &&
      identical(other.counts, counts) &&
      identical(other.tags, tags) &&
      setEquals(other.selectedTagIds, selectedTagIds) &&
      other.onlyUntagged == onlyUntagged &&
      other.filtering == filtering &&
      listEquals(other.order, order);

  @override
  int get hashCode => Object.hash(by, filtering, onlyUntagged, order.length);
}

/// Caches grouping and stable per-group rows against the notes, view and day.
class _TimelineRowsCache {
  List<Note>? _notes;
  List<HomeFolder>? _folders;
  String? _locale;
  String? _dayKey;
  bool? _solar;
  List<_NoteGroup>? _groups;
  _Arrange? _arrange;

  /// Which filters were applied when the list was last
  /// asked; see `_fadeOnViewChange`.
  String? view;

  /// Whether the list may load older notes as it nears its end — always by
  /// day; arranged, only while one shelf is the list ([nexShelvesGrow]).
  bool grows = true;

  /// Read by `TimelineScreenState.debugRowBuilds` to verify reuse.
  int builds = 0;

  List<_NoteGroup> assemble(
    BuildContext context, {
    required List<Note> notes,
    List<HomeFolder> folders = const [],
    required AppLocalizations l10n,
    required bool solar,
    required DateTime now,
    _Arrange? arrange,
  }) {
    final locale = Localizations.maybeLocaleOf(context)?.toString();
    final dayKey = nexDayKey(now);
    final calendar = arrange == null && solar;
    if (identical(_notes, notes) &&
        identical(folders, _folders) &&
        _locale == locale &&
        _dayKey == dayKey &&
        _solar == calendar &&
        _arrange == arrange) {
      return _groups!;
    }
    final previous =
        _locale == locale && _dayKey == dayKey && _solar == calendar
        ? _groups
        : null;
    final previousArrange = _arrange;
    // A window can also shrink or be replaced. Only extend a run when
    // every prior note is the same immutable object, in the same position.
    final prior = _notes;
    final append =
        previous != null &&
        previousArrange == null &&
        arrange == null &&
        folders.isEmpty &&
        _folders!.isEmpty &&
        prior != null &&
        notes.length > prior.length &&
        _hasPrefix(notes, prior);
    _notes = notes;
    _folders = folders;
    _locale = locale;
    _dayKey = dayKey;
    _solar = calendar;
    _arrange = arrange;
    builds++;
    final groups = arrange != null
        ? _shelveNotes(notes, arrange, l10n)
        : _groupNotes(
            append ? notes.skip(prior.length) : notes,
            folders,
            NexTimelineDateGroups(now, l10n, solar: solar),
            prefix: append ? previous : const [],
          );
    if (append) return _groups = groups;
    if (previous != null &&
        ((previousArrange == null && arrange == null) ||
            (previousArrange != null &&
                arrange != null &&
                previousArrange == arrange))) {
      final byKey = {for (final group in previous) group.key: group};
      for (var i = 0; i < groups.length; i++) {
        final group = groups[i];
        final old = byKey[group.key];
        if (old == null ||
            group.folders.isNotEmpty ||
            old.folders.isNotEmpty ||
            old.notes.length != group.notes.length ||
            old.label != group.label ||
            !_sameShelf(old.shelf, group.shelf) ||
            old.echoes.length != group.echoes.length ||
            !old.echoes.containsAll(group.echoes)) {
          continue;
        }
        var unchanged = true;
        for (var n = 0; n < group.notes.length; n++) {
          if (!identical(group.notes[n], old.notes[n])) {
            unchanged = false;
            break;
          }
        }
        // Reuse unchanged groups' row lists and adaptive grid layouts even
        // when the home is arranged into shelves.
        if (unchanged) groups[i] = old;
      }
    }
    return _groups = groups;
  }

  bool _hasPrefix(List<Note> notes, List<Note> prior) {
    for (var i = 0; i < prior.length; i++) {
      if (!identical(notes[i], prior[i])) return false;
    }
    return true;
  }

  bool _sameShelf(NexShelf? a, NexShelf? b) {
    if (identical(a, b)) return true;
    if (a == null || b == null) return false;
    return a.key == b.key &&
        a.kind == b.kind &&
        a.type == b.type &&
        a.tag?.id == b.tag?.id &&
        a.tag?.name == b.tag?.name &&
        a.tag?.color == b.tag?.color &&
        a.total == b.total &&
        a.exact == b.exact;
  }

  /// The shelves of a home arranged by kind or tag, as groups.
  List<_NoteGroup> _shelveNotes(
    List<Note> notes,
    _Arrange arrange,
    AppLocalizations l10n,
  ) {
    final shelves = nexArrangeShelves(
      notes,
      by: arrange.by,
      counts: arrange.counts,
      tags: arrange.tags,
      selectedTagIds: arrange.selectedTagIds,
      onlyUntagged: arrange.onlyUntagged,
      filtering: arrange.filtering,
      order: arrange.order,
    );
    grows = nexShelvesGrow(shelves);
    final seen = <String>{};
    return [
      for (final shelf in shelves)
        _NoteGroup(
          key: shelf.key,
          label: switch (shelf.kind) {
            NexShelfKind.pinned => l10n.timelineGroupPinned,
            NexShelfKind.type => l10n.timelineShelfType(shelf.type!.wireName),
            NexShelfKind.code => l10n.code,
            // The tag row's own words for a tag — a built-in tag reads in the
            // reader's language there, and must read the same here.
            NexShelfKind.tag =>
              shelf.tag == null ? '' : nexTagLabel(shelf.tag!, l10n),
            NexShelfKind.untagged => l10n.filterUntagged,
          },
          notes: shelf.notes,
          shelf: shelf,
          echoes: {
            for (final note in shelf.notes)
              if (!seen.add(note.id)) note.id,
          },
        ),
    ];
  }

  /// Splits an already-ordered list into date runs.
  ///
  /// Walks the list rather than sorting it: the order is the repository's —
  /// pinned first, then newest — and re-deriving it here would be a second
  /// answer to the same question that could disagree with the first. A group
  /// simply ends where the bucket changes, which only works because the list
  /// arrives ordered, and which is why the pin gets its own group instead of
  /// interrupting whichever day it belongs to.
  List<_NoteGroup> _groupNotes(
    Iterable<Note> source,
    List<HomeFolder> folders,
    NexTimelineDateGroups buckets, {
    required List<_NoteGroup> prefix,
  }) {
    final groups = [...prefix];
    grows = true;

    // Merge two ordered streams. Folder cards never enter the note model,
    // group commands, search results or the note pin quota.
    _NoteGroup groupFor((String, String) bucket) {
      if (groups.isEmpty || groups.last.key != bucket.$1) {
        groups.add(_NoteGroup(key: bucket.$1, label: bucket.$2, notes: []));
      } else if (groups.length == prefix.length &&
          identical(groups.last, prefix.last)) {
        // Only the final run can straddle pages. Never mutate the list
        // still used by the outgoing sliver or its animation.
        groups.last = _NoteGroup(
          key: bucket.$1,
          label: bucket.$2,
          notes: [...groups.last.notes],
        );
      }
      return groups.last;
    }

    var cursor = 0;
    bool before(HomeFolder f, Note n) {
      if (f.pinned != (n.pinnedAt != null)) return f.pinned;
      return (f.pinnedAt ?? f.activityAt!).isAfter(n.pinnedAt ?? n.updatedAt);
    }

    void addFolder(HomeFolder folder) {
      final group = groupFor(
        buckets.bucketAt(folder.activityAt!, pinned: folder.pinned),
      );
      group.folders[group.count] = folder;
    }

    for (final n in source) {
      while (cursor < folders.length && before(folders[cursor], n)) {
        addFolder(folders[cursor++]);
      }
      groupFor(buckets.bucketFor(n)).notes.add(n);
    }
    while (cursor < folders.length) {
      addFolder(folders[cursor++]);
    }
    return groups;
  }
}

/// Values read by a timeline card and its wrappers. Returning the same
/// widget while these match lets Flutter skip rebuilding unchanged rows.
class _RowInputs {
  const _RowInputs({
    required this.note,
    required this.l10n,
    required this.label,
    required this.expanded,
    required this.selected,
    required this.ringing,
    required this.primary,
    required this.anchored,
    required this.spotlighted,
    required this.landed,
    required this.density,
    required this.appearance,
    required this.haptics,
    required this.leading,
    required this.trailing,
    required this.age,
    required this.dueLabel,
    required this.clock24h,
  });

  final Note note;
  final AppLocalizations l10n;
  final String label;
  final bool expanded;
  final bool? selected;
  final bool ringing;
  final bool primary;
  final bool anchored;
  final bool spotlighted;
  final bool landed;
  final NexCardDensity density;
  final NexCardAppearance appearance;
  final bool haptics;
  final SwipeAction leading;
  final SwipeAction trailing;
  final (NexRelativeUnit, int) age;
  final String? dueLabel;
  final bool clock24h;

  bool matches(_RowInputs other) =>
      nexSameNote(note, other.note) &&
      identical(l10n, other.l10n) &&
      label == other.label &&
      expanded == other.expanded &&
      selected == other.selected &&
      ringing == other.ringing &&
      primary == other.primary &&
      anchored == other.anchored &&
      spotlighted == other.spotlighted &&
      landed == other.landed &&
      density == other.density &&
      appearance == other.appearance &&
      haptics == other.haptics &&
      leading == other.leading &&
      trailing == other.trailing &&
      age == other.age &&
      dueLabel == other.dueLabel &&
      clock24h == other.clock24h;
}

/// Each shelf has its own row even when another shelf shows the same note.
class _RowWidgetCache {
  static const _capacity = 600;

  final _entries = <(bool, String, String), (_RowInputs, Widget)>{};

  /// Read by timeline performance tests.
  int hits = 0;

  Widget row(
    (bool, String, String) key,
    _RowInputs inputs,
    Widget Function(String label) build,
  ) {
    final cached = _entries.remove(key);
    if (cached != null && cached.$1.matches(inputs)) {
      hits++;
      _entries[key] = cached;
      return cached.$2;
    }
    if (_entries.length == _capacity) _entries.remove(_entries.keys.first);
    final widget = build(inputs.label);
    _entries[key] = (inputs, widget);
    return widget;
  }
}

/// Working the flattened rows out of the notes the stream delivered.
extension _TimelineRows on TimelineScreenState {
  /// What the model's last notification does to the screen.
  ///
  /// Only notes and folds move the cards. A tags or commitments change is the
  /// filter row's and the brief card's business — they listen to the model
  /// themselves — so the second notification after a delivery (the tag row
  /// refreshing) no longer rebuilds every card on screen with it.
  void _onModelChange() {
    if (!mounted) return;
    if (_selected.isNotEmpty && _model.all != null) {
      _selected.removeWhere(
        (id) => id.startsWith('folder/')
            ? !_model.groupedHome ||
                  _model.folders.find(id.substring(7)) == null
            : _model.byId(id) == null ||
                  (_model.groupedHome && _model.folders.owner.containsKey(id)),
      );
    }
    final kind = _model.lastChange;
    if (kind == TimelineChange.folds) {
      _groupFoldPulse.value++;
      return;
    }
    final rowsChanged =
        kind == TimelineChange.notes ||
        kind == TimelineChange.window ||
        kind == TimelineChange.filters;
    if (kind == TimelineChange.notes || kind == TimelineChange.filters) {
      _fadeOnViewChange();
    }
    // Capture the old card positions before moving to the new viewport.
    _syncHomeScrollWithFilter();
    // The first notes of a launch arrive the way a search's results do —
    // eased in over the placeholders they replace, once — rather than being
    // there on one frame where grey bars were on the last.
    if (!_firstNotesShown && _model.all != null) {
      _firstNotesShown = true;
      _fadeInBody();
      _startLinkArt();
    }
    // Links saved without their picture ask for it once (2.8.3).
    if (kind == TimelineChange.notes || kind == TimelineChange.window) {
      _fillLinkArt();
    }
    // By tag, the tags are the headings: a renamed or new tag is a change to
    // the rows, not just to the filter row.
    final tagShelves =
        widget.preferences.timelineArrangement == NexTimelineArrangement.tag;
    final tagRowChanged =
        _lastTagRowVisible != null && _lastTagRowVisible != _showsTagRow;
    if ((kind != TimelineChange.tags || tagShelves || tagRowChanged) &&
        kind != TimelineChange.commitments) {
      if (kind == TimelineChange.window &&
          !tagRowChanged &&
          !_model.filtering &&
          !_model.groupedHome &&
          !_searching &&
          !_selecting &&
          _model.notes.isNotEmpty &&
          (_rowsCache._notes?.isNotEmpty ?? false)) {
        _windowPulse.value++;
      } else {
        _rebuild(() {});
      }
      if (rowsChanged || tagRowChanged) {
        // Rows replaced under a list that is already scrolled: the sticky day
        // names whichever card is passing under the filter row, and it is
        // stale until a scroll moves again.
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) _updateStickyDay();
        });
      }
    }
    if (kind == TimelineChange.notes && (_model.all?.isEmpty ?? false)) {
      unawaited(_countSetAside());
    }
    // Commitments and notes can arrive independently of the timeline stream.
    // A tag or shelf-count refresh cannot change what the brief says, and the
    // pass reads the waiting notes, the habits and the whole library before it
    // can decide nothing moved; it is not spent on a change that never
    // reaches its source.
    if (kind == TimelineChange.notes || kind == TimelineChange.commitments) {
      // One pass after the burst, not one per write. A note saved on every
      // keystroke, a batch delete and an import each announce themselves
      // here, and every pass reads the habits, the whole candidate library
      // and the semantic pairs before it can discover that nothing it cares
      // about moved. A short wait costs the brief nothing a reader can see
      // and keeps that read off the frame doing the writing.
      _briefReload?.cancel();
      _briefReload = Timer(const Duration(milliseconds: 250), () {
        if (mounted) unawaited(_loadAiSummary());
      });
    }
  }

  /// Link pictures: what is on disk known before the first tile, words a
  /// later fetch finds saved on their note, and the pictures of notes that
  /// are gone let go of (2.8.3).
  void _startLinkArt() {
    final art = NexLinkArt.instance;
    unawaited(widget.services.sweepOfflineArticles());
    if (!widget.locked) unawaited(nexResumeCapturedLinks(widget.services));
    unawaited(() async {
      await art.open();
      if (!mounted) return;
      _fillLinkArt();
      await art.sweep(widget.services.existingNoteIds);
    }());
  }

  void _fillLinkArt() {
    final services = widget.services;
    NexLinkArt.instance.fillIn(
      _model.all ?? const [],
      allowed: () => mounted && services.onlineLinkPreviews,
      onWords: (id, rev, title, excerpt) =>
          nexSavePreviewWords(services, id, rev, title, excerpt),
    );
  }
}
