import 'dart:async';

import 'package:flutter/material.dart';
import 'package:nex_ui/nex_ui.dart';

import '../l10n/app_localizations.dart';
import '../platform/nex_preferences.dart';
import '../widgets/nex_shelf.dart';
import '../widgets/vault_open_builder.dart';
import 'tools/tool_catalog.dart';
import 'tools/tool_pin_rows.dart';
import 'tools/tools_settings_screen.dart';

class ToolsScreen extends StatelessWidget {
  const ToolsScreen({super.key, this.preferences});

  final NexPreferences? preferences;
  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final preferences = this.preferences;
    // A hold pins a tool to the top of the timeline, or takes it off, with
    // the colour and icon it has here.
    Widget tile(NexTool tool) => preferences == null
        ? _ToolTile(tool: tool)
        : ListenableBuilder(
            listenable: preferences,
            builder: (context, _) => _ToolTile(
              tool: tool,
              pinned: preferences.isToolPinned(tool.id),
              onLongPress: () =>
                  unawaited(nexToggleToolPin(context, preferences, tool)),
            ),
          );
    return Scaffold(
      appBar: NexAppBar(
        title: Text(l.toolsTitle),
        actions: [
          if (preferences != null)
            IconButton(
              tooltip: l.toolsPinSettings,
              icon: const Icon(Icons.tune),
              onPressed: () => Navigator.of(context).push(
                NexPageRoute<void>(
                  builder: (_) => ToolsSettingsScreen(preferences: preferences),
                ),
              ),
            ),
        ],
      ),
      body: SafeArea(
        child: NexScrollFrame(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(
              NexSpacing.md,
              NexSpacing.xs,
              NexSpacing.md,
              NexSpacing.lg,
            ),
            children: [
              // Two shelves: what is behind the lock, and what is not. The
              // lock is the one thing that changes how a tool behaves, so it
              // is the line the page is divided on.
              NexShelfHeading(
                icon: Icons.lock_outline,
                title: l.toolsSectionPrivate,
                note: l.toolsPrivateHint,
              ),
              const SizedBox(height: NexSpacing.sm),
              nexShelfPairs([
                for (final tool in nexPrivateTools(
                  context,
                  biometricOnly: preferences?.appLockBiometricOnly ?? false,
                ))
                  tile(tool),
              ]),
              if (preferences != null) ...[
                const SizedBox(height: NexSpacing.md),
                Text(
                  l.vaultPinShortcutHint,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
              const SizedBox(height: NexSpacing.lg),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(
                    Icons.shield_outlined,
                    size: 18,
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                  const SizedBox(width: NexSpacing.sm),
                  Expanded(
                    child: Text(
                      l.vaultPrivacyHint,
                      style: theme.textTheme.bodySmall,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ToolTile extends StatelessWidget {
  const _ToolTile({required this.tool, this.pinned = false, this.onLongPress});

  final NexTool tool;
  final bool pinned;
  final VoidCallback? onLongPress;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    Widget tile({IconData? badge}) => NexShelfTile(
      key: ValueKey('tool-${tool.id}'),
      title: tool.title,
      subtitle: tool.subtitle,
      icon: tool.icon,
      hue: tool.hue,
      badge: badge,
      pinned: pinned,
      onTap: () => unawaited(tool.push(context)),
      onLongPress: onLongPress,
      longPressLabel: onLongPress == null
          ? null
          : (pinned ? l.unpinFromHome : l.pinToHome),
    );
    if (!tool.locked) return tile();
    return VaultOpenBuilder(
      builder: (context, open) => tile(badge: nexLockBadge(open: open)),
    );
  }
}
