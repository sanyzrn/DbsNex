part of '../timeline_screen.dart';

/// What frames the notes on a phone since 2.8.0: the row over them, the
/// home layout sheet, and the brief under the greeting. Split out of
/// timeline_layout.dart and timeline_ai_header.dart, which were at the size
/// limit.
extension _TimelineHomeChrome on TimelineScreenState {
  static const _tagRowPadding = EdgeInsets.symmetric(vertical: NexSpacing.xs);

  Widget _homeAppBar(
    BuildContext context,
    AppLocalizations l10n, {
    required bool desktop,
    required bool showTagRow,
    required bool otherFilters,
  }) {
    final glass = context.nexVisualStyle.liquidGlass;
    // On a phone the search field is the app bar's own (2.8.0): beside the
    // wordmark, where it stays put however far the list has moved. A wide
    // window keeps it as the list's first row, lined up with its grid.
    final searchInBar =
        !desktop && (widget.preferences.showSearchField || _searching);
    final ink = _LandscapeInk.of(context);
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final overSky = ink.colors != null;
    final normal = theme.appBarTheme.foregroundColor ?? scheme.onSurface;
    final lightIcons = ink.toolbar(normal).computeLuminance() > .179;
    return NexAppBar(
      backgroundColor: glass || overSky ? Colors.transparent : null,
      foregroundColor: overSky ? ink.toolbar(normal) : null,
      systemOverlayStyle: overSky
          ? (theme.appBarTheme.systemOverlayStyle ??
                    const SystemUiOverlayStyle())
                .copyWith(
                  statusBarColor: Colors.transparent,
                  statusBarIconBrightness: lightIcons
                      ? Brightness.light
                      : Brightness.dark,
                  statusBarBrightness: lightIcons
                      ? Brightness.dark
                      : Brightness.light,
                )
          : null,
      flexibleSpace: overSky
          ? const SizedBox.expand()
          : glass
          ? const NexGlassBar()
          : null,
      centerTitle: false,
      titleSpacing: NexSpacing.md,
      title: desktop
          ? null
          : _homeTitle(
              context,
              ink,
              availableWidth:
                  MediaQuery.sizeOf(context).width -
                  2 * NexSpacing.md -
                  (_searching
                      ? 0
                      : nexMinTapTarget +
                            NexSpacing.sm +
                            (widget.preferences.appLockEnabled &&
                                    widget.onLock != null
                                ? nexMinTapTarget
                                : 0)),
              onTap: _scrollToTop,
              searching: _searching,
              search: !searchInBar
                  ? null
                  : _quietWhilePicking(
                      NexSearchTapRegion(
                        searching: _searching,
                        controller: _search.query,
                        focusNode: _searchFocus,
                        filterCount: _search.activeFilterCount,
                        onClear: _clearOrExitSearch,
                        child: NexSearchPill(
                          landscapeInk: ink.colors?.toolbar,
                          landscapeAmount: ink.amount,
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
                                  ink: ink.toolbar(scheme.onSurfaceVariant),
                                  shadows: ink.shadows,
                                  active: _model.filtering,
                                  onPressed: () {
                                    if (_claimedByOverlay()) {
                                      return;
                                    }
                                    unawaited(_pickFilters());
                                  },
                                ),
                        ),
                      ),
                    ),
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
            icon: Icon(Icons.lock_outline, shadows: ink.shadows),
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
            icon: Icon(Icons.search, shadows: ink.shadows),
            // Not in the middle of picking notes (2.8.6).
            onPressed: _selecting ? null : () => unawaited(revealSearch()),
          ),
        // With both the search field and the tag row off, the app bar keeps
        // filters and saved views reachable on both phone and desktop.
        if (!widget.preferences.showSearchField && !_searching && !showTagRow)
          _FilterButton(
            buttonKey: const ValueKey('home-filter-in-bar'),
            ink: ink.toolbar(scheme.onSurfaceVariant),
            shadows: ink.shadows,
            inField: true,
            enabled: !_selecting,
            active: desktop
                ? (otherFilters || _model.onlyUntagged)
                : _model.filtering,
            onPressed: () {
              if (_claimedByOverlay()) {
                return;
              }
              unawaited(_pickFilters());
            },
          ),
        if (!_searching)
          if (desktop)
            IconButton(
              tooltip: l10n.layoutTitle,
              icon: Icon(
                Icons.dashboard_customize_outlined,
                shadows: ink.shadows,
              ),
              onPressed: _selecting ? null : () => unawaited(_openHomeLayout()),
            )
          else
            Padding(
              padding: const EdgeInsetsDirectional.only(end: NexSpacing.sm),
              child: _profileMenu(l10n, ink),
            ),
      ],
    );
  }

  Widget _profileMenu(AppLocalizations l10n, _LandscapeInk ink) {
    final prefs = widget.preferences;
    return NexTapGuarded(
      controller: _guard,
      child: NexPopupMenuButton<HomeMenuAction>(
        key: _profileAnchor,
        tooltip: l10n.homeProfileMenu,
        enabled: !_selecting,
        revealBelow: true,
        borderRadius: BorderRadius.circular(NexRadius.pill),
        onOpened: _tick,
        onSelected: (action) => unawaited(_openHomeMenuAction(action)),
        itemBuilder: (context) => [
          nexMenuItem(
            value: HomeMenuAction.profile,
            icon: Icons.person_outline,
            label: l10n.profileTitle,
          ),
          homeMenuDivider(),
          nexMenuItem(
            value: HomeMenuAction.vault,
            icon: Icons.lock_outline,
            label: l10n.toolsTitle,
          ),
          homeMenuDivider(),
          nexMenuItem(
            value: HomeMenuAction.layout,
            icon: Icons.dashboard_customize_outlined,
            label: l10n.homeMenuLayout,
          ),
          homeMenuDivider(),
          NexMenuControls<HomeMenuAction>(
            height: HomeLayoutShortcuts.height,
            child: HomeLayoutShortcuts(preferences: prefs),
          ),
        ],
        child: SizedBox.square(
          dimension: nexMinTapTarget,
          child: Center(
            child: ExcludeSemantics(
              child: ProfileAvatar(
                photo: resolveProfilePhoto(
                  widget.services.mediaDir,
                  prefs.profilePhotoPath,
                ),
                name: prefs.displayName?.trim() ?? '',
                size: 40,
                ring: ink.profileRing(Theme.of(context).colorScheme.surface),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _openHomeMenuAction(HomeMenuAction action) async {
    if (!mounted) return;
    final navigator = Navigator.of(context);
    final homeRoute = _route;
    var measureSmoothness = false;
    NexMotionDiagnostic? measureMotion;
    final page = switch (action) {
      HomeMenuAction.profile => ProfileScreen(
        services: widget.services,
        preferences: widget.preferences,
      ),
      HomeMenuAction.vault => ToolsScreen(preferences: widget.preferences),
      HomeMenuAction.settings => SettingsSheet(
        services: widget.services,
        preferences: widget.preferences,
        updates: widget.updates,
        onMeasureSmoothness: homeRoute == null
            ? null
            : () {
                measureSmoothness = true;
                navigator.popUntil((route) => identical(route, homeRoute));
              },
        onMeasureMotion: homeRoute == null
            ? null
            : (kind) {
                measureMotion = kind;
                navigator.popUntil((route) => identical(route, homeRoute));
              },
      ),
      HomeMenuAction.layout => null,
    };
    if (page == null) return _openHomeLayout();
    final route =
        action == HomeMenuAction.settings && !NexDesktopScope.isDesktop(context)
        ? _HomeSettingsRoute(
            builder: (_) => page,
            preferences: widget.preferences,
          )
        : NexPageRoute<void>(builder: (_) => page);
    await navigator.push<void>(route);
    if (measureSmoothness || measureMotion != null) {
      await route.completed;
      if (mounted) {
        final motion = measureMotion;
        if (motion != null) {
          await _measureHomeMotion(motion);
        } else {
          await _measureSmoothness();
        }
      }
    }
    if (mounted) await _model.loadCommitments();
  }

  List<Widget> _settingsAndLibrary(AppLocalizations l10n) => [
    NexDockAction(
      icon: Icons.settings_outlined,
      tooltip: l10n.settings,
      badge: _updateDot(l10n),
      onPressed: () {
        if (_claimedByOverlay()) {
          return;
        }
        _tick();
        unawaited(_openHomeMenuAction(HomeMenuAction.settings));
      },
    ),
    NexDockAction(
      key: _libraryAnchor,
      icon: Icons.inventory_2_outlined,
      tooltip: l10n.libraryTitle,
      onPressed: () => unawaited(
        _openDockPage(
          LibraryScreen(
            services: widget.services,
            preferences: widget.preferences,
          ),
          refreshLibrary: true,
        ),
      ),
    ),
  ];

  List<Widget> _planAndModules(AppLocalizations l10n) => [
    NexDockAction(
      icon: Icons.calendar_month_outlined,
      tooltip: l10n.planTitle,
      onPressed: () => unawaited(
        _openDockPage(RecurringScreen(services: widget.services, asPlan: true)),
      ),
    ),
    NexDockAction(
      icon: Icons.extension_outlined,
      tooltip: l10n.modulesTitle,
      onPressed: () => unawaited(
        _openDockPage(
          ModulesScreen(
            services: widget.services,
            preferences: widget.preferences,
          ),
        ),
      ),
    ),
  ];

  Future<void> _openDockPage(Widget page, {bool refreshLibrary = false}) async {
    if (_claimedByOverlay()) {
      return;
    }
    _tick();
    await Navigator.push<void>(
      context,
      NexPageRoute<void>(builder: (_) => page),
    );
    if (!mounted) return;
    if (refreshLibrary) {
      await _refresh();
    } else if (page is RecurringScreen) {
      await _model.loadCommitments();
    }
  }

  /// Where a home tip's button leads (2.8.4).
  void _openTipTarget(NexTipTarget target) {
    switch (target) {
      case NexTipTarget.tools:
        unawaited(
          Navigator.push<void>(
            context,
            NexPageRoute<void>(
              builder: (_) => ToolsScreen(preferences: widget.preferences),
            ),
          ),
        );
      case NexTipTarget.modules:
        unawaited(
          _openDockPage(
            ModulesScreen(
              services: widget.services,
              preferences: widget.preferences,
            ),
          ),
        );
      case NexTipTarget.homeLayout:
        unawaited(_openHomeLayout());
      case NexTipTarget.guide:
        unawaited(GuideScreen.show(context));
    }
  }

  /// The home layout sheet, one tap from the screen it changes.
  Future<void> _openHomeLayout() async {
    if (_claimedByOverlay()) {
      return;
    }
    await nexShowSheet<void>(
      context: context,
      // Layout and theme changes are live previews of the Home behind this
      // sheet. Keep that surface un-dimmed for this sheet alone.
      barrierColor: Colors.transparent,
      pickedOutline: true,
      builder: (_) => HomeLayoutSheet(preferences: widget.preferences),
    );
  }

  /// The tag row listens to the model so a tags-only change can repaint
  /// the pills without rebuilding the timeline cards.
  Widget _notesToolbar(AppLocalizations l10n) => ListenableBuilder(
    listenable: _model.filterChanges,
    builder: (context, _) => TagFilterRow(
      padding: _tagRowPadding,
      tags: _model.filterTags,
      tagCounts: _model.filterTagCounts,
      hasOtherFilters: _model.hasContentFilter,
      activeFilterLabel: [
        if (_model.foldersOnly) l10n.homeFoldersLabel,
        for (final type in nexShelfTypeOrder)
          if (_model.content.contains(type.wireName))
            nexNoteTypeFilterLabel(l10n, type.wireName),
        if (_model.content.contains('code')) l10n.code,
        if (_model.onlyReminders) l10n.filterHasReminder,
      ].join(' · '),
      onOpenActiveFilter: () => unawaited(_pickFilters()),
      onClearAll: () => unawaited(_clearFilters()),
      selectedTagIds: _model.selectedTagIds,
      allLabel: l10n.all,
      untaggedLabel: _model.hasUntagged ? l10n.filterUntagged : null,
      untaggedSelected: _model.onlyUntagged,
      onUntagged: () {
        _tick();
        unawaited(_model.selectUntagged(!_model.onlyUntagged));
      },
      tagLabel: (tag) => nexTagLabel(tag, l10n),
      leading: _FilterButton(
        active: _model.hasContentFilter,
        onPressed: () => unawaited(_pickFilters()),
      ),
      onSelected: (value) => unawaited(_selectTags(value)),
    ),
  );

  /// Keep the classic summary content and fold behaviour. On Damavand
  /// only the viewport has a fixed height, so every line stays reachable.
  Widget _briefCard(AppLocalizations l10n, {bool scenic = false}) {
    final prefs = widget.preferences;
    final byModel = prefs.briefStyle.usesModel;
    final hideHabits = !prefs.briefHabitsAllowed && _aiSummaryHasHabits;
    final notesOnly = hideHabits && byModel ? _cachedBrief : null;
    final fromCache =
        byModel && (hideHabits ? notesOnly != null : _aiSummaryUsesCache);
    final previous =
        fromCache &&
        (prefs.currentAiBrief == null ||
            (!prefs.briefHabitsAllowed && prefs.aiDaySummaryIncludesHabits));
    final title = previous ? l10n.aiDaySummaryPrevious : l10n.aiDaySummaryTitle;
    final semanticLabel = previous ? title : l10n.aiDaySummarySemanticLabel;
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    const corner = BorderRadius.all(Radius.circular(NexRadius.lg));
    // The light along the edge is not tied to a minimal appearance (2.8.1):
    // every designed palette is minimal, so it ran for almost nobody. The
    // surface is the plain card it always was (2.8.2): the 2.8.1 wash of the
    // accent read as one more coloured panel on a screen of them.
    final highContrast = MediaQuery.highContrastOf(context);
    Widget body(Widget panel) =>
        scenic ? ClipRRect(borderRadius: corner, child: panel) : panel;
    return Padding(
      padding: EdgeInsets.symmetric(
        horizontal: NexSpacing.md,
        vertical: scenic ? NexSpacing.xs : NexSpacing.sm,
      ),
      child: NexBorderBeam(
        borderRadius: corner,
        colors: [
          scheme.primary.withValues(alpha: 0.08),
          scheme.primary,
          scheme.primary.withValues(alpha: 0.08),
        ],
        thickness: 0.6,
        laps: 1,
        strength: highContrast ? 0 : 0.4,
        active: !scenic && !_aiSummaryCollapsed && !highContrast,
        token: _aiSummaryExpansion,
        playOnMount: !scenic && _aiSummaryBeamPending && !highContrast,
        onFinished: () => _aiSummaryBeamPending = false,
        // Only an explicit expansion earns a run; refreshed words do not.
        restsUnlit: true,
        child: NexGlassSurface(
          key: const ValueKey('timeline-recap-surface'),
          blur: false,
          borderRadius: corner,
          showShadow: false,
          fallbackColor: scheme.surfaceContainerLowest.withValues(
            alpha: scenic && !highContrast ? .86 : 1,
          ),
          child: body(
            _AiDaySummaryPanel(
              refresh: scenic || byModel ? _refreshBrief : null,
              fixed: scenic,
              turns: _briefRefreshTurns,
              // Keyed so a test can say "the brief is on screen" without
              // reaching for a glyph. It used to be found by its sparkle,
              // which is a thing any other surface could start wearing.
              key: const ValueKey('timeline-recap'),
              loading: _aiSummaryLoading,
              text: hideHabits
                  ? notesOnly ?? _notesOnlyBrief()
                  : !byModel && _aiSummaryUsesCache
                  ? null
                  : _aiSummaryText,
              emptyLabel: _aiSummaryLoading
                  ? l10n.aiDaySummaryPreparing
                  : l10n.aiDaySummaryEmpty,
              collapsed: !scenic && _aiSummaryCollapsed,
              semanticLabel: byModel
                  ? '$semanticLabel. ${l10n.aiDaySummaryByModel}. ${l10n.homeRefreshBrief}'
                  : semanticLabel,
              toggleTooltip: _aiSummaryCollapsed
                  ? l10n.aiDaySummaryExpand
                  : l10n.aiDaySummaryCollapse,
              onToggle: _toggleAiSummary,
              title: title,
              byModel: byModel,
              updatedAt:
                  fromCache &&
                      (!prefs.aiDaySummaryIncludesHabits ||
                          prefs.briefHabitsAllowed)
                  ? prefs.aiDaySummaryAt
                  : scenic && !byModel
                  ? _localBriefAt
                  : null,
              solarCalendar: widget.services.solarCalendar,
              noteFor: (line) => _briefLineNotes[line],
              onOpenNote: (id) {
                if (_claimedByOverlay()) {
                  return;
                }
                unawaited(_openNoteById(id));
              },
            ),
          ),
        ),
      ),
    );
  }
}

Widget _homeTitle(
  BuildContext context,
  _LandscapeInk ink, {
  double? availableWidth,
  required VoidCallback onTap,
  required Widget? search,
  bool searching = false,
}) {
  final theme = Theme.of(context);
  final scheme = theme.colorScheme;
  const minSearchField = 180.0;
  final markRoom =
      16 * NexBrand.wordBounds.width / NexBrand.wordBounds.height +
      NexSpacing.md +
      NexSpacing.xs;

  Widget buildRow(double maxWidth) {
    final markShown =
        !searching && (search == null || maxWidth >= markRoom + minSearchField);
    return Row(
      children: [
        NexInlineReveal(
          shown: markShown,
          child: Padding(
            padding: const EdgeInsetsDirectional.only(end: NexSpacing.md),
            child: _WordmarkTile(
              onTap: onTap,
              ink: ink.toolbar(NexBrand.ink(theme.brightness)),
              shadow: ink.shadows?.first,
              accent: Color.lerp(
                scheme.primary,
                ink.colors?.toolbar ?? scheme.primary,
                ink.amount * .83,
              )!,
            ),
          ),
        ),
        if (search != null) Expanded(child: search),
      ],
    );
  }

  // When the phone app bar already knows its width, avoid a LayoutBuilder so
  // focus and route changes inside the bar never mark _ScaffoldLayout dirty
  // for layout or repaint Home's cached depth layer.
  if (availableWidth != null) return buildRow(availableWidth);
  return LayoutBuilder(
    builder: (context, constraints) => buildRow(constraints.maxWidth),
  );
}

/// At the end of the Cupertino exit the moving Settings surface can sit
/// over the sky for several frames with only a sliver of its width visible.
class _HomeSettingsRoute extends NexPageRoute<void> {
  _HomeSettingsRoute({
    required super.builder,
    required this.preferences,
    this.landscapeOverride,
  });

  final NexPreferences preferences;
  final bool? landscapeOverride;

  @override
  Widget buildTransitions(
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) {
    final width = MediaQuery.sizeOf(context).width;
    final exit = Curves.fastEaseInToSlowEaseOut.flipped;
    final slide = animation.drive(
      Animatable<double>.fromCallback((t) {
        // Finish only the final two logical pixels. Leave the route clock,
        // entry, interactive swipe and all earlier slide positions untouched.
        if (t < .25 &&
            animation.status == AnimationStatus.reverse &&
            (landscapeOverride ?? preferences.showDamavand) &&
            exit.transform(t) * width <= 2) {
          return 0;
        }
        return t;
      }),
    );
    return super.buildTransitions(context, slide, secondaryAnimation, child);
  }
}
