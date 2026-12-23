part of '../nex_preferences.dart';

/// How the library is browsed: collapsed groups, expanded cards, saved
/// searches, media sweeps.
mixin _LibraryPreferences on _PreferencesStore {
  bool get onlineLinkPreviews =>
      _prefs.getBool('links.online_previews') ?? true;

  Future<void> setOnlineLinkPreviews(bool value) =>
      _setBool('links.online_previews', value);

  /* ------------------------------------------------- Timeline date groups */

  /// Date groups the timeline is showing folded away.
  ///
  /// Stored by key rather than by index: "Last week" is a different set of
  /// notes tomorrow than it is today, and an index would fold whichever group
  /// happened to land in that position.
  Set<String> get collapsedTimelineGroups =>
      (_prefs.getStringList('timeline.collapsed') ?? const []).toSet();

  /// Persists the fold for the next launch. The model already published the
  /// fold to its own listeners, so this write needs no preference notification.
  Future<void> setCollapsedTimelineGroups(Set<String> keys) async {
    await _prefs.setStringList('timeline.collapsed', keys.toList()..sort());
  }

  /// The reader's own order of the home's shelves, by kind or by tag
  /// (2.7.0) — shelf keys, first to last. Empty is the default order.
  List<String> timelineShelfOrder(NexTimelineArrangement by) =>
      _prefs.getStringList('timeline.shelf_order.${by.name}') ?? const [];

  Future<void> setTimelineShelfOrder(
    NexTimelineArrangement by,
    List<String> keys,
  ) async {
    await _prefs.setStringList('timeline.shelf_order.${by.name}', keys);
    _notifyNow();
  }

  /* ------------------------------------------------------- Expanded cards */

  /// Notes whose card shows all of itself instead of its first two lines.
  ///
  /// Here rather than on the note, and that is a decision worth the words. It
  /// is how a card is *drawn on this device*, not something true about the
  /// note — the same reason `pinnedAt` and `sortOrder` are documented as
  /// local-only and never synced. Keeping it here also means no migration, no
  /// new column for sync and merge to learn, and nothing for another device to
  /// disagree with about how tall a card should be.
  ///
  /// The cost is that it does not survive restoring the library on a new
  /// phone. A note that has to stay in view is one you are looking at now, so
  /// that is the right side to be wrong on.
  ///
  /// Held in memory rather than read back out of [_prefs] on every question,
  /// for the reason [_secureApiKeys] is: [isNoteExpanded] is asked once per
  /// card, inside the timeline's list builder, which is once per card per
  /// frame. Each of those calls used to copy the stored list and build a
  /// fresh `Set` from it — two allocations per card per frame, to answer a
  /// question about one string. The field beside it in the timeline
  /// (`_spentReminders`) carries a comment saying not to do this; this one
  /// did it anyway.
  ///
  /// It also only ever grows: nothing drops the id of a note that was later
  /// deleted for good. That is left alone deliberately — the entries are
  /// user-chosen and few (this is "keep *this* one open", not a default), and
  /// pruning them properly means a hook in the purge path down in the storage
  /// layer, which is a bigger change than one stale string per deleted note
  /// is worth.
  late final Set<String> _expandedNoteIds = <String>{
    ...?_prefs.getStringList('timeline.expanded'),
  };

  /// Unmodifiable: the only way in is [setNoteExpanded], which also persists.
  Set<String> get expandedNoteIds => Set.unmodifiable(_expandedNoteIds);

  bool isNoteExpanded(String id) => _expandedNoteIds.contains(id);

  Future<void> setNoteExpanded(String id, bool expanded) async {
    if (expanded ? !_expandedNoteIds.add(id) : !_expandedNoteIds.remove(id)) {
      return;
    }
    await _prefs.setStringList(
      'timeline.expanded',
      _expandedNoteIds.toList()..sort(),
    );
    _notifyNow();
  }

  /// Whether the orphaned-media sweep is due — see
  /// `NexServices.sweepOrphanMediaIfDue`.
  ///
  /// A bare timestamp rather than a policy object: there is one caller, it
  /// asks once per launch, and the question is only ever "has it been a day".
  bool mediaSweepDue(Duration interval) {
    final last = _prefs.getInt('media.last_sweep_at_ms');
    if (last == null) return true;
    final elapsed = DateTime.now().millisecondsSinceEpoch - last;
    return elapsed >= interval.inMilliseconds;
  }

  Future<void> markMediaSwept() => _prefs.setInt(
    'media.last_sweep_at_ms',
    DateTime.now().millisecondsSinceEpoch,
  );

  static const _savedViewsKey = 'search.saved_views';

  /// Whether saving another new view would exceed [NexPreferences.maxSavedViews].
  bool get savedFilterViewsAtLimit =>
      savedFilterViews.length >= NexPreferences.maxSavedViews;

  /// Named search + filter views persisted offline in preferences (K08).
  ///
  /// Falls back to legacy query-only `search.saved` entries until the first
  /// write so upgrades keep every previously saved search intact.
  Object? _savedViewsRaw = const Object();
  List<SavedFilterView> _savedViewsCache = const [];

  List<SavedFilterView> get savedFilterViews {
    final encoded = _prefs.getString(_savedViewsKey);
    if (encoded != null) {
      if (identical(encoded, _savedViewsRaw) || encoded == _savedViewsRaw) {
        return _savedViewsCache;
      }
      _savedViewsRaw = encoded;
      try {
        final decoded = jsonDecode(encoded);
        if (decoded is! List) {
          return _savedViewsCache = const [];
        }
        return _savedViewsCache = List<SavedFilterView>.unmodifiable([
          for (final entry in decoded) ?SavedFilterView.tryFromJson(entry),
        ]);
      } catch (_) {
        return _savedViewsCache = const [];
      }
    }
    final legacy = _prefs.getStringList('search.saved') ?? const [];
    final signature = legacy.join('\x00');
    if (signature == _savedViewsRaw) return _savedViewsCache;
    _savedViewsRaw = signature;
    return _savedViewsCache = List<SavedFilterView>.unmodifiable([
      for (final query in legacy)
        if (query.trim().isNotEmpty)
          SavedFilterView(
            id: 'legacy-${query.trim()}',
            name: query.trim(),
            query: query.trim(),
          ),
    ]);
  }

  Future<void> _writeSavedFilterViews(List<SavedFilterView> views) async {
    await _prefs.setString(
      _savedViewsKey,
      jsonEncode([for (final view in views) view.toJson()]),
    );
    await _prefs.setStringList('search.saved', [
      for (final view in views)
        if (view.isQueryOnly) view.query,
    ]);
    _notifyNow();
  }

  Future<SavedFilterView?> saveFilterView({
    required String name,
    String query = '',
    Iterable<String> tagIds = const [],
    Iterable<NoteType> types = const [],
    NoteDatePreset datePreset = NoteDatePreset.any,
    String? id,
  }) async {
    final candidate = SavedFilterView(
      id: (id != null && id.trim().isNotEmpty) ? id.trim() : newUuidV7(),
      name: name,
      query: query,
      tagIds: tagIds,
      types: types,
      datePreset: datePreset,
    );
    if (candidate.name.isEmpty || candidate.isEmpty) return null;
    final current = savedFilterViews;
    final updating = current.any((view) => view.id == candidate.id);
    if (!updating && current.length >= NexPreferences.maxSavedViews) {
      return null;
    }
    final updated = <SavedFilterView>[
      candidate,
      for (final view in current)
        if (view.id != candidate.id) view,
    ];
    await _writeSavedFilterViews(updated);
    return candidate;
  }

  Future<bool> renameFilterView(String id, String name) async {
    final trimmed = name.trim();
    if (trimmed.isEmpty) return false;
    final current = savedFilterViews;
    var changed = false;
    final updated = [
      for (final view in current)
        if (view.id == id) ...[
          if (view.name != trimmed)
            (() {
              changed = true;
              return view.copyWith(name: trimmed);
            })()
          else
            view,
        ] else
          view,
    ];
    if (!changed) return false;
    await _writeSavedFilterViews(updated);
    return true;
  }

  Future<bool> deleteFilterView(String id) async {
    final current = savedFilterViews;
    final remaining = [
      for (final view in current)
        if (view.id != id) view,
    ];
    if (remaining.length == current.length) return false;
    await _writeSavedFilterViews(remaining);
    return true;
  }

  Future<bool> restoreFilterView(SavedFilterView view, {int? index}) async {
    if (view.name.isEmpty || view.isEmpty) return false;
    final current = savedFilterViews;
    final updating = current.any((existing) => existing.id == view.id);
    if (!updating && current.length >= NexPreferences.maxSavedViews) {
      return false;
    }
    final next = [
      for (final existing in current)
        if (existing.id != view.id) existing,
    ];
    final at = (index ?? 0).clamp(0, next.length);
    next.insert(at, view);
    await _writeSavedFilterViews(next);
    return true;
  }

  List<String> get savedSearches => [
    for (final view in savedFilterViews)
      if (view.isQueryOnly) view.query,
  ];

  Future<void> saveSearch(String query) async {
    final trimmed = query.trim();
    if (trimmed.isEmpty) return;
    final current = savedFilterViews;
    final existing = current
        .where((v) => v.isQueryOnly && v.query == trimmed)
        .firstOrNull;
    if (existing == null && current.length >= NexPreferences.maxSavedViews) {
      return;
    }
    final entry =
        existing ??
        SavedFilterView(id: newUuidV7(), name: trimmed, query: trimmed);
    final updated = <SavedFilterView>[
      entry,
      for (final view in current)
        if (view.id != entry.id) view,
    ];
    await _writeSavedFilterViews(updated);
  }

  /// The last few searches that were used — a result opened from them, or
  /// left with the words still in the field — newest first. Only on this
  /// phone, and cleared from the search screen.
  List<String> get recentSearches =>
      _prefs.getStringList('search.recent') ?? const [];

  Future<void> rememberSearch(String query) async {
    final trimmed = query.trim();
    // A letter or two is a search still being typed, not one to go back to.
    if (trimmed.runes.length < 2) return;
    final updated = <String>[
      trimmed,
      for (final recent in recentSearches)
        if (recent != trimmed) recent,
    ];
    await _prefs.setStringList(
      'search.recent',
      updated.take(NexPreferences.maxRecentSearches).toList(),
    );
    _notifyNow();
  }

  Future<void> clearRecentSearches() async {
    await _prefs.remove('search.recent');
    _notifyNow();
  }

  Future<void> removeSavedSearch(String query) async {
    final current = savedFilterViews;
    final remaining = [
      for (final view in current)
        if (!(view.isQueryOnly && view.query == query)) view,
    ];
    if (remaining.length == current.length) return;
    await _writeSavedFilterViews(remaining);
  }
}
