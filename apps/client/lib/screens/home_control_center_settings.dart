import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:nex_ui/nex_ui.dart';

import '../l10n/app_localizations.dart';
import '../platform/nex_preferences.dart';
import '../widgets/nex_shelf.dart';

/// Uses the same grouped rows, switch and drag grip as notebook arrangement.
class HomeControlCenterSettings extends StatelessWidget {
  const HomeControlCenterSettings({super.key, required this.preferences});

  final NexPreferences preferences;

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: NexAppBar(title: Text(AppLocalizations.of(context).homeMenuLayout)),
    body: ListenableBuilder(
      listenable: preferences,
      builder: (context, _) {
        final l = AppLocalizations.of(context);
        final theme = Theme.of(context);
        final entries = preferences.homeControlCenter;
        final reduced = MediaQuery.disableAnimationsOf(context);

        void move(int from, int to) {
          if (to < 0 || to >= entries.length || from == to) return;
          final next = entries.toList();
          next.insert(to, next.removeAt(from));
          unawaited(preferences.setHomeControlCenter(next));
        }

        return NexScrollFrame(
          child: ReorderableListView(
            key: const ValueKey('control-center-settings-order'),
            padding: EdgeInsets.fromLTRB(
              NexSpacing.md,
              NexSpacing.md,
              NexSpacing.md,
              NexSpacing.lg + nexBottomInset(context),
            ),
            buildDefaultDragHandles: false,
            onReorderItem: move,
            proxyDecorator: (child, index, animation) {
              final lifted = Material(
                type: MaterialType.transparency,
                child: child,
              );
              if (reduced) return lifted;
              return ScaleTransition(
                scale: animation.drive(Tween(begin: 1, end: 1.02)),
                child: lifted,
              );
            },
            header: Padding(
              padding: const EdgeInsets.only(bottom: NexSpacing.md),
              child: Text(
                l.controlCenterCustomizeHint,
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ),
            footer: Padding(
              padding: const EdgeInsets.only(top: NexSpacing.md),
              child: Center(
                child: OutlinedButton.icon(
                  key: const ValueKey('control-center-reset'),
                  onPressed: () =>
                      unawaited(preferences.resetHomeControlCenter()),
                  icon: const Icon(Icons.restart_alt),
                  label: Text(l.controlCenterReset),
                ),
              ),
            ),
            children: [
              for (final (index, entry) in entries.indexed)
                NexGroupedRow(
                  key: ValueKey('control-center-row-${entry.control.name}'),
                  index: index,
                  count: entries.length,
                  child: Padding(
                    padding: const EdgeInsetsDirectional.only(
                      start: NexSpacing.md,
                      top: NexSpacing.xs,
                      bottom: NexSpacing.xs,
                    ),
                    child: Row(
                      children: [
                        Opacity(
                          opacity: entry.visible ? 1 : 0.5,
                          child: NexIconTile(
                            _icon(entry.control),
                            color: theme.colorScheme.primary,
                          ),
                        ),
                        const SizedBox(width: NexSpacing.md),
                        Expanded(
                          child: Text(
                            _label(l, entry.control),
                            style: theme.textTheme.bodyLarge?.copyWith(
                              color: entry.visible
                                  ? null
                                  : theme.colorScheme.onSurfaceVariant,
                            ),
                          ),
                        ),
                        Semantics(
                          label: _label(l, entry.control),
                          child: Switch(
                            key: ValueKey(
                              'control-center-visible-${entry.control.name}',
                            ),
                            value: entry.visible,
                            onChanged: (value) => unawaited(
                              preferences.setHomeControlCenter([
                                for (final current
                                    in preferences.homeControlCenter)
                                  current.control == entry.control
                                      ? (
                                          control: current.control,
                                          visible: value,
                                        )
                                      : current,
                              ]),
                            ),
                          ),
                        ),
                        ReorderableDragStartListener(
                          key: ValueKey(
                            'control-center-drag-${entry.control.name}',
                          ),
                          index: index,
                          child: CallbackShortcuts(
                            bindings: {
                              const SingleActivator(
                                LogicalKeyboardKey.arrowUp,
                              ): () =>
                                  move(index, index - 1),
                              const SingleActivator(
                                LogicalKeyboardKey.arrowDown,
                              ): () =>
                                  move(index, index + 1),
                            },
                            child: Focus(
                              child: Tooltip(
                                message:
                                    '${l.moduleDragTip} · ${_label(l, entry.control)}',
                                child: const SizedBox(
                                  width: nexMinTapTarget,
                                  height: nexMinTapTarget,
                                  child: Icon(Icons.drag_indicator),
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
          ),
        );
      },
    ),
  );

  String _label(AppLocalizations l, NexHomeControl control) =>
      switch (control) {
        NexHomeControl.theme => l.appearanceModeSetting,
        NexHomeControl.view => l.controlCenterDisplay,
        NexHomeControl.arrange => l.timelineArrange,
        NexHomeControl.sections => l.controlCenterSections,
        NexHomeControl.randomTheme => l.layoutRandomTheme,
      };

  IconData _icon(NexHomeControl control) => switch (control) {
    NexHomeControl.theme => Icons.contrast,
    NexHomeControl.view => Icons.grid_view_outlined,
    NexHomeControl.arrange => Icons.category_outlined,
    NexHomeControl.sections => Icons.dashboard_customize_outlined,
    NexHomeControl.randomTheme => Icons.shuffle_rounded,
  };
}
