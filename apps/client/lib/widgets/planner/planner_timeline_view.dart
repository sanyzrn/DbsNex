import 'package:flutter/material.dart';
import 'package:nex_ui/nex_ui.dart';

import '../../l10n/app_localizations.dart';
import '../../modules/module_hero.dart';
import '../../platform/display_date.dart';
import '../due_label.dart';
import '../nex_shelf.dart';
import '../plan_calendar_model.dart';
import 'planner_entry_style.dart';
import 'planner_logic.dart';

/// Compact hourly time-block rail for the Hybrid Planner's Timeline lens.
///
/// - Dynamically wraps the day's real entries (`08:00..20:00` by default,
///   widening only if earlier/later events exist) so quiet days stay calm.
/// - Displays a live Now line when viewing today.
/// - Marks free gaps (`>= 60m`) so users can tap straight into Quick Add at
///   that hour.
/// - Highlights overlaps clearly and routes moves through the explicit
///   confirmation sheet — never silently moving sensitive or module items.
class PlannerTimelineView extends StatelessWidget {
  const PlannerTimelineView({
    super.key,
    required this.day,
    required this.now,
    required this.entries,
    required this.conflictIds,
    required this.onOpenEntry,
    required this.onOpenPrivateGroup,
    required this.onToggleDone,
    required this.onMoveEntry,
    required this.onAddAtSlot,
  });

  final DateTime day;
  final DateTime now;
  final List<PlanAgendaEntry> entries;
  final Set<String> conflictIds;
  final ValueChanged<PlanAgendaEntry> onOpenEntry;
  final ValueChanged<PlanPrivateGroup> onOpenPrivateGroup;
  final ValueChanged<PlanAgendaEntry> onToggleDone;
  final ValueChanged<PlanAgendaEntry> onMoveEntry;
  final ValueChanged<TimeOfDay> onAddAtSlot;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final l10n = AppLocalizations.of(context);
    final persian = l10n.localeName.startsWith('fa');
    final isToday = DateUtils.isSameDay(day, now);

    final timed = [
      for (final e in entries)
        if (!e.isOptional && !isPlanAllDay(e)) e,
    ]..sort((a, b) => a.at.compareTo(b.at));

    if (timed.isEmpty) {
      return NexSurface(
        color: scheme.surfaceContainerLow,
        borderRadius: BorderRadius.circular(NexRadius.lg),
        padding: const EdgeInsets.all(NexSpacing.lg),
        child: Column(
          children: [
            Icon(Icons.wb_sunny_outlined, size: 28, color: scheme.primary),
            const SizedBox(height: NexSpacing.sm),
            Text(
              l10n.plannerQuietDay,
              style: theme.textTheme.titleSmall?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: NexSpacing.xs),
            Text(
              l10n.plannerQuietDayHint,
              textAlign: TextAlign.center,
              style: theme.textTheme.bodySmall?.copyWith(
                color: scheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: NexSpacing.sm),
            FilledButton.tonalIcon(
              onPressed: () => onAddAtSlot(
                TimeOfDay(
                  hour: isToday ? (now.hour + 1).clamp(8, 20) : 10,
                  minute: 0,
                ),
              ),
              icon: const Icon(Icons.add),
              label: Text(l10n.plannerQuickAddTitle),
            ),
          ],
        ),
      );
    }

    var startHour = planDayStartHour;
    var endHour = planDayEndHour;
    for (final e in timed) {
      if (e.at.hour < startHour) startHour = e.at.hour;
      if (e.at.hour + 1 > endHour) endHour = (e.at.hour + 1).clamp(endHour, 23);
    }
    if (isToday && now.hour >= startHour && now.hour > endHour) {
      endHour = now.hour;
    }

    final (:publicEntries, :privateGroups) = planPartitionPrivacy(timed);
    final gaps = planFindFreeGaps(
      timed,
      day: day,
      startHour: startHour,
      endHour: endHour,
      minGap: const Duration(minutes: 60),
    );
    final gapByHour = <int, ({DateTime start, Duration duration})>{
      for (final g in gaps) g.start.hour: g,
    };

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (var hour = startHour; hour <= endHour; hour++) ...[
          _hourRow(
            context,
            l10n: l10n,
            hour: hour,
            isNowHour: isToday && now.hour == hour,
            publicItems: [
              for (final e in publicEntries)
                if (e.at.hour == hour) e,
            ],
            privateHere: [
              for (final g in privateGroups)
                if (!g.isDateOnly && g.earliestAt.hour == hour) g,
            ],
            gap: gapByHour[hour],
            persian: persian,
          ),
        ],
      ],
    );
  }

  Widget _hourRow(
    BuildContext context, {
    required AppLocalizations l10n,
    required int hour,
    required bool isNowHour,
    required List<PlanAgendaEntry> publicItems,
    required List<PlanPrivateGroup> privateHere,
    required ({DateTime start, Duration duration})? gap,
    required bool persian,
  }) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final hourLabel = nexDigits(
      '${hour.toString().padLeft(2, '0')}:00',
      persian: persian,
    );
    final hasBlocks = publicItems.isNotEmpty || privateHere.isNotEmpty;
    return Container(
      decoration: BoxDecoration(
        border: Border(
          top: BorderSide(
            color: scheme.outlineVariant.withValues(alpha: 0.45),
            width: 0.8,
          ),
        ),
      ),
      padding: const EdgeInsets.symmetric(vertical: NexSpacing.xs),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 52,
            child: Padding(
              padding: const EdgeInsets.only(top: NexSpacing.xs),
              child: Text(
                hourLabel,
                style: theme.textTheme.labelSmall?.copyWith(
                  color: isNowHour ? scheme.primary : scheme.onSurfaceVariant,
                  fontWeight: isNowHour ? FontWeight.w700 : FontWeight.w500,
                ),
              ),
            ),
          ),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (isNowHour && now.minute < 30) _nowIndicator(context, l10n),
                for (final item in publicItems)
                  Padding(
                    padding: const EdgeInsets.only(bottom: NexSpacing.xs),
                    child: _timeBlock(context, l10n, item),
                  ),
                for (final group in privateHere)
                  Padding(
                    padding: const EdgeInsets.only(bottom: NexSpacing.xs),
                    child: _privateTimeBlock(context, l10n, group),
                  ),
                if (isNowHour && now.minute >= 30) _nowIndicator(context, l10n),
                if (!hasBlocks && gap != null)
                  _gapButton(context, l10n, gap)
                else if (!hasBlocks)
                  InkWell(
                    borderRadius: BorderRadius.circular(NexRadius.sm),
                    onTap: () => onAddAtSlot(TimeOfDay(hour: hour, minute: 0)),
                    child: const SizedBox(height: 28),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _nowIndicator(BuildContext context, AppLocalizations l10n) {
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: NexSpacing.xs),
      child: Row(
        children: [
          Container(
            width: 8,
            height: 8,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: scheme.primary,
            ),
          ),
          Expanded(child: Container(height: 1.5, color: scheme.primary)),
          const SizedBox(width: NexSpacing.xs),
          Text(
            '${l10n.plannerNowLabel} · ${nexDueClock(context, now)}',
            style: Theme.of(context).textTheme.labelSmall
                ?.copyWith(color: scheme.primary, fontWeight: FontWeight.w700),
          ),
        ],
      ),
    );
  }

  Widget _timeBlock(
    BuildContext context,
    AppLocalizations l10n,
    PlanAgendaEntry entry,
  ) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final conflict = conflictIds.contains(entry.id) && !entry.isDone;
    final accent = conflict
        ? NexHue.amber.on(context)
        : nexPlanEntryColor(context, entry);
    final title = nexPlanEntryTitle(l10n, entry);
    final canComplete =
        !entry.isDone &&
        !entry.isAdvanceAlert &&
        ((entry.kind == PlanEntryKind.recurring &&
                entry.isNextOccurrence &&
                entry.commitment != null) ||
            (entry.kind == PlanEntryKind.noteReminder && entry.note != null));
    final canMove = canMoveEntryIndividually(entry);

    return Material(
      color: conflict
          ? accent.withValues(alpha: 0.14)
          : scheme.surfaceContainerLow,
      borderRadius: BorderRadius.circular(NexRadius.md),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => onOpenEntry(entry),
        child: Container(
          decoration: BoxDecoration(
            border: BorderDirectional(
              start: BorderSide(color: accent, width: 3.5),
            ),
          ),
          padding: const EdgeInsetsDirectional.fromSTEB(
            NexSpacing.sm,
            NexSpacing.sm,
            NexSpacing.xs,
            NexSpacing.sm,
          ),
          child: Row(
            children: [
              if (canComplete)
                Semantics(
                  button: true,
                  label: l10n.plannerActionDone,
                  child: InkWell(
                    borderRadius: BorderRadius.circular(NexRadius.pill),
                    onTap: () => onToggleDone(entry),
                    child: Padding(
                      padding: const EdgeInsets.all(NexSpacing.xs),
                      child: Container(
                        width: 20,
                        height: 20,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          border: Border.all(color: accent, width: 1.8),
                        ),
                      ),
                    ),
                  ),
                )
              else
                Padding(
                  padding: const EdgeInsetsDirectional.only(
                    start: NexSpacing.xs,
                    end: NexSpacing.xs,
                  ),
                  child: Icon(
                    entry.isDone
                        ? Icons.check_circle
                        : nexPlanEntryIcon(entry, context),
                    size: 18,
                    color: entry.isDone ? scheme.onSurfaceVariant : accent,
                  ),
                ),
              const SizedBox(width: NexSpacing.xs),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            textDirection: nexDirectionOf(title),
                            style: theme.textTheme.bodyMedium?.copyWith(
                              fontWeight: FontWeight.w600,
                              color: entry.isDone
                                  ? scheme.onSurfaceVariant
                                  : scheme.onSurface,
                              decoration: entry.isDone
                                  ? TextDecoration.lineThrough
                                  : null,
                            ),
                          ),
                        ),
                        if (conflict)
                          Padding(
                            padding: const EdgeInsetsDirectional.only(
                              start: NexSpacing.xs,
                            ),
                            child: Icon(
                              Icons.warning_amber_rounded,
                              size: 16,
                              color: accent,
                            ),
                          ),
                      ],
                    ),
                    Text(
                      '${nexDueClock(context, entry.at)} · '
                      '${nexPlanEntrySourceLabel(context, entry)}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
              if (canMove)
                IconButton(
                  tooltip: l10n.planMoveOrSnooze,
                  icon: const Icon(Icons.more_time, size: 19),
                  onPressed: () => onMoveEntry(entry),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _privateTimeBlock(
    BuildContext context,
    AppLocalizations l10n,
    PlanPrivateGroup group,
  ) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final accent = nexModuleAccent(context, group.moduleId);
    return Material(
      color: scheme.surfaceContainerLow,
      borderRadius: BorderRadius.circular(NexRadius.md),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => onOpenPrivateGroup(group),
        child: Container(
          decoration: BoxDecoration(
            border: BorderDirectional(
              start: BorderSide(color: accent, width: 3.5),
            ),
          ),
          padding: const EdgeInsets.symmetric(
            horizontal: NexSpacing.sm,
            vertical: NexSpacing.sm,
          ),
          child: Row(
            children: [
              Icon(Icons.lock_outline, size: 17, color: accent),
              const SizedBox(width: NexSpacing.sm),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      group.moduleTitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    Text(
                      '${nexDueClock(context, group.earliestAt)} · '
                      '${l10n.plannerPrivateCount(group.count)}',
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
              Icon(Icons.navigate_next, color: scheme.onSurfaceVariant),
            ],
          ),
        ),
      ),
    );
  }

  Widget _gapButton(
    BuildContext context,
    AppLocalizations l10n,
    ({DateTime start, Duration duration}) gap,
  ) {
    final theme = Theme.of(context);
    final color = NexHue.teal.on(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: NexSpacing.xs),
      child: InkWell(
        borderRadius: BorderRadius.circular(NexRadius.md),
        onTap: () => onAddAtSlot(TimeOfDay.fromDateTime(gap.start)),
        child: Container(
          padding: const EdgeInsets.symmetric(
            horizontal: NexSpacing.sm,
            vertical: NexSpacing.xs + 2,
          ),
          decoration: BoxDecoration(
            color: color.withValues(alpha: 0.08),
            borderRadius: BorderRadius.circular(NexRadius.md),
          ),
          child: Row(
            children: [
              Icon(Icons.add, size: 16, color: color),
              const SizedBox(width: NexSpacing.xs),
              Expanded(
                child: Text(
                  l10n.plannerFreeSlot(nexPlanFormatSpan(l10n, gap.duration)),
                  style: theme.textTheme.labelMedium?.copyWith(
                    color: color,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              Text(
                l10n.plannerScheduleHere,
                style: theme.textTheme.labelSmall?.copyWith(color: color),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
