import 'package:flutter/material.dart';
import 'package:nex_client/modules/module_api.dart';

import 'habit_badges.dart';
import 'module.dart';

/// The three inner tabs of the Habits module (2.13): the day, the insights,
/// and the management tools — the module as its own small app.
enum HabitTab { today, insights, manage }

/// The three inner tabs as one quiet segmented pill.
class HabitTabBar extends StatelessWidget {
  const HabitTabBar({super.key, required this.tab, required this.onChanged});

  final HabitTab tab;
  final ValueChanged<HabitTab> onChanged;

  @override
  Widget build(BuildContext context) {
    final strings = habitsStrings;
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final labels = {
      HabitTab.today: 'today',
      HabitTab.insights: 'tabInsights',
      HabitTab.manage: 'tabManage',
    };
    return Container(
      height: 42,
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: scheme.surfaceContainerHighest.withValues(alpha: 0.65),
        borderRadius: BorderRadius.circular(NexRadius.pill),
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final segmentWidth = constraints.maxWidth / HabitTab.values.length;
          return Stack(
            fit: StackFit.expand,
            children: [
              // One surface moves between slots, just like Home layout.
              AnimatedPositionedDirectional(
                start: tab.index * segmentWidth,
                width: segmentWidth,
                top: 0,
                bottom: 0,
                duration: NexMotion.of(context, NexMotion.standard),
                curve: NexMotion.moveCurve,
                child: IgnorePointer(
                  key: const ValueKey('habits-tab-indicator'),
                  child: Material(
                    color: scheme.surface,
                    borderRadius: BorderRadius.circular(NexRadius.pill),
                    elevation: 1,
                    shadowColor: scheme.shadow.withValues(alpha: 0.25),
                  ),
                ),
              ),
              Material(
                type: MaterialType.transparency,
                child: Row(
                  children: [
                    for (final option in HabitTab.values)
                      Expanded(
                        child: Semantics(
                          button: true,
                          selected: option == tab,
                          child: InkWell(
                            key: ValueKey('habits-tab-${option.name}'),
                            borderRadius: BorderRadius.circular(NexRadius.pill),
                            splashFactory: NoSplash.splashFactory,
                            highlightColor: Colors.transparent,
                            hoverColor: Colors.transparent,
                            focusColor: scheme.primary.withValues(alpha: 0.12),
                            onTap: () => onChanged(option),
                            child: Center(
                              child: Padding(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: NexSpacing.xs,
                                ),
                                child: FittedBox(
                                  fit: BoxFit.scaleDown,
                                  child: Text(
                                    strings(context, labels[option]!),
                                    style: theme.textTheme.labelLarge?.copyWith(
                                      fontWeight: option == tab
                                          ? FontWeight.w700
                                          : FontWeight.w500,
                                      color: option == tab
                                          ? scheme.onSurface
                                          : scheme.onSurfaceVariant,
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
            ],
          );
        },
      ),
    );
  }
}

/// A small congratulation card when a badge is earned.
class HabitNewBadgeCard extends StatelessWidget {
  const HabitNewBadgeCard({
    super.key,
    required this.badges,
    required this.onDismiss,
  });

  final List<HabitBadgeStatus> badges;
  final VoidCallback onDismiss;

  @override
  Widget build(BuildContext context) {
    final strings = habitsStrings;
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final first = badges.first;
    final title = badges.length > 1
        ? strings(context, 'newBadgesEarned', {'n': badges.length})
        : strings(context, 'newBadgeEarned', {
            'name': strings(context, first.def.nameKey),
          });
    return Semantics(
      liveRegion: true,
      child: Container(
        key: const ValueKey('habit-new-badge'),
        padding: const EdgeInsetsDirectional.fromSTEB(
          NexSpacing.md,
          NexSpacing.sm,
          NexSpacing.xs,
          NexSpacing.sm,
        ),
        decoration: BoxDecoration(
          color: scheme.tertiaryContainer.withValues(alpha: 0.7),
          borderRadius: BorderRadius.circular(NexRadius.lg),
          border: Border.all(color: scheme.tertiary.withValues(alpha: 0.35)),
        ),
        child: Row(
          children: [
            CircleAvatar(
              radius: 18,
              backgroundColor: scheme.tertiary.withValues(alpha: 0.18),
              child: Icon(first.def.icon, size: 20, color: scheme.tertiary),
            ),
            const SizedBox(width: NexSpacing.sm),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    strings(context, 'newBadgeTitle'),
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: scheme.tertiary,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  Text(
                    title,
                    style: theme.textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),
            IconButton(
              key: const ValueKey('habit-new-badge-close'),
              tooltip: strings(context, 'close'),
              onPressed: onDismiss,
              icon: const Icon(Icons.close_rounded, size: 20),
            ),
          ],
        ),
      ),
    );
  }
}

/// A gentle, timer-free celebration when every habit for today is kept.
class HabitCelebrationCard extends StatelessWidget {
  const HabitCelebrationCard({super.key, required this.onDismiss});

  final VoidCallback onDismiss;

  @override
  Widget build(BuildContext context) {
    final strings = habitsStrings;
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return TweenAnimationBuilder<double>(
      key: const ValueKey('habits-celebration'),
      tween: Tween(begin: 0.92, end: 1),
      duration: NexMotion.of(context, NexMotion.pop),
      curve: NexMotion.popCurve,
      builder: (context, scale, child) =>
          Transform.scale(scale: scale, child: child),
      child: Container(
        padding: const EdgeInsetsDirectional.fromSTEB(
          NexSpacing.md,
          NexSpacing.md,
          NexSpacing.xs,
          NexSpacing.md,
        ),
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: AlignmentDirectional.topStart,
            end: AlignmentDirectional.bottomEnd,
            colors: [
              scheme.primaryContainer,
              scheme.tertiaryContainer.withValues(alpha: 0.85),
            ],
          ),
          borderRadius: BorderRadius.circular(NexRadius.lg),
        ),
        child: Row(
          children: [
            Icon(Icons.celebration_rounded, color: scheme.primary, size: 30),
            const SizedBox(width: NexSpacing.sm),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    strings(context, 'celebrateAllTitle'),
                    style: theme.textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    strings(context, 'celebrateAllBody'),
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
            IconButton(
              key: const ValueKey('habits-celebrate-close'),
              tooltip: strings(context, 'close'),
              onPressed: onDismiss,
              icon: const Icon(Icons.close_rounded, size: 20),
            ),
          ],
        ),
      ),
    );
  }
}
