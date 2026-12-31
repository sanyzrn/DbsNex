part of 'planner_month_sheet.dart';

/// Day headers and entries share one lazy sliver, even for an hourly series.
class _MonthRow {
  const _MonthRow(
    this.day, [
    this.entry,
    this.group,
    this.groupDeadline,
    this.groupDone = false,
  ]);
  final DateTime day;
  final PlanAgendaEntry? entry;
  final PlanPrivateGroup? group;
  final DateTime? groupDeadline;
  final bool groupDone;
}

// All-day items become late on the next civil day, not at midnight
// at the start of their date. Repeating reminders are never a backlog.
DateTime? _deadline(PlanAgendaEntry entry) {
  if (entry.isDone || entry.isAdvanceAlert) return null;
  if (entry.isOverdue) return entry.at;
  if (entry.isDateOnly) return null;
  return switch (entry.kind) {
    PlanEntryKind.moduleDue => entry.moduleDue!.passes ? null : entry.at,
    PlanEntryKind.recurring => entry.isNextOccurrence ? entry.at : null,
    PlanEntryKind.scheduledNote => entry.at,
    PlanEntryKind.noteReminder =>
      entry.repeat == NoteRepeat.once ? entry.at : null,
    _ => null,
  };
}

List<_MonthRow> _monthRows(PlanMonthDays days, {DateTime? only}) {
  final rows = <_MonthRow>[];
  final dates = only == null
      ? (days.keys.toList()..sort())
      : [if (days.containsKey(only)) only];
  for (final day in dates) {
    // These are the panel's own lists, never the underlying Plan collections.
    final items = days[day]!;
    items.sort((a, b) {
      if (isPlanAllDay(a) != isPlanAllDay(b)) {
        return isPlanAllDay(a) ? -1 : 1;
      }
      final order = a.at.compareTo(b.at);
      return order == 0 ? a.id.compareTo(b.id) : order;
    });
    if (only == null) rows.add(_MonthRow(day));
    // Mirror Plan's separate date-only and timed privacy groups, keeping
    // each group at the position of its earliest member.
    final groups = <(String, bool), List<PlanAgendaEntry>>{};
    for (final e in items) {
      if (e.moduleDue != null && isPlanEntrySensitive(e)) {
        (groups[(e.moduleDue!.moduleId, e.isDateOnly)] ??= []).add(e);
      }
    }
    for (final e in items) {
      if (e.moduleDue == null || !isPlanEntrySensitive(e)) {
        rows.add(_MonthRow(day, e));
        continue;
      }
      final due = e.moduleDue!;
      final members = groups.remove((due.moduleId, e.isDateOnly));
      if (members == null) continue;
      rows.add(
        _MonthRow(
          day,
          null,
          PlanPrivateGroup(
            moduleId: due.moduleId,
            moduleTitle: due.moduleTitle,
            count: members.length,
            earliestAt: e.at,
            isDateOnly: e.isDateOnly,
          ),
          members.map(_deadline).whereType<DateTime>().firstOrNull,
          members.every((item) => item.isDone),
        ),
      );
    }
  }
  return rows;
}

class _MonthAgenda extends StatelessWidget {
  const _MonthAgenda({
    required this.rows,
    required this.day,
    required this.filteredOut,
    required this.loading,
    required this.incomplete,
    required this.now,
    required this.solar,
    required this.onOpen,
    required this.retry,
  });
  final List<_MonthRow> rows;
  final DateTime? day;
  final bool filteredOut;
  final bool loading, incomplete, solar;
  final DateTime now;
  final Future<void> Function(_MonthRow) onOpen;
  final VoidCallback retry;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final theme = Theme.of(context), colors = theme.colorScheme;
    final persian = l.localeName.startsWith('fa');
    return SliverPadding(
      padding: const EdgeInsets.fromLTRB(
        NexSpacing.md,
        NexSpacing.sm,
        NexSpacing.md,
        NexSpacing.lg,
      ),
      sliver: SliverList.builder(
        itemCount: 1 + rows.length,
        itemBuilder: (context, index) {
          if (index == 0) {
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Divider(),
                if (day case final selected?)
                  Wrap(
                    alignment: WrapAlignment.spaceBetween,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      Semantics(
                        header: true,
                        liveRegion: true,
                        child: Text(
                          nexDisplayDate(
                            selected,
                            solar: solar,
                            persian: solar,
                          ),
                          style: theme.textTheme.titleMedium,
                        ),
                      ),
                      TextButton(
                        key: const ValueKey('plan-month-open-day'),
                        onPressed: () => Navigator.pop(context, selected),
                        child: Text(l.planMonthOpenDay),
                      ),
                    ],
                  )
                else
                  Padding(
                    padding: const EdgeInsets.symmetric(
                      vertical: NexSpacing.sm,
                    ),
                    child: Text(
                      l.planMonthEvents,
                      style: theme.textTheme.titleMedium,
                    ),
                  ),
                if (incomplete && !loading)
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          l.planMonthIncomplete,
                          style: theme.textTheme.bodySmall,
                        ),
                      ),
                      TextButton(onPressed: retry, child: Text(l.retry)),
                    ],
                  )
                else if (rows.isEmpty)
                  Padding(
                    padding: const EdgeInsets.symmetric(
                      vertical: NexSpacing.lg,
                    ),
                    child: Column(
                      children: [
                        if (!loading)
                          Icon(
                            Icons.event_available_outlined,
                            color: colors.outline,
                            size: 32,
                          ),
                        const SizedBox(height: NexSpacing.sm),
                        Text(
                          loading
                              ? l.planMonthLoading
                              : day == null
                              ? l.planMonthEmpty
                              : filteredOut
                              ? l.plannerFilteredEmpty
                              : l.planMonthDayEmpty,
                          textAlign: TextAlign.center,
                          style: theme.textTheme.bodyMedium?.copyWith(
                            color: colors.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
            );
          }
          final row = rows[index - 1];
          if (row.group == null && row.entry == null) {
            final today = DateUtils.isSameDay(row.day, now);
            final name = DateFormat.E(l.localeName).format(row.day);
            final d = solar
                ? nexPersianDate(row.day)
                : (year: row.day.year, month: row.day.month, day: row.day.day);
            final month = nexCalendarMonthName(
              d.month,
              solar: solar,
              persian: persian,
            );
            final date = nexDigits('${d.day} $month ${d.year}', persian: solar);
            return Semantics(
              header: true,
              child: Padding(
                padding: const EdgeInsets.only(
                  top: NexSpacing.md,
                  bottom: NexSpacing.xs,
                ),
                child: Text(
                  "${today ? '${l.plannerJumpToToday} · ' : ''}$name  $date",
                  style: theme.textTheme.labelLarge?.copyWith(
                    fontWeight: FontWeight.w700,
                    color: today ? colors.primary : colors.onSurfaceVariant,
                  ),
                ),
              ),
            );
          }
          return _item(context, row, l);
        },
      ),
    );
  }

  Widget _item(BuildContext context, _MonthRow row, AppLocalizations l) {
    final theme = Theme.of(context), colors = theme.colorScheme;
    final group = row.group;
    final entry = row.entry;
    final at = group?.earliestAt ?? entry!.at;
    final allDay = group?.isDateOnly ?? isPlanAllDay(entry!);
    final done = entry?.isDone ?? row.groupDone;
    final deadline = entry == null ? row.groupDeadline : _deadline(entry);
    final overdue =
        !done &&
        (entry?.isOverdue == true || (deadline?.isBefore(now) ?? false));
    final past =
        !done &&
        !overdue &&
        (allDay ? row.day.isBefore(DateUtils.dateOnly(now)) : at.isBefore(now));
    final accent = overdue
        ? colors.error
        : done || past
        ? colors.outline
        : group != null
        ? colors.primary
        : nexPlanEntryColor(context, entry!);
    final title =
        group?.moduleTitle ??
        // The in-app calendar may show the saved recurring title. Amounts
        // and protected tool records never enter the displayed text.
        (isPlanEntrySensitive(entry!) &&
                !(entry.kind == PlanEntryKind.recurring &&
                    entry.moduleDue == null &&
                    entry.commitment != null &&
                    entry.title.isNotEmpty)
            ? l.plannerPrivateItem
            : nexPlanEntryTitle(l, entry));
    final meta = [
      if (group != null)
        l.plannerPrivateCount(group.count)
      else
        nexPlanEntrySourceLabel(context, entry!),
      if (entry?.isAdvanceAlert == true) l.planAdvanceAlert,
      if (entry?.actualDueAt case final due?)
        l.planActualDue(
          nexReadableDate(
            due,
            solar: solar,
            persian: l.localeName.startsWith('fa'),
            time: true,
          ),
        ),
      if (entry?.sameDayAdvanceAt case final alert?)
        l.planAdvanceFrom(nexDueClock(context, alert)),
      if (entry?.isSnoozed == true) l.commitmentSnoozed,
      if (done)
        l.planReminderDone
      else if (overdue)
        l.remindOverdue
      else if (past)
        l.planMonthPast,
    ].join(' · ');
    final time = allDay ? l.planMonthAllDay : nexDueClock(context, at);
    final stack =
        MediaQuery.textScalerOf(context).scale(14) > 19 ||
        MediaQuery.sizeOf(context).width < 340;
    final icon = group != null
        ? Icons.lock_outline_rounded
        : done
        ? Icons.check_circle_outline
        : nexPlanEntryIcon(entry!, context);
    return InkWell(
      key: ValueKey(
        'plan-month-event-${entry?.id ?? "${group!.moduleId}-$allDay-${at.toIso8601String()}"}',
      ),
      onTap: loading ? null : () => unawaited(onOpen(row)),
      borderRadius: BorderRadius.circular(NexRadius.md),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: NexSpacing.sm),
        child: Row(
          children: [
            Container(
              width: 36,
              height: 36,
              decoration: BoxDecoration(
                color: accent.withValues(alpha: .11),
                shape: BoxShape.circle,
              ),
              child: Icon(icon, size: 19, color: accent),
            ),
            const SizedBox(width: NexSpacing.sm),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    textDirection: nexDirectionOf(title),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: done || past
                          ? colors.onSurfaceVariant
                          : colors.onSurface,
                      fontWeight: FontWeight.w600,
                      decoration: done ? TextDecoration.lineThrough : null,
                    ),
                  ),
                  Text(
                    stack ? '$time · $meta' : meta,
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: overdue ? colors.error : colors.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
            if (!stack) ...[
              const SizedBox(width: NexSpacing.sm),
              Text(
                time,
                style: theme.textTheme.labelMedium?.copyWith(
                  color: overdue ? colors.error : colors.onSurfaceVariant,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
