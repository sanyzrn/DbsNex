import 'dart:async';

import 'package:flutter/material.dart';
import 'package:nex_client/modules/module_api.dart';

import 'archive_screen.dart';
import 'habit_badges.dart';
import 'habit_controls.dart';
import 'habit_day_card.dart';
import 'habit_detail_screen.dart';
import 'habit_edit_sheet.dart';
import 'habit_export_sheet.dart';
import 'habit_insights_tab.dart';
import 'habit_log.dart';
import 'habit_manage_tab.dart';
import 'habit_math.dart';
import 'habit_model.dart';
import 'habit_notes.dart';
import 'habit_prefs.dart';
import 'habit_return.dart';
import 'habit_row.dart';
import 'habit_tabs.dart';
import 'habit_visuals.dart';
import 'module.dart';
import 'record_bundle.dart';
import 'store_state.dart';
import 'week_settings.dart';

/// The Habits module's Today screen (2.4.0, tabbed 2.13): the day as a ring
/// of every habit due today, then what is still to do, what is done, and the
/// habits resting today. A tap on a habit's mark keeps it — or adds one to
/// its amount; a tap on its words opens its page.
class HabitsScreen extends StatefulWidget {
  const HabitsScreen({super.key, required this.store});

  final NexModuleStore store;

  @override
  State<HabitsScreen> createState() => _HabitsScreenState();
}

class _HabitsScreenState extends State<HabitsScreen>
    with WidgetsBindingObserver, StoreState<HabitsScreen> {
  List<Habit> _habits = const [];
  List<HabitCheck> _checks = const [];
  List<HabitDayNote> _notes = const [];
  List<ModuleRecord> _badges = const [];
  HabitUiPrefs _prefs = const HabitUiPrefs();
  StreamSubscription<void>? _changes;
  int _loadToken = 0;
  int _firstDay = DateTime.saturday;
  bool _showDone = true;
  bool _showResting = false;
  HabitTab _tab = HabitTab.today;
  final TextEditingController _search = TextEditingController();
  String _query = '';
  final Set<String> _selectedTags = {};
  bool _pinnedOnly = false;
  bool _loadedOnce = false;
  bool _syncingBadges = false;
  bool _allDone = false;
  bool _showCelebration = false;
  List<HabitBadgeStatus> _newBadges = const [];
  late final HabitReturnTracker _returnFlow = HabitReturnTracker(widget.store);

  /// Habits whose write is still in flight, so a second tap does not race
  /// the first.
  final Set<String> _writing = {};
  final Set<String> _pinning = {};

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _changes = widget.store.changes.listen((_) => unawaited(_load()));
    unawaited(_load());
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) unawaited(_load());
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    unawaited(_changes?.cancel());
    _search.dispose();
    super.dispose();
  }

  /// Loads everything again. Only the newest call may land in `setState`:
  /// a slow earlier read arriving late must not overwrite fresher data.
  Future<void> _load() => readRecords(_read);

  Future<void> _read() async {
    await RecordBundle.recover(widget.store);
    final token = ++_loadToken;
    final habits = await widget.store.list('habit');
    final checks = await widget.store.list('check');
    final settings = await widget.store.get('settings', 'week');
    final uiPrefs = await widget.store.get('settings', 'ui');
    final noteRecords = await widget.store.list(habitDayNoteKind);
    final badgeRecords = await widget.store.list(habitBadgeKind);
    final visit = await widget.store.get('settings', habitVisitId);
    if (!mounted || token != _loadToken) return;
    final habitList = habits.map(Habit.fromRecord).toList()..sort(newestFirst);
    final checkList = checks.map(HabitCheck.fromRecord).toList();
    final noteList = <HabitDayNote>[];
    for (final record in noteRecords) {
      final note = HabitDayNote.fromRecord(record);
      if (!note.isEmpty && tryParseDateKey(note.dateKey) != null) {
        noteList.add(note);
      }
    }
    final firstDay = readFirstDay(settings);
    final now = DateTime.now();
    _returnFlow.track(
      visit: visit,
      habits: habitList,
      checks: checkList,
      now: now,
      firstDay: firstDay,
    );
    final allDone = habitAllDone(
      habits: habitList,
      checks: checkList,
      now: now,
      firstDay: firstDay,
    );
    final firstLoad = !_loadedOnce;
    setState(() {
      _habits = habitList;
      _checks = checkList;
      _notes = noteList;
      _badges = badgeRecords;
      _firstDay = firstDay;
      _prefs = readHabitUiPrefs(uiPrefs);
      _loadedOnce = true;
      if (firstLoad) {
        _allDone = allDone;
      } else {
        if (!_allDone && allDone) _showCelebration = true;
        if (!allDone) _showCelebration = false;
        _allDone = allDone;
      }
    });
    await _syncBadges(habitList, checkList, now, allDone, allowNew: !firstLoad);
  }

  /// Records newly earned badges and tells the screen about them — after
  /// the first load, which only persists what was already earned. A failure
  /// here never blocks checking in.
  Future<void> _syncBadges(
    List<Habit> habits,
    List<HabitCheck> checks,
    DateTime now,
    bool allDone, {
    required bool allowNew,
  }) async {
    if (_syncingBadges) return;
    _syncingBadges = true;
    try {
      final fresh = await discoverNewHabitBadges(
        widget.store,
        habits: habits,
        checks: checks,
        now: now,
        firstDay: _firstDay,
        allDoneToday: allDone,
      );
      List<ModuleRecord>? badges;
      try {
        badges = await widget.store.list(habitBadgeKind);
      } catch (_) {}
      if (!mounted) return;
      setState(() {
        if (allowNew && fresh.isNotEmpty) _newBadges = fresh;
        if (badges != null) _badges = badges;
      });
    } catch (_) {
      // Badge bookkeeping must never stand in the way of checking in.
    } finally {
      _syncingBadges = false;
    }
  }

  Map<String, List<HabitCheck>> get _checksByHabit {
    final map = <String, List<HabitCheck>>{};
    for (final check in _checks) {
      map.putIfAbsent(check.habitId, () => []).add(check);
    }
    return map;
  }

  List<HabitRow> _rowsOf(List<Habit> active, DateTime now) {
    final byHabit = _checksByHabit;
    final rows = <HabitRow>[];
    for (final habit in active) {
      final checks = byHabit[habit.id] ?? const <HabitCheck>[];
      final logged = HabitMath.loggedDays(habit, checks, now);
      final amounts = {
        for (final entry in logged.entries) dateKeyOf(entry.key): entry.value,
      };
      rows.add((
        habit: habit,
        standing: HabitMath.standing(
          habit,
          amounts.keys,
          now,
          firstDay: _firstDay,
          amounts: amounts,
        ),
        logged: logged,
      ));
    }
    return rows;
  }

  /// Runs one write for [habit], one at a time per habit.
  Future<void> _write(
    Habit habit,
    Future<void> Function(HabitLog log) write,
  ) async {
    if (_writing.contains(habit.id)) return;
    setState(() => _writing.add(habit.id));
    try {
      await write(HabitLog(widget.store, AppLocalizations.of(context)));
    } catch (_) {
      writeError();
    } finally {
      if (mounted) setState(() => _writing.remove(habit.id));
    }
  }

  /// The tap on a habit's mark. A tick is kept, or taken back with Undo —
  /// the one delete an accidental tap can cause, and Undo writes the exact
  /// record back. An amount goes up by one; once the day's goal is reached,
  /// the tap opens the amount sheet instead of adding past it by accident.
  Future<void> _mark(Habit habit, HabitStanding standing) async {
    if (habit.counted && standing.todayDone) return _amount(habit, standing);
    final messenger = NexBannerHost.of(context);
    final undoLabel = AppLocalizations.of(context).undo;
    final failed = habitsStrings(context, 'saveError');
    final day = dateKeyOf(DateTime.now());
    if (habit.counted) {
      final next = standing.todayAmount + 1;
      final message = habitAmountMessage(context, habit, next);
      await _write(
        habit,
        (log) => habitLogAmount(
          log,
          habit: habit,
          day: day,
          amount: next,
          messenger: messenger,
          undoLabel: undoLabel,
          message: message,
          failedMessage: failed,
        ),
      );
      return;
    }
    final removed = habitsStrings(context, 'checkinDeleted');
    final kept = habitsStrings(context, 'checkinKept');
    await _write(
      habit,
      (log) => habitLogToggle(
        log,
        habit: habit,
        day: day,
        messenger: messenger,
        undoLabel: undoLabel,
        keptMessage: kept,
        removedMessage: removed,
        failedMessage: failed,
      ),
    );
  }

  Future<void> _amount(Habit habit, HabitStanding standing) async {
    final day = dateKeyOf(DateTime.now());
    final value = await showHabitAmountSheet(
      context,
      habit: habit,
      current: standing.todayAmount,
    );
    if (value == null || value == standing.todayAmount || !mounted) return;
    final messenger = NexBannerHost.of(context);
    final undoLabel = AppLocalizations.of(context).undo;
    final failed = habitsStrings(context, 'saveError');
    final message = value == 0
        ? habitsStrings(context, 'checkinDeleted')
        : habitAmountMessage(context, habit, value);
    await _write(
      habit,
      (log) => habitLogAmount(
        log,
        habit: habit,
        day: day,
        amount: value,
        messenger: messenger,
        undoLabel: undoLabel,
        message: message,
        failedMessage: failed,
      ),
    );
  }

  Future<void> _newHabit() =>
      showHabitEditSheet(context, widget.store, firstDay: _firstDay);

  Future<void> _edit(Habit habit) => showHabitEditSheet(
    context,
    widget.store,
    habit: habit,
    firstDay: _firstDay,
  );

  Future<void> _togglePin(Habit habit) async {
    if (_pinning.contains(habit.id)) return;
    setState(() => _pinning.add(habit.id));
    final failed = habitsStrings(context, 'saveError');
    try {
      final body = await widget.store.get('habit', habit.id);
      if (body == null) return;
      final next = Habit.fromBody(
        habit.id,
        body,
      ).withFields(pinned: !habit.pinned);
      await widget.store.put('habit', habit.id, next.toJson());
    } catch (_) {
      if (mounted) {
        nexShowBanner(context, message: failed, kind: NexBannerKind.failed);
      }
    } finally {
      if (mounted) setState(() => _pinning.remove(habit.id));
    }
  }

  Future<void> _sort() async {
    final result = await showHabitSortSheet(context, widget.store, _prefs);
    if (result != null && mounted) {
      setState(() => _prefs = _prefs.copyWith(sort: result));
    }
  }

  Future<void> _arrange() async {
    final now = DateTime.now();
    final active = _habits.where((h) => !h.archived).toList();
    final standings = {
      for (final row in _rowsOf(active, now)) row.habit.id: row.standing,
    };
    final ordered = sortHabits(active, _prefs, standings: standings);
    final result = await showHabitArrangeSheet(
      context,
      widget.store,
      habits: ordered,
      prefs: _prefs,
    );
    if (result != null && mounted) {
      setState(
        () => _prefs = _prefs.copyWith(sort: HabitSort.manual, order: result),
      );
    }
  }

  Future<void> _openExport() => showHabitExportSheet(
    context,
    habits: _habits,
    checks: _checks,
    notes: _notes,
    badges: _badges,
    firstDay: _firstDay,
  );

  void _clearFilters() {
    _search.clear();
    setState(() {
      _query = '';
      _selectedTags.clear();
      _pinnedOnly = false;
    });
  }

  void _toggleTag(String tag) {
    setState(() {
      if (!_selectedTags.remove(tag)) _selectedTags.add(tag);
    });
  }

  void _open(Habit habit) {
    // A receipt from Today belongs to Today; the habit's page has its own.
    nexHideBanner();
    unawaited(
      Navigator.push(
        context,
        NexPageRoute<void>(
          builder: (_) =>
              HabitDetailScreen(store: widget.store, habitId: habit.id),
        ),
      ),
    );
  }

  void _openArchive() => unawaited(
    Navigator.push(
      context,
      NexPageRoute<void>(builder: (_) => ArchiveScreen(store: widget.store)),
    ),
  );

  void _openWeekSettings() =>
      unawaited(showWeekSettings(context, widget.store, _firstDay));

  @override
  Widget build(BuildContext context) {
    final strings = habitsStrings;
    final active = _habits.where((h) => !h.archived).toList();
    final archivedCount = _habits.length - active.length;
    final now = DateTime.now();
    final allRows = _rowsOf(active, now);
    final standings = {for (final row in allRows) row.habit.id: row.standing};
    final orderedAll = sortHabits(active, _prefs, standings: standings);
    final rowById = {for (final row in allRows) row.habit.id: row};
    final filterActive =
        _query.trim().isNotEmpty || _selectedTags.isNotEmpty || _pinnedOnly;
    final filteredHabits = filterHabits(
      orderedAll,
      query: _query,
      tags: _selectedTags,
      pinnedOnly: _pinnedOnly,
    );
    final visibleRows = [
      for (final habit in filteredHabits) ?rowById[habit.id],
    ];
    final todayKey = dateKeyOf(now);

    bool dueNow(HabitStanding s, Habit h) =>
        s.dueToday && !(h.weekly && s.weekCount >= h.target);

    ({
      List<HabitRow> paused,
      List<HabitRow> todo,
      List<HabitRow> done,
      List<HabitRow> resting,
    })
    sectionsOf(List<HabitRow> rows) {
      final paused = [
        for (final row in rows)
          if (row.habit.pauseOn(now) != null) row,
      ];
      final todo = [
        for (final row in rows)
          if (row.habit.pauseOn(now) == null &&
              !row.standing.todayDone &&
              dueNow(row.standing, row.habit))
            row,
      ];
      final done = [
        for (final row in rows)
          if (row.habit.pauseOn(now) == null && row.standing.todayDone) row,
      ];
      final resting = [
        for (final row in rows)
          if (row.habit.pauseOn(now) == null &&
              !row.standing.todayDone &&
              !dueNow(row.standing, row.habit))
            row,
      ];
      return (paused: paused, todo: todo, done: done, resting: resting);
    }

    final orderedRows = [for (final habit in orderedAll) ?rowById[habit.id]];
    final allSections = sectionsOf(orderedRows);
    final sections = sectionsOf(visibleRows);
    final heroToday = [...allSections.todo, ...allSections.done];
    final best = allRows.isEmpty
        ? null
        : (allRows.toList()..sort(
                (a, b) => b.standing.streak.compareTo(a.standing.streak),
              ))
              .first;

    Widget tile(HabitRow row) => HabitTile(
      key: ValueKey('habit-tile-${row.habit.id}'),
      habit: row.habit,
      standing: row.standing,
      logged: row.logged,
      firstDay: _firstDay,
      busy: _writing.contains(row.habit.id),
      hasTodayNote: hasHabitDayNote(_notes, row.habit.id, todayKey),
      onMark: () => unawaited(_mark(row.habit, row.standing)),
      onAmount: () => unawaited(_amount(row.habit, row.standing)),
      onOpen: () => _open(row.habit),
    );

    final filterBar = HabitFilterBar(
      controller: _search,
      onQueryChanged: (value) => setState(() => _query = value),
      tags: habitTagCatalog(orderedAll),
      selectedTags: _selectedTags,
      onToggleTag: _toggleTag,
      pinnedOnly: _pinnedOnly,
      onTogglePinned: () => setState(() => _pinnedOnly = !_pinnedOnly),
      onSort: () => unawaited(_sort()),
      onClear: _clearFilters,
      filterActive: filterActive,
    );

    Widget todayView() {
      if (_habits.isEmpty) {
        return ScrollSafeEmpty(
          child: NexEmptyState(
            icon: Icons.event_repeat_outlined,
            message: strings(context, 'empty'),
            action: FilledButton.icon(
              key: const ValueKey('habits-new'),
              onPressed: () => unawaited(_newHabit()),
              icon: const Icon(Icons.add),
              label: Text(strings(context, 'newHabit')),
            ),
          ),
        );
      }
      if (active.isEmpty) {
        return ScrollSafeEmpty(
          child: NexEmptyState(
            icon: Icons.archive_outlined,
            message: strings(context, 'allArchived'),
            action: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                FilledButton.icon(
                  onPressed: () => unawaited(_newHabit()),
                  icon: const Icon(Icons.add),
                  label: Text(strings(context, 'newHabit')),
                ),
                const SizedBox(height: NexSpacing.sm),
                TextButton.icon(
                  key: const ValueKey('habits-open-archived'),
                  onPressed: _openArchive,
                  icon: const Icon(Icons.archive_outlined),
                  label: Text(strings(context, 'openArchived')),
                ),
              ],
            ),
          ),
        );
      }
      return NexScrollFrame(
        child: ListView(
          padding: EdgeInsetsDirectional.fromSTEB(
            NexSpacing.md,
            NexSpacing.sm,
            NexSpacing.md,
            NexSpacing.xl * 3 + nexBottomInset(context),
          ),
          children: [
            HabitsDayCard(
              key: const ValueKey('habits-hero'),
              now: now,
              pieces: [
                for (final row in heroToday)
                  (
                    color: Color.lerp(
                      habitHueOf(row.habit).base,
                      Colors.white,
                      0.25,
                    )!,
                    progress: row.habit.counted
                        ? row.standing.todayAmount / row.habit.goal
                        : row.standing.todayDone
                        ? 1.0
                        : 0.0,
                  ),
              ],
              done: allSections.done.length,
              due: heroToday.length,
              resting: allSections.resting.length + allSections.paused.length,
              best: best,
            ),
            if (_returnFlow.pending case final back?) ...[
              const SizedBox(height: NexSpacing.md),
              HabitReturnSection(
                store: widget.store,
                info: back,
                onRestDone: () => setState(_returnFlow.clear),
                onFresh: () =>
                    setState(() => _returnFlow.startFresh(DateTime.now())),
              ),
            ],
            if (_newBadges.isNotEmpty) ...[
              const SizedBox(height: NexSpacing.md),
              HabitNewBadgeCard(
                badges: _newBadges,
                onDismiss: () => setState(() => _newBadges = const []),
              ),
            ],
            if (_showCelebration) ...[
              const SizedBox(height: NexSpacing.md),
              HabitCelebrationCard(
                onDismiss: () => setState(() => _showCelebration = false),
              ),
            ],
            const SizedBox(height: NexSpacing.md),
            if (active.length >= 2 || filterActive) ...[
              filterBar,
              const SizedBox(height: NexSpacing.sm),
            ],
            if (filterActive && visibleRows.isEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: NexSpacing.xl),
                child: Column(
                  children: [
                    Icon(
                      Icons.search_off_rounded,
                      size: 36,
                      color: Theme.of(context).colorScheme.outline,
                    ),
                    const SizedBox(height: NexSpacing.sm),
                    Text(
                      strings(context, 'filterEmpty'),
                      textAlign: TextAlign.center,
                      style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                        color: Theme.of(context).colorScheme.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(height: NexSpacing.xs),
                    TextButton(
                      key: const ValueKey('habits-filter-empty-clear'),
                      onPressed: _clearFilters,
                      child: Text(strings(context, 'filterClear')),
                    ),
                  ],
                ),
              ),
            if (sections.todo.isNotEmpty) ...[
              NexShelfHeading(
                icon: Icons.radio_button_unchecked_rounded,
                title: strings(context, 'toDo'),
                note: strings(context, 'todaySummary', {
                  'done': allSections.done.length,
                  'total': heroToday.length,
                }),
              ),
              const SizedBox(height: NexSpacing.sm),
              for (final row in sections.todo) tile(row),
            ],
            if (sections.paused.isNotEmpty) ...[
              const SizedBox(height: NexSpacing.sm),
              NexShelfHeading(
                icon: Icons.pause_circle_outline_rounded,
                title: strings(context, 'pauseTitle'),
              ),
              const SizedBox(height: NexSpacing.sm),
              for (final row in sections.paused) tile(row),
            ],
            if (sections.done.isNotEmpty) ...[
              const SizedBox(height: NexSpacing.sm),
              if (filterActive)
                NexShelfHeading(
                  icon: Icons.check_circle_rounded,
                  title: strings(context, 'doneToday'),
                )
              else
                HabitSectionToggle(
                  key: const ValueKey('habits-done-toggle'),
                  icon: Icons.check_circle_rounded,
                  title: strings(context, 'doneToday'),
                  count: sections.done.length,
                  open: _showDone,
                  onTap: () => setState(() => _showDone = !_showDone),
                ),
              if (filterActive || _showDone)
                for (final row in sections.done) tile(row),
            ],
            if (sections.resting.isNotEmpty) ...[
              const SizedBox(height: NexSpacing.sm),
              if (filterActive)
                NexShelfHeading(
                  icon: Icons.bedtime_outlined,
                  title: strings(context, 'notToday'),
                )
              else
                HabitSectionToggle(
                  key: const ValueKey('habits-resting-toggle'),
                  icon: Icons.bedtime_outlined,
                  title: strings(context, 'notToday'),
                  count: sections.resting.length,
                  open: _showResting,
                  onTap: () => setState(() => _showResting = !_showResting),
                ),
              if (filterActive || _showResting)
                for (final row in sections.resting) tile(row),
            ],
          ],
        ),
      );
    }

    final Widget tabBody = switch (_tab) {
      HabitTab.today => todayView(),
      HabitTab.insights => HabitInsightsTab(
        habits: _habits,
        checks: _checks,
        badges: _badges,
        firstDay: _firstDay,
      ),
      HabitTab.manage => HabitManageTab(
        habits: filteredHabits,
        activeCount: active.length,
        archivedCount: archivedCount,
        firstDay: _firstDay,
        header: HabitFilterBar(
          controller: _search,
          onQueryChanged: (value) => setState(() => _query = value),
          tags: habitTagCatalog(orderedAll),
          selectedTags: _selectedTags,
          onToggleTag: _toggleTag,
          pinnedOnly: _pinnedOnly,
          onTogglePinned: () => setState(() => _pinnedOnly = !_pinnedOnly),
          onSort: () => unawaited(_sort()),
          onClear: _clearFilters,
          filterActive: filterActive,
          alwaysShowChips: true,
        ),
        filterActive: filterActive,
        pinning: _pinning,
        onOpen: (habit) {
          if (mounted) _open(habit);
        },
        onEdit: (habit) => unawaited(_edit(habit)),
        onTogglePin: (habit) => unawaited(_togglePin(habit)),
        onArrange: () => unawaited(_arrange()),
        onOpenWeekSettings: _openWeekSettings,
        onOpenArchive: _openArchive,
        onExport: () => unawaited(_openExport()),
      ),
    };

    return Scaffold(
      appBar: NexAppBar(
        title: Text(strings(context, 'title')),
        actions: [
          IconButton(
            key: const ValueKey('habits-week-settings'),
            tooltip: strings(context, 'weekStart'),
            icon: const Icon(Icons.tune_outlined),
            onPressed: _openWeekSettings,
          ),
          IconButton(
            key: const ValueKey('habits-archive'),
            tooltip: strings(context, 'archived'),
            icon: const Icon(Icons.archive_outlined),
            onPressed: _openArchive,
          ),
        ],
      ),
      // One primary action per page: with nothing yet, it is the button in
      // the empty state, not a second one floating beside it.
      floatingActionButton: _habits.isEmpty
          ? null
          : FloatingActionButton.extended(
              // No hero: a page's button never flies into another's (2.8.2).
              heroTag: null,
              key: const ValueKey('habits-new'),
              onPressed: () => unawaited(_newHabit()),
              icon: const Icon(Icons.add),
              label: Text(strings(context, 'newHabit')),
            ),
      body: recordsBody(
        Column(
          children: [
            Padding(
              padding: const EdgeInsetsDirectional.fromSTEB(
                NexSpacing.md,
                NexSpacing.xs,
                NexSpacing.md,
                NexSpacing.xs,
              ),
              child: HabitTabBar(
                tab: _tab,
                onChanged: (tab) => setState(() => _tab = tab),
              ),
            ),
            Expanded(child: tabBody),
          ],
        ),
        () => unawaited(_load()),
      ),
    );
  }
}
