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
  bool pinPrimary = true,
}) => nexShowSheet<ModuleShelfAction>(
  context: context,
  builder: (context) {
    final l = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final color = module.hue.of(theme.brightness);
    final points = module.points(l);
    final primaryAction = pinned != null && pinPrimary
        ? ModuleShelfAction.pin
        : installed
        ? ModuleShelfAction.open
        : ModuleShelfAction.add;
    final secondaryAction = installed && pinned != null
        ? (pinPrimary ? ModuleShelfAction.open : ModuleShelfAction.pin)
        : null;
    IconData iconFor(ModuleShelfAction action) => switch (action) {
      ModuleShelfAction.pin =>
        (pinned ?? false) ? Icons.push_pin : Icons.push_pin_outlined,
      ModuleShelfAction.open => Icons.arrow_forward,
      ModuleShelfAction.add => Icons.add,
      ModuleShelfAction.remove => Icons.remove_rounded,
    };
    String labelFor(ModuleShelfAction action) => switch (action) {
      ModuleShelfAction.pin =>
        (pinned ?? false) ? l.unpinFromHome : l.pinToHome,
      ModuleShelfAction.open => l.moduleOpen,
      ModuleShelfAction.add => l.moduleAdd,
      ModuleShelfAction.remove => l.moduleRemove,
    };
    return SingleChildScrollView(
      padding: const EdgeInsets.all(NexSpacing.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              NexIconTile(module.icon, color: color),
              const SizedBox(width: NexSpacing.sm),
              Expanded(
                child: Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: color.withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(NexRadius.pill),
                    ),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: NexSpacing.sm,
                        vertical: NexSpacing.xs,
                      ),
                      child: Text(
                        l.moduleCategory(nexModuleCategory(module.id)),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.labelMedium?.copyWith(
                          color: nexReadableOn(
                            color,
                            scheme.surfaceContainerLowest,
                          ),
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              if (NexDesktopScope.isDesktop(context)) ...[
                const SizedBox(width: NexSpacing.xs),
                CloseButton(onPressed: () => Navigator.maybePop(context)),
              ],
            ],
          ),
          const SizedBox(height: NexSpacing.md),
          Text(module.title(l), style: theme.textTheme.titleLarge),
          const SizedBox(height: NexSpacing.sm),
          Text(
            module.about(l),
            style: theme.textTheme.bodyMedium?.copyWith(
              color: scheme.onSurfaceVariant,
              height: 1.5,
            ),
          ),
          if (points.isNotEmpty) ...[
            const SizedBox(height: NexSpacing.md),
            Wrap(
              spacing: NexSpacing.xs,
              runSpacing: NexSpacing.xs,
              children: [
                for (final point in points)
                  DecoratedBox(
                    decoration: BoxDecoration(
                      color: scheme.surfaceContainerHigh,
                      borderRadius: BorderRadius.circular(NexRadius.pill),
                    ),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: NexSpacing.sm,
                        vertical: NexSpacing.xs,
                      ),
                      child: Text(
                        point,
                        style: theme.textTheme.labelSmall?.copyWith(
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ],
          const SizedBox(height: NexSpacing.md),
          FilledButton.icon(
            key: ValueKey('module-${module.id}-${primaryAction.name}'),
            onPressed: () => Navigator.pop(context, primaryAction),
            icon: Icon(iconFor(primaryAction)),
            label: Text(labelFor(primaryAction)),
          ),
          if (secondaryAction != null) ...[
            const SizedBox(height: NexSpacing.xs),
            FilledButton.tonalIcon(
              key: ValueKey('module-${module.id}-${secondaryAction.name}'),
              onPressed: () => Navigator.pop(context, secondaryAction),
              icon: Icon(iconFor(secondaryAction)),
              label: Text(labelFor(secondaryAction)),
            ),
          ],
          if (installed) ...[
            const SizedBox(height: NexSpacing.xs),
            TextButton(
              key: ValueKey('module-${module.id}-remove'),
              style: TextButton.styleFrom(foregroundColor: scheme.error),
              onPressed: () => Navigator.pop(context, ModuleShelfAction.remove),
              child: Text(l.moduleRemove),
            ),
          ],
        ],
      ),
    );
  },
);
