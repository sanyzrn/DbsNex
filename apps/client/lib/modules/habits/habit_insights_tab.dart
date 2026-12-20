import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:nex_client/modules/module_api.dart';

import 'habit_badges.dart';
import 'habit_insights.dart';
import 'habit_model.dart';
import 'habit_visuals.dart';
import 'module.dart';

/// The Insights tab: today's quiet numbers, a two-week bar rhythm, how each
/// habit is doing, the badges earned, and a summary to share. Every figure
/// is computed from the same local records the rest of the module shows.
class HabitInsightsTab extends StatelessWidget {
  const HabitInsightsTab({
    super.key,
    required this.habits,
    required this.checks,
    required this.badges,
    required this.firstDay,
  });

  final List<Habit> habits;
  final List<HabitCheck> checks;
  final List<ModuleRecord> badges;
  final int firstDay;

  @override
  Widget build(BuildContext context) {
    final strings = habitsStrings;
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final now = DateTime.now();
    final active = habits.where((h) => !h.archived).toList();
    if (active.isEmpty) {
      return ListView(
        padding: const EdgeInsetsDirectional.all(NexSpacing.md),
        children: [
          const SizedBox(height: NexSpacing.xl),
          Center(
            child: NexEmptyState(
              icon: Icons.insights_rounded,
              message: strings(context, 'insightsEmpty'),
            ),
          ),
        ],
      );
    }
    final insights = buildHabitInsights(
      habits: habits,
      checks: checks,
      now: now,
      firstDay: firstDay,
    );
    final unlockedAt = habitBadgeUnlockTimes(badges);
    final badgeStatuses = evaluateHabitBadges(
      habits: habits,
      checks: checks,
      now: now,
      firstDay: firstDay,
      unlockedAt: unlockedAt,
    );
    final sortedBadges = [
      ...badgeStatuses.where((b) => b.unlocked),
      ...badgeStatuses.where((b) => !b.unlocked),
    ];
    final persian = NexModuleStrings.persian(context);
    String nameOf(String? id) {
      if (id == null) return '';
      final habit = active.where((h) => h.id == id).firstOrNull;
      if (habit == null) return '';
      return habit.name.trim().isEmpty
          ? strings(context, 'untitled')
          : habit.name.trim();
    }

    final sortedRates = [...active]
      ..sort(
        (a, b) => (insights.rates[b.id]?.percent ?? 0).compareTo(
          insights.rates[a.id]?.percent ?? 0,
        ),
      );

    return NexScrollFrame(
      child: ListView(
        padding: EdgeInsetsDirectional.fromSTEB(
          NexSpacing.md,
          NexSpacing.sm,
          NexSpacing.md,
          NexSpacing.xl * 2 + nexBottomInset(context),
        ),
        children: [
          NexPanel(
            icon: Icons.insights_rounded,
            title: strings(context, 'insightsTitle'),
            child: Column(
              children: [
                _MetricRow(
                  label: strings(context, 'insightsToday'),
                  value: nexDigits(
                    '${insights.doneToday}/${insights.dueToday}',
                    persian: persian,
                  ),
                ),
                _MetricRow(
                  label: strings(context, 'insightsTotal'),
                  value: nexDigits('${insights.totalDone}', persian: persian),
                ),
                _MetricRow(
                  label: strings(context, 'insightsAvg'),
                  value: nexDigits(
                    '${insights.averageRate}%',
                    persian: persian,
                  ),
                ),
                if (insights.bestWeekday != null)
                  _MetricRow(
                    label: strings(context, 'insightsBestDay'),
                    value: strings(context, 'insightsBestDayValue', {
                      'day': strings(context, 'weekday${insights.bestWeekday}'),
                      'n': insights.bestWeekdayCount,
                    }),
                  ),
              ],
            ),
          ),
          const SizedBox(height: NexSpacing.md),
          NexPanel(
            icon: Icons.bar_chart_rounded,
            title: strings(context, 'insights14Title'),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  strings(context, 'insights14Hint'),
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: NexSpacing.sm),
                SizedBox(
                  height: 112,
                  child: _FourteenDaysChart(
                    days: insights.days14,
                    counts: insights.last14Counts,
                  ),
                ),
              ],
            ),
          ),
          if (sortedRates.isNotEmpty) ...[
            const SizedBox(height: NexSpacing.md),
            NexPanel(
              icon: Icons.leaderboard_rounded,
              title: strings(context, 'insightsRates'),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (final habit in sortedRates)
                    Padding(
                      padding: const EdgeInsets.only(bottom: NexSpacing.sm),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Row(
                            children: [
                              Icon(
                                habitIconOf(habit),
                                size: 16,
                                color: habitColor(context, habit),
                              ),
                              const SizedBox(width: NexSpacing.xs),
                              Expanded(
                                child: Text(
                                  habit.name.trim().isEmpty
                                      ? strings(context, 'untitled')
                                      : habit.name.trim(),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: theme.textTheme.bodyMedium,
                                ),
                              ),
                              if (insights.mostConsistentId == habit.id)
                                Padding(
                                  padding: const EdgeInsetsDirectional.only(
                                    end: NexSpacing.xs,
                                  ),
                                  child: Icon(
                                    Icons.workspace_premium_rounded,
                                    size: 16,
                                    color: scheme.tertiary,
                                  ),
                                ),
                              Text(
                                nexDigits(
                                  '${insights.rates[habit.id]?.percent ?? 0}%',
                                  persian: persian,
                                ),
                                style: theme.textTheme.labelLarge?.copyWith(
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 4),
                          ClipRRect(
                            borderRadius: BorderRadius.circular(NexRadius.pill),
                            child: LinearProgressIndicator(
                              value:
                                  (insights.rates[habit.id]?.percent ?? 0) /
                                  100,
                              minHeight: 5,
                              color: habitColor(context, habit),
                              backgroundColor: scheme.surfaceContainerHighest,
                            ),
                          ),
                        ],
                      ),
                    ),
                ],
              ),
            ),
          ],
          if (insights.mostConsistentId != null) ...[
            const SizedBox(height: NexSpacing.sm),
            _InsightCallout(
              key: const ValueKey('habit-insight-most'),
              icon: Icons.emoji_events_rounded,
              color: scheme.tertiary,
              title: strings(context, 'insightsMost'),
              text: nameOf(insights.mostConsistentId),
            ),
          ],
          if (insights.attentionId != null) ...[
            const SizedBox(height: NexSpacing.sm),
            _InsightCallout(
              key: const ValueKey('habit-insight-attention'),
              icon: Icons.lightbulb_outline_rounded,
              color: scheme.secondary,
              title: strings(context, 'insightsAttention'),
              text: nameOf(insights.attentionId),
            ),
          ],
          const SizedBox(height: NexSpacing.md),
          NexPanel(
            icon: Icons.military_tech_outlined,
            title: strings(context, 'badgesTitle'),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  strings(context, 'badgesHint'),
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: NexSpacing.sm),
                LayoutBuilder(
                  builder: (context, constraints) {
                    const gap = NexSpacing.xs;
                    final width = math.max(
                      84.0,
                      (constraints.maxWidth - gap * 2) / 3,
                    );
                    return Wrap(
                      spacing: gap,
                      runSpacing: gap,
                      children: [
                        for (final status in sortedBadges)
                          SizedBox(
                            width: width,
                            child: _BadgeTile(
                              status: status,
                              onTap: () =>
                                  unawaited(_showBadgeSheet(context, status)),
                            ),
                          ),
                      ],
                    );
                  },
                ),
              ],
            ),
          ),
          const SizedBox(height: NexSpacing.md),
          Wrap(
            spacing: NexSpacing.sm,
            runSpacing: NexSpacing.xs,
            children: [
              FilledButton.icon(
                key: const ValueKey('habit-share-summary'),
                onPressed: () {
                  final text = habitSummaryText(
                    context,
                    habits: habits,
                    checks: checks,
                    now: now,
                    firstDay: firstDay,
                  );
                  unawaited(
                    nexModuleShareText(text).catchError((Object _) {
                      if (context.mounted) {
                        nexShowBanner(
                          context,
                          message: strings(context, 'saveError'),
                          kind: NexBannerKind.failed,
                        );
                      }
                    }),
                  );
                },
                icon: const Icon(Icons.share_outlined, size: 18),
                label: Text(strings(context, 'insightsShare')),
              ),
              OutlinedButton.icon(
                key: const ValueKey('habit-copy-summary'),
                onPressed: () => unawaited(() async {
                  final host = NexBannerHost.of(context);
                  final copied = strings(context, 'insightsCopied');
                  final failed = strings(context, 'saveError');
                  final text = habitSummaryText(
                    context,
                    habits: habits,
                    checks: checks,
                    now: now,
                    firstDay: firstDay,
                  );
                  try {
                    await nexModuleCopyText(text);
                    host?.show(message: copied);
                  } catch (_) {
                    host?.show(kind: NexBannerKind.failed, message: failed);
                  }
                }()),
                icon: const Icon(Icons.copy_rounded, size: 18),
                label: Text(strings(context, 'insightsCopy')),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Future<void> _showBadgeSheet(
    BuildContext context,
    HabitBadgeStatus status,
  ) => nexShowSheet<void>(
    context: context,
    builder: (sheet) {
      final strings = habitsStrings;
      final theme = Theme.of(sheet);
      final scheme = theme.colorScheme;
      final persian = NexModuleStrings.persian(sheet);
      final unlockedAt = status.unlockedAt;
      return Padding(
        padding: const EdgeInsetsDirectional.fromSTEB(
          NexSpacing.md,
          NexSpacing.md,
          NexSpacing.md,
          NexSpacing.xl,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                CircleAvatar(
                  radius: 24,
                  backgroundColor: status.unlocked
                      ? scheme.primary.withValues(alpha: 0.16)
                      : scheme.surfaceContainerHighest,
                  child: Icon(
                    status.def.icon,
                    color: status.unlocked ? scheme.primary : scheme.outline,
                  ),
                ),
                const SizedBox(width: NexSpacing.md),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        strings(sheet, status.def.nameKey),
                        style: theme.textTheme.titleMedium,
                      ),
                      if (status.habitName.isNotEmpty)
                        Text(
                          status.habitName,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: scheme.onSurfaceVariant,
                          ),
                        ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: NexSpacing.md),
            Text(
              strings(sheet, status.def.howKey),
              style: theme.textTheme.bodyMedium,
            ),
            const SizedBox(height: NexSpacing.sm),
            Text(
              status.unlocked && unlockedAt != null
                  ? strings(sheet, 'badgeUnlockedOn', {
                      'date': nexModuleDateLabel(sheet, unlockedAt.toLocal()),
                    })
                  : status.unlocked
                  ? strings(sheet, 'badgeUnlocked')
                  : strings(sheet, 'badgeProgress', {
                      'current': nexDigits(
                        '${status.shownCurrent}',
                        persian: persian,
                      ),
                      'target': nexDigits('${status.target}', persian: persian),
                    }),
              style: theme.textTheme.labelLarge?.copyWith(
                color: status.unlocked
                    ? scheme.primary
                    : scheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: NexSpacing.md),
            if (NexDesktopScope.isDesktop(sheet))
              Align(
                alignment: AlignmentDirectional.centerEnd,
                child: TextButton(
                  onPressed: () => Navigator.maybePop(sheet),
                  child: Text(strings(sheet, 'close')),
                ),
              ),
          ],
        ),
      );
    },
  );
}

class _MetricRow extends StatelessWidget {
  const _MetricRow({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Text(
              label,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ),
          const SizedBox(width: NexSpacing.sm),
          Text(
            value,
            textAlign: TextAlign.end,
            style: theme.textTheme.titleSmall?.copyWith(
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}

class _FourteenDaysChart extends StatelessWidget {
  const _FourteenDaysChart({required this.days, required this.counts});

  final List<DateTime> days;
  final List<int> counts;

  @override
  Widget build(BuildContext context) {
    final strings = habitsStrings;
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final maxCount = counts.fold<int>(0, (max, count) => math.max(max, count));
    final persian = NexModuleStrings.persian(context);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (var i = 0; i < days.length; i++)
          Expanded(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 1.5),
              child: Column(
                children: [
                  Expanded(
                    child: LayoutBuilder(
                      builder: (context, constraints) {
                        final factor = maxCount == 0
                            ? 0.06
                            : math.max(0.06, counts[i] / maxCount);
                        return Align(
                          alignment: Alignment.bottomCenter,
                          child: TweenAnimationBuilder<double>(
                            tween: Tween(begin: 0, end: factor),
                            duration: NexMotion.of(context, NexMotion.morph),
                            curve: Curves.easeOutCubic,
                            builder: (context, value, _) => Container(
                              height: constraints.maxHeight * value,
                              width: double.infinity,
                              decoration: BoxDecoration(
                                color: counts[i] > 0
                                    ? scheme.primary
                                    : scheme.outlineVariant.withValues(
                                        alpha: 0.45,
                                      ),
                                borderRadius: BorderRadius.circular(
                                  NexRadius.xs,
                                ),
                              ),
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                  const SizedBox(height: 4),
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      nexDigits('${counts[i]}', persian: persian),
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                  ),
                  const SizedBox(height: 2),
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      strings(context, 'wd${days[i].weekday}'),
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: scheme.onSurfaceVariant,
                        fontSize: 10,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }
}

class _InsightCallout extends StatelessWidget {
  const _InsightCallout({
    super.key,
    required this.icon,
    required this.color,
    required this.title,
    required this.text,
  });

  final IconData icon;
  final Color color;
  final String title;
  final String text;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.all(NexSpacing.sm),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(NexRadius.md),
      ),
      child: Row(
        children: [
          Icon(icon, color: color, size: 22),
          const SizedBox(width: NexSpacing.sm),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: theme.textTheme.labelSmall?.copyWith(color: color),
                ),
                Text(
                  text,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _BadgeTile extends StatelessWidget {
  const _BadgeTile({required this.status, required this.onTap});

  final HabitBadgeStatus status;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final strings = habitsStrings;
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final unlocked = status.unlocked;
    final persian = NexModuleStrings.persian(context);
    final detail = unlocked
        ? (status.habitId == null
              ? strings(context, 'badgeAllLabel')
              : status.habitName.isEmpty
              ? strings(context, 'untitled')
              : status.habitName)
        : strings(context, 'badgeProgress', {
            'current': nexDigits('${status.shownCurrent}', persian: persian),
            'target': nexDigits('${status.target}', persian: persian),
          });
    return Semantics(
      button: true,
      label: strings(context, status.def.nameKey),
      child: InkWell(
        key: ValueKey('habit-badge-${status.id}'),
        onTap: onTap,
        borderRadius: BorderRadius.circular(NexRadius.md),
        child: Container(
          padding: const EdgeInsets.symmetric(
            horizontal: NexSpacing.xs,
            vertical: NexSpacing.sm,
          ),
          decoration: BoxDecoration(
            color: unlocked
                ? scheme.primary.withValues(alpha: 0.1)
                : scheme.surfaceContainerHighest.withValues(alpha: 0.6),
            borderRadius: BorderRadius.circular(NexRadius.md),
            border: Border.all(
              color: unlocked
                  ? scheme.primary.withValues(alpha: 0.35)
                  : scheme.outlineVariant.withValues(alpha: 0.4),
            ),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                status.def.icon,
                size: 24,
                color: unlocked ? scheme.primary : scheme.outline,
              ),
              const SizedBox(height: 4),
              Text(
                strings(context, status.def.nameKey),
                maxLines: 2,
                textAlign: TextAlign.center,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.labelSmall?.copyWith(
                  fontWeight: FontWeight.w600,
                  color: unlocked ? scheme.onSurface : scheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                detail,
                maxLines: 1,
                textAlign: TextAlign.center,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.labelSmall?.copyWith(
                  fontSize: 10,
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
