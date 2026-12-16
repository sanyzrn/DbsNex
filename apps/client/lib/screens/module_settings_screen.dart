import 'dart:async';

import 'package:flutter/material.dart';
import 'package:nex_ui/nex_ui.dart';

import '../l10n/app_localizations.dart';
import '../modules/module_registry.dart';
import '../platform/nex_preferences.dart';
import 'module_shelf_sheet.dart';
import '../platform/nex_services.dart';
import '../widgets/nex_shelf.dart';
import 'tools/tool_catalog.dart';
import 'tools/tool_pin_rows.dart';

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
          final pinned = nexToolsInPinOrder(modules, preferences.pinnedTools);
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
          Widget pin(NexTool tool) => NexToolPinButton(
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
                NexToolPinRows(
                  listKey: 'arrange-home',
                  tools: pinned,
                  trailing: pin,
                  onManage: manage,
                  onReorder: (ids) =>
                      unawaited(preferences.reorderPinnedTools(ids)),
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
                NexToolPinRows(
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
