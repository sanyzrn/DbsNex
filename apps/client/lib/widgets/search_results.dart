import 'dart:async';

import 'package:flutter/material.dart';
import 'package:nex_core/nex_core.dart';
import 'package:nex_ui/nex_ui.dart';

import '../l10n/app_localizations.dart';
import '../platform/nex_preferences.dart';
import '../platform/note_search.dart';
import 'card_strings.dart';
import 'saved_filter_views.dart';
import 'search_field_header.dart' show nexSearchTapGroup;

/// Search results as slivers, so they can replace the timeline's cards inside
/// the timeline's own scroll view rather than on a screen of their own.
///
/// Returning slivers rather than a widget is the whole reason search no longer
/// needs a route: the query field stays pinned where it was typed into, and the
/// list under it simply becomes the answer.
List<Widget> searchResultSlivers({
  required BuildContext context,
  required NoteSearchController search,
  required ValueChanged<Note> onOpen,
  NexPreferences? preferences,
  ValueChanged<String>? onUseSaved,
  ValueChanged<SavedFilterView>? onSelectView,
  bool holdWhileKeyboardOpen = false,
  Widget Function(Note, Widget)? wrapCard,
}) {
  Widget resultCard(Note note, Widget child) =>
      wrapCard?.call(note, child) ?? child;
  final l10n = AppLocalizations.of(context);
  final theme = Theme.of(context);
  void selectView(SavedFilterView view) {
    if (onSelectView case final handler?) {
      handler(view);
      return;
    }
    if (view.isQueryOnly && onUseSaved != null) {
      onUseSaved(view.query);
      return;
    }
    unawaited(search.applySavedView(view));
  }

  if (search.query.text.trim().isEmpty && search.activeFilterCount == 0) {
    final views = preferences?.savedFilterViews ?? const <SavedFilterView>[];
    final savedQueries = {
      for (final view in views)
        if (view.isQueryOnly) view.query,
    };
    // What was searched lately, but not what is kept already: one chip for
    // one search, under the heading where it is easiest to find again.
    final recent = [
      for (final query in preferences?.recentSearches ?? const <String>[])
        if (!savedQueries.contains(query)) query,
    ];
    return [
      SliverToBoxAdapter(
        // Part of the search, like a result card: with the field empty, a
        // touch outside the search group leaves search on pointer-down, so a
        // recent or kept search chip outside it closed search instead of
        // running the search it names (2.6.27).
        child: TapRegion(
          groupId: nexSearchTapGroup,
          child: Padding(
            padding: const EdgeInsets.all(NexSpacing.lg),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(l10n.searchStart, style: theme.textTheme.bodyMedium),
                if (views.isNotEmpty && preferences != null) ...[
                  const SizedBox(height: NexSpacing.lg),
                  SavedViewsEmptySection(
                    views: views,
                    allTags: search.allTags,
                    preferences: preferences,
                    onSelect: selectView,
                  ),
                ],
                if (recent.isNotEmpty) ...[
                  const SizedBox(height: NexSpacing.lg),
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          l10n.recentSearches,
                          style: theme.textTheme.titleSmall,
                        ),
                      ),
                      IconButton(
                        key: const ValueKey('recent-searches-clear'),
                        tooltip: l10n.clearRecentSearches,
                        visualDensity: VisualDensity.compact,
                        iconSize: 20,
                        onPressed: () =>
                            unawaited(preferences!.clearRecentSearches()),
                        icon: const Icon(Icons.clear_all),
                      ),
                    ],
                  ),
                  const SizedBox(height: NexSpacing.xs),
                  Wrap(
                    spacing: NexSpacing.sm,
                    runSpacing: NexSpacing.sm,
                    children: [
                      for (final query in recent)
                        ActionChip(
                          key: ValueKey('recent-search-$query'),
                          avatar: const Icon(Icons.history, size: 16),
                          label: Text(
                            query,
                            textDirection: nexDirectionOf(query),
                          ),
                          onPressed: () => onUseSaved?.call(query),
                        ),
                    ],
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    ];
  }

  /// Offered above the results for saving the active criteria or switching to
  /// another saved view in one tap.
  Widget? viewsBar() {
    if (preferences == null) return null;
    final hasAny = preferences.savedFilterViews.isNotEmpty || search.narrowed;
    if (!hasAny) return null;
    return SliverToBoxAdapter(
      child: TapRegion(
        groupId: nexSearchTapGroup,
        child: SavedViewsStrip(
          search: search,
          preferences: preferences,
          onSelect: selectView,
        ),
      ),
    );
  }

  // Before "no results": a search that threw found nothing in the sense that
  // matters here, and saying "nothing matches" would blame the query for the
  // database's problem.
  if (search.failure != null) {
    return [
      SliverToBoxAdapter(
        child: TapRegion(
          groupId: nexSearchTapGroup,
          child: Padding(
            padding: const EdgeInsets.all(NexSpacing.lg),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(l10n.searchFailed, style: theme.textTheme.bodyMedium),
                const SizedBox(height: NexSpacing.sm),
                // The one thing worth offering. A search is cheap and the
                // failure may not repeat, so the way out is to ask again rather
                // than to leave search altogether — which was the only way out
                // before.
                Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: TextButton.icon(
                    onPressed: () => unawaited(search.run()),
                    icon: const Icon(Icons.refresh, size: 18),
                    label: Text(l10n.retry),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    ];
  }

  if (!search.hasRun) {
    return [
      SliverList.builder(
        itemCount: 3,
        itemBuilder: (_, _) => const NexCardSkeleton(),
      ),
    ];
  }

  if (search.results.isEmpty) {
    final trimmed = search.query.text.trim();
    return [
      ?viewsBar(),
      SliverToBoxAdapter(
        child: Padding(
          padding: const EdgeInsets.all(NexSpacing.lg),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                trimmed.isEmpty
                    ? l10n.filteredEmpty
                    : l10n.nothingMatches(search.query.text),
                style: theme.textTheme.titleSmall,
              ),
              if (trimmed.isNotEmpty) ...[
                const SizedBox(height: NexSpacing.lg),
                // The nearest miss is the point of this state: an empty result
                // that shows the closest thing you actually wrote is a different
                // experience from one that says "no results".
                if (search.nearest != null) ...[
                  Text(l10n.closestThing, style: theme.textTheme.bodySmall),
                  const SizedBox(height: NexSpacing.sm),
                ] else
                  Text(l10n.nothingClose, style: theme.textTheme.bodyMedium),
              ],
            ],
          ),
        ),
      ),
      if (search.nearest != null)
        _SearchTapGate(
          hold: holdWhileKeyboardOpen,
          sliver: SliverToBoxAdapter(
            child: TapRegion(
              groupId: nexSearchTapGroup,
              child: resultCard(
                search.nearest!,
                NoteCard(
                  note: search.nearest!,
                  strings: nexCardStrings(context),
                  onTap: () => onOpen(search.nearest!),
                ),
              ),
            ),
          ),
        ),
    ];
  }

  // One set of card strings for every result row, the way the timeline's
  // body does it: the builder used to build a fresh `NexCardStrings` —
  // ten closures deep — for every result it laid out, on every rebuild.
  final cardStrings = nexCardStrings(context);
  // Keys answered from a map rather than an O(children x results) scan for
  // every child a query update re-keys.
  final resultAt = {
    for (final (index, note) in search.results.indexed) note.id: index,
  };

  return [
    ?viewsBar(),
    if (search.narrowed)
      SliverToBoxAdapter(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(
            NexSpacing.md,
            NexSpacing.sm,
            NexSpacing.md,
            NexSpacing.sm,
          ),
          child: Text(
            nexDigits(
              l10n.resultCount(search.results.length),
              persian: Localizations.localeOf(context).languageCode == 'fa',
            ),
            style: theme.textTheme.bodySmall,
          ),
        ),
      ),
    _SearchTapGate(
      hold: holdWhileKeyboardOpen,
      sliver: SliverList.builder(
        itemCount: search.results.length,
        // A result that stays in the list as the query grows keeps its place
        // and its state, rather than playing its entrance again.
        findChildIndexCallback: (key) {
          if (key is! ValueKey<String>) return null;
          return resultAt[key.value];
        },
        itemBuilder: (context, index) {
          final note = search.results[index];
          final card = resultCard(
            note,
            NoteCard(
              note: note,
              strings: cardStrings,
              onTap: () => onOpen(note),
            ),
          );
          // Small notes above a card that say why it is here when the query
          // alone would not: it matched by meaning (W2.2), or it is a note put
          // to one side — the home screen does not show it, so search is the one
          // place that has to say it is still there.
          Widget marker(IconData icon, String text) => Padding(
            padding: const EdgeInsetsDirectional.fromSTEB(
              NexSpacing.lg,
              NexSpacing.xs,
              NexSpacing.lg,
              0,
            ),
            child: Row(
              children: [
                Icon(icon, size: 14, color: theme.colorScheme.onSurfaceVariant),
                const SizedBox(width: NexSpacing.xs),
                Flexible(
                  child: Text(
                    text,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                ),
              ],
            ),
          );
          final markers = <Widget>[
            if (search.meaningOnly.contains(note.id))
              marker(Icons.auto_awesome, l10n.searchByMeaning),
            if (note.isSetAside())
              marker(Icons.archive_outlined, l10n.setAsideMark),
          ];
          final result = TapRegion(
            groupId: nexSearchTapGroup,
            // Ranked in with the rest (W2.2), and marked: a note that shares
            // no word with the query needs a reason to be in the list.
            child: markers.isEmpty
                ? card
                : Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [...markers, card],
                  ),
          );
          return _Arrive(key: ValueKey(note.id), index: index, child: result);
        },
      ),
    ),
    if (search.hasMore)
      SliverToBoxAdapter(
        child: TapRegion(
          groupId: nexSearchTapGroup,
          child: Padding(
            padding: const EdgeInsets.all(NexSpacing.md),
            child: Column(
              children: [
                if (search.pageFailed)
                  Text(l10n.searchFailed, style: theme.textTheme.bodySmall),
                TextButton.icon(
                  onPressed: search.loadingMore
                      ? null
                      : () => unawaited(search.loadMore()),
                  icon: search.loadingMore
                      ? SizedBox(
                          width: 18,
                          height: 18,
                          // Frozen at half-turned under reduce-motion (F-08).
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            value: MediaQuery.disableAnimationsOf(context)
                                ? 0.5
                                : null,
                          ),
                        )
                      : const Icon(Icons.expand_more),
                  label: Text(search.pageFailed ? l10n.retry : l10n.searchMore),
                ),
              ],
            ),
          ),
        ),
      ),
  ];
}

/// A result easing into the list: it fades in and rises a little, a beat
/// after the one above it, the first time it is shown — so opening search
/// reads as the results arriving, not as one list swapped for another.
/// Still when animations are off.
class _Arrive extends StatefulWidget {
  const _Arrive({super.key, required this.index, required this.child});

  final int index;
  final Widget child;

  @override
  State<_Arrive> createState() => _ArriveState();
}

class _ArriveState extends State<_Arrive> with SingleTickerProviderStateMixin {
  AnimationController? _in;
  Timer? _wait;
  bool _started = false;
  bool _instant = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    // A short cascade down the first screenful; past it, at once — no delay,
    // no timer, and no AnimationController ticker allocated while scrolling.
    if (MediaQuery.disableAnimationsOf(context) || widget.index > 8) {
      _instant = true;
      return;
    }
    final controller = _in = AnimationController(
      vsync: this,
      duration: NexMotion.enter,
    );
    final delay = NexMotion.fast ~/ 3 * widget.index;
    if (delay == Duration.zero) {
      unawaited(controller.forward());
    } else {
      _wait = Timer(delay, () {
        if (mounted) unawaited(controller.forward());
      });
    }
  }

  @override
  void dispose() {
    _wait?.cancel();
    _in?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final controller = _in;
    if (_instant || controller == null || controller.isCompleted) {
      return widget.child;
    }
    return AnimatedBuilder(
      animation: controller,
      builder: (context, child) {
        if (controller.isCompleted) return child!;
        final t = NexMotion.curve.transform(controller.value);
        return Opacity(
          opacity: t,
          child: Transform.translate(
            offset: Offset(0, 14 * (1 - t)),
            child: child,
          ),
        );
      },
      child: widget.child,
    );
  }
}

/// Read the inset above Scaffold, which consumes it when resizing its body.
/// Only the result gate depends on the open/closed state. Neither it nor the
/// list needs a new build for intermediate keyboard heights.
class SearchKeyboardScope extends StatelessWidget {
  const SearchKeyboardScope({
    super.key,
    required this.child,
    required this.focus,
  });
  final Widget child;
  final FocusNode focus;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: focus,
      child: child,
      builder: (context, child) => _KeyboardVisibility(
        open: focus.hasFocus && MediaQuery.viewInsetsOf(context).bottom > 0,
        child: child!,
      ),
    );
  }
}

class _KeyboardVisibility extends InheritedWidget {
  const _KeyboardVisibility({required this.open, required super.child});
  final bool open;

  @override
  bool updateShouldNotify(_KeyboardVisibility oldWidget) =>
      oldWidget.open != open;
}

class _SearchTapGate extends StatelessWidget {
  const _SearchTapGate({required this.hold, required this.sliver});
  final bool hold;
  final Widget sliver;

  @override
  Widget build(BuildContext context) => SliverIgnorePointer(
    ignoring:
        hold &&
        (context
                .dependOnInheritedWidgetOfExactType<_KeyboardVisibility>()
                ?.open ??
            false),
    sliver: sliver,
  );
}
