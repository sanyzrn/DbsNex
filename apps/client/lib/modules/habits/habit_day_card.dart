import 'package:flutter/material.dart';
import 'package:nex_client/modules/module_api.dart';

import 'habit_row.dart';
import 'habit_visuals.dart';
import 'module.dart';

/// The card at the top of Today, coloured by the hour — dawn, day, dusk,
/// night — with the day ring, how many are kept, and the longest streak
/// still going.
class HabitsDayCard extends StatelessWidget {
  const HabitsDayCard({
    super.key,
    required this.now,
    required this.pieces,
    required this.done,
    required this.due,
    required this.resting,
    required this.best,
  });

  final DateTime now;
  final List<HabitDayPiece> pieces;
  final int done;
  final int due;
  final int resting;
  final HabitRow? best;

  static (Color, Color) _sky(int hour) => switch (hour) {
    >= 5 && < 11 => (const Color(0xFFB45309), const Color(0xFFBE123C)),
    >= 11 && < 17 => (const Color(0xFF0369A1), const Color(0xFF0F766E)),
    >= 17 && < 21 => (const Color(0xFF4338CA), const Color(0xFF7E22CE)),
    _ => (const Color(0xFF1E1B4B), const Color(0xFF3730A3)),
  };

  @override
  Widget build(BuildContext context) {
    final strings = habitsStrings;
    final theme = Theme.of(context);
    final persian = NexModuleStrings.persian(context);
    const white = Colors.white;
    final (from, to) = _sky(now.hour);
    final left = due - done;
    final caption = due == 0
        ? strings(context, resting > 0 ? 'heroRest' : 'heroNone')
        : left == 0
        ? strings(context, 'heroAll')
        : left == 1
        ? strings(context, 'heroOneLeft')
        : strings(context, 'heroLeft', {'n': left});
    final best = this.best;
    final bestName = best == null
        ? ''
        : best.habit.name.isEmpty
        ? strings(context, 'untitled')
        : best.habit.name;
    return Semantics(
      container: true,
      label: strings(context, 'todaySummary', {'done': done, 'total': due}),
      child: DecoratedBox(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: AlignmentDirectional.topStart,
            end: AlignmentDirectional.bottomEnd,
            colors: [from, to],
          ),
          borderRadius: BorderRadius.circular(NexRadius.xl),
          boxShadow: [
            BoxShadow(
              color: to.withValues(alpha: 0.28),
              blurRadius: 18,
              offset: const Offset(0, 8),
            ),
          ],
        ),
        child: Padding(
          padding: const EdgeInsets.all(NexSpacing.lg),
          child: Row(
            children: [
              HabitDayRing(
                pieces: pieces,
                size: 104,
                child: ExcludeSemantics(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        nexDigits('$done/$due', persian: persian),
                        style: theme.textTheme.headlineSmall?.copyWith(
                          color: white,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      Icon(
                        due > 0 && done >= due
                            ? Icons.celebration_rounded
                            : Icons.wb_sunny_outlined,
                        size: 16,
                        color: white.withValues(alpha: 0.8),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: NexSpacing.lg),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      nexModuleDateLabel(context, now),
                      style: theme.textTheme.labelLarge?.copyWith(
                        color: white.withValues(alpha: 0.85),
                      ),
                    ),
                    const SizedBox(height: NexSpacing.xs),
                    Text(
                      caption,
                      key: const ValueKey('habits-hero-caption'),
                      style: theme.textTheme.titleMedium?.copyWith(
                        color: white,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    if (best != null && best.standing.streak >= 2) ...[
                      const SizedBox(height: NexSpacing.sm),
                      DecoratedBox(
                        decoration: BoxDecoration(
                          color: white.withValues(alpha: 0.16),
                          borderRadius: BorderRadius.circular(NexRadius.pill),
                        ),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: NexSpacing.sm,
                            vertical: 4,
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(
                                Icons.local_fire_department_rounded,
                                size: 16,
                                color: white,
                              ),
                              const SizedBox(width: 4),
                              Flexible(
                                child: Text(
                                  strings(context, 'bestGoing', {
                                    'n': best.standing.streak,
                                    'name': bestName,
                                  }),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: theme.textTheme.labelMedium?.copyWith(
                                    color: white,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// The gentle welcome-back card after a few days away: no missed-day blame,
/// one tap to make the missed days rest days, or to begin again today.
class HabitReturnCard extends StatelessWidget {
  const HabitReturnCard({
    super.key,
    required this.days,
    required this.busy,
    required this.onRest,
    required this.onFresh,
  });

  final int days;
  final bool busy;
  final VoidCallback onRest;
  final VoidCallback onFresh;

  @override
  Widget build(BuildContext context) {
    final strings = habitsStrings;
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return NexPanel(
      key: const ValueKey('habits-return-card'),
      icon: Icons.waving_hand_outlined,
      title: strings(context, 'returnTitle'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            strings(context, 'returnBody', {'n': days}),
            style: theme.textTheme.bodyMedium?.copyWith(
              color: scheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: NexSpacing.md),
          FilledButton.tonalIcon(
            key: const ValueKey('habits-return-rest'),
            onPressed: busy ? null : onRest,
            icon: const Icon(Icons.bedtime_outlined),
            label: Text(strings(context, 'returnRest')),
          ),
          const SizedBox(height: NexSpacing.xs),
          TextButton(
            key: const ValueKey('habits-return-fresh'),
            onPressed: busy ? null : onFresh,
            child: Text(strings(context, 'returnFresh')),
          ),
        ],
      ),
    );
  }
}

/// A section's heading that folds it: its name, how many, and a chevron.
class HabitSectionToggle extends StatelessWidget {
  const HabitSectionToggle({
    super.key,
    required this.icon,
    required this.title,
    required this.count,
    required this.open,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final int count;
  final bool open;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Semantics(
      button: true,
      expanded: open,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(NexRadius.md),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 48),
          child: Row(
            children: [
              Icon(icon, size: 20, color: scheme.onSurfaceVariant),
              const SizedBox(width: NexSpacing.sm),
              Flexible(
                child: Text(
                  title,
                  style: theme.textTheme.titleSmall?.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
                ),
              ),
              const SizedBox(width: NexSpacing.xs),
              Text(
                nexDigits('$count', persian: NexModuleStrings.persian(context)),
                style: theme.textTheme.labelMedium?.copyWith(
                  color: scheme.onSurfaceVariant,
                ),
              ),
              const Spacer(),
              AnimatedRotation(
                turns: open ? 0.5 : 0,
                duration: NexMotion.of(context, NexMotion.standard),
                child: Icon(
                  Icons.expand_more_rounded,
                  color: scheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
