import 'dart:async';

import 'package:flutter/foundation.dart' show precisionErrorTolerance;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:nex_ui/nex_ui.dart';

import '../l10n/app_localizations.dart';
import '../modules/module_registry.dart';
import '../platform/nex_preferences.dart';
import 'module_shelf_sheet.dart';
import '../platform/nex_services.dart';
import '../widgets/nex_banner.dart';
import '../widgets/nex_shelf.dart';
import 'tools/tool_catalog.dart';
import 'tools/tool_pin_rows.dart';

/// Independent orders for the module shelf and its Home shortcuts.
class ModuleSettingsScreen extends StatefulWidget {
  const ModuleSettingsScreen({
    super.key,
    required this.services,
    required this.preferences,
  });

  final NexServices services;
  final NexPreferences preferences;

  @override
  State<ModuleSettingsScreen> createState() => _ModuleSettingsScreenState();
}

class _ModuleSettingsScreenState extends State<ModuleSettingsScreen> {
  bool _managing = false;

  Future<void> _manage(NexTool tool) async {
    if (_managing) return;
    final module = nexModulesById[tool.id.substring('module.'.length)];
    if (module == null) return;
    _managing = true;
    try {
      final action = await showModuleShelfSheet(
        context,
        module,
        installed: true,
        pinned: widget.preferences.isToolPinned(tool.id),
      );
      if (!mounted) return;
      final l = AppLocalizations.of(context);
      if (action == ModuleShelfAction.pin) {
        await nexToggleToolPin(context, widget.preferences, tool);
      } else if (action == ModuleShelfAction.open) {
        if (!module.available || !module.isOn(widget.preferences)) return;
        await Navigator.of(context).push(
          NexPageRoute<void>(
            builder: (_) => module.open(
              services: widget.services,
              preferences: widget.preferences,
            ),
          ),
        );
      } else if (action == ModuleShelfAction.remove) {
        final removed = await module.turnOff(
          context,
          services: widget.services,
          preferences: widget.preferences,
        );
        if (removed && mounted) {
          nexShowBanner(
            context,
            message: l.moduleRemovedBanner(module.title(l)),
          );
        }
      }
    } finally {
      _managing = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final preferences = widget.preferences;
    return Scaffold(
      appBar: NexAppBar(title: Text(l.modulesSettingsLabel)),
      body: ListenableBuilder(
        listenable: preferences,
        builder: (context, _) {
          final modules = nexModuleTools(
            context,
            services: widget.services,
            preferences: preferences,
          );
          final pinned = nexToolsInPinOrder(modules, preferences.pinnedTools);

          final quiet = theme.textTheme.bodyMedium?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          );
          Widget pin(NexTool tool) => NexToolPinButton(
            pinned: preferences.isToolPinned(tool.id),
            onPressed: () =>
                unawaited(nexToggleToolPin(context, preferences, tool)),
          );
          return NexScrollFrame(
            child: CustomScrollView(
              slivers: [
                _PinnedSection(
                  pinCount: pinned.length,
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(
                      NexSpacing.md,
                      NexSpacing.sm,
                      NexSpacing.md,
                      0,
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text(
                          l.modulesArrangePin,
                          style: theme.textTheme.headlineMedium,
                        ),
                        Text(l.modulesSettingsIntro, style: quiet),
                        const SizedBox(height: NexSpacing.lg),
                        NexShelfHeading(
                          icon: Icons.push_pin_outlined,
                          title: l.moduleSettingsHome,
                          note: pinned.length < 2
                              ? null
                              : l.moduleSettingsHomeHint,
                        ),
                        const SizedBox(height: NexSpacing.sm),
                        if (pinned.isEmpty)
                          Text(l.modulesNoPins, style: quiet)
                        else
                          NexToolPinRows(
                            listKey: 'arrange-home',
                            tools: pinned,
                            trailing: pin,
                            onManage: _manage,
                            onReorder: pinned.length < 2
                                ? null
                                : (ids) => unawaited(
                                    preferences.reorderPinnedTools(ids),
                                  ),
                          ),
                        const SizedBox(height: NexSpacing.lg),
                      ],
                    ),
                  ),
                ),
                SliverPadding(
                  padding: EdgeInsets.fromLTRB(
                    NexSpacing.md,
                    0,
                    NexSpacing.md,
                    NexSpacing.lg + nexBottomInset(context),
                  ),
                  sliver: SliverList.list(
                    children: [
                      NexShelfHeading(
                        icon: Icons.extension_outlined,
                        title: l.moduleSettingsYours,
                        note: modules.length < 2
                            ? null
                            : l.moduleSettingsYoursHint,
                      ),
                      const SizedBox(height: NexSpacing.sm),
                      if (modules.isEmpty)
                        Text(l.moduleSettingsNoModules, style: quiet)
                      else
                        NexToolPinRows(
                          listKey: 'arrange-modules',
                          tools: modules,
                          trailing: pin,
                          onManage: _manage,
                          onReorder: modules.length < 2
                              ? null
                              : (ids) => unawaited(
                                  preferences.setModuleOrder(
                                    _reordered(preferences.moduleOrder, [
                                      for (final id in ids)
                                        id.substring('module.'.length),
                                    ]),
                                  ),
                                ),
                        ),
                      if (modules.length > 1 || pinned.length > 1) ...[
                        const SizedBox(height: NexSpacing.lg),
                        Text(
                          l.modulesGripHelp,
                          textAlign: TextAlign.center,
                          style: quiet,
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}

/// Keep the section below this one at the same screen coordinate while the
/// pinned group grows or shrinks. The correction is applied during layout,
/// so no displaced frame is painted and no synthetic scroll is dispatched.
class _PinnedSection extends SliverToBoxAdapter {
  const _PinnedSection({required this.pinCount, required super.child});

  final int pinCount;

  @override
  _RenderPinnedSection createRenderObject(BuildContext context) =>
      _RenderPinnedSection(pinCount);

  @override
  void updateRenderObject(
    BuildContext context,
    _RenderPinnedSection renderObject,
  ) => renderObject.pinCount = pinCount;
}

class _RenderPinnedSection extends RenderSliverToBoxAdapter {
  _RenderPinnedSection(this._pinCount);

  int _pinCount;
  int? _laidOutPinCount;
  double? _previousExtent;

  set pinCount(int value) {
    if (value == _pinCount) return;
    _pinCount = value;
    markNeedsLayout();
  }

  @override
  void performLayout() {
    super.performLayout();
    final oldExtent = _previousExtent;
    final newExtent = geometry!.scrollExtent;
    final pinsChanged = _laidOutPinCount != _pinCount;
    _previousExtent = newExtent;
    _laidOutPinCount = _pinCount;

    // If only the pinned section is visible, leave it alone. When the lower
    // list is in view, compensate by the actual height of the changed prefix.
    if (!pinsChanged || oldExtent == null) return;
    final offset = constraints.scrollOffset;
    if (oldExtent - offset >= constraints.remainingPaintExtent) {
      return;
    }
    final correction = (newExtent - oldExtent).clamp(-offset, double.infinity);
    if (correction.abs() > precisionErrorTolerance) {
      geometry = SliverGeometry(scrollOffsetCorrection: correction);
    }
  }
}

// Hidden pins and past installation choices keep their stored slots.
List<String> _reordered(List<String> stored, List<String> visible) {
  final slots = visible.toSet();
  var next = 0;
  return [
    for (final id in stored) slots.contains(id) ? visible[next++] : id,
    ...visible.skip(next),
  ];
}
