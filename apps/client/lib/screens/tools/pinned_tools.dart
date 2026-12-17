import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:nex_ui/nex_ui.dart';

import '../../l10n/app_localizations.dart';
import '../../modules/module_registry.dart';
import '../../platform/nex_preferences.dart';
import '../../platform/nex_services.dart';
import '../../modules/nex_stored_module.dart';
import '../../widgets/module_peek.dart';
import '../../widgets/nex_shelf.dart';
import '../../widgets/vault_open_builder.dart';
import 'tool_pin_rows.dart';
import 'pinned_module_summary.dart';
import 'tool_catalog.dart';

/// The tools pinned to the home screen, as one row of small live tiles —
/// see [NexGlanceRail].
///
/// Private tools use square shortcuts with a lock badge. Module cards pair
/// their name with local facts and show progress when they can measure it.
class PinnedTools extends StatefulWidget {
  const PinnedTools({
    super.key,
    required this.services,
    required this.preferences,
    this.hidden = false,
  });

  final NexServices services;
  final NexPreferences preferences;
  final bool hidden;

  @override
  State<PinnedTools> createState() => _PinnedToolsState();
}

class _PinnedToolsState extends State<PinnedTools> with WidgetsBindingObserver {
  StreamSubscription<String>? _modules;
  StreamSubscription<void>? _cycle;
  Timer? _day;
  Map<String, NexPinnedSummary> _facts = const {};
  String _signature = '';
  int _generation = 0;
  bool _queued = false;
  bool _foreground = true;

  String get _currentSignature {
    final p = widget.preferences;
    final pinnedModules = p.pinnedTools.where((id) {
      const prefix = 'module.';
      return id.startsWith(prefix) &&
          nexModuleActive(id.substring(prefix.length), p);
    }).toList()..sort();
    return '${pinnedModules.join(',')}|${p.solarCalendar}|'
        '${p.pauseMode}|${p.pauseLength}|'
        '${p.cycleSetUp}|${p.cycleMode}|${p.cycleTypicalLength}|'
        '${p.cycleTypicalPeriod}|${p.cyclePregnancyStart}';
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _attach();
  }

  void _attach() {
    _signature = _currentSignature;
    widget.preferences.addListener(_preferencesChanged);
    _modules = widget.services.moduleChanges.listen((id) {
      if (widget.preferences.pinnedTools.contains('module.$id')) _queueLoad();
    });
    _cycle = widget.services.cycleChanges.listen((_) {
      if (widget.preferences.pinnedTools.contains('module.cycle')) _queueLoad();
    });
  }

  void _preferencesChanged() {
    final next = _currentSignature;
    if (next == _signature) return;
    _signature = next;
    _queueLoad();
  }

  void _queueLoad() {
    if (_queued || !mounted || !_foreground) return;
    _queued = true;
    scheduleMicrotask(() {
      _queued = false;
      if (mounted && _foreground) unawaited(_load());
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _queueLoad();
  }

  @override
  void didUpdateWidget(PinnedTools old) {
    super.didUpdateWidget(old);
    if (old.services != widget.services ||
        old.preferences != widget.preferences) {
      unawaited(_modules?.cancel());
      unawaited(_cycle?.cancel());
      old.preferences.removeListener(_preferencesChanged);
      _facts = const {};
      _attach();
    }
    if (old.hidden != widget.hidden ||
        old.services != widget.services ||
        old.preferences != widget.preferences) {
      _generation++;
      _queueLoad();
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _foreground = state == AppLifecycleState.resumed;
    if (_foreground) {
      _queueLoad();
    } else {
      _day?.cancel();
    }
  }

  Future<void> _load() async {
    final generation = ++_generation;
    _day?.cancel();
    final tools = widget.hidden
        ? const <NexTool>[]
        : nexPinnedTools(
            context,
            services: widget.services,
            preferences: widget.preferences,
          );
    final ids = tools
        .where((t) => t.id.startsWith('module.'))
        .map((t) => t.id.substring('module.'.length))
        .toList();
    if (ids.isEmpty) {
      if (_facts.isNotEmpty) setState(() => _facts = const {});
      return;
    }
    final l = AppLocalizations.of(context);
    final now = DateTime.now();
    final results = await Future.wait(
      ids.map((id) async {
        try {
          return MapEntry(
            id,
            await nexPinnedModuleSummary(
              id: id,
              services: widget.services,
              preferences: widget.preferences,
              l10n: l,
              now: now,
            ),
          );
        } catch (_) {
          return MapEntry(id, NexPinnedSummary(l.pinModuleUnavailable));
        }
      }),
    );
    if (!mounted || generation != _generation || widget.hidden) return;
    setState(
      () => _facts = {
        for (final result in results)
          if (result.value != null) result.key: result.value!,
      },
    );
    if (_foreground) {
      final after = DateTime.now();
      _day = Timer(
        DateTime(after.year, after.month, after.day + 1).difference(after) +
            const Duration(seconds: 1),
        _queueLoad,
      );
    }
  }

  Future<void> _tap(BuildContext context, NexTool tool) async {
    final id = tool.id.startsWith('module.')
        ? tool.id.substring('module.'.length)
        : null;
    if (nexModulesById[id] case final NexStoredModule module) {
      return nexShowModulePeek(
        context,
        module: module,
        services: widget.services,
        preferences: widget.preferences,
      );
    }
    return tool.push(context);
  }

  @override
  void dispose() {
    _generation++;
    _day?.cancel();
    unawaited(_modules?.cancel());
    unawaited(_cycle?.cancel());
    widget.preferences.removeListener(_preferencesChanged);
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: widget.preferences,
    builder: (context, _) {
      final tools = widget.hidden
          ? const <NexTool>[]
          : nexPinnedTools(
              context,
              services: widget.services,
              preferences: widget.preferences,
            );
      final l = AppLocalizations.of(context);
      Widget tile(NexTool tool, NexPinnedSummary facts) => NexShelfTile(
        compact: true,
        title: tool.title,
        subtitle: '',
        icon: tool.icon,
        hue: tool.hue,
        progress: facts.progress,
        compactContent: _PinnedFacts(title: tool.title, facts: facts),
        onTap: () => unawaited(_tap(context, tool)),
        onLongPress: () =>
            unawaited(nexToggleToolPin(context, widget.preferences, tool)),
        longPressLabel: l.unpinFromHome,
      );
      final vault = tools.where((tool) => tool.locked).toList();
      return NexAnimatedSize(
        duration: NexMotion.standard,
        reverseDuration: NexMotion.standard,
        child: tools.isEmpty
            ? const SizedBox(width: double.infinity)
            : Padding(
                padding: const EdgeInsets.only(
                  top: NexSpacing.xs,
                  bottom: NexSpacing.sm,
                ),
                child: NexGlanceRail(
                  itemCount: tools.length,
                  vaultCount: vault.length,
                  vault: vault.isEmpty
                      ? null
                      : VaultOpenBuilder(
                          builder: (context, open) => _VaultCapsule(
                            open: open,
                            children: [
                              for (final tool in vault)
                                _VaultShortcut(
                                  key: ValueKey('pinned-tool-${tool.id}'),
                                  tool: tool,
                                  open: open,
                                  onTap: () => unawaited(_tap(context, tool)),
                                  onLongPress: () => unawaited(
                                    nexToggleToolPin(
                                      context,
                                      widget.preferences,
                                      tool,
                                    ),
                                  ),
                                ),
                            ],
                          ),
                        ),
                  modules: [
                    for (final tool in tools)
                      if (!tool.locked)
                        KeyedSubtree(
                          key: ValueKey('pinned-tool-${tool.id}'),
                          child: tile(
                            tool,
                            _facts[tool.id.substring('module.'.length)] ??
                                NexPinnedSummary(l.pinModuleLoading),
                          ),
                        ),
                  ],
                ),
              ),
      );
    },
  );
}

/// The pinned tools as one row across the home screen (2.8.0): each a small
/// live tile, the row scrolling sideways once there are more than fit.
///
/// They used to be a grid two to a row, which gave three modules two rows of
/// the first screen — and a whole row to whichever was the odd one out — on
/// a screen whose subject is the notes below. Modules retain their readable
/// card widths while private shortcuts share a compact capsule.
class NexGlanceRail extends StatelessWidget {
  const NexGlanceRail({
    super.key,
    required this.modules,
    required this.itemCount,
    this.vault,
    this.vaultCount = 0,
  });

  final List<Widget> modules;
  final Widget? vault;
  final int vaultCount;

  /// Total pinned shortcuts (private + modules).
  final int itemCount;

  /// The room between two tiles.
  static const _gap = NexSpacing.sm + NexSpacing.xs;

  /// As wide as a tile gets, so two tiles in a wide window stay tiles.
  static const _widest = 280.0;

  /// As narrow as a tile gets in a scrolling row, so its facts stay readable.
  static const _narrowest = 148.0;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final inner = constraints.maxWidth - NexSpacing.md * 2;
      // Larger text gets wider tiles rather than cut-off facts: the row
      // scrolls, so a tile can afford the room its words need.
      final scale = MediaQuery.textScalerOf(context).scale(1).clamp(1.0, 1.5);
      final minWidth = _narrowest * scale;
      final maxWidth = _widest * scale;
      final vaultWidth = vault != null && vaultCount > 0
          ? 2 * NexSpacing.xs + vaultCount * nexMinTapTarget + (vaultCount - 1)
          : 0.0;
      final available = vault != null && vaultCount > 0
          ? inner - vaultWidth - _gap
          : inner;
      final double width;
      if (modules.length <= 1) {
        width = available.clamp(minWidth, maxWidth);
      } else if (modules.length == 2) {
        width = ((available - _gap) / 2).clamp(minWidth, maxWidth);
      } else {
        width = ((inner - _gap * 2) / 2.3).clamp(minWidth, maxWidth);
      }
      return SingleChildScrollView(
        key: const ValueKey('glance-rail'),
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: NexSpacing.md),
        child: IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (vault case final group?) Center(child: group),
              for (final (i, module) in modules.indexed) ...[
                if (i > 0 || vault != null) const SizedBox(width: _gap),
                SizedBox(width: math.max(0, width), child: module),
              ],
            ],
          ),
        ),
      );
    },
  );
}

const _vaultCapsuleHeight = nexMinTapTarget + NexSpacing.sm;

class _VaultCapsule extends StatelessWidget {
  const _VaultCapsule({required this.open, required this.children});

  final bool open;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final shape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(NexRadius.lg),
      side: BorderSide(color: scheme.outlineVariant),
    );
    return Stack(
      key: const ValueKey('vault-shortcut-capsule'),
      children: [
        Material(
          color: scheme.surfaceContainerLow,
          shape: shape,
          clipBehavior: Clip.antiAlias,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: NexSpacing.xs),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                for (final (index, child) in children.indexed) ...[
                  if (index != 0)
                    SizedBox(
                      key: ValueKey('vault-shortcut-divider-$index'),
                      width: 1,
                      height: NexSpacing.md,
                      child: ColoredBox(color: scheme.outlineVariant),
                    ),
                  SizedBox(
                    width: nexMinTapTarget,
                    height: _vaultCapsuleHeight,
                    child: child,
                  ),
                ],
              ],
            ),
          ),
        ),
        PositionedDirectional(
          top: 0,
          end: 0,
          child: IgnorePointer(
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: scheme.surface,
                shape: BoxShape.circle,
                border: Border.all(color: scheme.outlineVariant),
              ),
              child: SizedBox.square(
                dimension: NexSpacing.md + 2,
                child: Icon(
                  nexLockBadge(open: open),
                  size: 12,
                  color: scheme.onSurfaceVariant,
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _VaultShortcut extends StatelessWidget {
  const _VaultShortcut({
    super.key,
    required this.tool,
    required this.open,
    required this.onTap,
    required this.onLongPress,
  });

  final NexTool tool;
  final bool open;
  final VoidCallback onTap;
  final VoidCallback onLongPress;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final foreground = Theme.of(context).colorScheme.onSurfaceVariant;
    return Semantics(
      button: true,
      label: tool.title,
      value: open ? null : l10n.vaultLocked,
      onLongPressHint: l10n.unpinFromHome,
      child: Tooltip(
        message: tool.title,
        excludeFromSemantics: true,
        child: InkWell(
          onTap: onTap,
          onLongPress: onLongPress,
          focusColor: foreground.withValues(alpha: 0.22),
          hoverColor: foreground.withValues(alpha: 0.10),
          splashColor: foreground.withValues(alpha: 0.18),
          child: Icon(tool.icon, color: foreground, size: 22),
        ),
      ),
    );
  }
}

class _PinnedFacts extends StatelessWidget {
  const _PinnedFacts({required this.title, required this.facts});

  final String title;
  final NexPinnedSummary facts;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        ExcludeSemantics(
          child: Text(
            title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: theme.textTheme.labelSmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
              height: 1.15,
            ),
          ),
        ),
        const SizedBox(height: NexSpacing.xs),
        Text(
          facts.primary,
          // With nothing under it the first fact has both rows: "Add your
          // first word" reads whole instead of being cut at the tile's edge.
          maxLines: facts.secondary == null ? 2 : 1,
          overflow: TextOverflow.ellipsis,
          textDirection: nexDirectionOf(facts.primary),
          style: theme.textTheme.bodySmall?.copyWith(
            fontWeight: FontWeight.w600,
            height: 1.15,
          ),
        ),
        if (facts.secondary case final text?)
          Text(
            text,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            textDirection: nexDirectionOf(text),
            style: theme.textTheme.labelSmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
              height: 1.15,
            ),
          ),
      ],
    );
  }
}
