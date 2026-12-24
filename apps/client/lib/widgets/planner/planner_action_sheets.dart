import 'dart:async';

import 'package:flutter/material.dart';
import 'package:nex_ui/nex_ui.dart';

import '../../l10n/app_localizations.dart';
import '../../modules/module_hero.dart';
import '../../platform/display_date.dart';
import '../due_label.dart';
import '../nex_dialog.dart';
import '../nex_shelf.dart';
import '../nex_time_picker.dart';
import '../plan_calendar_model.dart';
import 'planner_entry_style.dart';
import 'planner_logic.dart';

/// Reschedule sheet proposing safe destinations, always gated by explicit
/// confirmation before mutating any record.
Future<DateTime?> nexShowPlannerRescheduleSheet(
  BuildContext context, {
  required PlanAgendaEntry entry,
  required List<PlanAgendaEntry> selectedDayEntries,
  required DateTime now,
  required bool solar,
}) async {
  final l10n = AppLocalizations.of(context);
  final persian = l10n.localeName.startsWith('fa');
  final title = nexPlanEntryTitle(l10n, entry);
  final today = DateUtils.dateOnly(now);
  final plusHour = entry.at.add(const Duration(hours: 1));
  final tonight = DateTime(today.year, today.month, today.day, 20, 30);
  final tomorrow = DateTime(
    today.year,
    today.month,
    today.day + 1,
    entry.at.hour,
    entry.at.minute,
  );
  final nextWeek = DateTime(
    entry.at.year,
    entry.at.month,
    entry.at.day + 7,
    entry.at.hour,
    entry.at.minute,
  );
  final firstFree = planFindFirstFreeSlot(
    selectedDayEntries,
    day: today,
    after: now.add(const Duration(minutes: 15)),
    ignoreEntryId: entry.id,
  );

  final picked = await nexShowSheet<Object>(
    context: context,
    builder: (ctx) {
      final theme = Theme.of(ctx);
      final scheme = theme.colorScheme;
      final options = <(String, DateTime)>[
        if (plusHour.isAfter(now)) (l10n.plannerReschedulePlusHour, plusHour),
        if (tonight.isAfter(now)) (l10n.plannerRescheduleTonight, tonight),
        if (tomorrow.isAfter(now)) (l10n.plannerRescheduleTomorrow, tomorrow),
        if (nextWeek.isAfter(now)) (l10n.plannerRescheduleNextWeek, nextWeek),
        if (firstFree != null) (l10n.plannerRescheduleFirstFree, firstFree),
      ];
      return SingleChildScrollView(
        padding: const EdgeInsetsDirectional.fromSTEB(
          NexSpacing.md,
          NexSpacing.xs,
          NexSpacing.md,
          NexSpacing.lg,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              l10n.plannerRescheduleTitle,
              style: theme.textTheme.titleLarge,
            ),
            const SizedBox(height: NexSpacing.xs),
            Text(
              title,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              textDirection: nexDirectionOf(title),
              style: theme.textTheme.bodyMedium?.copyWith(
                color: scheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: NexSpacing.sm),
            for (final (label, target) in options)
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: Icon(Icons.schedule_outlined, color: scheme.primary),
                title: Text(label),
                subtitle: Text(
                  nexReadableDate(
                    target,
                    solar: solar,
                    persian: persian,
                    time: true,
                  ),
                ),
                onTap: () => Navigator.pop(ctx, target),
              ),
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: Icon(Icons.event_outlined, color: scheme.primary),
              title: Text(l10n.plannerReschedulePick),
              onTap: () => Navigator.pop(ctx, 'pick'),
            ),
          ],
        ),
      );
    },
  );
  if (!context.mounted || picked == null) return null;

  DateTime? target;
  if (picked is DateTime) {
    target = picked;
  } else if (picked == 'pick') {
    final day = await nexPickDate(
      context,
      initial: entry.at,
      first: DateTime(now.year - 1),
      last: DateTime(now.year + 5),
      solar: solar,
    );
    if (day == null || !context.mounted) return null;
    final time = await nexPickTime(
      context,
      initial: TimeOfDay.fromDateTime(entry.at),
    );
    if (time == null || !context.mounted) return null;
    target = DateTime(day.year, day.month, day.day, time.hour, time.minute);
  }
  if (target == null || !context.mounted) return null;

  final confirmed = await nexConfirmPlanMove(
    context,
    title: title,
    from: entry.at,
    to: target,
    solar: solar,
  );
  return confirmed ? target : null;
}

/// Review sheet for overlapping timed plans. Sensitive/module items are
/// flagged as protected and never auto-shifted.
Future<void> nexShowPlannerConflictSheet(
  BuildContext context, {
  required PlanConflicts conflicts,
  required bool solar,
  required Future<void> Function(PlanAgendaEntry entry, DateTime target)
  onMoveConfirmed,
  required Future<void> Function(PlanAgendaEntry entry) onOpenEntry,
}) => nexShowSheet<void>(
  context: context,
  builder: (ctx) {
    final theme = Theme.of(ctx);
    final scheme = theme.colorScheme;
    final l10n = AppLocalizations.of(ctx);
    final persian = l10n.localeName.startsWith('fa');
    return SingleChildScrollView(
      padding: const EdgeInsetsDirectional.fromSTEB(
        NexSpacing.md,
        NexSpacing.xs,
        NexSpacing.md,
        NexSpacing.lg,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(l10n.plannerConflictTitle, style: theme.textTheme.titleLarge),
          const SizedBox(height: NexSpacing.xs),
          Text(
            l10n.plannerConflictSubtitle,
            style: theme.textTheme.bodySmall?.copyWith(
              color: scheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: NexSpacing.md),
          for (final pair in conflicts.pairs) ...[
            NexSurface(
              color: scheme.surfaceContainerLow,
              borderRadius: BorderRadius.circular(NexRadius.lg),
              padding: const EdgeInsets.all(NexSpacing.md),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _conflictLine(ctx, l10n, pair.first, onOpenEntry),
                  const SizedBox(height: NexSpacing.xs),
                  _conflictLine(ctx, l10n, pair.second, onOpenEntry),
                  const SizedBox(height: NexSpacing.sm),
                  if (pair.movable case final movable?)
                    if (pair.suggestedAt case final target?)
                      Align(
                        alignment: AlignmentDirectional.centerEnd,
                        child: FilledButton.tonalIcon(
                          icon: const Icon(Icons.more_time),
                          label: Text(
                            l10n.plannerConflictMoveAction(
                              nexDueClock(ctx, target),
                            ),
                          ),
                          onPressed: () async {
                            final ok = await nexConfirmPlanMove(
                              ctx,
                              title: nexPlanEntryTitle(l10n, movable),
                              from: movable.at,
                              to: target,
                              solar: solar,
                            );
                            if (!ok || !ctx.mounted) return;
                            Navigator.pop(ctx);
                            await onMoveConfirmed(movable, target);
                          },
                        ),
                      )
                    else
                      Text(
                        l10n.plannerConflictNoSlot,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: scheme.onSurfaceVariant,
                        ),
                      )
                  else
                    Text(
                      l10n.plannerConflictProtected,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: NexHue.amber.on(ctx),
                      ),
                    ),
                  if (pair.suggestedAt case final slot?
                      when pair.movable != null)
                    Padding(
                      padding: const EdgeInsets.only(top: NexSpacing.xs),
                      child: Text(
                        l10n.plannerConflictSuggested(
                          nexReadableDate(
                            slot,
                            solar: solar,
                            persian: persian,
                            time: true,
                          ),
                        ),
                        style: theme.textTheme.labelSmall?.copyWith(
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(height: NexSpacing.sm),
          ],
        ],
      ),
    );
  },
);

Widget _conflictLine(
  BuildContext context,
  AppLocalizations l10n,
  PlanAgendaEntry entry,
  Future<void> Function(PlanAgendaEntry entry) onOpenEntry,
) {
  final scheme = Theme.of(context).colorScheme;
  final title = nexPlanEntryTitle(l10n, entry);
  final protected = isPlanEntrySensitive(entry) || entry.moduleDue != null;
  return InkWell(
    borderRadius: BorderRadius.circular(NexRadius.sm),
    onTap: () {
      Navigator.pop(context);
      unawaited(onOpenEntry(entry));
    },
    child: Padding(
      padding: const EdgeInsets.symmetric(vertical: NexSpacing.xs),
      child: Row(
        children: [
          Icon(
            protected ? Icons.lock_outline : nexPlanEntryIcon(entry, context),
            size: 18,
            color: nexPlanEntryColor(context, entry),
          ),
          const SizedBox(width: NexSpacing.sm),
          Expanded(
            child: Text(
              title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textDirection: nexDirectionOf(title),
              style: Theme.of(context).textTheme.bodyMedium
                  ?.copyWith(fontWeight: FontWeight.w600),
            ),
          ),
          const SizedBox(width: NexSpacing.sm),
          Text(
            nexDueClock(context, entry.at),
            style: Theme.of(context).textTheme.labelMedium
                ?.copyWith(color: scheme.onSurfaceVariant),
          ),
        ],
      ),
    ),
  );
}

/// Overdue review sheet cleanly separating movable core items from protected
/// sensitive/module dates.
Future<void> nexShowPlannerOverdueSheet(
  BuildContext context, {
  required PlanOverdueBuckets buckets,
  required DateTime today,
  required bool solar,
  required Future<void> Function(
    List<PlanAgendaEntry> entries, {
    required bool toTomorrow,
  })
  onBulkMoveConfirmed,
  required Future<void> Function(PlanAgendaEntry entry) onOpenEntry,
  required Future<void> Function(PlanPrivateGroup group) onOpenPrivateGroup,
}) => nexShowSheet<void>(
  context: context,
  builder: (_) => _PlannerOverdueSheet(
    buckets: buckets,
    today: today,
    solar: solar,
    onBulkMoveConfirmed: onBulkMoveConfirmed,
    onOpenEntry: onOpenEntry,
    onOpenPrivateGroup: onOpenPrivateGroup,
  ),
);

class _PlannerOverdueSheet extends StatefulWidget {
  const _PlannerOverdueSheet({
    required this.buckets,
    required this.today,
    required this.solar,
    required this.onBulkMoveConfirmed,
    required this.onOpenEntry,
    required this.onOpenPrivateGroup,
  });

  final PlanOverdueBuckets buckets;
  final DateTime today;
  final bool solar;
  final Future<void> Function(
    List<PlanAgendaEntry> entries, {
    required bool toTomorrow,
  })
  onBulkMoveConfirmed;
  final Future<void> Function(PlanAgendaEntry entry) onOpenEntry;
  final Future<void> Function(PlanPrivateGroup group) onOpenPrivateGroup;

  @override
  State<_PlannerOverdueSheet> createState() => _PlannerOverdueSheetState();
}

class _PlannerOverdueSheetState extends State<_PlannerOverdueSheet> {
  late final Set<String> _selected = {
    for (final entry in widget.buckets.movable) entry.id,
  };

  Future<void> _moveSelected({required bool toTomorrow}) async {
    final l10n = AppLocalizations.of(context);
    final chosen = [
      for (final entry in widget.buckets.movable)
        if (_selected.contains(entry.id)) entry,
    ];
    if (chosen.isEmpty) return;
    final targetLabel = toTomorrow
        ? l10n.remindDayTomorrow
        : l10n.remindDayToday;
    final ok = await nexShowDialog<bool>(
      context: context,
      builder: (dialog) => NexAlertDialog(
        title: Text(l10n.plannerRescheduleConfirmTitle),
        content: NexDialogBody(
          child: Text(
            l10n.plannerOverdueMoveConfirm(chosen.length, targetLabel),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialog, false),
            child: Text(l10n.cancel),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialog, true),
            child: Text(l10n.plannerMoveConfirmButton),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    Navigator.pop(context);
    await widget.onBulkMoveConfirmed(chosen, toTomorrow: toTomorrow);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final l10n = AppLocalizations.of(context);
    final persian = l10n.localeName.startsWith('fa');
    final (:publicEntries, :privateGroups) = planPartitionPrivacy(
      widget.buckets.protected,
    );

    return SingleChildScrollView(
      padding: const EdgeInsetsDirectional.fromSTEB(
        NexSpacing.md,
        NexSpacing.xs,
        NexSpacing.md,
        NexSpacing.lg,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(l10n.plannerOverdueTitle, style: theme.textTheme.titleLarge),
          const SizedBox(height: NexSpacing.xs),
          Text(
            l10n.plannerOverdueSubtitle,
            style: theme.textTheme.bodySmall?.copyWith(
              color: scheme.onSurfaceVariant,
            ),
          ),
          if (widget.buckets.isEmpty) ...[
            const SizedBox(height: NexSpacing.lg),
            Text(
              l10n.plannerOverdueNone,
              textAlign: TextAlign.center,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: scheme.onSurfaceVariant,
              ),
            ),
          ],
          if (widget.buckets.movable.isNotEmpty) ...[
            const SizedBox(height: NexSpacing.md),
            Text(
              l10n.plannerOverdueMovableHeading,
              style: theme.textTheme.labelLarge?.copyWith(
                color: scheme.onSurfaceVariant,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: NexSpacing.xs),
            for (final entry in widget.buckets.movable)
              CheckboxListTile(
                contentPadding: EdgeInsets.zero,
                value: _selected.contains(entry.id),
                onChanged: (checked) => setState(() {
                  if (checked == true) {
                    _selected.add(entry.id);
                  } else {
                    _selected.remove(entry.id);
                  }
                }),
                title: Text(
                  nexPlanEntryTitle(l10n, entry),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  textDirection: nexDirectionOf(nexPlanEntryTitle(l10n, entry)),
                ),
                subtitle: Text(
                  nexReadableDate(
                    entry.at,
                    solar: widget.solar,
                    persian: persian,
                    time: !entry.isDateOnly,
                  ),
                ),
              ),
            const SizedBox(height: NexSpacing.sm),
            Row(
              children: [
                Expanded(
                  child: FilledButton(
                    onPressed: _selected.isEmpty
                        ? null
                        : () => unawaited(_moveSelected(toTomorrow: false)),
                    child: Text(l10n.plannerOverdueMoveSelectedToday),
                  ),
                ),
                const SizedBox(width: NexSpacing.sm),
                Expanded(
                  child: FilledButton.tonal(
                    onPressed: _selected.isEmpty
                        ? null
                        : () => unawaited(_moveSelected(toTomorrow: true)),
                    child: Text(l10n.plannerOverdueMoveSelectedTomorrow),
                  ),
                ),
              ],
            ),
          ],
          if (widget.buckets.protected.isNotEmpty) ...[
            const SizedBox(height: NexSpacing.lg),
            Text(
              l10n.plannerOverdueProtectedHeading,
              style: theme.textTheme.labelLarge?.copyWith(
                color: scheme.onSurfaceVariant,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: NexSpacing.xs),
            Text(
              l10n.plannerDueSensitiveNote,
              style: theme.textTheme.bodySmall?.copyWith(
                color: scheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: NexSpacing.xs),
            for (final group in privateGroups)
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: Icon(
                  Icons.lock_outline,
                  color: nexModuleAccent(context, group.moduleId),
                ),
                title: Text(group.moduleTitle),
                subtitle: Text(l10n.plannerPrivateCount(group.count)),
                trailing: const Icon(Icons.navigate_next),
                onTap: () {
                  Navigator.pop(context);
                  unawaited(widget.onOpenPrivateGroup(group));
                },
              ),
            for (final entry in publicEntries)
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: Icon(
                  nexPlanEntryIcon(entry, context),
                  color: nexPlanEntryColor(context, entry),
                ),
                title: Text(
                  nexPlanEntryTitle(l10n, entry),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  textDirection: nexDirectionOf(nexPlanEntryTitle(l10n, entry)),
                ),
                subtitle: Text(
                  nexReadableDate(
                    entry.at,
                    solar: widget.solar,
                    persian: persian,
                    time: !entry.isDateOnly,
                  ),
                ),
                trailing: const Icon(Icons.navigate_next),
                onTap: () {
                  Navigator.pop(context);
                  unawaited(widget.onOpenEntry(entry));
                },
              ),
          ],
        ],
      ),
    );
  }
}
