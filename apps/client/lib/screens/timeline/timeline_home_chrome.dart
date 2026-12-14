part of '../timeline_screen.dart';

/// What frames the notes on a phone since 2.8.0: the row over them, the
/// home layout sheet, and the brief under the greeting. Split out of
/// timeline_layout.dart and timeline_ai_header.dart, which were at the size
/// limit.
extension _TimelineHomeChrome on TimelineScreenState {
  Widget _profileMenu(AppLocalizations l10n) {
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
            value: HomeMenuAction.settings,
            icon: Icons.settings_outlined,
            label: l10n.settings,
          ),
          homeMenuDivider(),
          nexMenuItem(
            value: HomeMenuAction.layout,
            icon: Icons.dashboard_customize_outlined,
            label: l10n.homeMenuLayout,
          ),
          NexMenuControls<HomeMenuAction>(
            height: HomeLayoutMenu.height,
            child: HomeLayoutMenu(preferences: prefs),
          ),
        ],
        child: SizedBox.square(
          dimension: nexMinTapTarget,
          child: Stack(
            alignment: Alignment.center,
            children: [
              ExcludeSemantics(
                child: ProfileAvatar(
                  photo: resolveProfilePhoto(
                    widget.services.mediaDir,
                    prefs.profilePhotoPath,
                  ),
                  name: prefs.displayName?.trim() ?? '',
                  size: 40,
                ),
              ),
              if (_updateDot(l10n) case final badge?)
                PositionedDirectional(
                  top: NexSpacing.xs,
                  end: NexSpacing.xs,
                  child: badge,
                ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _openHomeMenuAction(HomeMenuAction action) async {
    if (!mounted) return;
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
      ),
      HomeMenuAction.layout => null,
    };
    if (page == null) return _openHomeLayout();
    await Navigator.push<void>(
      context,
      NexPageRoute<void>(builder: (_) => page),
    );
    if (mounted) await _model.loadCommitments();
  }

  List<Widget> _settingsAndLibrary(AppLocalizations l10n) => [
    NexDockAction(
      icon: Icons.settings_outlined,
      tooltip: l10n.settings,
      onPressed: () {
        if (_claimedByOverlay()) return;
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
    if (_claimedByOverlay()) return;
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
    if (_claimedByOverlay()) return;
    // The sheet's own writes rebuild this screen through the preferences
    // listener; what is left to catch is a sheet dismissed without a change,
    // and that must not repaint every card mid sheet-close transition.
    final prefs = widget.preferences;
    String layout() =>
        '${prefs.showGreeting}|${prefs.showDaySummary}|'
        '${prefs.showSearchField}|${prefs.showTagRow}';
    final before = layout();
    await nexShowSheet<void>(
      context: context,
      // Leave the live notes visible while trying the controls. The sheet
      // already scrolls, and a desktop opens a separate panel.
      builder: (context) {
        final sheet = HomeLayoutSheet(preferences: widget.preferences);
        if (NexDesktopScope.isDesktop(context)) return sheet;
        return ConstrainedBox(
          constraints: BoxConstraints(
            maxHeight: math.max(280, MediaQuery.sizeOf(context).height * 0.46),
          ),
          child: sheet,
        );
      },
    );
    if (mounted && layout() != before) _rebuild(() {});
  }

  /// The row over the notes: what narrows them at its head, the tags along
  /// it, and how the notes are laid out at its end.
  ///
  /// The view switch stands still while the tags scroll under its edge:
  /// list or grid is asked for while looking at the notes, and it used to
  /// be two taps and a sheet away.
  Widget _notesToolbar(AppLocalizations l10n, bool otherFilters) => Row(
    children: [
      Expanded(
        // The pills thin out as they reach the switch instead of being cut
        // off against it. A mask over the row's own alpha, so it is right on
        // any background the reader has chosen, where a fade painted in the
        // page colour was a smudge across a patterned one.
        child: ShaderMask(
          blendMode: BlendMode.dstIn,
          shaderCallback: (bounds) => LinearGradient(
            begin: AlignmentDirectional.centerStart,
            end: AlignmentDirectional.centerEnd,
            colors: const [Colors.white, Colors.white, Colors.transparent],
            stops: [
              0,
              1 - NexSpacing.lg / math.max(bounds.width, NexSpacing.lg),
              1,
            ],
          ).createShader(bounds, textDirection: Directionality.of(context)),
          // The row listens to the model itself, so a tags-only change —
          // the filter row refreshing after a delivery — repaints the pills
          // without rebuilding every card on the screen with them.
          child: ListenableBuilder(
            listenable: _model,
            builder: (context, _) => TagFilterRow(
              padding: const EdgeInsetsDirectional.fromSTEB(
                NexSpacing.md,
                NexSpacing.sm,
                NexSpacing.md,
                NexSpacing.sm,
              ),
              tags: _model.filterTags,
              tagCounts: _model.filterTagCounts,
              hasOtherFilters:
                  _model.selectedType != null || _model.onlyReminders,
              activeFilterLabel: [
                if (_model.selectedType != null)
                  _model.onlyCode
                      ? l10n.code
                      : nexNoteTypeFilterLabel(
                          l10n,
                          _model.selectedType!.wireName,
                        ),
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
                active: _model.selectedType != null || _model.onlyReminders,
                onPressed: () => unawaited(_pickFilters()),
              ),
              onSelected: (value) => unawaited(_selectTags(value)),
            ),
          ),
        ),
      ),
      Padding(
        padding: const EdgeInsetsDirectional.only(end: NexSpacing.md),
        child: _ViewToggle(
          grid: widget.preferences.timelineGrid,
          onChanged: (grid) {
            _tick();
            unawaited(widget.preferences.setTimelineGrid(grid));
          },
        ),
      ),
    ],
  );

  /// The brief, under the greeting it follows on from.
  ///
  /// It has a card's corner and none of a note card's height rule: this is
  /// the app reading the day back, and how long it is depends on how much
  /// there was to say. Nor a note card's colour: it is the plain card ground,
  /// with the app's own heading on it.
  ///
  /// The light going round its edge plays once, when it is opened by hand.
  Widget _briefCard(AppLocalizations l10n) {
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
    return Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: NexSpacing.md,
        vertical: NexSpacing.sm,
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
        active: !_aiSummaryCollapsed && !highContrast,
        token: _aiSummaryExpansion,
        playOnMount: _aiSummaryBeamPending && !highContrast,
        onFinished: () => _aiSummaryBeamPending = false,
        // Only an explicit expansion earns a run; refreshed words do not.
        restsUnlit: true,
        child: NexGlassSurface(
          key: const ValueKey('timeline-recap-surface'),
          blur: false,
          borderRadius: corner,
          showShadow: false,
          fallbackColor: scheme.surfaceContainerLowest,
          child: _AiDaySummaryPanel(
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
            collapsed: _aiSummaryCollapsed,
            semanticLabel: byModel
                ? '$semanticLabel. ${l10n.aiDaySummaryByModel}'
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
                : null,
            solarCalendar: widget.services.solarCalendar,
            noteFor: (line) => _briefLineNotes[line],
            onOpenNote: (id) {
              if (_claimedByOverlay()) return;
              unawaited(_openNoteById(id));
            },
          ),
        ),
      ),
    );
  }
}
