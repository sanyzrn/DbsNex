import 'package:flutter/material.dart';
import 'package:nex_ui/nex_ui.dart';

import '../../l10n/app_localizations.dart';
import '../../modules/module_registry.dart';
import '../../platform/nex_preferences.dart';
import '../../platform/nex_services.dart';
import '../../platform/vault_store.dart';
import '../../widgets/nex_shelf.dart';
import '../vault_screen.dart';

/// One thing on the Tools page: what it is called, how it looks, and where it
/// leads. The Tools page and the tools pinned to the home screen are drawn
/// from the same list, so a pinned tool has the colour and icon it has there.
class NexTool {
  const NexTool({
    required this.id,
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.hue,
    required this.open,
    this.locked = false,
  });

  /// Stable: what a pin is stored as.
  final String id;
  final String title, subtitle;
  final IconData icon;
  final NexHue hue;

  /// Behind the fingerprint. Its screen asks for it, wherever it is opened
  /// from, and its pinned shortcut never shows private contents.
  final bool locked;

  final WidgetBuilder open;

  Future<void> push(BuildContext context) =>
      Navigator.push(context, NexPageRoute<void>(builder: open));
}

/// The private tools, behind the lock.
///
/// [biometricOnly] is the Security screen's switch of the same name, passed
/// through so the vault asks for the fingerprint exactly when the app's own
/// gate does — a preference the vault quietly ignored is a preference
/// enforced nowhere (SEC-01).
List<NexTool> nexPrivateTools(
  BuildContext context, {
  bool biometricOnly = false,
}) {
  final l = AppLocalizations.of(context);
  return [
    NexTool(
      id: 'vault.password',
      title: l.vaultPasswords,
      subtitle: l.vaultPasswordsHint,
      icon: Icons.key_rounded,
      hue: NexHue.amber,
      locked: true,
      open: (_) =>
          VaultScreen(kind: VaultKind.password, biometricOnly: biometricOnly),
    ),
    NexTool(
      id: 'vault.card',
      title: l.vaultCards,
      subtitle: l.vaultCardsHint,
      icon: Icons.credit_card_rounded,
      hue: NexHue.teal,
      locked: true,
      open: (_) =>
          VaultScreen(kind: VaultKind.card, biometricOnly: biometricOnly),
    ),
    NexTool(
      id: 'vault.message',
      title: l.toolsMessages,
      subtitle: l.toolsMessagesHint,
      icon: Icons.chat_bubble_outline,
      hue: NexHue.violet,
      locked: true,
      open: (_) =>
          VaultScreen(kind: VaultKind.message, biometricOnly: biometricOnly),
    ),
  ];
}

/// The modules that are added.
List<NexTool> nexModuleTools(
  BuildContext context, {
  required NexServices services,
  required NexPreferences preferences,
}) {
  final l = AppLocalizations.of(context);
  return [
    for (final module in nexModulesInOrder(
      nexModulesOn(preferences),
      preferences,
    ))
      NexTool(
        id: 'module.${module.id}',
        title: module.title(l),
        subtitle: module.tagline(l),
        icon: module.icon,
        hue: module.hue,
        open: (_) => module.open(services: services, preferences: preferences),
      ),
  ];
}

/// Tools selected from saved pins, in the order within that group.
List<NexTool> nexToolsInPinOrder(List<NexTool> tools, List<String> pins) {
  final byId = {for (final tool in tools) tool.id: tool};
  return [for (final id in pins.toSet()) ?byId[id]];
}

/// Private tool shortcuts lead the rail, with modules following in their own
/// saved pin order. Missing or retired shortcuts are skipped on display.
List<NexTool> nexPinnedTools(
  BuildContext context, {
  required NexServices services,
  required NexPreferences preferences,
}) {
  final pins = preferences.pinnedTools;
  if (pins.isEmpty) return const [];
  return [
    ...nexToolsInPinOrder(
      nexPrivateTools(context, biometricOnly: preferences.appLockBiometricOnly),
      pins,
    ),
    if (pins.any((id) => id.startsWith('module.')))
      ...nexToolsInPinOrder(
        nexModuleTools(context, services: services, preferences: preferences),
        pins,
      ),
  ];
}
