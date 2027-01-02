part of '../timeline_screen.dart';

/// The list itself: the header, date groups, folding, pinch
/// and the filter sheet.
extension _TimelineBody on TimelineScreenState {
  /// Everything this screen shows, read again.
  /// Syncing is part of it only when a server is configured, and its failure
  /// is reported without taking the local reload down with it: the notes on
  /// this device are the point, and they reloaded either way.
  Future<void> _refresh() async {
    await Future.wait([
      widget.services.refreshTimeline(),
      _model.loadFilterTags(),
    ]);
    if (widget.services.textSyncConnected) {
      await widget.services.syncTextNow();
      if (mounted) await _model.loadFilterTags();
    }
  }

  /// The content filter, behind the mockup's icon button.
  Future<void> _pickFilters() async {
    final l10n = AppLocalizations.of(context);
    final savedViews = widget.preferences.savedFilterViews;
    final chosen = await nexShowSheet<SavedFilterView>(
      context: context,
      builder: (ctx) => ListenableBuilder(
        listenable: _model.filterChanges,
        builder: (_, _) => SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              ListTile(
                title: Text(
                  l10n.filters,
                  style: Theme.of(context).textTheme.titleLarge,
                ),
                trailing: _model.filtering
                    ? TextButton(
                        key: const ValueKey('home-filter-clear'),
                        onPressed: _clearFilters,
                        child: Text(l10n.clearFilters),
                      )
                    : null,
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: NexSpacing.md),
                child: _contentFilters(ctx, l10n),
              ),
              if (savedViews.isNotEmpty) ...[
                const Divider(height: 1),
                Padding(
                  padding: const EdgeInsetsDirectional.fromSTEB(
                    NexSpacing.md,
                    NexSpacing.sm,
                    NexSpacing.md,
                    NexSpacing.xs,
                  ),
                  child: Text(
                    l10n.savedViews,
                    style: Theme.of(ctx).textTheme.labelLarge?.copyWith(
                      color: Theme.of(ctx).colorScheme.onSurfaceVariant,
                    ),
                  ),
                ),
                for (final view in savedViews)
                  Builder(
                    builder: (tileCtx) {
                      final summary = nexSavedViewSummary(
                        tileCtx,
                        view,
                        _search.allTags,
                      );
                      final showSub =
                          summary.isNotEmpty &&
                          summary != view.name &&
                          summary != '“${view.name}”';
                      return ListTile(
                        key: ValueKey('home-filter-saved-view-${view.id}'),
                        leading: Icon(
                          view.filterCount > 0
                              ? Icons.bookmarks_outlined
                              : Icons.bookmark_outline,
                        ),
                        title: Text(
                          view.name,
                          textDirection: nexDirectionOf(view.name),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        subtitle: showSub
                            ? Text(
                                summary,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              )
                            : null,
                        onTap: () => Navigator.pop(ctx, view),
                      );
                    },
                  ),
              ],
            ],
          ),
        ),
      ),
    );
    if (chosen != null && mounted) await openSavedView(chosen);
  }

  Widget _contentFilters(BuildContext context, AppLocalizations l10n) {
    final scheme = Theme.of(context).colorScheme;
    Widget option(String key, String label, IconData icon) {
      final picked = switch (key) {
        'all' => !_model.hasContentFilter,
        'folders' => _model.foldersOnly,
        _ => _model.content.contains(key),
      };
      return NexFilterPill(
        key: ValueKey('home-content-$key'),
        label: label,
        icon: icon,
        picked: picked,
        tint: nexNoteTypeTint(key, scheme),
        compact: true,
        onTap: () {
          _tick();
          unawaited(switch (key) {
            'all' => _model.clearFilters(),
            'folders' => _model.clearFilters(folders: true),
            _ => _model.toggleContent(key),
          });
        },
      );
    }

    return LayoutBuilder(
      builder: (context, box) {
        final two =
            box.maxWidth >= 280 &&
            MediaQuery.textScalerOf(context).scale(14) <= 19;
        Widget grid(List<Widget> items) => Wrap(
          spacing: NexSpacing.sm,
          runSpacing: NexSpacing.sm,
          children: [
            for (final item in items)
              SizedBox(
                width: two ? (box.maxWidth - NexSpacing.sm) / 2 : box.maxWidth,
                child: item,
              ),
          ],
        );
        return Column(
          children: [
            grid([
              option('all', l10n.all, Icons.all_inclusive),
              option('folders', l10n.homeFoldersLabel, Icons.folder_outlined),
            ]),
            Padding(
              padding: const EdgeInsets.symmetric(vertical: NexSpacing.sm),
              child: Row(
                children: [
                  Text(
                    l10n.homeContentType,
                    style: Theme.of(context).textTheme.labelMedium,
                  ),
                  const SizedBox(width: NexSpacing.sm),
                  const Expanded(child: Divider(height: 1)),
                ],
              ),
            ),
            grid([
              for (final type in nexShelfTypeOrder)
                option(
                  type.wireName,
                  nexNoteTypeFilterLabel(l10n, type.wireName),
                  nexNoteTypeIcon(
                    type == NoteType.photo ? 'media' : type.wireName,
                  ),
                ),
              option('code', l10n.code, Icons.code_rounded),
              option('reminder', l10n.filterHasReminder, Icons.alarm),
            ]),
          ],
        );
      },
    );
  }

  /// Everything above the search field: the greeting, the generated headline,
  /// and the recap card.
  ///
  /// Which of those appear depends on what is configured, and the four cases
  /// are the whole design:
  ///
  /// - nothing set up at all — no header, just the search field, as before;
  /// - a name but no AI — the greeting *is* the headline, at headline size,
  ///   and holding it re-rolls the phrasing;
  /// - AI but no name — the generated line alone;
  /// - both — the greeting small above, the generated line large below.
  ///
  /// The whole text block is one tap target rather than two: they read as one
  /// paragraph, and a refresh that only fires on the second of two adjacent
  /// lines is a refresh people report as broken.
  Widget _header(AppLocalizations l10n) {
    final theme = Theme.of(context);
    final showGreeting = widget.preferences.showGreeting;
    final greeting = showGreeting
        ? _greeting(l10n, aiPhrase: _greetingPhrase())
        : null;
    // The line is there either because there is a greeting to say or because
    // a provider is going to write one — the slot is a skeleton first and
    // text second, rather than appearing from nowhere later and pushing the
    // card below it down.
    final showLine = showGreeting && (greeting != null || _aiHeaderAvailable);
    // The brief used to live here too. It is its own card now, in the slot
    // above the notes — see [_briefCard].
    if (!showLine) return const SizedBox.shrink();
    // The greeting has its own face: Fraunces in English and Dastkhat Bar in
    // Persian. The date above it keeps the normal compact label.
    final persian = Localizations.localeOf(context).languageCode == 'fa';
    final compact = MediaQuery.sizeOf(context).height < 700;
    final headlineStyle = TextStyle(
      fontFamily: persian ? 'DastkhatBar' : 'Fraunces',
      fontFamilyFallback: const ['Vazirmatn', 'Inter'],
      fontSize: persian ? (compact ? 23 : 26) : (compact ? 24 : 28),
      fontWeight: FontWeight.w400,
      height: persian ? 1.3 : 1.2,
      color: theme.colorScheme.onSurface,
    );
    // The generated line has a slot as soon as there is a provider: it is a
    // skeleton first and text second, rather than appearing from nowhere and
    // pushing the card down once the request lands.
    final hasHeadlineSlot = _aiHeaderAvailable && showGreeting;

    return Padding(
      padding: EdgeInsets.fromLTRB(
        NexSpacing.md,
        MediaQuery.sizeOf(context).height < 700 ? NexSpacing.xs : NexSpacing.sm,
        NexSpacing.md,
        0,
      ),
      child: Column(
        // Stretch, so the tappable text block spans the column and the
        // centring inside it has something to centre against — sized to its
        // own content it would sit at one edge no matter how it aligned its
        // children. The card below wants the full width anyway.
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (showLine)
            NexTappable(
              onTap: () {},
              onLongPress: _refreshHeadline,
              semanticLabel: l10n.aiHeadlineRefresh,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(NexRadius.lg),
              ),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: NexSpacing.xs,
                  vertical: NexSpacing.sm,
                ),
                // One line, and now genuinely one. It used to be the greeting
                // and a separate generated sentence joined by an em dash, which
                // read as two openings competing — "The quiet hours, Saeed —
                // Midnight code audits taste like stale glue." The model now
                // writes the greeting itself and the name is added locally, so
                // there is one thought here instead of two.
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _TodayLine(
                      solar: widget.services.solarCalendar,
                      now: widget.clock(),
                    ),
                    const SizedBox(height: NexSpacing.xs),
                    _GreetingLine(
                      text: greeting ?? '',
                      loading: hasHeadlineSlot && _aiHeadlineLoading,
                      style: headlineStyle,
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }

  /// A finger off the list. The gesture stays a multi-touch one until the
  /// last finger is up, so the finger left behind after a pinch cannot turn
  /// into a pull.
  void _pinchLift(PointerEvent event) {
    _pinchPointers.remove(event.pointer);
    _pinchNotePointers.remove(event.pointer);
    // After this event, not during it: the scroll view ends its drag on the
    // same lift, after this listener has seen it, and the fling it starts
    // must still find the list held — see `_PinchHoldPhysics`.
    if (_pinchPointers.isEmpty) {
      scheduleMicrotask(() {
        if (_pinchPointers.isEmpty) _multiTouch = false;
      });
    }
  }

  void _pinchMove(PointerMoveEvent event) {
    if (!_pinchPointers.containsKey(event.pointer)) return;
    _pinchPointers[event.pointer] = event.localPosition;
    if (_pinchPointers.length != 2 ||
        _pinchApplied ||
        _selecting ||
        _searching ||
        _model.notes.isEmpty ||
        !_pinchNotePointers.containsAll(_pinchPointers.keys)) {
      return;
    }
    final points = _pinchPointers.values.toList();
    final distance = (points[0] - points[1]).distance;
    final initial = _pinchDistance;
    if (initial == null || initial < 40) {
      _pinchDistance = distance;
      return;
    }
    final scale = distance / initial;
    if (scale > .80 && scale < 1.25) return;
    _pinchApplied = true;
    nexBump();
    // The headings on screen now — days, or shelves by kind or tag. It used
    // to be a fixed list of day keys: arranged by kind or tag, a pinch in
    // folded nothing, and a pinch out opened every shelf (2.7.1). Folds
    // remembered for headings not on screen are left as they are.
    final shown = {
      for (final group in _rowsCache._groups ?? const <_NoteGroup>[]) group.key,
      // By day, every day there can be, as before: a day that is not on
      // screen yet is folded too, and comes in folded.
      if (widget.preferences.timelineArrangement ==
          NexTimelineArrangement.time) ...const {
        'pinned',
        'today',
        'yesterday',
        'week',
        'month',
        'older',
      },
    };
    final before = _model.collapsedGroups;
    unawaited(
      _foldAll(scale < 1 ? {...before, ...shown} : before.difference(shown)),
    );
  }

  /// A tap or pinch changes the fold target immediately. Reversing a group
  /// reuses its current progress, even if a previous animation is still on.
  Future<void> _foldAll(Set<String> folded) async {
    final before = _model.collapsedGroups;
    final changed = {
      ...folded.difference(before),
      ...before.difference(folded),
    };
    if (changed.isEmpty) return;
    final duration = NexMotion.of(context, NexMotion.standard);
    final moving = <String, AnimationController>{};
    for (final group in _rowsCache._groups ?? const <_NoteGroup>[]) {
      final key = group.key;
      if (!changed.contains(key)) continue;
      if (duration == Duration.zero) {
        _groupFolds.remove(key)?.dispose();
        continue;
      }
      moving[key] = _groupFolds.putIfAbsent(
        key,
        () => AnimationController(
          vsync: this,
          duration: duration,
          value: before.contains(key) ? 0 : 1,
        ),
      );
    }
    _model.setCollapsedGroups(folded);
    await Future.wait([
      for (final entry in moving.entries)
        _finishGroupFold(
          entry.key,
          entry.value,
          closing: folded.contains(entry.key),
        ),
    ]);
    if (!mounted) return;
    // No scroll notification accompanies the new heading position.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _updateStickyDay();
    });
  }

  Future<void> _finishGroupFold(
    String key,
    AnimationController progress, {
    required bool closing,
  }) async {
    try {
      await (closing
              ? progress.animateBack(0, curve: NexMotion.curve)
              : progress.animateTo(1, curve: NexMotion.curve))
          .orCancel;
    } on TickerCanceled {
      return;
    }
    if (!mounted || !identical(_groupFolds[key], progress)) return;
    // The settled group's reveal hands back to the viewport's own layout,
    // and its scope drops the body it was holding open. Only that group's
    // own sliver hears this — no card anywhere rebuilds for a fold settling.
    _groupFolds.remove(key);
    _groupFoldPulse.value++;
    progress.dispose();
  }

  Widget _groupBody(_NoteGroup group, Widget sliver) => _GroupReveal(
    key: ValueKey('group-body-${group.key}'),
    progress: _groupFolds[group.key] ?? kAlwaysCompleteAnimation,
    morph: _cardMorph,
    group: group.key,
    sliver: sliver,
  );

  Widget _trackPinch({required Widget child}) => Listener(
    onPointerDown: (event) {
      _pinchPointers[event.pointer] = event.localPosition;
      if (_pinchPointers.length >= 2) _multiTouch = true;
      if (_pinchPointers.length == 2) {
        final points = _pinchPointers.values.toList();
        _pinchDistance = (points[0] - points[1]).distance;
        _pinchApplied = false;
      }
    },
    onPointerMove: _pinchMove,
    onPointerUp: _pinchLift,
    onPointerCancel: _pinchLift,
    child: child,
  );

  Future<void> _refreshBrief() async {
    if (!_briefAvailable ||
        !widget.preferences.showDaySummary ||
        widget.locked) {
      return;
    }
    _tick();
    _rebuild(() => _briefRefreshTurns++);
    await _loadAiSummary(force: true, manual: true);
  }

  /// The dot on the Settings shortcut, or nothing.
  ///
  /// Rebuilt from the update service rather than from this screen's state, so
  /// a check that finishes while the timeline is idle still shows.
  Widget? _updateDot(AppLocalizations l10n) {
    final service = widget.updates;
    if (service == null) return null;
    return AnimatedBuilder(
      animation: service,
      builder: (context, _) => service.hasUpdate
          // TalkBack users get the one fact the dot carries — the only
          // update signal in the app was invisible to them.
          ? Semantics(
              label: l10n.updateAvailableBadge,
              child: const ExcludeSemantics(child: NexBadgeDot()),
            )
          : const SizedBox.shrink(),
    );
  }

  /// Whatever belongs under the chrome: results, skeletons, an empty state, or
  /// the timeline itself.
  List<Widget> _bodySlivers(AppLocalizations l10n) {
    if (_searching) {
      // Words typed and the keyboard up: a touch on a result only puts the
      // keyboard away, so a result is never opened by the touch meant to
      // close it. The touch passes through to the app's keyboard dismisser.
      // Scrolling the results still works.
      return searchResultSlivers(
        context: context,
        search: _search,
        preferences: widget.preferences,
        holdWhileKeyboardOpen: _search.query.text.trim().isNotEmpty,
        wrapCard: _searchFolderMenu,
        onUseSaved: (query) {
          _search.query.value = TextEditingValue(
            text: query,
            selection: TextSelection.collapsed(offset: query.length),
          );
          _searchFocus.unfocus();
          unawaited(_search.run());
        },
        onSelectView: (view) => unawaited(_applySavedView(view)),
        onOpen: (note) {
          unawaited(widget.preferences.rememberSearch(_search.query.text));
          if (_searchStarted case final started?) {
            NexMetrics.shared.record(NexMetric.searchToOpen, started.elapsed);
            _searchStarted = null;
          }
          // The field gives up its focus first: kept, it was handed back when
          // the note closed, and the keyboard came up again unasked.
          _searchFocus.unfocus();
          unawaited(_openNote(note));
        },
      );
    }

    // Three states, not two. "Not loaded yet" was indistinguishable from
    // "empty", which is why the onboarding screen flashed on every launch.
    final all = _model.all;
    if (all == null) {
      // A failed first read is a fourth state: skeletons that never resolve
      // are a hang the user can only interpret as "the app is broken".
      if (_model.loadFailed) {
        return [
          SliverFillRemaining(
            hasScrollBody: false,
            child: NexEmptyState(
              icon: Icons.error_outline,
              message: l10n.timelineLoadFailed,
              action: FilledButton(
                onPressed: () async {
                  final loaded = await _model.retry();
                  if (!mounted || loaded == null) return;
                  _requestAiHeader(loaded);
                  _tourWhenReady();
                },
                child: Text(l10n.tryAgain),
              ),
            ),
          ),
        ];
      }
      return [
        SliverList.builder(
          itemCount: 4,
          itemBuilder: (_, _) => const NexCardSkeleton(),
        ),
      ];
    }

    // The empty state belongs to an empty *library*, not an empty result. It
    // used to replace the whole body whenever a filter matched nothing, taking
    // the filter row with it — so the filter that caused it could not be
    // cleared without restarting the app.
    // Grouped by date or arranged on type/tag shelves (ADR-043).
    final desktop = NexDesktopScope.isDesktop(context);
    final showFolders = (!desktop || _model.foldersOnly) && _model.groupedHome;
    final groups = _rowsCache.assemble(
      context,
      notes: showFolders ? _model.homeNotes : _model.notes,
      folders: showFolders ? _model.folders.folders : const [],
      l10n: l10n,
      solar: widget.preferences.solarCalendar,
      now: widget.clock().toLocal(),
      arrange: _arrangeNow(),
    );

    final beforeLayout = _cardMorph._layout;
    final beforeGroups = _cardMorph._previousGroups;
    _gridMotion.reflowList(beforeGroups, groups);
    _cardMorph.prepare(groups, desktop: desktop);
    final archive = _gridMotion._archiveLayoutPending;
    _gridMotion._archiveLayoutPending = false;
    if (!desktop &&
        beforeLayout == _cardMorph._layout &&
        widget.preferences.timelineGrid &&
        beforeGroups != null) {
      _gridMotion.reflowPins(_cardMorph, beforeGroups);
    }
    final cardStrings = nexCardStrings(
      context,
      solarCalendar: widget.preferences.solarCalendar,
    );
    return [
      if (desktop)
        ..._desktopSlivers(groups, l10n)
      else if (widget.preferences.timelineGrid)
        ..._gridSlivers(groups, l10n)
      else ...[
        ?_cardMorph._unpin.spacer,
        for (final group in groups)
          _GroupSliver(
            key: ValueKey(group.key),
            measureKey: _cardMorph._unpin.measureKeyFor(group.key),
            screen: this,
            group: group,
            folds: _groupFoldPulse,
            heading: () => _listMotion(
              group.key,
              '#heading',
              _groupHeading(group, groups, l10n),
            ),
            body: () => _listSliver(group, l10n, cardStrings, archive: archive),
          ),
      ],
      if (_model.notes.isEmpty && !showFolders)
        SliverFillRemaining(
          hasScrollBody: false,
          child: all.isEmpty && !_model.filtering
              ? EmptyTimeline(
                  onWrite: () => unawaited(openCapture()),
                  onSpeak: () =>
                      unawaited(openCapture(kind: CaptureKind.voice)),
                  onPhotograph: () =>
                      unawaited(capturePhoto(ImageSource.camera)),
                  setAsideCount: _setAsideTotal,
                  onShowSetAside: () => unawaited(_openSetAside()),
                )
              : _FilteredEmpty(onClear: () => unawaited(_clearFilters())),
        ),
    ];
  }

  Widget _listSliver(
    _NoteGroup group,
    AppLocalizations l10n,
    NexCardStrings cardStrings, {
    required bool archive,
  }) => _TimelineList(
    key: ValueKey(_homeFilterKey),
    rows: group.rows,
    preservePinPosition: _cardMorph.preservingPins || archive,
    canAnimatePinDeparture: (row) {
      final anchor = _cardMorph.anchor;
      final id = row.note?.id;
      if (anchor == null || id == null) return false;
      if (!_cardMorph._unpin.departs(group.key, id, _cardMorph.newlyPinned)) {
        return false;
      }
      final card = _cardMorph.cards[(group.key, id)];
      final reader = _cardMorph.cards[(anchor.group, anchor.id)];
      return card != null &&
          reader != null &&
          card.current.top > reader.current.top + 0.5;
    },
    fixedPrefix: (density) => _fixedListPrefix(group, density),
    paintDeparture: (row) {
      final id = row.note?.id;
      return id == null || !_deleteDust.covers((group.key, id));
    },
    removedBuilder: (context, row) {
      if (row.moreOf case final group?) return _shelfMore(group, l10n);
      if (row.folder case final f?) {
        return _FolderCard(folder: f, grid: false, onTap: null);
      }
      return _listCard(row.note!, cardStrings, interactive: false);
    },
    builder: (context, row) {
      if (row.moreOf case final group?) return _shelfMore(group, l10n);
      if (row.folder case final f?) {
        return _listMotion(
          group.key,
          row.key,
          _folderTile(f, group, grid: false),
        );
      }
      final note = row.note!;
      final tile = _rowWidget(
        note,
        group: group,
        primary: row.primary,
        l10n: l10n,
        build: (label) {
          final wide = _usesWideListTile(note);
          final radius = NexCardAppearance.of(context)
              .radiusFor(wide ? NexRadius.xl : NexRadius.lg);
          final card = _listCard(
            note,
            cardStrings,
            cardOutline: row.primary ? _viewedOutline(note, radius) : null,
          );
          return _DayMark(
            label: label,
            marks: _dayMarks,
            child: NoteSpotlight(
              key: _spotlightId == note.id && row.primary
                  ? _spotlightAnchor
                  : null,
              active: _spotlightId == note.id && _spotlightReady,
              radius: radius,
              onDone: () {
                if (mounted && _spotlightId == note.id) {
                  _rebuild(() => _spotlightId = null);
                }
              },
              child: CommitReceipt(
                key: ValueKey(note.id),
                active: landedId == note.id,
                onDone: () {
                  if (mounted && landedId == note.id) {
                    _rebuild(() => landedId = null);
                  }
                },
                child: SwipeableNoteCard(
                  haptics: widget.preferences.haptics,
                  controller: _swipe,
                  resolveAction: ({required bool isLeading}) => _selecting
                      ? null
                      : nexSwipeSpec(
                          l10n,
                          isLeading
                              ? widget.preferences.leadingAction
                              : widget.preferences.trailingAction,
                          pinned: note.pinnedAt != null,
                          allowPin: !widget.services.homeFolders.owner
                              .containsKey(note.id),
                        ),
                  onAction: (action) => unawaited(_runSwipe(action, note)),
                  child: NoteContextMenu(
                    emoji: note.emoji,
                    onEmoji: (emoji) =>
                        unawaited(widget.services.setNoteEmoji(note.id, emoji)),
                    cardInsets: nexCardInsetsFor(context),
                    cardRadius: radius,
                    entriesBuilder: (menuContext, width) =>
                        _holdEntries(note, menuContext, width),
                    onHold: _selecting ? () => _pickNote(note) : null,
                    child: _morphCard(group, note, _pickShield(note, card)),
                  ),
                ),
              ),
            ),
          );
        },
      );
      return _listMotion(group.key, note.id, tile);
    },
  );

  Future<void> _toggleGroup(String key) {
    nexBump();
    final folded = {..._model.collapsedGroups};
    if (!folded.remove(key)) folded.add(key);
    return _foldAll(folded);
  }
}

// A sliver reports where each finger started, without claiming a gesture
// from the scroll view or changing the geometry of its group. The outer
// listener still tracks all fingers to hold the list steady during a pinch.
class _PinchNoteRegion extends SingleChildRenderObjectWidget {
  const _PinchNoteRegion({required this.onDown, required super.child});

  final void Function(PointerDownEvent) onDown;

  @override
  _RenderPinchNoteRegion createRenderObject(BuildContext context) =>
      _RenderPinchNoteRegion(onDown);

  @override
  void updateRenderObject(
    BuildContext context,
    _RenderPinchNoteRegion renderObject,
  ) {
    renderObject.onDown = onDown;
  }
}

class _RenderPinchNoteRegion extends RenderProxySliver {
  _RenderPinchNoteRegion(this.onDown);

  void Function(PointerDownEvent) onDown;

  @override
  bool hitTestSelf({
    required double mainAxisPosition,
    required double crossAxisPosition,
  }) => true;

  @override
  void handleEvent(PointerEvent event, SliverHitTestEntry entry) {
    if (event is PointerDownEvent) onDown(event);
  }
}
