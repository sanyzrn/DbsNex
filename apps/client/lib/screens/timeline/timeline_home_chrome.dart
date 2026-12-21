part of '../timeline_screen.dart';

/// What frames the notes on a phone since 2.8.0: the row over them, the
/// home layout sheet, and the brief under the greeting. Split out of
/// timeline_layout.dart and timeline_ai_header.dart, which were at the size
/// limit.
extension _TimelineHomeChrome on TimelineScreenState {
  static const _tagRowPadding = EdgeInsetsDirectional.fromSTEB(
    NexSpacing.md,
    NexSpacing.xs,
    NexSpacing.md,
    NexSpacing.xs,
  );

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
              ),
            ),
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
      badge: _updateDot(l10n),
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
    await nexShowSheet<void>(
      context: context,
      builder: (_) => HomeLayoutSheet(preferences: widget.preferences),
    );
  }

  /// The tag row listens to the model so a tags-only change can repaint
  /// the pills without rebuilding the timeline cards.
  Widget _notesToolbar(AppLocalizations l10n) => ListenableBuilder(
    listenable: _model,
    builder: (context, _) => TagFilterRow(
      padding: _tagRowPadding,
      tags: _model.filterTags,
      tagCounts: _model.filterTagCounts,
      hasOtherFilters: _model.selectedType != null || _model.onlyReminders,
      activeFilterLabel: [
        if (_model.selectedType != null)
          _model.onlyCode
              ? l10n.code
              : nexNoteTypeFilterLabel(l10n, _model.selectedType!.wireName),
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
    Widget body(Widget panel) => scenic
        ? ClipRRect(
            borderRadius: corner,
            child: _RecapViewport(child: panel),
          )
        : panel;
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
          fallbackColor: scheme.surfaceContainerLowest.withValues(
            alpha: scenic && !highContrast ? .86 : 1,
          ),
          child: body(
            _AiDaySummaryPanel(
              refresh: byModel ? _refreshBrief : null,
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
      ),
    );
  }
}

/// Show a slim thumb when more of the recap is tucked below the edge.
/// This controller must never inherit the notes' scroll position.
class _RecapViewport extends StatefulWidget {
  const _RecapViewport({required this.child});
  final Widget child;

  @override
  State<_RecapViewport> createState() => _RecapViewportState();
}

class _RecapViewportState extends State<_RecapViewport> {
  final scroll = ScrollController(keepScrollOffset: false);

  @override
  void dispose() {
    scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => RawScrollbar(
    controller: scroll,
    interactive: false,
    thumbVisibility: true,
    thumbColor: Theme.of(context).colorScheme.onSurface.withValues(alpha: .28),
    radius: const Radius.circular(NexRadius.pill),
    thickness: 2,
    mainAxisMargin: NexSpacing.md,
    crossAxisMargin: NexSpacing.xs,
    child: SingleChildScrollView(
      key: const ValueKey('home-brief-scroll'),
      controller: scroll,
      primary: false,
      child: widget.child,
    ),
  );
}
