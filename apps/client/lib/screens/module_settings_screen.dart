import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:nex_ui/nex_ui.dart';

import '../l10n/app_localizations.dart';
import '../modules/module_registry.dart';
import '../platform/nex_preferences.dart';
import 'module_shelf_sheet.dart';
import '../platform/nex_services.dart';
import '../widgets/nex_shelf.dart';
import 'tools/tool_catalog.dart';
import 'tools_screen.dart' show nexToggleToolPin;

/// Independent orders for the module shelf and its Home shortcuts.
class ModuleSettingsScreen extends StatelessWidget {
  const ModuleSettingsScreen({
    super.key,
    required this.services,
    required this.preferences,
  });

  final NexServices services;
  final NexPreferences preferences;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final theme = Theme.of(context);
    return Scaffold(
      appBar: NexAppBar(title: Text(l.modulesSettingsLabel)),
      body: ListenableBuilder(
        listenable: preferences,
        builder: (context, _) {
          final modules = nexModuleTools(
            context,
            services: services,
            preferences: preferences,
          );
          final byId = {for (final tool in modules) tool.id: tool};
          final pinned = [for (final id in preferences.pinnedTools) ?byId[id]];
          Future<void> manage(NexTool tool) async {
            final module = nexModulesById[tool.id.substring('module.'.length)]!;
            final action = await showModuleShelfSheet(
              context,
              module,
              installed: true,
              pinned: preferences.isToolPinned(tool.id),
            );
            if (!context.mounted) return;
            if (action == ModuleShelfAction.pin) {
              await nexToggleToolPin(context, preferences, tool);
            } else if (action == ModuleShelfAction.remove) {
              await module.turnOff(
                context,
                services: services,
                preferences: preferences,
              );
            }
          }

          final quiet = theme.textTheme.bodyMedium?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          );
          Widget pin(NexTool tool) => _PinButton(
            pinned: preferences.isToolPinned(tool.id),
            onPressed: () =>
                unawaited(nexToggleToolPin(context, preferences, tool)),
          );
          return ListView(
            padding: EdgeInsets.fromLTRB(
              NexSpacing.md,
              NexSpacing.sm,
              NexSpacing.md,
              NexSpacing.lg + nexBottomInset(context),
            ),
            children: [
              Text(l.modulesArrangePin, style: theme.textTheme.headlineMedium),
              Text(l.modulesSettingsIntro, style: quiet),
              const SizedBox(height: NexSpacing.lg),
              NexShelfHeading(
                icon: Icons.push_pin_outlined,
                title: l.moduleSettingsHome,
                note: pinned.isEmpty ? null : l.moduleSettingsHomeHint,
              ),
              const SizedBox(height: NexSpacing.sm),
              if (pinned.isEmpty)
                Padding(
                  padding: const EdgeInsets.only(bottom: NexSpacing.md),
                  child: Text(l.modulesNoPins, style: quiet),
                )
              else
                _Arranged(
                  listKey: 'arrange-home',
                  tools: pinned,
                  trailing: pin,
                  onManage: manage,
                  onReorder: (ids) => unawaited(
                    preferences.setPinnedTools(
                      _reordered(preferences.pinnedTools, ids),
                    ),
                  ),
                ),
              const SizedBox(height: NexSpacing.lg),
              NexShelfHeading(
                icon: Icons.extension_outlined,
                title: l.moduleSettingsYours,
                note: modules.length < 2 ? null : l.moduleSettingsYoursHint,
              ),
              const SizedBox(height: NexSpacing.sm),
              if (modules.isEmpty)
                Text(l.moduleSettingsNoModules, style: quiet)
              else
                _Arranged(
                  listKey: 'arrange-modules',
                  tools: modules,
                  trailing: pin,
                  onManage: manage,
                  onReorder: (ids) => unawaited(
                    preferences.setModuleOrder(
                      _reordered(preferences.moduleOrder, [
                        for (final id in ids) id.substring('module.'.length),
                      ]),
                    ),
                  ),
                ),
              const SizedBox(height: NexSpacing.lg),
              Text(
                l.modulesGripHelp,
                textAlign: TextAlign.center,
                style: quiet,
              ),
            ],
          );
        },
      ),
    );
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

/// Tools in an order the person sets by dragging.
class _Arranged extends StatelessWidget {
  const _Arranged({
    required this.listKey,
    required this.tools,
    required this.trailing,
    required this.onManage,
    required this.onReorder,
  });

  final String listKey;
  final List<NexTool> tools;
  final Widget Function(NexTool tool) trailing;
  final ValueChanged<List<String>> onReorder;
  final ValueChanged<NexTool> onManage;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    void move(int from, int to) {
      if (to < 0 || to >= tools.length || to == from) return;
      final ids = [for (final tool in tools) tool.id];
      ids.insert(to, ids.removeAt(from));
      onReorder(ids);
    }

    return ReorderableListView(
      key: ValueKey(listKey),
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      buildDefaultDragHandles: false,
      proxyDecorator: (child, index, animation) => Material(
        type: MaterialType.transparency,
        child: ScaleTransition(
          scale: animation.drive(Tween(begin: 1, end: 1.02)),
          child: child,
        ),
      ),
      onReorderItem: move,
      children: [
        for (final (i, tool) in tools.indexed)
          NexGroupedRow(
            key: ValueKey('$listKey-${tool.id}'),
            index: i,
            count: tools.length,
            child: _ToolRow(
              tool: tool,
              onTap: () => onManage(tool),
              trailing: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  trailing(tool),
                  ReorderableDragStartListener(
                    index: i,
                    child: CallbackShortcuts(
                      bindings: {
                        const SingleActivator(LogicalKeyboardKey.arrowUp): () =>
                            move(i, i - 1),
                        const SingleActivator(
                          LogicalKeyboardKey.arrowDown,
                        ): () =>
                            move(i, i + 1),
                      },
                      child: Focus(
                        child: Tooltip(
                          message: '${l.moduleDragTip} · ${tool.title}',
                          child: SizedBox.square(
                            dimension: 48,
                            child: Center(
                              child: DecoratedBox(
                                decoration: BoxDecoration(
                                  color: Theme.of(context)
                                      .colorScheme
                                      .surfaceContainerLow,
                                  borderRadius: BorderRadius.circular(
                                    NexRadius.md,
                                  ),
                                  border: Border.all(
                                    color: Theme.of(context)
                                        .colorScheme
                                        .outlineVariant,
                                  ),
                                ),
                                child: const Padding(
                                  padding: EdgeInsets.all(NexSpacing.xs),
                                  child: Icon(Icons.drag_indicator),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }
}

class _ToolRow extends StatelessWidget {
  const _ToolRow({
    required this.tool,
    required this.onTap,
    required this.trailing,
  });

  final NexTool tool;
  final VoidCallback onTap;
  final Widget trailing;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsetsDirectional.only(
          start: NexSpacing.md,
          top: NexSpacing.xs,
          bottom: NexSpacing.xs,
        ),
        child: Row(
          children: [
            NexIconTile(tool.icon, color: tool.hue.of(theme.brightness)),
            const SizedBox(width: NexSpacing.md),
            Expanded(
              child: Text(
                tool.title,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.bodyLarge,
              ),
            ),
            trailing,
          ],
        ),
      ),
    );
  }
}

class _PinButton extends StatelessWidget {
  const _PinButton({required this.pinned, required this.onPressed});

  final bool pinned;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final scheme = Theme.of(context).colorScheme;
    return IconButton(
      tooltip: pinned ? l.unpinFromHome : l.pinToHome,
      style: IconButton.styleFrom(
        backgroundColor: pinned
            ? scheme.primaryContainer
            : scheme.surfaceContainerLow,
        side: BorderSide(
          color: pinned ? scheme.primary : scheme.outlineVariant,
        ),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(NexRadius.md),
        ),
      ),
      isSelected: pinned,
      onPressed: onPressed,
      icon: Icon(Icons.push_pin_outlined, color: scheme.onSurfaceVariant),
      selectedIcon: Icon(Icons.push_pin, color: scheme.primary),
    );
  }
}
