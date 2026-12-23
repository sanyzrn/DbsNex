import 'dart:async';

import 'package:flutter/material.dart';
import 'package:nex_core/nex_core.dart';

import 'nex_services.dart';
import 'crash_reporter.dart';
import 'saved_filter_view.dart';

export 'saved_filter_view.dart';

/// Everything a search needs to run, independent of where it is shown.
///
/// Search used to live entirely inside a full-screen route, which is why
/// putting a query field on the timeline would have meant a second copy of the
/// debounce, the stale-response guard and the nearest-miss lookup. This is the
/// one copy.
class NoteSearchController extends ChangeNotifier {
  NoteSearchController({required this.services});

  final NexServices services;

  final query = TextEditingController();
  final tags = <String>{};
  final types = <NoteType>{};
  DateTimeRange? range;

  List<Note> results = const [];
  List<Tag> allTags = const [];

  /// The closest thing the user did write, when nothing matched.
  Note? nearest;

  /// The results that no word of the query matched — found by meaning and
  /// fused into [results] (W2.2). Empty whenever semantic search is off or
  /// unconfigured. Kept so the list can say why such a note is there.
  Set<String> meaningOnly = const {};

  /// Null until the first search resolves, so "no results" and "not searched
  /// yet" are different states rather than the same empty list.
  bool get hasRun => _hasRun;
  bool _hasRun = false;
  static const _pageSize = 100;
  SearchFilters? _pageFilters;
  int _nextOffset = 0;
  bool hasMore = false;
  bool loadingMore = false;
  bool pageFailed = false;

  /// Why the last search did not run, or null if it ran.
  ///
  /// A thrown search used to leave `run()` before `_hasRun` was ever set, and
  /// the results area shows skeletons for as long as that is false — so the
  /// one visible consequence of a failed search was three placeholder cards,
  /// for ever. "Search keeps loading" is a worse report than "search failed",
  /// because there is nothing in it to act on.
  ///
  /// The reason is kept rather than dropped, on the same principle the
  /// reminders follow, even though the results area shows only the plain
  /// sentence: a database error is not something the reader can act on, and
  /// the retry beside it is.
  String? get failure => _failure;
  String? _failure;

  Timer? _debounce;
  Timer? _semanticTimer;
  Completer<bool>? _semanticGate;
  bool _semanticActive = false;

  void _cancelSemantic() {
    _semanticTimer?.cancel();
    _semanticTimer = null;
    final gate = _semanticGate;
    _semanticGate = null;
    if (gate != null && !gate.isCompleted) gate.complete(false);
    if (_semanticActive) {
      _semanticActive = false;
      unawaited(services.cancelSemanticSearch());
    }
  }

  /// Guards against an older query resolving after a newer one and overwriting
  /// it — the classic search race.
  int _request = 0;

  int get activeFilterCount =>
      tags.length + types.length + (range == null ? 0 : 1);

  /// Whether anything typed or chosen narrows the list. Without it the list
  /// is only the newest notes, a page of them, and a count of that page
  /// would read as the size of the library.
  bool get narrowed => query.text.trim().isNotEmpty || activeFilterCount > 0;

  /// The preset the current [range] came from, if it still matches one.
  /// A null range is "any time".
  NoteDatePreset get datePreset {
    if (range == null) return NoteDatePreset.any;
    final now = DateTime.now();
    for (final preset in NoteDatePreset.values) {
      final resolved = preset.resolve(now);
      if (resolved == null) continue;
      if (_sameDay(resolved.start, range!.start) &&
          _sameDay(resolved.end, range!.end)) {
        return preset;
      }
    }
    return NoteDatePreset.any;
  }

  static bool _sameDay(DateTime a, DateTime b) =>
      a.year == b.year && a.month == b.month && a.day == b.day;

  /// Toggles one tag in the filter set and re-runs the search.
  void toggleTag(String tagId) {
    if (!tags.add(tagId)) tags.remove(tagId);
    schedule();
  }

  /// Toggles one note type in the filter set and re-runs the search.
  void toggleType(NoteType type) {
    if (!types.add(type)) types.remove(type);
    schedule();
  }

  /// Sets the date window from a preset and re-runs the search.
  void setDatePreset(NoteDatePreset preset) {
    range = preset.resolve(DateTime.now());
    schedule();
  }

  /// Drops every chip filter at once. The typed query is left alone — it is
  /// what the field shows, and clearing text the user typed is not a filter
  /// operation.
  void clearFilters() {
    if (activeFilterCount == 0) return;
    tags.clear();
    types.clear();
    range = null;
    schedule();
  }

  /// The saved view whose criteria match the current query and active filters.
  SavedFilterView? matchingSavedView(Iterable<SavedFilterView> views) {
    final preset = datePreset;
    for (final view in views) {
      if (view.matchesCriteria(
        query: query.text,
        tagIds: tags,
        types: types,
        datePreset: preset,
      )) {
        return view;
      }
    }
    return null;
  }

  /// Replaces the current query and filters with [view]'s saved criteria and
  /// runs them immediately against the current library (K08).
  Future<void> applySavedView(SavedFilterView view) async {
    _debounce?.cancel();
    _cancelSemantic();
    query.value = TextEditingValue(
      text: view.query,
      selection: TextSelection.collapsed(offset: view.query.length),
    );
    tags
      ..clear()
      ..addAll(view.tagIds);
    types
      ..clear()
      ..addAll(view.types);
    range = view.datePreset.resolve(DateTime.now());
    notifyListeners();
    if (allTags.isEmpty &&
        (view.tagIds.isNotEmpty ||
            parseSearchQuery(view.query).tagNames.isNotEmpty)) {
      await loadTags();
    }
    await run();
  }

  /// Stands in for a `tag:` nobody has ever used.
  ///
  /// An id that matches nothing, rather than dropping the term: searching for
  /// a tag that does not exist has no results, and silently ignoring it would
  /// show every note instead — the opposite of what was asked for.
  static const _noSuchTag = '\u0000no-such-tag';

  String? _tagIdNamed(String name) {
    // Folded and run together, the way every other word the box is compared
    // on is folded: a tag written with Arabic yeh or kaf — the spelling
    // Windows-1256 text and some keyboards produce — the same name typed
    // without the half-space, or with spaces where the name has none, are
    // all one tag. `toLowerCase` alone saw them all as strangers, and a
    // `tag:` for a tag the sheet plainly lists answered "nothing found".
    final wanted = _tagKey(name);
    for (final tag in allTags) {
      if (_tagKey(tag.name) == wanted) return tag.id;
    }
    return null;
  }

  /// A tag name as the `tag:` operator sees it: folded, lower-cased, spaces
  /// gone — «كار‌های شخصي», «کارهای شخصی» and «کارهای‌شخصی» are one key.
  static String _tagKey(String name) =>
      nexSearchFold(name.trim().toLowerCase()).replaceAll(RegExp(r'\s+'), '');

  /// Reads the tag list the sheet and the `tag:` operator resolve against.
  ///
  /// Nothing in production called this for the whole life of the controller:
  /// `allTags` stayed empty, so the sheet's Tags section never appeared (its
  /// `isNotEmpty` guard) and a typed `tag:name` resolved to [_noSuchTag] — a
  /// deliberate no-match that turned every such search into "nothing found".
  /// The timeline now loads it once after the first frame and again whenever
  /// the library changes, and the sheet refreshes it as it opens.
  ///
  /// Notifies only when something actually changed: this runs on every
  /// timeline delivery, and a notify per delivery would rebuild the screen
  /// for an identical list — the same discipline [loadFilterTags] follows on
  /// the timeline model.
  Future<void> loadTags() async {
    final loaded = await services.listTags();
    if (_sameTags(allTags, loaded)) return;
    allTags = loaded;
    notifyListeners();
  }

  static bool _sameTags(List<Tag> a, List<Tag> b) {
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (a[i].id != b[i].id ||
          a[i].name != b[i].name ||
          a[i].color != b[i].color) {
        return false;
      }
    }
    return true;
  }

  /// Coalesces keystrokes. Without it every character is a database round trip.
  void schedule() {
    ++_request;
    _cancelSemantic();
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 150), () {
      unawaited(run(semanticDelay: const Duration(milliseconds: 300)));
    });
  }

  Future<void> run({Duration semanticDelay = Duration.zero}) async {
    _debounce?.cancel();
    _cancelSemantic();
    final current = ++_request;
    _pageFilters = null;
    hasMore = false;
    loadingMore = false;
    pageFailed = false;
    // `tag:` and `type:` typed into the box mean the same as the chips above
    // it, and combine with them rather than replacing them: someone who has
    // tapped a tag and then types `type:link` wants both.
    final typed = parseSearchQuery(query.text);
    final typedTagIds = <String>[
      for (final name in typed.tagNames)
        if (_tagIdNamed(name) case final id?) id else _noSuchTag,
    ];
    final filters = SearchFilters(
      query: typed.text,
      tagIds: {...tags, ...typedTagIds}.toList(),
      types: {...types, ...typed.types}.toList(),
      createdFrom: range?.start,
      // The last day, whole: +1 day from a time-of-day end used to admit
      // notes created tomorrow before that hour. The search bound is inclusive.
      createdTo: range == null
          ? null
          : DateTime(
              range!.end.year,
              range!.end.month,
              range!.end.day + 1,
            ).subtract(const Duration(microseconds: 1)),
      pageSize: typed.text.trim().isEmpty ? _pageSize + 1 : null,
    );
    final trimmed = typed.text.trim();
    // A query with no words in it — only quotes, stars or the half-space —
    // and no tag or type operator either: nothing to look for and nothing
    // for the meaning round to embed. It used to reach the substring pass as
    // an empty needle, which matched every note in the library; a lone quote
    // read as no query at all and showed the newest notes as if searching.
    if (query.text.trim().isNotEmpty &&
        nexSearchTokens(typed.text).isEmpty &&
        typed.tagNames.isEmpty &&
        typed.types.isEmpty) {
      results = const [];
      meaningOnly = const {};
      nearest = null;
      _failure = null;
      _hasRun = true;
      notifyListeners();
      return;
    }
    try {
      // Keyword matches first, ranked: they come straight from the local
      // index, so they are on screen while the meaning search is still
      // asking the provider for the query's embedding.
      final found = await services.search(filters);
      if (current != _request) return;
      final useSemantic =
          services.semanticSearchEnabled && trimmed.runes.length >= 3;
      // Shown now unless semantic search is still coming for an empty result:
      // "nothing matches" flashing up before the meaning search answers would
      // be wrong half the time.
      if (trimmed.isEmpty || found.isNotEmpty || !useSemantic) {
        results = trimmed.isEmpty ? found.take(_pageSize).toList() : found;
        if (trimmed.isEmpty) {
          _pageFilters = filters;
          _nextOffset = _pageSize;
          hasMore = found.length > _pageSize;
        }
        meaningOnly = const {};
        nearest = null;
        _failure = null;
        if (trimmed.isEmpty || !useSemantic) {
          if (found.isEmpty && trimmed.isNotEmpty) {
            final close = await services.nearestMiss(trimmed);
            if (current != _request) return;
            nearest = close;
          }
          _hasRun = true;
          notifyListeners();
          return;
        }
        _hasRun = found.isNotEmpty;
        notifyListeners();
      }

      // Then one list: the same matches fused with what means the same
      // thing (W2.2). Without a provider this returns null and nothing on
      // screen moves.
      List<Note> fused;
      if (semanticDelay > Duration.zero) {
        final gate = Completer<bool>();
        _semanticGate = gate;
        _semanticTimer = Timer(semanticDelay, () {
          if (!gate.isCompleted) gate.complete(true);
        });
        if (!await gate.future || current != _request) return;
        _semanticGate = null;
        _semanticTimer = null;
      }
      _semanticActive = true;
      try {
        fused = await services.fusedSearch(filters) ?? found;
      } catch (_) {
        fused = found;
      } finally {
        if (current == _request) _semanticActive = false;
      }
      if (current != _request) return;
      // Keyword hits are already visible. A second, identical ranking
      // must not rebuild the result cards while the reader is scrolling.
      // Keep the fresh objects, and still finish empty queries below so
      // nearest misses and the end of loading reach the view.
      if (found.isNotEmpty && nexSameNotes(found, fused)) {
        results = fused;
        return;
      }
      final byWord = {for (final note in found) note.id};
      _failure = null;
      nearest = null;
      results = fused;
      meaningOnly = {
        for (final note in fused)
          if (!byWord.contains(note.id)) note.id,
      };
      if (fused.isEmpty) {
        final close = await services.nearestMiss(trimmed);
        if (current != _request) return;
        nearest = close;
      }
    } catch (error) {
      // A newer query is already in flight and will report for itself; an
      // older one's failure is not news.
      if (current != _request) return;
      results = const [];
      nearest = null;
      meaningOnly = const {};
      _failure = '$error';
      unawaited(NexCrashLog.handled('search.read', error));
    }
    // Either way the search has now been *attempted*, which is what stops the
    // skeletons. Reached only by the paths that did not return early above.
    _hasRun = true;
    notifyListeners();
  }

  Future<void> loadMore() async {
    final filters = _pageFilters;
    if (filters == null || !hasMore || loadingMore) return;
    final request = _request;
    loadingMore = true;
    pageFailed = false;
    notifyListeners();
    try {
      final page = await services.search(
        SearchFilters(
          tagIds: filters.tagIds,
          types: filters.types,
          createdFrom: filters.createdFrom,
          createdTo: filters.createdTo,
          pageSize: _pageSize + 1,
          offset: _nextOffset,
        ),
      );
      if (request != _request) return;
      final seen = {for (final note in results) note.id};
      results = [
        ...results,
        ...page.take(_pageSize).where((note) => seen.add(note.id)),
      ];
      _nextOffset += _pageSize;
      hasMore = page.length > _pageSize;
    } catch (error) {
      if (request != _request) return;
      pageFailed = true;
      unawaited(NexCrashLog.handled('search.page', error));
    } finally {
      if (request == _request) {
        loadingMore = false;
        notifyListeners();
      }
    }
  }

  /// Back to a blank search, without disposing anything.
  void clear() {
    ++_request;
    _cancelSemantic();
    _pageFilters = null;
    hasMore = false;
    loadingMore = false;
    pageFailed = false;
    _debounce?.cancel();
    query.clear();
    tags.clear();
    types.clear();
    range = null;
    results = const [];
    nearest = null;
    meaningOnly = const {};
    _hasRun = false;
    _failure = null;
    notifyListeners();
  }

  @override
  void dispose() {
    ++_request;
    _cancelSemantic();
    _debounce?.cancel();
    query.dispose();
    super.dispose();
  }
}
