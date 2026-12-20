import 'package:flutter/material.dart';
import 'package:nex_client/modules/module_api.dart';

import 'habit_model.dart';
import 'habit_row.dart';
import 'habit_visuals.dart';
import 'module.dart';

/// The Manage tab: every active habit (filtered and sorted by the same
/// controls as Today) with quick pin and edit, plus the deeper tools —
/// arranging by hand, week start, archived habits and export.
class HabitManageTab extends StatelessWidget {
  const HabitManageTab({
    super.key,
    required this.habits,
    required this.activeCount,
    required this.archivedCount,
    required this.firstDay,
    required this.header,
    required this.filterActive,
    required this.pinning,
    required this.onOpen,
    required this.onEdit,
    required this.onTogglePin,
    required this.onArrange,
    required this.onOpenWeekSettings,
    required this.onOpenArchive,
    required this.onExport,
  });

  final List<Habit> habits;
  final int activeCount;
  final int archivedCount;
  final int firstDay;
  final Widget header;
  final bool filterActive;
  final Set<String> pinning;
  final ValueChanged<Habit> onOpen;
  final ValueChanged<Habit> onEdit;
  final ValueChanged<Habit> onTogglePin;
  final VoidCallback onArrange;
  final VoidCallback onOpenWeekSettings;
  final VoidCallback onOpenArchive;
  final VoidCallback onExport;

  @override
  Widget build(BuildContext context) {
    final strings = habitsStrings;
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final persian = NexModuleStrings.persian(context);
    return NexScrollFrame(
      child: ListView(
        padding: EdgeInsetsDirectional.fromSTEB(
          NexSpacing.md,
          NexSpacing.sm,
          NexSpacing.md,
          NexSpacing.xl * 2 + nexBottomInset(context),
        ),
        children: [
          header,
          const SizedBox(height: NexSpacing.sm),
          if (habits.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: NexSpacing.lg),
              child: Center(
                child: Text(
                  strings(
                    context,
                    filterActive ? 'filterEmpty' : 'manageEmpty',
                  ),
                  textAlign: TextAlign.center,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
                ),
              ),
            )
          else ...[
            NexShelfHeading(
              icon: Icons.checklist_rounded,
              title: strings(context, 'manageTitle'),
              note: strings(context, 'totalCheckins', {'n': activeCount}),
            ),
            const SizedBox(height: NexSpacing.xs),
            for (final (index, habit) in habits.indexed)
              NexGroupedRow(
                index: index,
                count: habits.length,
                child: ListTile(
                  key: ValueKey('habit-manage-${habit.id}'),
                  contentPadding: const EdgeInsetsDirectional.only(
                    start: NexSpacing.xs,
                    end: NexSpacing.xs,
                  ),
                  leading: CircleAvatar(
                    backgroundColor: habitColor(
                      context,
                      habit,
                    ).withValues(alpha: 0.16),
                    child: Icon(
                      habitIconOf(habit),
                      size: 20,
                      color: habitColor(context, habit),
                    ),
                  ),
                  title: Text(
                    habit.name.trim().isEmpty
                        ? strings(context, 'untitled')
                        : habit.name.trim(),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                  subtitle: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(habitPlanLine(context, habit, firstDay)),
                      if (habit.tags.isNotEmpty)
                        Text(
                          habit.tags.join(' · '),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: habitColor(context, habit),
                          ),
                        ),
                    ],
                  ),
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      IconButton(
                        key: ValueKey('habit-pin-${habit.id}'),
                        tooltip: strings(
                          context,
                          habit.pinned ? 'unpinHabit' : 'pinHabit',
                        ),
                        onPressed: pinning.contains(habit.id)
                            ? null
                            : () => onTogglePin(habit),
                        icon: Icon(
                          habit.pinned
                              ? Icons.push_pin_rounded
                              : Icons.push_pin_outlined,
                          color: habit.pinned
                              ? habitColor(context, habit)
                              : scheme.onSurfaceVariant,
                        ),
                      ),
                      IconButton(
                        key: ValueKey('habit-manage-edit-${habit.id}'),
                        tooltip: strings(context, 'editHabit'),
                        onPressed: () => onEdit(habit),
                        icon: const Icon(Icons.edit_outlined),
                      ),
                    ],
                  ),
                  onTap: () => onOpen(habit),
                ),
              ),
          ],
          const SizedBox(height: NexSpacing.md),
          NexPanel(
            icon: Icons.tune_rounded,
            title: strings(context, 'manageData'),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                ListTile(
                  key: const ValueKey('habits-arrange'),
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(Icons.swap_vert_rounded),
                  title: Text(strings(context, 'arrangeTitle')),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: onArrange,
                ),
                ListTile(
                  key: const ValueKey('habits-export'),
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(Icons.ios_share_outlined),
                  title: Text(strings(context, 'manageExport')),
                  subtitle: Text(strings(context, 'manageExportHint')),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: onExport,
                ),
                ListTile(
                  key: const ValueKey('habits-manage-week'),
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(Icons.calendar_today_outlined),
                  title: Text(strings(context, 'weekStart')),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: onOpenWeekSettings,
                ),
                ListTile(
                  key: const ValueKey('habits-manage-archive'),
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(Icons.archive_outlined),
                  title: Text(strings(context, 'manageOpenArchived')),
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        nexDigits('$archivedCount', persian: persian),
                        style: theme.textTheme.labelLarge?.copyWith(
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                      const Icon(Icons.chevron_right_rounded),
                    ],
                  ),
                  onTap: onOpenArchive,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
