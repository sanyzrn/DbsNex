import 'dart:async';

import 'package:flutter/material.dart';
import 'package:nex_ui/nex_ui.dart';

import '../l10n/app_localizations.dart';
import '../platform/nex_preferences.dart';
import '../platform/timeline_shelves.dart';

/// Live shortcuts use the same preferences as Appearance and Home layout.
class HomeLayoutMenu extends StatelessWidget {
  const HomeLayoutMenu({super.key, required this.preferences});

  final NexPreferences preferences;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    return ListenableBuilder(
      listenable: preferences,
      builder: (context, _) => Padding(
        padding: const EdgeInsets.symmetric(horizontal: NexSpacing.sm),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Divider(),
            Row(
              children: [
                for (final grid in [false, true])
                  _choice(
                    grid ? 'view-grid' : 'view-list',
                    grid ? Icons.grid_view_rounded : Icons.view_agenda_outlined,
                    grid ? l.timelineViewGrid : l.timelineViewList,
                    preferences.timelineGrid == grid,
                    () => preferences.setTimelineGrid(grid),
                  ),
                Expanded(
                  child: IconButton(
                    tooltip: l.layoutTitle,
                    icon: const Icon(Icons.dashboard_customize_outlined),
                    onPressed: () =>
                        Navigator.pop(context, HomeMenuAction.layout),
                  ),
                ),
              ],
            ),
            Row(
              children: [
                for (final density in NexCardDensity.values)
                  _choice(
                    'density-${density.name}',
                    switch (density) {
                      NexCardDensity.compact => Icons.density_small,
                      NexCardDensity.standard => Icons.density_medium,
                      NexCardDensity.readable => Icons.density_large,
                    },
                    switch (density) {
                      NexCardDensity.compact => l.cardDensityCompact,
                      NexCardDensity.standard => l.cardDensityStandard,
                      NexCardDensity.readable => l.cardDensityReadable,
                    },
                    preferences.cardDensity == density,
                    () => preferences.setCardDensity(density),
                  ),
              ],
            ),
            Row(
              children: [
                for (final by in NexTimelineArrangement.values)
                  _choice(
                    'arrange-${by.name}',
                    switch (by) {
                      NexTimelineArrangement.time => Icons.schedule_rounded,
                      NexTimelineArrangement.type => Icons.category_outlined,
                      NexTimelineArrangement.tag => Icons.sell_outlined,
                    },
                    switch (by) {
                      NexTimelineArrangement.time => l.timelineArrangeTime,
                      NexTimelineArrangement.type => l.timelineArrangeType,
                      NexTimelineArrangement.tag => l.timelineArrangeTag,
                    },
                    preferences.timelineArrangement == by,
                    () => preferences.setTimelineArrangement(by),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _choice(
    String key,
    IconData icon,
    String label,
    bool selected,
    Future<void> Function() set,
  ) => Expanded(
    child: SizedBox(
      height: nexMinTapTarget,
      child: IconButton.filledTonal(
        key: ValueKey('home-menu-$key'),
        tooltip: label,
        isSelected: selected,
        icon: Icon(icon),
        style: ButtonStyle(
          tapTargetSize: MaterialTapTargetSize.padded,
          backgroundColor: selected
              ? null
              : const WidgetStatePropertyAll(Colors.transparent),
        ),
        onPressed: () {
          if (selected) return;
          nexTick();
          unawaited(set());
        },
      ),
    ),
  );
}

enum HomeMenuAction { profile, settings, layout }
