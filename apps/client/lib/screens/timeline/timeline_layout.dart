part of '../timeline_screen.dart';

/// The screen's frame: app bar, list and bottom bar.
extension _TimelineLayout on TimelineScreenState {
  double? _tagRowTopInViewport() {
    final tagRow = _stickyLine.currentContext?.findRenderObject();
    final viewport = _dissolve.boundary.currentContext?.findRenderObject();
    if (tagRow is! rendering.RenderBox ||
        viewport is! rendering.RenderBox ||
        !tagRow.attached ||
        !viewport.attached ||
        !tagRow.hasSize ||
        !viewport.hasSize) {
      return null;
    }
    final rowTop = tagRow.localToGlobal(Offset.zero, ancestor: viewport).dy;
    if (!rowTop.isFinite) return null;
    return rowTop <= 0 ? 0 : rowTop;
  }

  bool get _showsTagRow =>
      !NexDesktopScope.isDesktop(context) &&
      widget.preferences.showTagRow &&
      (_model.filterTags.isNotEmpty || _model.filtering);

  Widget _screen(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    // A wide window: the rail has the wordmark and the tags, and the notes are
    // a grid (docs/27-desktop.md).
    final desktop = NexDesktopScope.isDesktop(context);
    final cardInset = desktop ? _desktopGutter : nexCardInsetsFor(context).left;
    final cardRadius = desktop
        ? NexRadius.md
        : widget.preferences.timelineGrid ||
              NexCardDensity.of(context) == NexCardDensity.readable
        ? NexRadius.xl
        : NexRadius.lg;

    final glass = context.nexVisualStyle.liquidGlass;
    // The same condition the header uses to decide whether to draw the recap
    // at all. It decides here whether the pull is wired up, because the pull
    // exists to rewrite the recap and nothing else.
    final showSummary =
        !_searching &&
        _briefAvailable &&
        widget.preferences.showDaySummary &&
        (widget.preferences.briefStyle.usesModel ||
            (_model.all?.isNotEmpty ?? false) ||
            _model.commitments.isNotEmpty ||
            (_aiSummaryText?.trim().isNotEmpty ?? false));
    final otherFilters = _model.selectedType != null || _model.onlyReminders;
    // The row over the notes: what narrows them.
    // It is there for as long as it has something to say — tags to pick
    // from, or a filter that is on. With neither, a row holding just "All"
    // — always selected, narrowing nothing — was a whole band of the screen
    // saying nothing, and the filter button moves into the search field.
    final showTagRow = _lastTagRowVisible = _showsTagRow;
    final sponsor = _sponsorCard();
    final emptyHome = !_searching && _model.all != null && _model.notes.isEmpty;
    // On a phone the search field is the app bar's own (2.8.0): beside the
    // wordmark, where it stays put however far the list has moved. A wide
    // window keeps it as the list's first row, lined up with its grid.
    final searchInBar =
        !desktop && (widget.preferences.showSearchField || _searching);
    final screen = Scaffold(
      appBar: NexAppBar(
        // Transparent so the blur below has the list to work on rather than a
        // fill of the bar's own — see [NexGlassBar]. Null keeps the theme's
        // opaque colour everywhere else.
        backgroundColor: glass ? Colors.transparent : null,
        flexibleSpace: glass ? const NexGlassBar() : null,
        centerTitle: false,
        titleSpacing: NexSpacing.md,
        title: desktop
            ? null
            : LayoutBuilder(
                builder: (context, constraints) {
                  // The mark gives its room to the field as search opens:
                  // a query wants the whole width, and the screen is plainly
                  // still Nex. It also steps aside on a bar too narrow to
                  // hold both the mark and a usable field — a 320dp phone's
                  // title row — so the field is never left with a handful of
                  // pixels to type in. The field itself never drops.
                  const minSearchField = 180.0;
                  final markRoom =
                      16 *
                          NexBrand.wordBounds.width /
                          NexBrand.wordBounds.height +
                      NexSpacing.md +
                      NexSpacing.xs;
                  final markShown =
                      !_searching &&
                      (!searchInBar ||
                          constraints.maxWidth >= markRoom + minSearchField);
                  return Row(
                    children: [
                      NexInlineReveal(
                        shown: markShown,
                        child: Padding(
                          padding: const EdgeInsetsDirectional.only(
                            end: NexSpacing.md,
                          ),
                          child: _WordmarkTile(onTap: _scrollToTop),
                        ),
                      ),
                      if (searchInBar)
                        Expanded(
                          child: _quietWhilePicking(
                            NexSearchTapRegion(
                              searching: _searching,
                              controller: _search.query,
                              focusNode: _searchFocus,
                              filterCount: _search.activeFilterCount,
                              onClear: _clearOrExitSearch,
                              child: NexSearchPill(
                                anchor: _searchAnchor,
                                controller: _search.query,
                                focusNode: _searchFocus,
                                searching: _searching,
                                onTap: () => unawaited(revealSearch()),
                                onChanged: (_) => _search.schedule(),
                                onSubmitted: _submitSearch,
                                onClear: _clearOrExitSearch,
                                filterCount: _search.activeFilterCount,
                                onShowFilters: () => unawaited(
                                  nexShowSearchFilterSheet(
                                    context,
                                    search: _search,
                                    preferences: widget.preferences,
                                  ),
                                ),
                                // With no tag row to head, the timeline's own
                                // filter lives inside the field's end.
                                resting: showTagRow
                                    ? null
                                    : _FilterButton(
                                        inField: true,
                                        active: _model.filtering,
                                        onPressed: () {
                                          if (_claimedByOverlay()) return;
                                          unawaited(_pickFilters());
                                        },
                                      ),
                              ),
                            ),
                          ),
                        ),
                    ],
                  );
                },
              ),
        actions: [
          // First, so it never moves. The icons after it come and go with
          // settings — the search icon appears only when the field is off —
          // and a control that locks the library is the wrong one to have
          // slide under a thumb that was aiming at something else.
          //
          // None of them while searching: the field has the bar to itself.
          if (!_searching &&
              widget.preferences.appLockEnabled &&
              widget.onLock != null)
            IconButton(
              tooltip: l10n.securityLockNow,
              icon: const Icon(Icons.lock_outline),
              onPressed: () {
                if (widget.preferences.haptics) HapticFeedback.mediumImpact();
                widget.onLock!.call();
              },
            ),
          // The icon comes back exactly when the field it used to duplicate
          // is not on screen. It was removed because it pointed at something
          // already visible; with the field switched off, it is the only way
          // to search at all.
          if (!widget.preferences.showSearchField && !_searching)
            IconButton(
              tooltip: l10n.search,
              icon: const Icon(Icons.search),
              // Not in the middle of picking notes (2.8.6).
              onPressed: _selecting ? null : () => unawaited(revealSearch()),
            ),
          // With both the search field and the tag row off, the app bar keeps
          // filters and saved views reachable on both phone and desktop.
          if (!widget.preferences.showSearchField && !_searching && !showTagRow)
            _FilterButton(
              buttonKey: const ValueKey('home-filter-in-bar'),
              inField: true,
              enabled: !_selecting,
              active: desktop
                  ? (otherFilters || _model.onlyUntagged)
                  : _model.filtering,
              onPressed: () {
                if (_claimedByOverlay()) return;
                unawaited(_pickFilters());
              },
            ),
          if (!_searching)
            if (desktop)
              IconButton(
                tooltip: l10n.layoutTitle,
                icon: const Icon(Icons.dashboard_customize_outlined),
                onPressed: _selecting
                    ? null
                    : () => unawaited(_openHomeLayout()),
              )
            else
              Padding(
                padding: const EdgeInsetsDirectional.only(end: NexSpacing.sm),
                child: _profileMenu(l10n),
              ),
        ],
      ),
      // Android's back gesture leaves search before it leaves the screen.
      body: PopScope(
        // Never popped by the framework: what Back means here depends on
        // things that change without this screen rebuilding — above all an
        // update downloading in the background.
        canPop: false,
        onPopInvokedWithResult: (didPop, _) {
          if (didPop) return;
          // Picking several notes is left before anything else.
          if (_selecting) return _endSelection();
          if (_searching) return _exitSearch();
          // A filter still narrowing the list goes next: Back takes it off
          // before it takes the app off the screen. Leaving with it on meant
          // the next visit opened on a narrowed list whose reason was no
          // longer visible — and exiting outright felt like the Back key
          // ignoring two layers of state in one press.
          if (_model.filtering) return unawaited(_clearFilters());
          unawaited(_leave());
        },
        // The list keeps drawing all the way down, and stops *listening*
        // where the system's own navigation gestures begin. Without this the
        // two competed for the same upward drag at the bottom of the screen,
        // and which one won depended on the angle of the finger.
        //
        // Over the body, under the capture button: the FAB is a Scaffold slot
        // painted above this, so it stays tappable where the two overlap.
        child: Stack(
          children: [
            GestureDetector(
              behavior: HitTestBehavior.translucent,
              // A background tap dismisses an open overlay first, then can
              // end a selection. The selection bar has the named action
              // for screen readers.
              excludeFromSemantics: true,
              onTapUp: _onSelectionBackgroundTap,
              child: NotificationListener<ScrollNotification>(
                onNotification: (notification) {
                  // Only the timeline's own scroll, not a nested one. The tag
                  // row under the pinned header scrolls horizontally, and its
                  // notifications bubble through the viewport to here with a
                  // depth above zero: a horizontal drag there used to collapse
                  // the recap (its "pixels" read as the timeline's) and to
                  // ask page after page of the timeline past the window,
                  // because a tag row always has almost no extent left.
                  if (notification.depth != 0) return false;
                  // Scrolling dismisses an open card, the way every list with
                  // swipe actions behaves.
                  if (notification is ScrollStartNotification) {
                    _swipe.closeAll();
                  }
                  // Past 200 notes, this is the only thing that ever asks for
                  // the rest — nothing rendered the tail of a long timeline
                  // before this, it just never loaded.
                  if (notification.metrics.extentAfter < 600) _maybeLoadMore();
                  return false;
                },
                child: Center(
                  // One column, and the filter row is inside it. It used to be a
                  // sibling *above* this, so on a wide window the pills started at
                  // the window edge while the cards sat in a narrower column — two
                  // things that belong to each other, visibly unaligned.
                  child: ConstrainedBox(
                    constraints: BoxConstraints(
                      maxWidth: desktop
                          ? TimelineScreenState._desktopColumnWidth
                          : TimelineScreenState._timelineColumnWidth,
                    ),
                    // The pull rewrites the recap, and that is the only thing
                    // it does.
                    //
                    // For a long time there was no pull here at all, and the
                    // reasoning held: the timeline is a broadcast stream that
                    // every mutation path already re-fires, the filter row
                    // reloads on the same event, and "Sync now" lives in
                    // Settings where a sync server is configured. A pull that
                    // re-reads data which is already current does nothing,
                    // and this screen's own history says why that is worse
                    // than no gesture — the pull used to be "reveal the
                    // search field", and it was replaced precisely because it
                    // never revealed anything.
                    //
                    // The recap is the one thing on this screen that does not
                    // refresh itself, so it owns the pull gesture. When that
                    // gesture exists, sponsor recovery piggybacks on it too;
                    // the sponsor service keeps its own traffic limits.
                    child: NotificationListener<ScrollNotification>(
                      onNotification: _onScroll,
                      child: _ViewDissolveLayer(
                        dissolve: _dissolve,
                        deleteDust: desktop || _searching || widget.locked
                            ? null
                            : _deleteDust,
                        fade: _searchFade,
                        cardInset: cardInset,
                        cardRadius: cardRadius,
                        // The opening stays round above the tags until
                        // their actual top reaches the clipping shoulders.
                        topRevealFrom: showTagRow && !_searching
                            ? _tagRowTopInViewport
                            : null,
                        reclip: showTagRow && !_searching ? _scroll : null,
                        gridMotion:
                            (widget.preferences.timelineGrid || desktop) &&
                                !_searching
                            ? _gridMotion
                            : null,
                        child: _wrapInRefresh(
                          cardInset: cardInset,
                          cardRadius: cardRadius,
                          enabled:
                              showSummary &&
                              widget.preferences.briefStyle.usesModel,
                          child: CustomScrollView(
                            // Warm a little less than one screen in either
                            // direction, instead of building 900 logical px
                            // even on a short phone. The lazy slivers still
                            // prepare rows before they enter the viewport.
                            scrollCacheExtent: const ScrollCacheExtent.viewport(
                              0.75,
                            ),
                            controller: _scroll,
                            // Always scrollable, so a short list still bounces rather
                            // than feeling locked.
                            physics: _PinchHoldPhysics(
                              holding: () => _multiTouch,
                              parent: _pullRefresh.physics(
                                parent: const AlwaysScrollableScrollPhysics(),
                              ),
                            ),
                            slivers: [
                              // The day's header: the date and the greeting.
                              // It collapses to nothing rather than leaving the
                              // list, the same reason the headers below do.
                              SliverToBoxAdapter(
                                key: const ValueKey('timeline-header'),
                                child: NexTapGuarded(
                                  controller: _guard,
                                  child: _quietWhilePicking(
                                    NexAnimatedSize(
                                      duration: NexMotion.slow,
                                      child: _searching
                                          ? const SizedBox(
                                              width: double.infinity,
                                            )
                                          : desktop
                                          ? Padding(
                                              padding:
                                                  const EdgeInsets.symmetric(
                                                    horizontal:
                                                        _desktopGutter -
                                                        NexSpacing.md,
                                                  ),
                                              child: _header(l10n),
                                            )
                                          : _HeroRecede(
                                              scroll: _scroll,
                                              child: _header(l10n),
                                            ),
                                    ),
                                  ),
                                ),
                              ),
                              // A wide window keeps the field as the list's
                              // first row. Both headers are always in the list,
                              // keyed, and collapse to zero extent rather than
                              // leaving it: a sliver list that changes length
                              // while another sliver changes its pinning leaves
                              // the viewport painting a child it never laid
                              // out. Kept while a search is running even when
                              // it is switched off, or the field the app bar
                              // icon just asked for would not exist.
                              if (desktop &&
                                  (widget.preferences.showSearchField ||
                                      _searching))
                                SliverPersistentHeader(
                                  key: const ValueKey('search-header'),
                                  delegate: SearchFieldHeader(
                                    gutter: _desktopGutter,
                                    maxWidth: 560,
                                    extent:
                                        math.max(
                                          nexMinTapTarget,
                                          MediaQuery.textScalerOf(context)
                                                      .scale(16) *
                                                  1.5 +
                                              16,
                                        ) +
                                        NexSpacing.md * 2,
                                    anchor: _searchAnchor,
                                    controller: _search.query,
                                    focusNode: _searchFocus,
                                    searching: _searching,
                                    onTap: () => unawaited(revealSearch()),
                                    onChanged: (_) => _search.schedule(),
                                    onSubmitted: _submitSearch,
                                    onClear: _clearOrExitSearch,
                                    filterCount: _search.activeFilterCount,
                                    trailing: _quietWhilePicking(
                                      NexTapGuarded(
                                        controller: _guard,
                                        child: _FilterButton(
                                          round: true,
                                          active:
                                              otherFilters ||
                                              _model.onlyUntagged,
                                          onPressed: () =>
                                              unawaited(_pickFilters()),
                                        ),
                                      ),
                                    ),
                                    onShowFilters: () => unawaited(
                                      nexShowSearchFilterSheet(
                                        context,
                                        search: _search,
                                        preferences: widget.preferences,
                                      ),
                                    ),
                                  ),
                                ),
                              // The brief: the app reading the day back, right
                              // under the greeting it follows on from. Its own
                              // sliver, so a brief that comes and goes never
                              // renumbers a row of the list under it.
                              SliverToBoxAdapter(
                                key: const ValueKey('timeline-brief-slot'),
                                child: NexReveal(
                                  visible: showSummary,
                                  child: NexRefreshCompletion(
                                    pulse: _refreshPulse,
                                    // The brief listens to the model for itself:
                                    // a commitments-only change repaints the
                                    // card without rebuilding every note with it.
                                    child: _quietWhilePicking(
                                      ListenableBuilder(
                                        listenable: _model,
                                        builder: (context, _) =>
                                            _briefCard(l10n),
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                              // Tools pinned from the Tools page: one row of
                              // small live tiles closing the day's header.
                              // Always in the list, keyed, and collapsed to
                              // nothing in a search — that is about notes —
                              // for the reason the headers above are.
                              SliverToBoxAdapter(
                                key: const ValueKey('pinned-tools'),
                                child: _quietWhilePicking(
                                  PinnedTools(
                                    services: widget.services,
                                    preferences: widget.preferences,
                                    hidden: _searching,
                                  ),
                                ),
                              ),
                              // What the modules have falling due (2.8.4).
                              SliverToBoxAdapter(
                                key: const ValueKey('tool-dates-row'),
                                // Kept in place while notes are picked,
                                // only quieted (2.8.7): taking it away
                                // made the list jump under the finger.
                                child: _quietWhilePicking(
                                  NexToolDates(
                                    services: widget.services,
                                    preferences: widget.preferences,
                                    hidden: _searching,
                                  ),
                                ),
                              ),
                              // Now and then, one tip (2.8.4): keyed and
                              // collapsed to nothing, like the row above.
                              SliverToBoxAdapter(
                                key: const ValueKey('home-tip'),
                                child: _quietWhilePicking(
                                  NexHomeTip(
                                    preferences: widget.preferences,
                                    notes: _model.all ?? const <Note>[],
                                    hidden: _searching || widget.locked,
                                    onOpen: _openTipTarget,
                                  ),
                                ),
                              ),
                              // Keep the pinned sliver and sticky-day state
                              // when the first or last tag changes. With no
                              // filters the header becomes a hairline.
                              SliverPersistentHeader(
                                key: const ValueKey('filter-header'),
                                pinned: true,
                                delegate: _FilterRowHeader(
                                  roundPinnedEdge: showTagRow,
                                  cardInset: cardInset,
                                  cardRadius: cardRadius,
                                  visible: !_searching,
                                  lineKey: _stickyLine,
                                  below: TimelineStickyDay(
                                    day: _stickyDay,
                                    scroll: _scroll,
                                  ),
                                  extent: showTagRow
                                      ? TagFilterRow.heightFor(
                                          context,
                                          _TimelineHomeChrome._tagRowPadding,
                                        )
                                      : 1,
                                  child: showTagRow && !_searching
                                      ? NexTapGuarded(
                                          controller: _guard,
                                          child: _quietWhilePicking(
                                            _notesToolbar(l10n),
                                          ),
                                        )
                                      : const SizedBox.shrink(),
                                ),
                              ),
                              for (final sliver in _bodySlivers(l10n))
                                SliverFadeTransition(
                                  // The first pin inserts a shelf before the
                                  // source; retain that shelf's live list.
                                  key: sliver.key,
                                  opacity: _searchFadeIn,
                                  sliver: _PinchNoteRegion(
                                    onDown: (event) =>
                                        _pinchNotePointers.add(event.pointer),
                                    child: sliver,
                                  ),
                                ),
                              // And the sponsor goes last, under the notes.
                              // Nothing about a card that pays for itself earns
                              // the top of somebody's own page.
                              if (sponsor case final card?)
                                SliverToBoxAdapter(child: card),
                              // The capture button floats over the list, and on a
                              // device with a three-button navigation bar the system's
                              // own bar sits under that — the last card has to clear
                              // both, or it cannot be read or tapped.
                              // Empty states already reserve this space
                              // inside their fill sliver.
                              if (!emptyHome || sponsor != null)
                                SliverToBoxAdapter(
                                  child: SizedBox(
                                    height: nexDockClearance(context),
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
            // Fade moving cards into the page tone before they pass beneath
            // the dock. This keeps the actions readable without a black band
            // cutting across the bottom of the light or Comfort appearance.
            Positioned(
              left: 0,
              right: 0,
              bottom: 0,
              height: nexBottomScrim + nexBottomInset(context),
              // It thins with the dock it is there for: with only capture
              // left there is far less to keep readable, and the notes get
              // the bottom of the screen back.
              child: IgnorePointer(
                child: FadeTransition(
                  opacity: _dockReceded.drive(Tween(begin: 1.0, end: 0.3)),
                  child: const _BottomScrim(),
                ),
              ),
            ),
            const NexBottomGestureShield(),
          ],
        ),
      ),
      // The whole bottom bar goes in the Scaffold's floating slot, not in
      // `bottomNavigationBar`. A navigation bar is laid out *beside* the
      // body, so the list would stop at its top edge and the glass would
      // have nothing behind it but the page — the same mistake documented on
      // [NexGlassBar] for the top. Floating keeps the timeline running under
      // it, which is the only arrangement in which any of this is glass.
      floatingActionButtonLocation: FloatingActionButtonLocation.centerFloat,
      // This slot holds the whole dock, not a single circular FAB. Restoring
      // it after the keyboard closes must not rotate or scale the capsule.
      floatingActionButtonAnimator: FloatingActionButtonAnimator.noAnimation,
      // Capture is a timeline action. Left up while searching, the bar read
      // as part of the search flow itself rather than what it actually still
      // did — open a fresh note, unrelated to whatever was just searched.
      // It also gives way under any open keyboard — not only the search
      // field's: floating over a keyboard puts it in the typing's own
      // airspace. It returns at full size without an entrance animation.
      // The desktop's rail replaces the dock; the selection bar stays.
      floatingActionButton: (NexDesktopScope.isDesktop(context) && !_selecting)
          ? null
          : _TimelineDockSlot(
              child: _searching
                  ? null
                  : AnimatedSwitcher(
                      // The dock does not cross-fade into the selection bar: it
                      // gives way. The capsule leaving narrows and sinks, the one
                      // arriving rises and widens out of it, and the bar's buttons
                      // then land one after another (see [_StaggerIn]) — so the
                      // change reads as the same bar turning into a different
                      // tool rather than one picture swapped for another.
                      duration: NexMotion.of(context, NexMotion.morph),
                      reverseDuration: NexMotion.of(context, NexMotion.exit),
                      switchInCurve: NexMotion.curve,
                      switchOutCurve: NexMotion.exitCurve,
                      transitionBuilder: _morphTransition,
                      // Bottom-aligned: the selection bar carries a count above it,
                      // and centring the two would lift the capsule mid-change.
                      layoutBuilder: (current, previous) => Stack(
                        alignment: Alignment.bottomCenter,
                        children: [...previous, ?current],
                      ),
                      child: _selecting
                          ? KeyedSubtree(
                              key: const ValueKey('selection'),
                              child: _selectionBar(l10n),
                            )
                          : KeyedSubtree(
                              key: const ValueKey('dock'),
                              child: _bottomBar(l10n),
                            ),
                    ),
            ),
    );
    return _withNoteDepth(screen);
  }

  /// Back with nothing open on the home screen: leave the app — except
  /// that while an update downloads, Nex goes to the background the way
  /// Home sends it, because closing it stopped the download.
  Future<void> _leave() async {
    final navigator = Navigator.of(context);
    if (navigator.canPop()) {
      navigator.pop();
      return;
    }
    // An on-device model downloads the same way: closing the window would
    // stop it, going to the background does not.
    final downloading =
        (widget.updates?.isDownloading ?? false) ||
        ModelInstallController.instance.isRunning;
    if (downloading && await NexDownloadNotice.sendAppToBack()) {
      return;
    }
    await SystemNavigator.pop();
  }

  /// One dock along the bottom, with capture lifted above its quieter actions.
  ///
  /// Tools and recurring items stay to one side, library and settings
  /// to the other. The four destinations share a surface so the raised capture
  /// button is unmistakably the primary action.
  ///
  /// It mirrors in Persian like every other row in the app: the leading
  /// places (settings, library) sit on the right and the trailing ones
  /// (plan, modules) on the left, with capture between them either way.
  Widget _bottomBar(AppLocalizations l10n) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        // Only while the hold actually leads somewhere: with intelligence off
        // (the default) the taught gesture ends in the "turn it on" banner,
        // which is a strange first lesson. The hint waits until it can be
        // true.
        if (!widget.preferences.captureHoldHintSeen &&
            AiChatSheet.availableFor(widget.preferences))
          Builder(
            builder: (context) {
              final theme = Theme.of(context);
              final scheme = theme.colorScheme;
              return FadeTransition(
                opacity: _dockReceded.drive(Tween(begin: 1.0, end: 0.0)),
                child: Container(
                  constraints: const BoxConstraints(maxWidth: 260),
                  padding: const EdgeInsetsDirectional.fromSTEB(
                    NexSpacing.md,
                    NexSpacing.sm,
                    NexSpacing.xs,
                    0,
                  ),
                  margin: const EdgeInsets.only(bottom: NexSpacing.sm),
                  decoration: BoxDecoration(
                    color: scheme.inverseSurface,
                    borderRadius: BorderRadius.circular(NexRadius.xl),
                  ),
                  // The words are the lesson; the button is the exit — a
                  // "Got it" that was part of the sentence read as decoration
                  // and dismissed wherever in the capsule the finger landed.
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Flexible(
                        child: Text(
                          AppLocalizations.of(context).assistantHoldHint,
                          textAlign: TextAlign.center,
                          style: theme.textTheme.labelSmall?.copyWith(
                            color: scheme.onInverseSurface,
                          ),
                        ),
                      ),
                      TextButton(
                        onPressed: () =>
                            widget.preferences.dismissCaptureHoldHint(),
                        style: TextButton.styleFrom(
                          foregroundColor: scheme.inversePrimary,
                          padding: const EdgeInsets.symmetric(
                            horizontal: NexSpacing.sm,
                          ),
                          minimumSize: const Size(40, 40),
                          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                          textStyle: theme.textTheme.labelSmall?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        child: Text(AppLocalizations.of(context).gotIt),
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
        ValueListenableBuilder<bool>(
          valueListenable: _dockAway,
          builder: (context, away, _) => NexNavigationDock(
            recede: _dockMorph,
            away: away,
            leading: _settingsAndLibrary(l10n),
            // Hold capture for the assistant, or flick for a shortcut.
            capture: NexLongPressGlow(
              startDelay: CaptureFlick.assistantDelay,
              colors: nexAssistantSpectrum,
              onHoldStart: _tick,
              onTriggered: () {
                if (_claimedByOverlay()) return;
                unawaited(widget.preferences.dismissCaptureHoldHint());
                _openAssistant();
              },
              // Flicked sideways, a shortcut: see [CaptureFlick].
              child: CaptureFlick(
                preferences: widget.preferences,
                onShortcut: (shortcut) {
                  if (_claimedByOverlay()) return;
                  unawaited(runCaptureShortcut(shortcut));
                },
                builder: (context, glyph) => FloatingActionButton(
                  // No hero: a page's button never flies into another's (2.8.2).
                  heroTag: null,
                  key: _captureAnchor,
                  onPressed: () {
                    if (_claimedByOverlay()) return;
                    openCapture();
                  },
                  tooltip: l10n.capture,
                  child: glyph,
                ),
              ),
            ),
            trailing: _planAndModules(l10n),
          ),
        ),
      ],
    );
  }
}
