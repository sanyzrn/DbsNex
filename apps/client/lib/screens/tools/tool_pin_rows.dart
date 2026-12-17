import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:nex_ui/nex_ui.dart';

import '../../l10n/app_localizations.dart';
import '../../platform/nex_preferences.dart';
import '../../widgets/nex_banner.dart';
import '../../widgets/nex_shelf.dart';
import 'tool_catalog.dart';

const _rowActionIconSize = 24.0;
const _pinIconSize = 20.0;
// Match the original drag frame (icon plus padding), not its touch target.
const _rowActionFrameSize = _rowActionIconSize + 2 * NexSpacing.xs;

/// Tools in an order the person sets by dragging.
class NexToolPinRows extends StatelessWidget {
  const NexToolPinRows({
    super.key,
    required this.listKey,
    required this.tools,
    required this.trailing,
    this.onManage,
    this.onReorder,
  });

  final String listKey;
  final List<NexTool> tools;
  final Widget Function(NexTool tool) trailing;
  final ValueChanged<List<String>>? onReorder;
  final ValueChanged<NexTool>? onManage;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    void move(int from, int to) {
      if (to < 0 || to >= tools.length || to == from) return;
      unawaited(HapticFeedback.selectionClick());
      final ids = [for (final tool in tools) tool.id];
      ids.insert(to, ids.removeAt(from));
      onReorder?.call(ids);
    }

    final rows = <Widget>[
      for (final (i, tool) in tools.indexed)
        NexGroupedRow(
          key: ValueKey('$listKey-${tool.id}'),
          index: i,
          count: tools.length,
          child: _ToolRow(
            tool: tool,
            onTap: onManage == null ? null : () => onManage!(tool),
            trailing: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                trailing(tool),
                if (onReorder != null)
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
                            dimension: nexMinTapTarget,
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
                                child: const SizedBox.square(
                                  dimension: _rowActionFrameSize,
                                  child: Icon(
                                    Icons.drag_indicator,
                                    size: _rowActionIconSize,
                                  ),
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
    ];
    if (onReorder == null) {
      return NexViewportCard(
        radius: NexRadius.lg,
        child: Column(children: rows),
      );
    }
    final reduced = MediaQuery.disableAnimationsOf(context);
    final scheme = Theme.of(context).colorScheme;
    return NexViewportCard(
      radius: NexRadius.lg,
      child: ReorderableListView(
        key: ValueKey(listKey),
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        buildDefaultDragHandles: false,
        onReorderStart: (_) => unawaited(HapticFeedback.selectionClick()),
        proxyDecorator: (child, index, animation) {
          final lifted = Material(
            elevation: 4,
            shadowColor: scheme.shadow.withValues(alpha: 0.24),
            color: Colors.transparent,
            borderRadius: BorderRadius.circular(NexRadius.lg),
            clipBehavior: Clip.antiAlias,
            child: child,
          );
          if (reduced) return lifted;
          return ScaleTransition(
            scale: animation.drive(Tween(begin: 1, end: 1.02)),
            child: lifted,
          );
        },
        onReorderItem: move,
        children: rows,
      ),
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
  final VoidCallback? onTap;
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

class NexToolPinButton extends StatelessWidget {
  const NexToolPinButton({
    super.key,
    required this.pinned,
    required this.onPressed,
  });

  final bool pinned;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final scheme = Theme.of(context).colorScheme;
    return IconButton(
      tooltip: pinned ? l.unpinFromHome : l.pinToHome,
      style: IconButton.styleFrom(
        minimumSize: const Size.square(_rowActionFrameSize),
        fixedSize: const Size.square(_rowActionFrameSize),
        maximumSize: const Size.square(_rowActionFrameSize),
        iconSize: _pinIconSize,
        padding: EdgeInsets.zero,
        visualDensity: VisualDensity.standard,
        tapTargetSize: MaterialTapTargetSize.padded,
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

/// Pins [tool] to the home screen or takes it off, and says which, with a
/// way back.
Future<void> nexToggleToolPin(
  BuildContext context,
  NexPreferences preferences,
  NexTool tool,
) async {
  final l = AppLocalizations.of(context);
  unawaited(HapticFeedback.selectionClick());
  final slot = preferences.pinnedTools.indexOf(tool.id);
  final pinned = await preferences.togglePinnedTool(tool.id);
  if (!context.mounted) return;
  nexShowBanner(
    context,
    message: pinned ? l.toolPinned : l.toolUnpinned,
    actionLabel: l.undo,
    onAction: () =>
        unawaited(_undoPin(preferences, tool.id, pinned: pinned, slot: slot)),
  );
}

/// Undo puts the tool back in its old place instead of at the end, and leaves
/// pins made since then alone.
Future<void> _undoPin(
  NexPreferences preferences,
  String id, {
  required bool pinned,
  required int slot,
}) {
  final pins = [...preferences.pinnedTools];
  if (pinned) {
    pins.remove(id);
  } else if (!pins.contains(id)) {
    pins.insert(slot < 0 ? pins.length : slot.clamp(0, pins.length), id);
  }
  return preferences.setPinnedTools(pins);
}
