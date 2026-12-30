part of '../timeline_screen.dart';

/// The observers and ticker every timeline state needs, in one place so the
/// screen file can keep its class declaration on one line.
abstract class _TimelineStateBase extends State<TimelineScreen>
    with RouteAware, WidgetsBindingObserver, TickerProviderStateMixin {}

/// Home's place in the list across search and filters.
///
/// Kept in its own piece of state so the screen file stays under its size
/// limit; the commands and the model listener both read the same fields.
mixin _HomeScrollMemory on State<TimelineScreen> {
  /// Where home was before search replaced it, so closing search leaves the
  /// reader on the same card instead of at the top of the list.
  double? _homeOffsetBeforeSearch;

  /// Where home was before a filter narrowed it, and the filter it was
  /// narrowed to. Applied from deep in the list, a filter starts at the top;
  /// clearing it puts the reader back where the filter found them.
  double? _homeOffsetBeforeFilter;
  String? _homeFilterSignature;
  bool _homeFilterWasActive = false;
  int _homeScrollJump = 0;

  /// Whether the last layout reserved space for the pinned filter row.
  bool? _lastTagRowVisible;
}

/// What makes two delete banners the same batch: one swipe delete and the
/// next one, or a selection's delete followed by one more. Consecutive
/// deletes share one count and one Undo; anything else — a save, a share —
/// keeps its own banner beside it.
const _deletedNotesGroup = ValueKey<String>('timeline-deleted-notes');

/// What the timeline can be asked to do from outside: open the capture
/// sheet, or delete a note with an undo. Split out of timeline_screen.dart
/// (REL-10).
extension TimelineCommands on TimelineScreenState {
  /// The capture sheet, open on [kind] — a note unless an entry point says
  /// otherwise (the widget's list button, the voice shortcut).
  Future<void> openCapture({CaptureKind kind = CaptureKind.note}) async {
    // The lock gate is opaque, but the sheet pushed under it still takes
    // the keyboard's focus, and keys typed at the lock went into a note
    // nobody could see — the same bug the backgrounding fix closed (see
    // app.dart). The gate is down: nothing opens.
    if (widget.locked || _capturing) return;
    _capturing = true;
    String? committed;
    String? existingLink;
    var counted = false;
    // The three-second promise, timed the way a person lives it: from the
    // sheet opening to the note existing (W3.4).
    final opened = Stopwatch()..start();
    try {
      await nexShowSheet<void>(
        context: context,
        dismissible: false,
        swipeToClose: true,
        builder: (sheetContext) => CaptureSheet(
          services: widget.services,
          preferences: widget.preferences,
          initialKind: kind,
          onCommitted: (id) {
            committed = id;
            landedId = id;
            // Once a sheet: the words becoming a list as it closes are the
            // same capture, not a second one — and one capture is one buzz.
            // The first commit (the first keystroke, when the note first
            // exists — ADR-002) is the receipt's moment; the conversion that
            // follows on close keeps the same words, so it re-runs the
            // receipt flash without re-running the haptic that used to arrive
            // with it.
            if (!counted) {
              counted = true;
              NexMetrics.shared
                ..record(NexMetric.capture, opened.elapsed)
                ..markCapture();
              if (widget.preferences.haptics) {
                unawaited(HapticFeedback.lightImpact());
              }
            }
          },
          onRetracted: (id) {
            if (committed == id) committed = null;
          },
          onKeepVoice: (path, durationMs) =>
              unawaited(_keepVoice(path, durationMs)),
          // The page is read after the note exists, never before: a bookmark
          // is saved the moment you ask for it, and the title and description
          // are an improvement that arrives late or not at all.
          onLinkCaptured: (note) =>
              unawaited(nexEnrichCapturedLink(widget.services, note)),
          onOpenExistingLink: (id) => existingLink = id,
          onCamera: () {
            Navigator.pop(sheetContext);
            unawaited(capturePhoto(ImageSource.camera));
          },
          onGallery: () {
            Navigator.pop(sheetContext);
            unawaited(capturePhoto(ImageSource.gallery));
          },
          onFile: () {
            Navigator.pop(sheetContext);
            unawaited(captureFile());
          },
        ),
      );
    } finally {
      _capturing = false;
    }
    if (committed case final id?) {
      unawaited(_afterCaptureLanded(id));
      // Once the sheet is closed, not at the first keystroke that created the
      // note: only then is there a whole note to compare.
      unawaited(_offerThread(id));
    } else {
      unawaited(widget.services.refreshTimeline());
    }
    if (existingLink case final id? when mounted) {
      await _openDuplicateLink(id);
    }
  }

  /// What a flick of the + button starts: the capture sheet already on the
  /// kind, or the camera, the gallery or a file straight away.
  Future<void> runCaptureShortcut(CaptureShortcut shortcut) =>
      switch (shortcut) {
        CaptureShortcut.none => Future.value(),
        CaptureShortcut.voice => openCapture(kind: CaptureKind.voice),
        CaptureShortcut.checklist => openCapture(kind: CaptureKind.checklist),
        CaptureShortcut.link => openCapture(kind: CaptureKind.link),
        CaptureShortcut.camera => capturePhoto(ImageSource.camera),
        CaptureShortcut.gallery => capturePhoto(ImageSource.gallery),
        CaptureShortcut.file => captureFile(),
      };

  /// The post-capture offer on its own, for tests that cannot drive a
  /// capture sheet to its close.
  @visibleForTesting
  Future<void> offerThreadFor(String noteId) => _offerThread(noteId);

  Future<void> deleteWithUndo(Note note) async {
    final l10n = AppLocalizations.of(context);
    // The row is committed; the screen mirrors it instead of waiting for the
    // whole window to be read back. The Undo notice is then the first thing
    // that happens, not the last thing after a full library read and rebuild
    // — the frame it used to share with them is what read as jank.
    await widget.services.deleteNote(note.id, refresh: false);
    if (!mounted) return;
    _deleteDust.play({note.id});
    _gridMotion.arm([note.id], restoring: false);
    _model.removeNotes([note.id]);
    // The tag row counts this note; the brief and the home widgets read the
    // library. Both catch up off this frame.
    unawaited(_model.loadFilterTags());
    _showDeleteUndo(l10n, [note]);
    // One reconcile read, once the notice is up. The snapshot matches the
    // window this screen already holds, so `_take` suppresses its
    // notification: the services' cache, paging and widgets catch up without
    // rebuilding a card under the notice.
    unawaited(widget.services.refreshTimeline());
  }

  void _showDeleteUndo(AppLocalizations l10n, List<Note> notes) {
    final services = widget.services;
    nexShowBanner(
      context,
      message: notes.length == 1
          ? l10n.noteDeleted
          : l10n.groupDeleted(notes.length),
      haptics: false,
      actionLabel: l10n.undo,
      group: NexBannerGroup(
        key: (services, _deletedNotesGroup),
        count: notes.length,
        message: l10n.groupDeleted,
        batch: (
          ids: [for (final note in notes) note.id],
          run: (ids) {
            if (mounted) {
              _tick();
              _deleteDust.clear();
              _gridMotion.arm(ids, restoring: true);
            }
            unawaited(() async {
              await services.undeleteNotes(ids);
              // Notes older than the timeline window do not change the window
              // snapshot, so refresh open search results directly.
              if (mounted && _searching) unawaited(_search.run());
            }());
          },
        ),
      ),
    );
  }

  /// Whether this touch belongs to closing an open card or menu rather than
  /// to what it landed on.
  ///
  /// The controls inside the list are made inert structurally — see
  /// [NexTapGuarded]. The capture button and the app bar are `Scaffold` slots
  /// that ask instead.
  bool _claimedByOverlay() => _guard.claim();

  /// The assistant, for the desktop rail (the phone holds the capture button).
  void showAssistant() => _openAssistant();

  /// A desktop rail section closed: catch up the way the dock does when its
  /// pages close — the timeline (Trash, Archive) and the brief (Recurring).
  Future<void> refreshAfterSection() async {
    await _refresh();
    await _model.loadCommitments();
  }

  /// What the desktop rail reads and drives: the tags the list is narrowed to.
  Set<String> get activeTagIds => _model.selectedTagIds;
  Listenable get filterChanges => _model.filterChanges;

  /// Shows only the notes with [tagId], or all of them if that is already the
  /// one on show.
  Future<void> showOnlyTag(String tagId) {
    if (_searching) _exitSearch(restorePosition: false);
    if (_selecting) _endSelection();
    return _model.selectTags(
      _model.selectedTagIds.length == 1 && _model.selectedTagIds.contains(tagId)
          ? const {}
          : {tagId},
    );
  }

  Future<void> clearFilterForRail() {
    if (_searching) _exitSearch(restorePosition: false);
    if (_selecting) _endSelection();
    return _model.clearFilters();
  }

  // Search and filter commands share the timeline's existing state.

  /// Brings the field in and puts the cursor in it.
  ///
  /// Tapping the field itself does this, and so does Ctrl+F — the field lives
  /// at the top of the list permanently now, so a dedicated AppBar icon for it
  /// pointed at something already on screen.
  Future<void> revealSearch() async {
    // Behind the lock gate the search field would take the keyboard's
    // focus under an opaque sheet — see [openCapture] for the same rule.
    if (widget.locked) return;
    // Already searching with the cursor already in the field: this tap came
    // from the field itself — moving the caret, a paste, a second look — and
    // the search it would restart is the one already on screen. Re-running
    // it re-faded the results and re-billed the semantic round trip for a
    // query that never changed; the field's own edits debounce on their own.
    if (_searching && _searchFocus.hasFocus) {
      _searchFocus.requestFocus();
      return;
    }
    if (!_searching) {
      _homeOffsetBeforeSearch = _scroll.hasClients ? _scroll.offset : 0;
    }
    if (_scroll.hasClients && _scroll.offset > 0) {
      final duration = _scenicHome
          ? Duration.zero
          : NexMotion.of(context, NexMotion.standard);
      if (duration == Duration.zero) {
        _scroll.jumpTo(0);
      } else {
        await _scroll.animateTo(0, duration: duration, curve: NexMotion.curve);
      }
    }
    if (!mounted) return;
    _cardMorph.reset();
    _gridMotion.reset();
    _rebuild(() {
      _searching = true;
      _selected.clear();
    });
    _fadeInBody();
    _searchStarted = Stopwatch()..start();
    // After the frame: with the field switched off it is not in the list
    // until this setState puts it there, and a focus request aimed at a node
    // no widget has attached yet is simply dropped.
    await WidgetsBinding.instance.endOfFrame;
    if (!mounted || !_searching || widget.locked) return;
    _searchFocus.requestFocus();
    unawaited(_search.run());
  }

  void _submitSearch(String query) {
    unawaited(widget.preferences.rememberSearch(query));
    unawaited(_search.run());
  }

  /// Enters search mode and restores [view]'s saved query and filters in one
  /// step against the current library (K08).
  Future<void> openSavedView(SavedFilterView view) async {
    if (widget.locked) return;
    if (!_searching) {
      _homeOffsetBeforeSearch = _scroll.hasClients ? _scroll.offset : 0;
      if (_scroll.hasClients && _scroll.offset > 0) {
        final duration = _scenicHome
            ? Duration.zero
            : NexMotion.of(context, NexMotion.standard);
        if (duration == Duration.zero) {
          _scroll.jumpTo(0);
        } else {
          await _scroll.animateTo(
            0,
            duration: duration,
            curve: NexMotion.curve,
          );
        }
      }
      if (!mounted) return;
      _cardMorph.reset();
      _gridMotion.reset();
      _rebuild(() {
        _searching = true;
        _selected.clear();
      });
      _fadeInBody();
      _searchStarted = Stopwatch()..start();
    }
    await _applySavedView(view);
  }

  Future<void> _applySavedView(SavedFilterView view) async {
    _searchFocus.unfocus();
    await _search.applySavedView(view);
  }

  void _clearOrExitSearch() {
    if (_search.query.text.isEmpty) {
      _exitSearch();
    } else {
      _search.query.clear();
      unawaited(_search.run());
    }
  }

  void _exitSearch({bool restorePosition = true}) {
    _searchStarted = null;
    _searchFocus.unfocus();
    _search.clear();
    final restore = _homeOffsetBeforeSearch;
    _homeOffsetBeforeSearch = null;
    _rebuild(() => _searching = false);
    _fadeInBody();
    // Search replaced the list and started at its top. Coming back puts the
    // reader on the same note rather than at the top of what they were
    // reading — except when the exit is the first step of going somewhere
    // else (a tapped reminder), where [_spotlight] owns the scroll.
    if (restorePosition && restore != null) {
      // The scenic slot returns at full height on this layout. Position it
      // before paint so a deep return never flashes the mountain for a frame.
      if (_scenicHome &&
          _scroll.positions.length == 1 &&
          _scroll.offset != restore) {
        _scroll.jumpTo(restore);
      }
      _jumpHomeScrollAfterFrame(restore);
    }
  }

  /// The signature of the home filters that change which rows exist.
  String get _homeFilterKey => [
    _model.onlyCode ? 'code' : _model.selectedType?.name,
    (_model.selectedTagIds.toList()..sort()).join(','),
    _model.onlyUntagged,
    _model.onlyReminders,
  ].join('|');

  /// Keeps home's scroll in step with its filters: a filter opens at the top
  /// of its results, and clearing it returns to where the reader was.
  void _syncHomeScrollWithFilter() {
    final signature = _homeFilterKey;
    final active = _model.filtering;
    final previous = _homeFilterSignature;
    final wasActive = _homeFilterWasActive;
    _homeFilterSignature = signature;
    _homeFilterWasActive = active;
    if (previous == null || previous == signature || _searching) return;
    if (active) {
      if (!wasActive) {
        _homeOffsetBeforeFilter = _scroll.hasClients ? _scroll.offset : 0;
      }
      _positionFilter(0);
      return;
    }
    final restore = _homeOffsetBeforeFilter;
    _homeOffsetBeforeFilter = null;
    if (wasActive && restore != null) _positionFilter(restore);
  }

  // Set the offset before the first layout, or a full frame of unrelated
  // rows appears before the filter opens or returns to the saved place.
  void _positionFilter(double offset) {
    if (_scroll.positions.length != 1) return;
    final position = _scroll.position;
    if (position.userScrollDirection != ScrollDirection.idle) return;
    _homeScrollJump++;
    if ((position.pixels - offset).abs() > 0.5) position.jumpTo(offset);
  }

  /// Search replaces the scroll contents. Wait until Home has laid out
  /// its rows and the saved position is reachable again.
  void _jumpHomeScrollAfterFrame(double offset) {
    final generation = ++_homeScrollJump;
    double? lastMaxExtent;
    var settledFrames = 0;
    void attempt(int frame) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted || _searching || generation != _homeScrollJump) return;
        if (!_scroll.hasClients || _scroll.positions.length != 1) return;
        final position = _scroll.position;
        if (!position.hasContentDimensions) return;
        if (position.userScrollDirection != ScrollDirection.idle) return;
        final maxExtent = position.maxScrollExtent;
        final target = offset.clamp(position.minScrollExtent, maxExtent);
        if ((position.pixels - target).abs() > 0.5) {
          position.jumpTo(target);
          _updateStickyDay();
        }
        if (target >= offset - 0.5) return;
        if (lastMaxExtent != null && (maxExtent - lastMaxExtent!).abs() < 0.5) {
          settledFrames++;
          if (settledFrames >= 2) return;
        } else {
          settledFrames = 0;
        }
        lastMaxExtent = maxExtent;
        if (frame < 40) attempt(frame + 1);
      });
    }

    attempt(0);
  }

  Future<void> _selectTags(Set<String> tagIds) async {
    _tick();
    await _model.selectTags(tagIds);
  }

  Future<void> _selectType(NoteType? type, {bool code = false}) async {
    _tick();
    await _model.selectType(type, code: code);
  }

  Future<void> _selectOnlyReminders(bool only) async {
    _tick();
    await _model.selectOnlyReminders(only);
  }

  void _tick() => nexTick();

  Future<void> _clearFilters() async {
    _tick();
    await _model.clearFilters();
  }
}
