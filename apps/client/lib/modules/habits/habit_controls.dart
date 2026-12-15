import 'dart:async';

import 'package:flutter/material.dart';
import 'package:nex_client/modules/module_api.dart';

import 'habit_model.dart';
import 'habit_prefs.dart';
import 'module.dart';

/// Search, tag/pinned filters and sort for the habit lists. It appears on
/// Today once there is more than one active habit (or a filter is in use) and
/// always on Manage.
class HabitFilterBar extends StatelessWidget {
  const HabitFilterBar({
    super.key,
    required this.controller,
    required this.onQueryChanged,
    required this.tags,
    required this.selectedTags,
    required this.onToggleTag,
    required this.pinnedOnly,
    required this.onTogglePinned,
    required this.onSort,
    required this.onClear,
    required this.filterActive,
    this.alwaysShowChips = false,
  });

  final TextEditingController controller;
  final ValueChanged<String> onQueryChanged;
  final List<String> tags;
  final Set<String> selectedTags;
  final ValueChanged<String> onToggleTag;
  final bool pinnedOnly;
  final VoidCallback onTogglePinned;
  final VoidCallback onSort;
  final VoidCallback onClear;
  final bool filterActive;
  final bool alwaysShowChips;

  @override
  Widget build(BuildContext context) {
    final strings = habitsStrings;
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final showChips =
        alwaysShowChips ||
        tags.isNotEmpty ||
        pinnedOnly ||
        selectedTags.isNotEmpty;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: NexSearchField(
                controller: controller,
                fieldKey: const ValueKey('habits-search'),
                hintText: strings(context, 'searchHint'),
                dense: true,
                onChanged: onQueryChanged,
              ),
            ),
            IconButton(
              key: const ValueKey('habits-sort'),
              tooltip: strings(context, 'sortLabel'),
              onPressed: onSort,
              icon: const Icon(Icons.sort_rounded),
            ),
          ],
        ),
        if (showChips) ...[
          const SizedBox(height: NexSpacing.xs),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                FilterChip(
                  key: const ValueKey('habits-filter-pinned'),
                  avatar: Icon(
                    Icons.push_pin_rounded,
                    size: 16,
                    color: pinnedOnly
                        ? scheme.onSecondaryContainer
                        : scheme.onSurfaceVariant,
                  ),
                  label: Text(strings(context, 'pinned')),
                  selected: pinnedOnly,
                  onSelected: (_) => onTogglePinned(),
                ),
                for (final tag in tags) ...[
                  const SizedBox(width: NexSpacing.xs),
                  FilterChip(
                    key: ValueKey('habits-filter-tag-$tag'),
                    label: Text(tag),
                    selected: selectedTags.contains(tag),
                    onSelected: (_) => onToggleTag(tag),
                  ),
                ],
              ],
            ),
          ),
        ],
        if (filterActive)
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: TextButton.icon(
              key: const ValueKey('habits-clear-filters'),
              onPressed: onClear,
              icon: const Icon(Icons.filter_alt_off_outlined, size: 18),
              label: Text(strings(context, 'filterClear')),
            ),
          ),
      ],
    );
  }
}

/// Lets the person choose how habits are ordered; the choice lives in the
/// module's own settings record.
Future<HabitSort?> showHabitSortSheet(
  BuildContext context,
  NexModuleStore store,
  HabitUiPrefs prefs,
) => nexShowSheet<HabitSort>(
  context: context,
  builder: (_) => _SortSheet(store: store, prefs: prefs),
);

class _SortSheet extends StatefulWidget {
  const _SortSheet({required this.store, required this.prefs});

  final NexModuleStore store;
  final HabitUiPrefs prefs;

  @override
  State<_SortSheet> createState() => _SortSheetState();
}

class _SortSheetState extends State<_SortSheet> {
  bool _busy = false;

  Future<void> _choose(HabitSort sort) async {
    if (_busy) return;
    setState(() => _busy = true);
    final strings = habitsStrings;
    try {
      await saveHabitUiPrefs(widget.store, widget.prefs.copyWith(sort: sort));
      if (mounted) Navigator.of(context).pop(sort);
    } catch (_) {
      if (mounted) {
        setState(() => _busy = false);
        nexShowBanner(
          context,
          message: strings(context, 'saveError'),
          kind: NexBannerKind.failed,
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final strings = habitsStrings;
    final scheme = Theme.of(context).colorScheme;
    return ListView(
      shrinkWrap: true,
      padding: const EdgeInsetsDirectional.all(NexSpacing.md),
      children: [
        Text(
          strings(context, 'sortTitle'),
          style: Theme.of(context).textTheme.titleMedium,
        ),
        const SizedBox(height: NexSpacing.sm),
        for (final sort in HabitSort.values)
          ListTile(
            key: ValueKey('habit-sort-${sort.name}'),
            contentPadding: EdgeInsets.zero,
            leading: Icon(
              sort == widget.prefs.sort
                  ? Icons.radio_button_checked_rounded
                  : Icons.radio_button_unchecked_rounded,
              color: sort == widget.prefs.sort
                  ? scheme.primary
                  : scheme.onSurfaceVariant,
            ),
            title: Text(strings(context, 'sort_${sort.name}')),
            onTap: _busy ? null : () => unawaited(_choose(sort)),
          ),
      ],
    );
  }
}

/// Reorders habits by hand with up/down buttons and saves the order as the
/// person's own (switches the sort to My order).
Future<List<String>?> showHabitArrangeSheet(
  BuildContext context,
  NexModuleStore store, {
  required List<Habit> habits,
  required HabitUiPrefs prefs,
}) => nexShowSheet<List<String>>(
  context: context,
  builder: (_) => _ArrangeSheet(store: store, habits: habits, prefs: prefs),
);

class _ArrangeSheet extends StatefulWidget {
  const _ArrangeSheet({
    required this.store,
    required this.habits,
    required this.prefs,
  });

  final NexModuleStore store;
  final List<Habit> habits;
  final HabitUiPrefs prefs;

  @override
  State<_ArrangeSheet> createState() => _ArrangeSheetState();
}

class _ArrangeSheetState extends State<_ArrangeSheet> {
  late final List<Habit> _habits = widget.habits.toList();
  bool _busy = false;

  Future<void> _save() async {
    if (_busy) return;
    setState(() => _busy = true);
    final strings = habitsStrings;
    final ids = [for (final habit in _habits) habit.id];
    try {
      await saveHabitUiPrefs(
        widget.store,
        widget.prefs.copyWith(sort: HabitSort.manual, order: ids),
      );
      if (mounted) Navigator.of(context).pop(ids);
    } catch (_) {
      if (mounted) {
        setState(() => _busy = false);
        nexShowBanner(
          context,
          message: strings(context, 'saveError'),
          kind: NexBannerKind.failed,
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final strings = habitsStrings;
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return SafeArea(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsetsDirectional.fromSTEB(
              NexSpacing.md,
              NexSpacing.md,
              NexSpacing.md,
              0,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  strings(context, 'arrangeTitle'),
                  style: theme.textTheme.titleMedium,
                ),
                const SizedBox(height: NexSpacing.xs),
                Text(
                  strings(context, 'arrangeHint'),
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: NexSpacing.sm),
          Flexible(
            child: ListView.builder(
              shrinkWrap: true,
              padding: const EdgeInsets.symmetric(horizontal: NexSpacing.md),
              itemCount: _habits.length,
              itemBuilder: (context, index) {
                final habit = _habits[index];
                final name = habit.name.trim().isEmpty
                    ? strings(context, 'untitled')
                    : habit.name.trim();
                return ListTile(
                  key: ValueKey('habit-arrange-${habit.id}'),
                  contentPadding: EdgeInsets.zero,
                  title: Text(
                    name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      IconButton(
                        key: ValueKey('habit-move-up-${habit.id}'),
                        tooltip: strings(context, 'moveUp'),
                        onPressed: index == 0 || _busy
                            ? null
                            : () => setState(() {
                                final item = _habits.removeAt(index);
                                _habits.insert(index - 1, item);
                              }),
                        icon: const Icon(Icons.arrow_upward_rounded),
                      ),
                      IconButton(
                        key: ValueKey('habit-move-down-${habit.id}'),
                        tooltip: strings(context, 'moveDown'),
                        onPressed: index == _habits.length - 1 || _busy
                            ? null
                            : () => setState(() {
                                final item = _habits.removeAt(index);
                                _habits.insert(index + 1, item);
                              }),
                        icon: const Icon(Icons.arrow_downward_rounded),
                      ),
                    ],
                  ),
                );
              },
            ),
          ),
          Padding(
            padding: const EdgeInsetsDirectional.fromSTEB(
              NexSpacing.md,
              NexSpacing.sm,
              NexSpacing.md,
              NexSpacing.md,
            ),
            child: FilledButton(
              key: const ValueKey('habit-arrange-save'),
              onPressed: _busy ? null : () => unawaited(_save()),
              child: Text(AppLocalizations.of(context).save),
            ),
          ),
        ],
      ),
    );
  }
}
