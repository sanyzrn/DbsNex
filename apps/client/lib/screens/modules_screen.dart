import 'dart:async';

import 'package:flutter/material.dart';
import 'package:nex_ui/nex_ui.dart';
import 'package:nex_core/nex_core.dart' show nexDigits;

import '../l10n/app_localizations.dart';
import 'module_shelves.dart';
import '../modules/module_plans.dart';
import '../modules/module_registry.dart';
import '../modules/module_segments.dart';
import '../platform/nex_preferences.dart';
import '../platform/feedback_service.dart';
import '../platform/nex_services.dart';
import '../widgets/feedback_sheet.dart';
import '../widgets/module_install.dart';
import '../widgets/nex_banner.dart';
import '../widgets/nex_shelf.dart';
import 'module_settings_screen.dart';
import 'module_shelf_sheet.dart';
import 'modules_shelf_details.dart';
import 'tools/tool_catalog.dart';
import 'tools/tool_pin_rows.dart';

part 'modules_plan_card.dart';
part 'modules_catalog_card.dart';

/// Modules: every optional feature Nex ships, and the one place to
/// add or remove each — see `docs/17-modules.md`.
///
/// Compact, searchable cards reveal details and management actions on tap.
/// Added modules stay first; browsing never enables a module.
class ModulesScreen extends StatefulWidget {
  const ModulesScreen({
    super.key,
    required this.services,
    required this.preferences,
  });

  final NexServices services;
  final NexPreferences preferences;

  @override
  State<ModulesScreen> createState() => _ModulesScreenState();
}

class _ModulesScreenState extends State<ModulesScreen>
    with SingleTickerProviderStateMixin {
  /// The module whose add or remove is under way, so its buttons do not
  /// take a second tap while the first is still asking its question.
  String? _busy;
  bool _explore = false;
  bool _details = false;
  String _query = '';

  /// Each wanted module's own banner offering to tell the developer, so
  /// taking one mark back removes only that module's offer and leaves any
  /// other wanted module's banner standing.
  final Map<String, NexBannerHandle> _wantBanners = {};

  /// The diacritics/ZWNJ strip, compiled once — it used to be re-compiled
  /// for every module and the query on every keystroke of the search box.
  static final RegExp _arabicMarks = RegExp(r'[\u064B-\u065F\u0670\u200C]');
  final _search = TextEditingController();
  final _scroll = ScrollController();

  /// The shelf of modules on show; null for all of them (2.8.3).
  String? _category;

  String _searchText(String text) => text
      .toLowerCase()
      .replaceAll('ي', 'ی')
      .replaceAll('ك', 'ک')
      .replaceAll(_arabicMarks, '');

  String? _installing;
  String? _removing;
  late final _run = AnimationController(vsync: this);

  @override
  void dispose() {
    for (final banner in _wantBanners.values) {
      banner.hide();
    }
    _wantBanners.clear();
    _scroll.dispose();
    _search.dispose();
    _run.dispose();
    super.dispose();
  }

  Future<void> _play(Duration duration) async {
    _run.duration = NexMotion.of(context, duration);
    try {
      await _run.forward(from: 0).orCancel;
    } on TickerCanceled {
      // The page closed mid-run; what was asked still happens.
    }
  }

  Future<void> _add(NexModule module) async {
    if (_busy != null || !module.available) return;
    final l10n = AppLocalizations.of(context);
    final navigator = Navigator.of(context);
    final services = widget.services;
    final preferences = widget.preferences;
    setState(() => _busy = _installing = module.id);
    try {
      nexTick();
      await _play(moduleInstallTime);
      if (!mounted) {
        // The page closed mid-animation; the add still happens. The
        // navigator outlives this page and carries the app's localizations.
        if (navigator.mounted) {
          await module.turnOn(
            navigator.context,
            services: services,
            preferences: preferences,
          );
        }
        return;
      }
      await module.turnOn(
        context,
        services: services,
        preferences: preferences,
      );
      if (!mounted) return;
      nexBump();
      nexShowBanner(
        context,
        message: l10n.moduleAddedBanner(module.title(l10n)),
        actionLabel: l10n.moduleOpen,
        // The banner outlives this page; Open uses the navigator captured
        // before the wait so it still works after going back.
        onAction: () => _open(module, navigator: navigator),
        haptics: false,
      );
    } finally {
      if (mounted) setState(() => _busy = _installing = null);
    }
  }

  void _selectTab(bool explore) {
    FocusManager.instance.primaryFocus?.unfocus();
    _search.clear();
    if (_scroll.hasClients) _scroll.jumpTo(0);
    setState(() {
      _query = '';
      _category = null;
      _explore = explore;
    });
  }

  NexTool _toolFor(NexModule module, AppLocalizations l10n) => NexTool(
    id: 'module.${module.id}',
    title: module.title(l10n),
    subtitle: module.tagline(l10n),
    icon: module.icon,
    hue: module.hue,
    open: (_) =>
        module.open(services: widget.services, preferences: widget.preferences),
  );

  Future<void> _togglePin(NexModule module) => nexToggleToolPin(
    context,
    widget.preferences,
    _toolFor(module, AppLocalizations.of(context)),
  );

  Future<void> _preview(NexModule module, {bool animateCatalog = false}) async {
    if (_busy != null) return;
    FocusManager.instance.primaryFocus?.unfocus();
    final installed = module.isOn(widget.preferences);
    final action = await showModuleShelfSheet(
      context,
      module,
      installed: installed,
      pinned: installed
          ? widget.preferences.isToolPinned('module.${module.id}')
          : null,
      pinPrimary: false,
    );
    if (!mounted) return;
    if (action == ModuleShelfAction.open) _open(module);
    if (action == ModuleShelfAction.pin) await _togglePin(module);
    if (action == ModuleShelfAction.add) await _add(module);
    if (action == ModuleShelfAction.remove) {
      await _remove(module, animateCatalog: animateCatalog);
    }
  }

  Future<void> _remove(NexModule module, {bool animateCatalog = false}) async {
    if (_busy != null || !module.isOn(widget.preferences)) return;
    setState(() => _busy = module.id);
    try {
      final removed = await module.turnOff(
        context,
        services: widget.services,
        preferences: widget.preferences,
      );
      if (!mounted || !removed) return;
      if (animateCatalog) {
        setState(() => _removing = module.id);
        await _play(moduleRemoveTime);
        if (!mounted) return;
      }
      final l10n = AppLocalizations.of(context);
      nexShowBanner(
        context,
        message: l10n.moduleRemovedBanner(module.title(l10n)),
      );
    } finally {
      if (mounted) setState(() => _busy = _removing = null);
    }
  }

  void _open(NexModule module, {NavigatorState? navigator}) {
    if (!module.available || !module.isOn(widget.preferences)) return;
    final nav = navigator ?? (mounted ? Navigator.of(context) : null);
    if (nav == null || !nav.mounted) return;
    final services = widget.services;
    final preferences = widget.preferences;
    unawaited(
      nav.push(
        NexPageRoute<void>(
          builder: (_) =>
              module.open(services: services, preferences: preferences),
        ),
      ),
    );
  }

  /// Marks a module still to come as wanted, or takes the mark back; on
  /// marking, offers to say so to the developer, in the person's own words
  /// (2.8.3).
  Future<void> _want(NexModulePlan plan) async {
    final l10n = AppLocalizations.of(context);
    final wanted = !widget.preferences.wantedModules.contains(plan.id);
    nexTick();
    await widget.preferences.setModuleWanted(plan.id, wanted);
    if (!mounted) return;
    _wantBanners.remove(plan.id)?.hide();
    if (!wanted) return;
    final banner = nexShowBanner(
      context,
      message: l10n.moduleWantBanner,
      actionLabel: l10n.moduleWantTell,
      // A banner can outlive the mark by an animation frame: never open the
      // suggestion sheet for a module the person has already taken back.
      onAction: () {
        if (!mounted || !widget.preferences.wantedModules.contains(plan.id)) {
          return;
        }
        _wantBanners.remove(plan.id)?.hide();
        unawaited(_suggest(initialText: l10n.moduleWantIdea(plan.title(l10n))));
      },
      haptics: false,
    );
    if (banner != null) _wantBanners[plan.id] = banner;
  }

  /// An idea for a module goes the way any other word to the developer
  /// does, through the feedback service, in a sheet that only asks for the
  /// idea.
  Future<void> _suggest({String? initialText}) async {
    if (!mounted) return;
    final service = FeedbackService(preferences: widget.preferences);
    await FeedbackSheet.show(
      context,
      service: service,
      idea: true,
      initialText: initialText,
    );
    service.close();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    return Scaffold(
      appBar: NexAppBar(
        actions: [
          IconButton(
            key: const ValueKey('modules-arrange'),
            tooltip: l10n.modulesSettingsLabel,
            icon: const Icon(Icons.tune),
            onPressed: () => Navigator.push(
              context,
              NexPageRoute<void>(
                builder: (_) => ModuleSettingsScreen(
                  services: widget.services,
                  preferences: widget.preferences,
                ),
              ),
            ),
          ),
        ],
      ),
      body: ListenableBuilder(
        listenable: widget.preferences,
        builder: (context, _) {
          final searching = _query.trim().isNotEmpty;
          final catalog = _explore || searching;
          bool shownOn(NexModule m) =>
              m.isOn(widget.preferences) && m.id != _installing;
          final terms = _searchText(_query).trim().split(RegExp(r'\s+'));
          bool matches(String text) {
            final searchable = _searchText(text);
            return terms.every(searchable.contains);
          }

          bool inShelf(String id) =>
              searching ||
              _category == null ||
              nexModuleCategory(id) == _category;
          final everyAvailable = nexModules.where(
            (m) => m.available && m.listedInModules,
          );
          final addedCount = everyAvailable.where(shownOn).length;
          final visible = everyAvailable
              .where((m) => inShelf(m.id))
              .where(
                (m) => matches(
                  '${m.title(l10n)} ${m.tagline(l10n)} ${m.about(l10n)} '
                  '${m.points(l10n).join(' ')}',
                ),
              )
              .toList();
          final plans =
              [
                    for (final m in nexModules)
                      if (!m.available && m.listedInModules)
                        NexModulePlan.forModule(m),
                    ...nexModulePlans,
                  ]
                  .where((p) => inShelf(p.id))
                  .where((p) => matches('${p.title(l10n)} ${p.about(l10n)}'))
                  .toList();
          final added = nexModulesInOrder([
            for (final m in visible)
              if (shownOn(m)) m,
          ], widget.preferences);

          String count(int n) =>
              nexDigits('$n', persian: l10n.localeName == 'fa');
          final scheme = theme.colorScheme;
          final browseTile = NexShelfTile(
            key: const ValueKey('modules-explore'),
            title: l10n.modulesMoreTools,
            subtitle: l10n.modulesBrowse,
            icon: Icons.add,
            hue: NexHue.violet,
            onTap: () => _selectTab(true),
          );
          return NexScrollFrame(
            child: ListView(
              controller: _scroll,
              keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
              padding: EdgeInsets.fromLTRB(
                NexSpacing.md,
                NexSpacing.sm,
                NexSpacing.md,
                NexSpacing.lg + nexBottomInset(context),
              ),
              children: [
                NexSurface(
                  color: scheme.primaryContainer,
                  borderRadius: BorderRadius.circular(NexRadius.xl),
                  child: Padding(
                    padding: const EdgeInsets.all(NexSpacing.lg),
                    child: Row(
                      children: [
                        Expanded(
                          flex: 2,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                l10n.modulesWorkspace,
                                style: theme.textTheme.labelMedium,
                              ),
                              Text(
                                l10n.modulesTitle,
                                style: theme.textTheme.headlineLarge,
                              ),
                              const SizedBox(height: NexSpacing.xs),
                              Text(l10n.modulesTagline),
                            ],
                          ),
                        ),
                        Flexible(
                          child: Image.asset(
                            'assets/branding/modules_shelf.png',
                            matchTextDirection: true,
                            excludeFromSemantics: true,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: NexSpacing.md),
                NexSearchField(
                  fieldKey: const ValueKey('modules-search'),
                  controller: _search,
                  hintText: l10n.modulesSearchHint,
                  onChanged: (text) => setState(() => _query = text),
                ),
                const SizedBox(height: NexSpacing.sm),
                if (!searching)
                  NexAdaptiveSegments<bool>(
                    segments: [
                      ButtonSegment(
                        value: false,
                        label: Text(
                          '${l10n.modulesMine}  ${count(addedCount)}',
                        ),
                        icon: const Icon(Icons.grid_view),
                      ),
                      ButtonSegment(
                        value: true,
                        label: Text(
                          '${l10n.modulesExplore}  ${count(everyAvailable.length - addedCount)}',
                        ),
                        icon: const Icon(Icons.explore_outlined),
                      ),
                    ],
                    selected: {_explore},
                    onSelectionChanged: (values) => _selectTab(values.first),
                  ),
                const SizedBox(height: NexSpacing.lg),
                if (!catalog) ...[
                  NexShelfHeading(
                    title: l10n.modulesShelfTitle,
                    icon: Icons.grid_view,
                    note: added.isNotEmpty && _details
                        ? l10n.modulesDetailIntro
                        : l10n.modulesShelfHint,
                    trailing: added.isEmpty
                        ? null
                        : TextButton.icon(
                            key: const ValueKey('modules-details'),
                            onPressed: () =>
                                setState(() => _details = !_details),
                            icon: Icon(
                              _details ? Icons.grid_view : Icons.bar_chart,
                            ),
                            label: Text(
                              _details
                                  ? l10n.modulesCompactMode
                                  : l10n.modulesDetailMode,
                            ),
                          ),
                  ),
                  const SizedBox(height: NexSpacing.sm),
                  if (added.isNotEmpty && _details)
                    ListTile(
                      leading: const Icon(Icons.lock_outline),
                      title: Text(l10n.modulesLocalFacts),
                    ),
                  if (added.isEmpty) ...[
                    Padding(
                      padding: const EdgeInsets.only(bottom: NexSpacing.md),
                      child: Text(
                        l10n.modulesEmpty,
                        style: theme.textTheme.bodyMedium?.copyWith(
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                    ),
                    browseTile,
                  ] else if (_details)
                    LayoutBuilder(
                      builder: (context, constraints) {
                        final cards = [
                          for (final m in added)
                            ModuleShelfDetail(
                              key: ValueKey('details-${m.id}'),
                              module: m,
                              services: widget.services,
                              preferences: widget.preferences,
                              pinned: widget.preferences.isToolPinned(
                                'module.${m.id}',
                              ),
                              onTap: () => _preview(m),
                              onLongPress: () => unawaited(_togglePin(m)),
                              longPressLabel:
                                  widget.preferences.isToolPinned(
                                    'module.${m.id}',
                                  )
                                  ? l10n.unpinFromHome
                                  : l10n.pinToHome,
                            ),
                          browseTile,
                        ];
                        if (constraints.maxWidth >= 570) {
                          return nexShelfPairs(cards);
                        }
                        return Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          spacing: NexSpacing.sm,
                          children: cards,
                        );
                      },
                    )
                  else
                    nexShelfPairs([
                      for (final m in added)
                        NexShelfTile(
                          key: ValueKey('module-${m.id}-go'),
                          title: m.title(l10n),
                          subtitle: m.tagline(l10n),
                          icon: m.icon,
                          hue: m.hue,
                          pinned: widget.preferences.isToolPinned(
                            'module.${m.id}',
                          ),
                          badge: Icons.arrow_forward,
                          onTap: () => _preview(m),
                          onLongPress: () => unawaited(_togglePin(m)),
                          longPressLabel:
                              widget.preferences.isToolPinned('module.${m.id}')
                              ? l10n.unpinFromHome
                              : l10n.pinToHome,
                        ),
                      browseTile,
                    ]),
                ] else ...[
                  NexShelfHeading(
                    icon: searching ? Icons.search : Icons.explore_outlined,
                    title: searching
                        ? l10n.modulesResults
                        : l10n.modulesDiscover,
                    note: searching ? null : l10n.modulesDiscoverHint,
                  ),
                  const SizedBox(height: NexSpacing.sm),
                  if (!searching)
                    SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: Row(
                        children: [
                          for (final kind in [null, ...nexModuleCategories])
                            Padding(
                              padding: const EdgeInsetsDirectional.only(
                                end: NexSpacing.sm,
                              ),
                              child: ChoiceChip(
                                key: ValueKey('modules-shelf-${kind ?? 'all'}'),
                                label: Text(l10n.moduleCategory(kind ?? 'all')),
                                selected: _category == kind,
                                onSelected: (_) {
                                  FocusManager.instance.primaryFocus?.unfocus();
                                  nexTick();
                                  setState(
                                    () => _category =
                                        kind != null && _category == kind
                                        ? null
                                        : kind,
                                  );
                                },
                              ),
                            ),
                        ],
                      ),
                    ),
                  const SizedBox(height: NexSpacing.md),
                  if (visible.isEmpty && plans.isEmpty)
                    Padding(
                      padding: const EdgeInsets.only(bottom: NexSpacing.md),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            l10n.modulesSearchEmpty,
                            style: theme.textTheme.bodyMedium?.copyWith(
                              color: scheme.onSurfaceVariant,
                            ),
                          ),
                          if (searching) ...[
                            const SizedBox(height: NexSpacing.xs),
                            TextButton(
                              key: const ValueKey('modules-search-clear'),
                              onPressed: () {
                                _search.clear();
                                setState(() => _query = '');
                              },
                              child: Text(l10n.clear),
                            ),
                          ],
                        ],
                      ),
                    ),
                  for (final m in visible)
                    Padding(
                      padding: const EdgeInsets.only(bottom: NexSpacing.sm),
                      child: _CatalogCard(
                        key: ValueKey('module-${m.id}'),
                        module: m,
                        installed: shownOn(m),
                        phase: m.id == _installing
                            ? ModuleInstallPhase.installing
                            : m.id == _removing
                            ? ModuleInstallPhase.removing
                            : ModuleInstallPhase.idle,
                        progress: _run,
                        pending: m.id == _busy,
                        onPreview: _busy == null
                            ? () => _preview(m, animateCatalog: true)
                            : null,
                        onToggle: _busy != null
                            ? null
                            : shownOn(m)
                            ? () => _remove(m, animateCatalog: true)
                            : () => _add(m),
                      ),
                    ),
                  if (plans.isNotEmpty) ...[
                    const SizedBox(height: NexSpacing.sm),
                    NexShelfHeading(
                      icon: Icons.schedule_outlined,
                      title: l10n.modulesComing,
                    ),
                    const SizedBox(height: NexSpacing.sm),
                    for (final plan in plans)
                      Padding(
                        padding: const EdgeInsets.only(bottom: NexSpacing.sm),
                        child: _PlanCard(
                          plan: plan,
                          wanted: widget.preferences.wantedModules.contains(
                            plan.id,
                          ),
                          onWant: () => unawaited(_want(plan)),
                        ),
                      ),
                    const SizedBox(height: NexSpacing.sm),
                  ],
                  _SuggestRow(onTap: _suggest),
                ],
              ],
            ),
          );
        },
      ),
    );
  }
}

class _SuggestRow extends StatelessWidget {
  const _SuggestRow({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return NexSurface(
      color: scheme.primary.withValues(alpha: 0.1),
      borderRadius: BorderRadius.circular(NexRadius.lg),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        key: const ValueKey('modules-suggest'),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(NexSpacing.md),
          child: Row(
            children: [
              Icon(Icons.lightbulb_outline, color: scheme.primary),
              const SizedBox(width: NexSpacing.md),
              Expanded(
                child: Text(
                  l10n.modulesSuggest,
                  style: theme.textTheme.titleSmall,
                ),
              ),
              Icon(Icons.chevron_right, color: scheme.onSurfaceVariant),
            ],
          ),
        ),
      ),
    );
  }
}
