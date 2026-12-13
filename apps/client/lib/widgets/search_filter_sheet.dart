import 'dart:async';

import 'package:flutter/material.dart';
import 'package:nex_core/nex_core.dart';
import 'package:nex_ui/nex_ui.dart';

import '../l10n/app_localizations.dart';
import '../platform/nex_preferences.dart';
import '../platform/note_search.dart';
import '../platform/timeline_shelves.dart';
import 'nex_dialog.dart';
import 'saved_filter_views.dart';
import 'tag_label.dart';

/// The search filter sheet: tags, note types and a date window.
///
/// The controller has carried a tag set, a type set and a date range since
/// search moved onto the timeline — the parser even documents that "the filter
/// row can express the first two by tapping" — but nothing in the UI ever
/// wrote to them, so the only way to filter was typing `tag:` and `type:`
/// operators into the field, a syntax documented once, in the tour. This
/// sheet is the tapping.
///
/// Chips apply immediately (the controller re-runs the debounced search), the
/// sheet stays open underneath so several can be combined — that is what
/// "filters" means; a picker that closes after one choice is a picker.
///
/// Opening is also when the tag list is re-read: a tag renamed or created
/// anywhere else in the app does not always move a note, so the timeline's
/// own delivery would not have refreshed it, and a sheet that offers stale
/// names teaches its reader not to trust it.
Future<void> nexShowSearchFilterSheet(
  BuildContext context, {
  required NoteSearchController search,
  NexPreferences? preferences,
}) {
  unawaited(search.loadTags());
  return nexShowSheet(
    context: context,
    builder: (context) =>
        _SearchFilterSheet(search: search, preferences: preferences),
  );
}

class _SearchFilterSheet extends StatelessWidget {
  const _SearchFilterSheet({required this.search, this.preferences});

  final NoteSearchController search;
  final NexPreferences? preferences;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final scheme = Theme.of(context).colorScheme;

    return AnimatedBuilder(
      animation: search,
      builder: (context, _) {
        final active = search.activeFilterCount;
        final canSave =
            preferences != null &&
            search.narrowed &&
            search.matchingSavedView(preferences!.savedFilterViews) == null;
        final missingTags = search.tags.difference({
          for (final tag in search.allTags) tag.id,
        });
        return Padding(
          padding: const EdgeInsets.fromLTRB(
            NexSpacing.lg,
            NexSpacing.sm,
            NexSpacing.lg,
            NexSpacing.lg,
          ),
          // Scrolls, because the tags this sheet exists to offer were never
          // reachable: the sheet sized itself to its content and a library
          // with a dozen tags pushed the types and dates past the bottom of
          // the screen, where a chip nobody could tap might as well not be
          // there. `MainAxisSize.min` keeps a short list short; the scroll
          // view only earns its keep once the content stops fitting.
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        l10n.searchFilters,
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                    ),
                    if (active > 0)
                      TextButton(
                        onPressed: search.clearFilters,
                        child: Text(l10n.searchFiltersClear(active)),
                      ),
                  ],
                ),
                const SizedBox(height: NexSpacing.sm),
                if (search.allTags.isNotEmpty || missingTags.isNotEmpty) ...[
                  Text(
                    l10n.searchFilterTags,
                    style: Theme.of(context).textTheme.labelLarge,
                  ),
                  const SizedBox(height: NexSpacing.xs),
                  Wrap(
                    spacing: NexSpacing.xs,
                    runSpacing: NexSpacing.xs,
                    children: [
                      for (final tag in search.allTags)
                        Builder(
                          builder: (context) {
                            final label = nexTagLabel(tag, l10n);
                            return FilterChip(
                              label: Text(
                                label,
                                textDirection: nexDirectionOf(label),
                              ),
                              selected: search.tags.contains(tag.id),
                              onSelected: (_) => search.toggleTag(tag.id),
                            );
                          },
                        ),
                      for (final id in missingTags)
                        FilterChip(
                          label: Text(l10n.searchFilterMissingTag),
                          selected: true,
                          onSelected: (_) => search.toggleTag(id),
                        ),
                    ],
                  ),
                  const SizedBox(height: NexSpacing.md),
                ],
                Text(
                  l10n.searchFilterTypes,
                  style: Theme.of(context).textTheme.labelLarge,
                ),
                const SizedBox(height: NexSpacing.xs),
                Wrap(
                  spacing: NexSpacing.xs,
                  runSpacing: NexSpacing.xs,
                  children: [
                    for (final type in NoteType.values)
                      FilterChip(
                        label: Text(
                          nexNoteTypeFilterLabel(l10n, type.wireName),
                        ),
                        selected: search.types.contains(type),
                        onSelected: (_) => search.toggleType(type),
                      ),
                  ],
                ),
                const SizedBox(height: NexSpacing.md),
                Text(
                  l10n.searchFilterDates,
                  style: Theme.of(context).textTheme.labelLarge,
                ),
                const SizedBox(height: NexSpacing.xs),
                Wrap(
                  spacing: NexSpacing.xs,
                  runSpacing: NexSpacing.xs,
                  children: [
                    for (final preset in NoteDatePreset.values)
                      ChoiceChip(
                        label: Text(switch (preset) {
                          NoteDatePreset.any => l10n.searchFilterAnyTime,
                          NoteDatePreset.today => l10n.searchFilterToday,
                          NoteDatePreset.last7Days =>
                            l10n.searchFilterLast7Days,
                          NoteDatePreset.last30Days =>
                            l10n.searchFilterLast30Days,
                        }),
                        selected: search.datePreset == preset,
                        onSelected: (_) => search.setDatePreset(preset),
                      ),
                  ],
                ),
                // The scrim gap under a sheet the keyboard can close into is
                // handled by nexShowSheet; this row keeps the accent visible so
                // the sheet reads as finished, not truncated.
                const SizedBox(height: NexSpacing.lg),
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        active == 0
                            ? l10n.searchFiltersHint
                            : l10n.searchFiltersActive(active),
                        style: Theme.of(context).textTheme.bodySmall
                            ?.copyWith(color: scheme.onSurfaceVariant),
                      ),
                    ),
                    if (canSave)
                      TextButton.icon(
                        key: const ValueKey('filter-sheet-save-view'),
                        onPressed: () => unawaited(
                          nexShowSaveFilterViewDialog(
                            context,
                            search: search,
                            preferences: preferences!,
                          ),
                        ),
                        icon: const Icon(Icons.bookmark_add_outlined, size: 18),
                        label: Text(l10n.saveView),
                      ),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
