part of '../timeline_screen.dart';

/// Arriving from outside the list: the first-run tour, a tapped reminder,
/// widget or notification, and the update screen.
extension _TimelineNavigation on TimelineScreenState {
  /// Shows the walk-through once, after the first note exists.
  ///
  /// It used to open on the first timeline after onboarding, which put two
  /// tutorials back to back: five pages of introduction, then four stops of
  /// overlay, and only then somewhere to write. For an app whose whole claim
  /// is capture in seconds, the first thing a new install did was ask to be
  /// read.
  ///
  /// Waiting for a note inverts that. The first thing that happens is the
  /// thing the app is for, and the tour arrives when it has something to
  /// point at and something to explain — where the note just written went,
  /// and how to find it again — rather than describing an empty screen to
  /// someone who has not used it yet.
  ///
  /// An install that already has notes still sees it once, so this changes
  /// when it opens and not whether.
  ///
  /// In an overlay rather than as part of this screen's tree: it has to paint
  /// over the app bar and the capture button, both of which the `Scaffold`
  /// draws above its own body.
  void _maybeStartTour() {
    // Switched off, deliberately and at the top, rather than deleted.
    //
    // A four-stop walkthrough that arrives before anybody has done anything
    // and asks to be clicked through is a toll on the first launch, and the
    // one thing this app promises is that capture costs nothing. It was also
    // the source of two separate bugs about *when* it appears, which is a
    // lot of correctness spent on a screen most people dismiss.
    //
    // Everything it needs is still here — the anchors, the stops, the
    // overlay — so bringing it back, or bringing it back as something
    // somebody asks for from the guide rather than something that happens to
    // them, is one line.
    if (!nexFirstRunTourEnabled) return;
    if (!mounted || widget.preferences.tourComplete || _tour != null) return;
    // Null is "not loaded yet" rather than "empty" — see [_model.all]. Either way
    // there is nothing to point at, and the next load comes back here.
    if (_model.all?.isEmpty ?? true) return;
    // And only while the timeline is the screen being looked at. Both things
    // that make the tour due — a first note arriving on the stream, a cold
    // launch finishing its read — can land seconds after launch, by which
    // time somebody may well have opened Settings. The tour went up over the
    // sheet anyway and pointed at four controls that were not on the screen:
    // its stops measure `GlobalKey`s on *this* screen's widgets, which are
    // still laid out underneath, so nothing failed loudly. [didPopNext] asks
    // again when the timeline comes back.
    if (!_routeIsCurrent) return;
    final l10n = AppLocalizations.of(context);
    final overlay = Overlay.maybeOf(context);
    if (overlay == null) return;
    final entry = OverlayEntry(
      builder: (_) => FirstRunTour(
        onFinished: _endTour,
        stops: [
          TourStop(
            key: _captureAnchor,
            title: l10n.tourCaptureTitle,
            body: l10n.tourCaptureBody,
            radius: NexRadius.pill,
          ),
          TourStop(
            key: _searchAnchor,
            title: l10n.tourSearchTitle,
            body: l10n.tourSearchBody,
            radius: NexRadius.pill,
          ),
          TourStop(
            key: _libraryAnchor,
            title: l10n.tourLibraryTitle,
            body: l10n.tourLibraryBody,
            radius: NexRadius.pill,
          ),
          TourStop(
            key: _profileAnchor,
            title: l10n.tourSettingsTitle,
            body: l10n.tourSettingsBody,
            radius: NexRadius.pill,
          ),
        ],
      ),
    );
    _tour = entry;
    overlay.insert(entry);
  }

  void _endTour() {
    _tour?.remove();
    _tour = null;
    unawaited(widget.preferences.completeTour());
  }

  /// Points at the note a reminder was about.
  ///
  /// A search or a filter left over from last time would hide the very note
  /// the reminder just named, so both are cleared first — and so is the
  /// collapsed state of whichever date group holds it, since a folded group
  /// is the other way for a card to be absent from a list that contains it.
  /// [_spotlight], for a note a notification named. A reminder's note is
  /// already on the timeline and is pointed at at once; a scheduled note's
  /// may only now be arriving, so it is released first.
  ///
  /// [cold] is a tap that started the app. Its first frames are the busiest the
  /// screen ever has, and a scroll and a pulse that play through them are over
  /// before anyone is looking — so it waits for the screen to settle first.
  /// Under the app lock it waits for the unlock, then for the gate to clear.
  void _openArrived(String noteId, {bool cold = false}) {
    // A tapped reminder rings on its card until the card is opened: the
    // scroll and the blink say where it is, the bell says it is still asking.
    unawaited(widget.services.ring(noteId));
    if (widget.locked) {
      _arrivalHeld = noteId;
      return;
    }
    if (cold) {
      unawaited(
        Future<void>.delayed(const Duration(milliseconds: 700))
            .then((_) => mounted ? _openArrived(noteId) : null),
      );
      return;
    }
    if (_model.byId(noteId) != null) {
      _spotlight(noteId);
      return;
    }
    unawaited(_revealOrRecurring(noteId));
  }

  /// Not on the timeline yet: a scheduled note arriving, or — from a
  /// notification shown before 2.3.1, whose payload was a recurring item's
  /// bare id — a recurring item, which opens its page.
  Future<void> _revealOrRecurring(String noteId) async {
    await widget.services.releaseDueNotes();
    if (!mounted) return;
    if (_model.byId(noteId) == null &&
        (await widget.services.commitments()).any((c) => c.id == noteId)) {
      await _openRecurring();
      return;
    }
    _spotlight(noteId);
  }

  void _openModuleFromNotification(NexModuleTarget target) {
    if (!mounted) return;
    if (widget.locked) {
      _moduleArrivalHeld = target;
      return;
    }
    unawaited(
      nexOpenModuleNotification(
        context,
        target: target,
        services: widget.services,
        preferences: widget.preferences,
      ),
    );
  }

  /// A recurring item's reminder was tapped: its page, where it is ticked.
  /// Behind the lock its destination waits until the gate opens.
  Future<void> _openRecurring() async {
    if (!mounted) return;
    if (widget.locked) {
      _recurringArrivalHeld = true;
      return;
    }
    await _applyMetFromShade();
    if (!mounted) return;
    if (widget.locked) {
      _recurringArrivalHeld = true;
      return;
    }
    _surfaceTimeline();
    await RecurringScreen.show(context, services: widget.services);
    await _model.loadCommitments();
  }

  /// **Done** pressed on a recurring item's reminder: met when it was
  /// pressed, and the brief told.
  Future<void> _applyMetFromShade() async {
    if (await widget.services.applyMetFromShade() > 0 && mounted) {
      await _model.loadCommitments();
    }
  }

  /// Keeps the cards' bells in step with the shade: on arrival, on every
  /// return to the app, after a reminder button, and once a minute while the
  /// app is in front (a reminder can ring while it is open).
  void _wireRinging() {
    widget.services.ringing.addListener(_onRinging);
    widget.services.reminders.onAction = (noteId, action) {
      if (action == NexHabitNotificationActions.done) {
        unawaited(widget.services.applyHabitActions());
        return;
      }
      if (action != NexReminderActions.done) return;
      if (noteId.startsWith(NexReminderActions.commitmentPrefix)) {
        unawaited(_applyMetFromShade());
      } else {
        unawaited(widget.services.acknowledgeRinging(noteId));
      }
    };
    _syncRinging();
    widget.services.reminderCleared.addListener(_onReminderCleared);
    // A Done pressed while Nex was away is settled at launch, before this
    // screen listened.
    WidgetsBinding.instance.addPostFrameCallback((_) => _onReminderCleared());
  }

  /// Notes a "remove when done" reminder sent to Recently deleted (2.8.4):
  /// one banner says so, and its Undo brings them back as ordinary notes.
  void _onReminderCleared() {
    final ids = widget.services.reminderCleared.value;
    if (!mounted || ids.isEmpty) return;
    widget.services.reminderCleared.value = const [];
    final l10n = AppLocalizations.of(context);
    nexShowBanner(
      context,
      message: l10n.remindClearedNotes(ids.length),
      kind: NexBannerKind.done,
      actionLabel: l10n.undo,
      onAction: () => unawaited(widget.services.keepCleared(ids)),
    );
  }

  /// Whether nothing covers the timeline. True before the route is known.
  ///
  /// Read from the route [NexRouteProbe] handed over rather than from
  /// `ModalRoute.of(context)`, which would make the whole screen — every card
  /// on it — rebuild each time anything opens or closes over the timeline.
  bool get _routeIsCurrent => _route?.isCurrent ?? true;

  void _onRoute(ModalRoute<Object?>? route) {
    if (identical(route, _route)) return;
    nexRouteObserver.unsubscribe(this);
    _route = route;
    if (route is ModalRoute<void>) nexRouteObserver.subscribe(this, route);
  }

  void _unwireRinging() {
    _ringingSync?.cancel();
    widget.services.ringing.removeListener(_onRinging);
    widget.services.reminderCleared.removeListener(_onReminderCleared);
    widget.services.reminders.onAction = null;
    widget.services.reminders.onOpenRecurring = null;
    widget.services.reminders.onOpenModule = null;
  }

  void _syncRinging() {
    unawaited(widget.services.syncRinging());
    unawaited(_applyMetFromShade());
    unawaited(widget.services.applyHabitActions());
    _ringingSync?.cancel();
    _ringingSync = Timer.periodic(
      const Duration(minutes: 1),
      (_) => unawaited(widget.services.syncRinging()),
    );
  }

  void _onRinging() {
    if (mounted) _rebuild(() {});
  }

  /// The lock has just opened: points at the note a tap named while it was up,
  /// once the gate has finished leaving.
  void _resumeHeldArrival() {
    final os = _osArrivalHeld;
    _osArrivalHeld = null;
    final module = _moduleArrivalHeld;
    _moduleArrivalHeld = null;
    if (module != null) {
      WidgetsBinding.instance.addPostFrameCallback(
        (_) => _openModuleFromNotification(module),
      );
    }
    if (os != null) {
      WidgetsBinding.instance.addPostFrameCallback(
        (_) => mounted ? os() : null,
      );
    }
    if (_recurringArrivalHeld) {
      _recurringArrivalHeld = false;
      WidgetsBinding.instance.addPostFrameCallback(
        (_) => unawaited(_openRecurring()),
      );
    }
    final noteId = _arrivalHeld;
    _arrivalHeld = null;
    if (noteId == null) return;
    unawaited(
      Future<void>.delayed(const Duration(milliseconds: 500))
          .then((_) => mounted ? _openArrived(noteId) : null),
    );
  }

  /// What the platform asked for before this screen existed, and what it asks
  /// for from now on: shares refused, widget taps, a tapped download.
  void _wireOsRequests() {
    // Both halves of a share Nex would not keep, for the same reason as the
    // two lines above: it can arrive into a running app, or be the intent
    // that launched it — in which case the refusal already happened, during
    // bootstrap, with nothing on screen to say so.
    widget.osCapture?.onRejected = _sayTooLarge;
    widget.osCapture?.onDuplicateLink = _offerSharedDuplicate;
    if (widget.osCapture?.duplicateLinkNoteId != null) {
      WidgetsBinding.instance.addPostFrameCallback(
        (_) => _offerSharedDuplicate(),
      );
    }
    final refused = widget.osCapture?.takeRejection();
    if (refused != null) {
      WidgetsBinding.instance.addPostFrameCallback(
        (_) => _sayTooLarge(refused),
      );
    }
    // Both halves of a widget tap, in the same two worlds and for the same
    // reason: the Capture tile asks for the capture sheet, a Timeline row
    // asks for the note it is showing. A tap that cold-started the app
    // arrives while this screen is still being built, so it waits in the
    // bridge until there is something here to answer it.
    widget.osCapture?.onCaptureRequested = _openCaptureFromOs;
    widget.osCapture?.onCaptureModeRequested = _captureFromOs;
    // The platform keeps its own copy of this switch so the notification
    // survives a reboot; this makes the two agree after a restore or an
    // update.
    unawaited(
      QuickCaptureNotification.setEnabled(
        widget.preferences.quickCaptureNotification,
      ),
    );
    widget.osCapture?.onOpenNoteRequested = _openNoteFromOs;
    widget.osCapture?.onRecapRefreshRequested = _refreshRecapFromOs;
    widget.osCapture?.onOpenTimelineRequested = _openTimelineFromOs;
    widget.osCapture?.onOpenCycleRequested = _openCycleFromOs;
    widget.osCapture?.onOpenPlanRequested = _openPlanFromOs;
    final requested = widget.osCapture?.takeRequest();
    if (requested != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        switch (requested.kind) {
          case PendingOsRequestKind.refreshRecap:
            _refreshRecapFromOs();
          case PendingOsRequestKind.capture:
            if (requested.captureMode case final mode?) {
              _captureFromOs(mode);
            } else {
              _openCaptureFromOs();
            }
          case PendingOsRequestKind.openTimeline:
            _openTimelineFromOs();
          case PendingOsRequestKind.openCycle:
            _openCycleFromOs();
          case PendingOsRequestKind.openNote:
            _openNoteFromOs(requested.noteId!);
          case PendingOsRequestKind.openPlan:
            _openPlanFromOs(requested.planEntryId);
        }
      });
    }
  }

  void _offerSharedDuplicate() {
    if (!mounted) return;
    final bridge = widget.osCapture;
    final id = bridge?.duplicateLinkNoteId;
    if (widget.locked || _duplicateShareShowing || id == null) return;
    _duplicateShareShowing = true;
    unawaited(() async {
      try {
        final choice = await nexAskDuplicateLink(
          context,
          discardLabel: AppLocalizations.of(context).duplicateLinkDiscardShare,
          hasDraftDetails: bridge!.duplicateLinkHasCaption,
        );
        if (!mounted) return;
        // The app may have locked while Android was in the background.
        if (widget.locked && choice != null) return;
        await bridge.resolveDuplicateLink(
          saveCopy: choice == DuplicateLinkChoice.copy,
          openExisting: choice == DuplicateLinkChoice.open,
          discard: choice == DuplicateLinkChoice.discard,
        );
        if (choice == DuplicateLinkChoice.open) {
          _surfaceTimeline();
          await _openDuplicateLink(id);
        }
      } catch (_) {
        if (mounted) {
          final l10n = AppLocalizations.of(context);
          nexShowBanner(
            context,
            message: l10n.captureFailed,
            kind: NexBannerKind.failed,
            actionLabel: l10n.retry,
            onAction: _offerSharedDuplicate,
          );
        }
        return;
      } finally {
        _duplicateShareShowing = false;
      }
      // Resolving one may have uncovered another inbox item.
      if (mounted) _offerSharedDuplicate();
    }());
  }

  Future<void> _openDuplicateLink(String id) async {
    final note = await widget.services.getById(id);
    if (!mounted || widget.locked) return;
    if (note?.type != NoteType.link) {
      nexShowBanner(
        context,
        message: AppLocalizations.of(context).noteNotFound,
      );
      return;
    }
    // Opening from a duplicate prompt does not answer a ringing reminder or
    // clear a note whose reminder was marked "remove when done".
    final opened = await _showTimelineNote(id, note: note);
    final result = opened.result;
    if (mounted && result == DetailResult.deleted && note != null) {
      await deleteWithUndo(note);
    }
  }

  void _spotlight(String noteId) {
    if (!mounted) return;
    // A tapped reminder is an OS surface like any other: it means "show me
    // this note", and it cannot do that from underneath Settings. Search
    // closes without restoring home's old offset: the spotlight scrolls.
    _surfaceTimeline(restoreSearchPosition: false);
    _rebuild(() {
      _spotlightId = noteId;
      _spotlightReady = false;
    });
    unawaited(_revealSpotlight(noteId).catchError((Object _) {}));
  }

  Future<void> _revealSpotlight(String noteId) async {
    final l10n = AppLocalizations.of(context);
    final reducedMotion = MediaQuery.disableAnimationsOf(context);
    final desktop = NexDesktopScope.isDesktop(context);
    final generation = ++_revealGeneration;
    bool current() =>
        mounted && generation == _revealGeneration && _spotlightId == noteId;
    // The spotlighted note is the destination: do not restore a pre-filter
    // scroll offset when lifting filters to reveal it.
    _homeOffsetBeforeFilter = null;
    await _model.clearFilters();
    if (!current()) return;
    // A grouped card has no anchor on Home. Reveal it in its own sheet,
    // leaving the ringing reminder unanswered until the user actually opens it.
    if (!desktop && _model.groupedHome) {
      final index = widget.services.homeFolders;
      final owner = index.owner[noteId];
      final folder = owner == null ? null : index.find(owner);
      if (folder != null && folder.visible.contains(noteId)) {
        _rebuild(() => _spotlightId = null);
        await _openFolder(folder, spotlight: noteId);
        return;
      }
    }
    if (!await _model.ensureLoaded(noteId) || !current()) return;
    final note = _model.byId(noteId);
    final shelf = note == null ? null : await _revealShelf(note);
    if (!current()) return;
    final key = note == null
        ? null
        : shelf ??
              NexTimelineDateGroups(
                widget.clock(),
                l10n,
                solar: widget.preferences.solarCalendar,
              ).bucketFor(note).$1;
    if (key != null && _model.collapsedGroups.contains(key)) {
      await _toggleGroup(key);
    }
    await WidgetsBinding.instance.endOfFrame;
    if (!current() || !_scroll.hasClients) return;
    // Start at a lower-bound estimate. Headers, footnotes and expanded cards
    // can only add height, then viewport steps materialize the lazy target.
    final visible = desktop ? _model.notes : _model.homeNotes;
    final index = visible.indexWhere((n) => n.id == noteId);
    if (_spotlightAnchor.currentContext == null && index >= 0) {
      final estimate = widget.preferences.timelineGrid
          ? _gridOffsetEstimate(index)
          : _listOffsetEstimate(index);
      _scroll.jumpTo(estimate.clamp(0.0, _scroll.position.maxScrollExtent));
      await WidgetsBinding.instance.endOfFrame;
    }
    // The estimated sliver extent can itself change as rows are laid out.
    // If an estimate overshot, restart from the top once; no eager full list.
    var restarted = false;
    for (var step = 0; current() && step <= _model.notes.length + 10; step++) {
      final anchor = _spotlightAnchor.currentContext;
      if (anchor != null && anchor.mounted) {
        await Scrollable.ensureVisible(
          anchor,
          duration: reducedMotion ? Duration.zero : NexMotion.slow,
          curve: NexMotion.curve,
          alignment: 0.3,
        );
        if (current()) _rebuild(() => _spotlightReady = true);
        return;
      }
      if (!_scroll.hasClients) return;
      final position = _scroll.position;
      final next = (position.pixels + position.viewportDimension * 0.8).clamp(
        0.0,
        position.maxScrollExtent,
      );
      if (next <= position.pixels) {
        if (restarted) return;
        restarted = true;
        _scroll.jumpTo(0);
      } else {
        _scroll.jumpTo(next);
      }
      await WidgetsBinding.instance.endOfFrame;
    }
  }

  /// Re-checks whether the walk-through is due, after the frame.
  ///
  /// Called from both paths that can produce the first note: the initial load
  /// for an install that already has some, and the stream for the capture
  /// that has just made one. After the frame because each stop measures a
  /// real widget, which has to have been laid out first.
  void _tourWhenReady() {
    if (widget.preferences.tourComplete || _tour != null) return;
    WidgetsBinding.instance.addPostFrameCallback((_) => _maybeStartTour());
  }

  /// FR-4 filter chips. TagFilterRow shipped in packages/ui, complete and
  /// covered by its own test, but nothing ever imported it — the timeline had
  /// no way to filter at all.
  ///
  /// Built from usage counts rather than the bare tag list: a tag nothing is
  /// tagged with anymore (its last note deleted, or created and never used)
  /// was still showing up as a pill that filtered to an empty list.
  /// Opens the update screen, from a tap on the download's notification.
  ///
  /// The installer is already on disk by then, so this lands on Install —
  /// which is the whole point of the notification saying it is ready.
  void _openUpdate() {
    final service = widget.updates;
    if (service == null || !mounted) return;
    // From a notification, so the same rule as every other OS surface: the
    // sheet opens on the timeline, not on top of wherever the app was left.
    _surfaceTimeline();
    unawaited(
      UpdateSheet.show(
        context,
        haptics: widget.preferences.haptics,
        service: service,
      ),
    );
  }

  /// Brings the timeline itself to the front, before an OS surface acts on
  /// it.
  ///
  /// Every path below arrives from outside the app — a widget, a
  /// notification — and lands on this screen because this is where the
  /// answer lives. But "this screen" was not necessarily what was on screen:
  /// Android resumes a task exactly as it was left, so somebody whose last
  /// act in Nex was opening Settings tapped a widget and arrived in Settings,
  /// with the sheet the tap asked for opening behind it or not at all.
  ///
  /// So anything stacked over the timeline is dismissed first. That is the
  /// same thing the system back gesture does to those routes, one at a time,
  /// and it discards nothing the back gesture would have kept — a capture in
  /// progress is already saved, and an editor that has not been saved is
  /// already thrown away by a back press. Nothing is dismissed when the
  /// timeline is already what is showing, which is the ordinary case.
  void _surfaceTimeline({bool restoreSearchPosition = true}) {
    final navigator = Navigator.of(context);
    if (navigator.canPop()) navigator.popUntil((route) => route.isFirst);
    if (_searching) _exitSearch(restorePosition: restoreSearchPosition);
    if (_selecting) _endSelection();
  }

  /// A plain tap on a widget: no errand, just the app.
  ///
  /// It does exactly the surfacing above and nothing else — which is the
  /// whole of what was missing, and why this looks like an empty method.
  void _openTimelineFromOs() {
    if (!mounted) return;
    _surfaceTimeline();
  }

  /// A Cycle widget: «Cycle» itself, on top of the timeline — or just the
  /// timeline when Cycle has been turned off since the widget was placed.
  void _openCycleFromOs() {
    if (!mounted) return;
    if (widget.locked) {
      _osArrivalHeld = () {
        _openCycleFromOs();
      };
      return;
    }
    _surfaceTimeline();
    if (!widget.preferences.cycleEnabled) return;
    unawaited(
      Navigator.of(context).push(
        NexPageRoute<void>(
          builder: (_) => CycleScreen(
            services: widget.services,
            preferences: widget.preferences,
          ),
        ),
      ),
    );
  }

  void _openPlanFromOs(String? entryId) {
    if (!mounted) return;
    if (widget.locked) {
      _osArrivalHeld = () => _openPlanFromOs(entryId);
      return;
    }
    _surfaceTimeline();
    unawaited(
      _openDockPage(
        RecurringScreen(
          services: widget.services,
          asPlan: true,
          initialPlanEntryId: entryId,
        ),
      ),
    );
  }

  void _openCaptureFromOs() {
    if (!mounted) return;
    if (widget.locked) {
      _osArrivalHeld = () {
        _openCaptureFromOs();
      };
      return;
    }
    _surfaceTimeline();
    unawaited(openCapture());
  }

  /// A quick-capture notification button, or one of the Timeline widget's
  /// capture row: straight to the kind it names.
  void _captureFromOs(OsCaptureMode mode) {
    if (!mounted) return;
    if (widget.locked) {
      _osArrivalHeld = () {
        _captureFromOs(mode);
      };
      return;
    }
    _surfaceTimeline();
    switch (mode) {
      case OsCaptureMode.text:
        unawaited(openCapture());
      case OsCaptureMode.voice:
        unawaited(openCapture(kind: CaptureKind.voice));
      case OsCaptureMode.photo:
        unawaited(capturePhoto(ImageSource.camera));
      case OsCaptureMode.gallery:
        unawaited(capturePhoto(ImageSource.gallery));
      case OsCaptureMode.checklist:
        unawaited(openCapture(kind: CaptureKind.checklist));
    }
  }

  void _openNoteFromOs(String noteId) {
    if (!mounted) return;
    if (widget.locked) {
      _osArrivalHeld = () {
        _openNoteFromOs(noteId);
      };
      return;
    }
    _surfaceTimeline();
    unawaited(_openNoteById(noteId));
  }

  /// Compatibility with a launcher PendingIntent saved by an older Nex.
  void _refreshRecapFromOs() {
    if (!mounted) return;
    // The card that is about to spin has to be the card in front of you.
    _surfaceTimeline();
    unawaited(_loadAiSummary(force: true));
  }
}
