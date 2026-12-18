import 'dart:async';

import 'package:flutter/material.dart';
import 'package:nex_ui/nex_ui.dart';

import '../../l10n/app_localizations.dart';
import '../../platform/nex_preferences.dart';
import '../../widgets/nex_shelf.dart';
import 'tool_catalog.dart';
import 'tool_pin_rows.dart';

/// The order and visibility of the private tool shortcuts on Home.
class ToolsSettingsScreen extends StatelessWidget {
  const ToolsSettingsScreen({super.key, required this.preferences});

  final NexPreferences preferences;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final theme = Theme.of(context);
    return Scaffold(
      appBar: NexAppBar(title: Text(l.toolsPinSettings)),
      body: ListenableBuilder(
        listenable: preferences,
        builder: (context, _) {
          final tools = nexPrivateTools(context);
          final pinned = nexToolsInPinOrder(tools, preferences.pinnedTools);
          final unpinned = [
            for (final tool in tools)
              if (!preferences.isToolPinned(tool.id)) tool,
          ];
          Widget pin(NexTool tool) => NexToolPinButton(
            pinned: preferences.isToolPinned(tool.id),
            onPressed: () =>
                unawaited(nexToggleToolPin(context, preferences, tool)),
          );
          return NexScrollFrame(
            child: ListView(
              padding: EdgeInsets.fromLTRB(
                NexSpacing.md,
                NexSpacing.sm,
                NexSpacing.md,
                NexSpacing.lg + nexBottomInset(context),
              ),
              children: [
                NexShelfHeading(
                  icon: Icons.push_pin_outlined,
                  title: l.moduleSettingsHome,
                  note: pinned.length > 1 ? l.moduleSettingsHomeHint : null,
                ),
                const SizedBox(height: NexSpacing.sm),
                if (pinned.isEmpty)
                  Text(
                    l.moduleSettingsHomeEmpty,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  )
                else
                  NexToolPinRows(
                    listKey: 'arrange-private',
                    tools: pinned,
                    trailing: pin,
                    onReorder: pinned.length < 2
                        ? null
                        : (ids) =>
                              unawaited(preferences.reorderPinnedTools(ids)),
                  ),
                if (unpinned.isNotEmpty) ...[
                  const SizedBox(height: NexSpacing.lg),
                  NexShelfHeading(
                    icon: Icons.lock_outline,
                    title: l.toolsUnpinned,
                  ),
                  const SizedBox(height: NexSpacing.sm),
                  NexToolPinRows(
                    listKey: 'pin-private',
                    tools: unpinned,
                    trailing: pin,
                  ),
                ],
                if (pinned.length > 1) ...[
                  const SizedBox(height: NexSpacing.lg),
                  Text(
                    l.modulesGripHelp,
                    textAlign: TextAlign.center,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ],
            ),
          );
        },
      ),
    );
  }
}
