import 'package:flutter/material.dart';
import 'package:nex_ui/nex_ui.dart';

import '../l10n/app_localizations.dart';
import '../modules/module_registry.dart';
import '../widgets/nex_dialog.dart';
import '../widgets/nex_shelf.dart';
import 'module_shelves.dart';

enum ModuleShelfAction { add, open, pin, remove }

Future<ModuleShelfAction?> showModuleShelfSheet(
  BuildContext context,
  NexModule module, {
  required bool installed,
  bool? pinned,
}) => nexShowSheet<ModuleShelfAction>(
  context: context,
  builder: (context) {
    final l = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final action = pinned != null
        ? ModuleShelfAction.pin
        : installed
        ? ModuleShelfAction.open
        : ModuleShelfAction.add;
    return SingleChildScrollView(
      padding: const EdgeInsets.all(NexSpacing.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              NexIconTile(module.icon, color: module.hue.of(theme.brightness)),
              const Spacer(),
              CloseButton(onPressed: () => Navigator.pop(context)),
            ],
          ),
          const SizedBox(height: NexSpacing.md),
          Text(module.title(l), style: theme.textTheme.titleLarge),
          const SizedBox(height: NexSpacing.sm),
          Text(module.about(l)),
          const SizedBox(height: NexSpacing.sm),
          Text(
            l.moduleCategory(nexModuleCategory(module.id)),
            style: theme.textTheme.labelMedium,
          ),
          const SizedBox(height: NexSpacing.md),
          FilledButton.icon(
            key: ValueKey('module-${module.id}-${action.name}'),
            onPressed: () => Navigator.pop(context, action),
            icon: Icon(
              pinned != null
                  ? Icons.push_pin_outlined
                  : installed
                  ? Icons.arrow_forward
                  : Icons.add,
            ),
            label: Text(
              pinned != null
                  ? (pinned ? l.unpinFromHome : l.pinToHome)
                  : installed
                  ? l.moduleOpen
                  : l.moduleAdd,
            ),
          ),
          if (pinned != null)
            TextButton(
              key: ValueKey('module-${module.id}-remove'),
              onPressed: () => Navigator.pop(context, ModuleShelfAction.remove),
              child: Text(l.moduleRemove),
            ),
        ],
      ),
    );
  },
);
