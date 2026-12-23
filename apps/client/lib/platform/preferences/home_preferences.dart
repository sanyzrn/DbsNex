part of '../nex_preferences.dart';

/// What a sideways flick of the + button starts, instead of the capture
/// sheet: a recording, the camera, a list, a link, a photo from the
/// gallery or a file — or nothing, for a side left free.
enum CaptureShortcut {
  none,
  voice,
  camera,
  checklist,
  link,
  gallery,
  file;

  static CaptureShortcut? fromWire(String? wire) {
    for (final value in values) {
      if (value.name == wire) return value;
    }
    return null;
  }
}

/// The home screen: what it shows, the swipe and hold actions, the widget, the
/// nudge.
mixin _HomePreferences on _PreferencesStore {
  SwipeAction get leadingAction =>
      SwipeActionWire.fromWire(_prefs.getString('swipe.leading') ?? 'add_tag');

  SwipeAction get trailingAction =>
      SwipeActionWire.fromWire(_prefs.getString('swipe.trailing') ?? 'delete');

  /// Which note types the home-screen widget may show, by wire name.
  ///
  /// Empty means all of them, which is both the default and the honest
  /// encoding: a widget filtered to nothing would be a widget that is
  /// permanently empty, so "none selected" can only sensibly mean "no filter".
  Set<String> get widgetTypes =>
      (_prefs.getStringList('widget.types') ?? const <String>[]).toSet();

  /// Whether the widget floats pinned notes to the top, the way the timeline
  /// does.
  ///
  /// On by default, because the widget's promise is "the top of your
  /// timeline" and the timeline pins. Off is for someone who pins inside the
  /// app for a different reason than they use the widget for: pinned notes
  /// then sit wherever their own date puts them, as though they were not
  /// pinned at all, and the widget is purely the most recent thing that
  /// happened.
  bool get widgetPinnedFirst => _prefs.getBool('widget.pinned_first') ?? true;

  /// Whether the widget keeps its notes while the library is locked.
  ///
  /// Off by default, and off is the strict reading: the snapshot empties the
  /// moment the lock closes, so a phone lying on a table shows the widget's
  /// empty state rather than the top of someone's timeline.
  ///
  /// It is a choice rather than a rule because the honest answer depends on
  /// the phone. A lock set to close after an hour is protecting against
  /// someone picking the phone up later, not against the person holding it —
  /// and for them a widget that is blank whenever the lock happens to be
  /// closed is a widget that is usually blank. Whoever turned the lock on is
  /// the one who knows which of those they meant.
  bool get widgetShowWhenLocked =>
      _prefs.getBool('widget.show_when_locked') ?? false;

  bool get planWidgetShowTitles =>
      _prefs.getBool('widget.plan.show_titles') ?? false;

  CaptureShortcut get captureWidgetSecondary =>
      CaptureShortcut.fromWire(_prefs.getString('widget.capture.secondary')) ??
      CaptureShortcut.voice;

  /// Which tags the widget is limited to, as id to name. Empty is the whole
  /// timeline.
  ///
  /// A set rather than one tag, because one tag is not how anybody files:
  /// somebody who keeps Work and Errands wants both on the home screen and
  /// neither of the other six. The names ride along so the settings row can
  /// say which tags without a database read on every rebuild — a tag renamed
  /// elsewhere leaves this stale until the screen is opened again, which is a
  /// cosmetic cost paid to keep a synchronous getter synchronous.
  String? _widgetTagsRaw;
  Map<String, String> _widgetTagsCache = const {};
  Set<String> _widgetTagIdsCache = const {};

  Map<String, String> get widgetTags {
    final raw = _prefs.getString('widget.tags');
    if (raw == _widgetTagsRaw) return _widgetTagsCache;
    _widgetTagsRaw = raw;
    if (raw == null) {
      _widgetTagsCache = const {};
      _widgetTagIdsCache = const {};
      return _widgetTagsCache;
    }
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! Map) {
        _widgetTagsCache = const {};
        _widgetTagIdsCache = const {};
        return _widgetTagsCache;
      }
      final map = Map<String, String>.unmodifiable({
        for (final entry in decoded.entries) '${entry.key}': '${entry.value}',
      });
      _widgetTagsCache = map;
      _widgetTagIdsCache = Set<String>.unmodifiable(map.keys);
      return map;
    } catch (_) {
      _widgetTagsCache = const {};
      _widgetTagIdsCache = const {};
      return _widgetTagsCache;
    }
  }

  Set<String> get widgetTagIds {
    widgetTags;
    return _widgetTagIdsCache;
  }

  /* --------------------------------------------------- Home screen layout */

  // The timeline can rebuild frequently. Reparse only when the stored
  // value changes, including after a preferences reload.
  Object? _landscapeRaw;
  LandscapeOptions? _landscape;
  LandscapeOptions? get landscapeOptions {
    final raw = _prefs.get('home.landscape.v1');
    if (raw != _landscapeRaw) {
      _landscapeRaw = raw;
      _landscape = LandscapeOptions.decode(raw);
    }
    return _landscape;
  }

  Future<void> setLandscapeOptions(LandscapeOptions options) async {
    final value = options.encode();
    if (_prefs.get('home.landscape.v1') == value) return;
    await _prefs.setString('home.landscape.v1', value);
    _notifyNow();
  }

  bool get showDamavand => _prefs.getBool('home.damavand') ?? false;
  Future<void> setShowDamavand(bool value) => _setHomePart('damavand', value);

  /// Which of the four things above the notes the home screen is showing.
  ///
  /// All four are on by default, and every one of them is something the app
  /// decided to put there rather than something the reader asked for: a
  /// greeting, a generated summary, a search field and a row of tags, on a
  /// screen whose subject is the notes underneath them. Someone who wants the
  /// notes and nothing else should be able to have that without the app
  /// arguing.
  ///
  /// Turning the search field off does not take search away — the app bar
  /// grows the icon back, which is where it lived before the field became
  /// permanent.
  bool get showGreeting => _prefs.getBool('home.greeting') ?? true;

  bool get showDaySummary => _prefs.getBool('home.day_summary') ?? true;

  bool get showSearchField => _prefs.getBool('home.search') ?? true;

  bool get showTagRow => _prefs.getBool('home.tags') ?? true;

  Future<void> setShowGreeting(bool value) => _setHomePart('greeting', value);

  Future<void> setShowDaySummary(bool value) =>
      _setHomePart('day_summary', value);

  Future<void> setShowSearchField(bool value) => _setHomePart('search', value);

  Future<void> setShowTagRow(bool value) => _setHomePart('tags', value);

  /// The Tools page's tools pinned to the top of the timeline, by
  /// `NexTool.id`, in the order they were pinned.
  List<String> get pinnedTools =>
      _prefs.getStringList('home.pinned_tools') ?? const [];

  bool isToolPinned(String id) => pinnedTools.contains(id);

  /// Pins [id] at the end, or takes it off; answers whether it is pinned now.
  Future<bool> togglePinnedTool(String id) async {
    final pins = [...pinnedTools];
    final pinned = !pins.remove(id);
    if (pinned) pins.add(id);
    await _prefs.setStringList('home.pinned_tools', pins);
    _notifyNow();
    return pinned;
  }

  /// Puts the pinned tools in [ids]' order — the order they sit in at the
  /// top of the timeline (2.8.3).
  Future<void> setPinnedTools(List<String> ids) async {
    await _prefs.setStringList('home.pinned_tools', [...ids]);
    _notifyNow();
  }

  /// Reorders only the supplied group, retaining other saved pins in place.
  /// An item unpinned while a drag was underway is left out.
  Future<void> reorderPinnedTools(List<String> ordered) {
    final stored = pinnedTools;
    final existing = stored.toSet();
    final group = ordered.where(existing.contains).toSet();
    final remaining = group.iterator;
    return setPinnedTools([
      for (final id in stored)
        if (!group.contains(id))
          id
        else if (remaining.moveNext())
          remaining.current,
    ]);
  }

  Future<void> _setHomePart(String key, bool value) async {
    await _prefs.setBool('home.$key', value);
    _notifyNow();
  }

  /// Whether the home screen gathers the modules' dates — what is overdue
  /// and what falls due this week (2.8.4). On by default; money and health
  /// items show only their module's name.
  bool get showToolDates => _prefs.getBool('home.tool_dates') ?? true;

  Future<void> setShowToolDates(bool value) =>
      _setHomePart('tool_dates', value);

  /// Whether the dates card is open to every line (2.8.6) rather than its
  /// nearest two. Remembered quietly: folding a card is not a setting that
  /// should rebuild the app.
  bool get toolDatesOpen => _prefs.getBool('home.tool_dates_open') ?? false;

  Future<void> setToolDatesOpen(bool value) =>
      _prefs.setBool('home.tool_dates_open', value);

  /// Whether the home screen shows a tip now and then (2.8.4). On by
  /// default; the schedule keeps them rare.
  bool get showTips => _prefs.getBool('home.tips') ?? true;

  Future<void> setShowTips(bool value) => _setHomePart('tips', value);

  /// Where the tips are: which have been shown, which is up, when the last
  /// one was closed — `NexTipState`'s JSON. Written quietly: the card keeps
  /// its own state, and a write here must not rebuild the whole home screen.
  String? get tipState => _prefs.getString('home.tip_state');

  Future<void> setTipState(String json) =>
      _prefs.setString('home.tip_state', json);

  Future<void> setWidgetTypes(Set<String> value) async {
    await _prefs.setStringList('widget.types', value.toList()..sort());
    _notifyNow();
  }

  Future<void> setWidgetPinnedFirst(bool value) async {
    await _prefs.setBool('widget.pinned_first', value);
    _notifyNow();
  }

  Future<void> setWidgetShowWhenLocked(bool value) async {
    await _prefs.setBool('widget.show_when_locked', value);
    _notifyNow();
  }

  Future<void> setPlanWidgetShowTitles(bool value) =>
      _setBool('widget.plan.show_titles', value);

  Future<void> setCaptureWidgetSecondary(CaptureShortcut value) async {
    await _prefs.setString('widget.capture.secondary', value.name);
    _notifyNow();
  }

  Future<void> setWidgetTags(Map<String, String> value) async {
    if (value.isEmpty) {
      await _prefs.remove('widget.tags');
    } else {
      await _prefs.setString('widget.tags', jsonEncode(value));
    }
    _notifyNow();
  }

  /// The silent quick-capture row in the notification shade (W5.2). Off by
  /// default: something that stays in the shade is opted into.
  bool get quickCaptureNotification =>
      _prefs.getBool('capture.quick_notification') ?? false;

  Future<void> setQuickCaptureNotification(bool value) =>
      _setBool('capture.quick_notification', value);

  /// Whether a capture that clearly continues something offers a thread
  /// (W5.3). Off until switched on in Settings → Capture: an offer after a
  /// capture is a question at the moment Nex promises to ask none.
  bool get threadSuggestions =>
      _prefs.getBool('capture.thread_suggestions') ?? false;

  Future<void> setThreadSuggestions(bool value) =>
      _setBool('capture.thread_suggestions', value);

  /// Assigns one edge, and only that edge.
  ///
  /// The edges are independent: setting one no longer displaces the other, so
  /// both may hold the same action, or none at all. Coupling them made the
  /// control a swap button wearing a menu's clothes.
  Future<void> setSwipeAction({
    required bool isLeading,
    required SwipeAction action,
  }) async {
    await _prefs.setString(
      isLeading ? 'swipe.leading' : 'swipe.trailing',
      action.wireName,
    );
    _notifyNow();
  }

  SwipeAction actionFor({required bool isLeading}) =>
      isLeading ? leadingAction : trailingAction;

  /// What a flick of the + button to the left starts (`CaptureFlick`).
  ///
  /// Sides are the screen's, not the language's: the dock the button sits
  /// in does not mirror in Persian, so neither does a flick across it.
  CaptureShortcut get captureFlickLeft =>
      CaptureShortcut.fromWire(_prefs.getString('capture.flick_left')) ??
      CaptureShortcut.voice;

  /// What a flick of the + button to the right starts.
  CaptureShortcut get captureFlickRight =>
      CaptureShortcut.fromWire(_prefs.getString('capture.flick_right')) ??
      CaptureShortcut.camera;

  Future<void> setCaptureFlick({
    required bool left,
    required CaptureShortcut shortcut,
  }) async {
    await _prefs.setString(
      left ? 'capture.flick_left' : 'capture.flick_right',
      shortcut.name,
    );
    _notifyNow();
  }

  /// What the daily brief is — see [NexBriefStyle].
  ///
  /// Default is the style the card has always had, so an upgrade changes
  /// nothing for anyone who was happy with it. The one that asks nothing of a
  /// provider is a choice people make deliberately, not one they should be
  /// moved to behind their backs.
  /// What a note's hold menu offers, in menu order. Unset means the default
  /// five; an unknown name (from a newer build's backup) is skipped.
  List<NexHoldAction> get holdMenuActions {
    final stored = _prefs.getStringList('hold_menu.actions');
    if (stored == null) return NexHoldAction.defaults;
    final chosen = {for (final name in stored) ?NexHoldAction.fromWire(name)};
    return [
      for (final action in NexHoldAction.choices)
        if (chosen.contains(action)) action,
    ];
  }

  Future<void> setHoldMenuActions(Iterable<NexHoldAction> actions) async {
    await _prefs.setStringList('hold_menu.actions', [
      for (final action in actions) action.name,
    ]);
    _notifyNow();
  }

  /* --------------------------------------------------------- Saved searches */

  /// Searches the user asked to keep, newest first.
  ///
  /// Plain strings, because that is exactly what a search is now that `tag:`
  /// and `type:` are part of the box: one line captures the terms and the
  /// filters together, survives a tag being renamed as gracefully as anything
  /// could, and needs no schema.
  /* ------------------------------------------------------- Daily nudge */

  /// Whether Nex sends one notification a day.
  ///
  /// Off by default. A notes app that starts notifying without being asked is
  /// one people turn notifications off for entirely, which costs the reminders
  /// they actually set.
  bool get dailyNudge => _prefs.getBool('nudge.on') ?? false;

  Future<void> setDailyNudge(bool value) async {
    await _prefs.setBool('nudge.on', value);
    _notifyNow();
  }

  /// Whether a day with nothing due may quote a note written on the same
  /// date in an earlier year ("on this day", 2.6.23). On with the nudge: it
  /// replaces a line anyone could be sent with one of the person's own. A
  /// switch of its own because not every old note is one to be met again
  /// unasked.
  bool get dailyNudgeMemories => _prefs.getBool('nudge.memories') ?? true;

  Future<void> setDailyNudgeMemories(bool value) async {
    await _prefs.setBool('nudge.memories', value);
    _notifyNow();
  }

  /// When it arrives, as minutes past midnight. Nine in the morning until
  /// someone says otherwise.
  int get dailyNudgeMinutes => _prefs.getInt('nudge.at') ?? 9 * 60;

  Future<void> setDailyNudgeMinutes(int value) async {
    await _prefs.setInt('nudge.at', value.clamp(0, 24 * 60 - 1));
    _notifyNow();
  }
}
