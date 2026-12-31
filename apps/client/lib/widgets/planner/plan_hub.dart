import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/gestures.dart' show DragStartBehavior;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:intl/intl.dart' show DateFormat;
import 'package:nex_core/nex_core.dart';
import 'package:nex_ui/nex_ui.dart';
import 'package:nex_data/nex_data.dart'
    show PlanEdit, ArrivalEdit, RecurringEdit, ReminderEdit;

import '../../l10n/app_localizations.dart';
import '../../modules/module_hero.dart';
import '../../modules/module_registry.dart';
import '../../modules/module_segments.dart';
import '../../modules/nex_stored_module.dart';
import '../../platform/display_date.dart';
import '../../platform/module_notification_route.dart';
import '../../platform/nex_services.dart';
import '../../platform/plan_widget_snapshot.dart';
import '../../platform/reminders.dart';
import '../../screens/scheduled_screen.dart';
import '../commitments_sheet.dart';
import '../due_label.dart';
import '../module_peek.dart';
import '../nex_banner.dart';
import '../nex_shelf.dart';
import '../plan_calendar_model.dart';
import '../plan_calendar_sheets.dart';
import 'planner_action_sheets.dart';
import 'planner_entry_style.dart';
import 'planner_logic.dart';
import 'planner_module_loader.dart';
import 'planner_month_sheet.dart';
import 'planner_quick_add_sheet.dart';
import 'planner_timeline_view.dart';

part 'planner_actions.dart';
part 'planner_header_widgets.dart';
part 'planner_week_ribbon.dart';
part 'planner_day_widgets.dart';

enum _HubMenuAction { recurring, scheduled, dailyNudge }

/// Nex's Hybrid Planner: a quiet compass calendar over a day-first Flow agenda
/// and a one-tap Timeline view, connected to core Nex and every active module
/// implementing `duesBetween()`.
class PlanHub extends StatefulWidget {
  const PlanHub({
    super.key,
    required this.services,
    this.initialPlanEntryId,
    this.clock,
    this.diagnosticReadOnly = false,
  });

  final NexServices services;
  final String? initialPlanEntryId;
  final DateTime Function()? clock;
  final bool diagnosticReadOnly;

  @override
  State<PlanHub> createState() => _PlanHubState();
}

class _PlanHubState extends State<PlanHub> with WidgetsBindingObserver {
  DateTime get _now => widget.clock?.call() ?? DateTime.now();
  DateTime get _today => DateUtils.dateOnly(_now);

  late DateTime _selected = _today;
  // Today starts in the middle of the seven-day window. A ribbon swipe
  // shifts both the window and selected date by one calendar day.
  DateTime? _ribbonAnchor;
  late bool _ribbonSolar;
  final ScrollController _agendaScroll = ScrollController();
  bool _timelineMode = false;
  String? _filterKey; // null, 'kind:<name>', or 'mod:<id>'
  bool _allDayExpanded = true;
  bool _allDayTouched = false;
  bool _tomorrowOpen = false;
  bool _working = false;

  List<NexCommitment> _commitments = const [];
  List<ScheduledNote> _scheduledNotes = const [];
  List<Note> _notes = const [];
  bool _loadedOnce = false;
  bool _notesFailed = false;
  bool _handledInitialEntry = false;
  (DateTime, DateTime, int)? _requestedNotesRange;
  int _dataRevision = 0;
  int _coreLoadGen = 0;
  // Only a completed read of the latest generation can seed the month.
  int _resolvedCoreGen = -1;
  int _rangeLoadGen = 0;
  Object? _byDayCacheKey;
  Map<DateTime, List<PlanAgendaEntry>>? _byDayCache;

  Timer? _minuteTick;
  StreamSubscription<void>? _planChanges;

  bool get _solar => widget.services.solarCalendar;
  bool get _showSecondary => widget.services.preferences.showSecondaryCalendar;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _ribbonSolar = _solar;
    _attachServices(widget.services);
    _startClock();
    unawaited(_reloadCore());
  }

  @override
  void didUpdateWidget(covariant PlanHub oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.services != widget.services) {
      _detachServices(oldWidget.services);
      _attachServices(widget.services);
      _ribbonAnchor = null;
      _ribbonSolar = _solar;
      _requestedNotesRange = null;
      _loadedOnce = false;
      unawaited(_reloadCore());
    }
    if (oldWidget.clock != widget.clock) {
      _startClock();
    }
  }

  void _attachServices(NexServices services) {
    services.preferences.addListener(_onPrefsChanged);
    _planChanges = services.planChanges.listen((_) => unawaited(_reloadCore()));
  }

  void _detachServices(NexServices services) {
    unawaited(_planChanges?.cancel());
    services.preferences.removeListener(_onPrefsChanged);
  }

  void _startClock() {
    _minuteTick?.cancel();
    if (widget.clock != null) return;
    _minuteTick = Timer.periodic(const Duration(minutes: 1), (_) {
      if (mounted) setState(() {});
    });
  }

  void _onPrefsChanged() {
    if (!mounted) return;
    final solar = _solar;
    final calendarChanged = solar != _ribbonSolar;
    setState(() {
      if (calendarChanged) {
        _ribbonAnchor = null;
        _ribbonSolar = solar;
      }
    });
    if (calendarChanged) unawaited(_ensureNotesForSelected());
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _startClock();
      unawaited(_reloadCore());
    } else {
      _minuteTick?.cancel();
    }
  }

  @override
  void dispose() {
    _minuteTick?.cancel();
    _agendaScroll.dispose();
    _detachServices(widget.services);
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  void _setHubState(VoidCallback update) => setState(update);

  DateTime _weekStart(DateTime day) {
    final first = _solar ? DateTime.saturday : DateTime.monday;
    final back = (day.weekday - first) % 7;
    return DateTime(day.year, day.month, day.day - back);
  }

  DateTime get _ribbonStart => _ribbonAnchor ?? _offsetDay(_selected, -3);

  DateTime _offsetDay(DateTime day, int offset) =>
      DateTime(day.year, day.month, day.day + offset);

  /// Window spanning overdue lookback (60 days) and upcoming horizon so the
  /// week ribbon, overdue review, and tomorrow peek share one fast read.
  (DateTime, DateTime) _dataWindow() {
    final today = _today;
    // Include the neighbours revealed during a swipe, and round outward to
    // real weeks to avoid reloading modules on every one-day step outside the
    // ordinary horizon.
    final weekStart = _weekStart(_offsetDay(_ribbonStart, -1));
    final weekEnd = _offsetDay(_weekStart(_offsetDay(_ribbonStart, 7)), 7);
    final overdueStart = DateTime(today.year, today.month, today.day - 60);
    final horizonEnd = DateTime(today.year, today.month, today.day + 35);
    final from = weekStart.isBefore(overdueStart) ? weekStart : overdueStart;
    final to = weekEnd.isAfter(horizonEnd) ? weekEnd : horizonEnd;
    return (from, to);
  }

  Future<void> _reloadCore() async {
    final gen = ++_coreLoadGen;
    if (_loadedOnce) setState(() {});
    _rangeLoadGen++; // Invalidate older partial range loads.
    final services = widget.services;
    final (from, to) = _dataWindow();
    try {
      if (!widget.diagnosticReadOnly) await services.releaseDueNotes();
      final (commitments, scheduled, notes) = await (
        services.commitments(),
        services.scheduledNotes(),
        services.planNotes(from, DateTime(to.year, to.month, to.day + 1)),
      ).wait;
      if (!mounted || gen != _coreLoadGen) return;
      setState(() {
        _resolvedCoreGen = gen;
        _commitments = commitments;
        _scheduledNotes = scheduled;
        _notes = notes;
        _loadedOnce = true;
        _notesFailed = false;
        _requestedNotesRange = (from, to, ++_dataRevision);
      });
      if (!_handledInitialEntry) {
        _handledInitialEntry = true;
        unawaited(_openInitialPlanEntry());
      }
    } catch (_) {
      if (!mounted || gen != _coreLoadGen) return;
      setState(() {
        _loadedOnce = true;
        _notesFailed = true;
      });
    }
  }

  Future<void> _ensureNotesForSelected() async {
    final (from, to) = _dataWindow();
    final prev = _requestedNotesRange;
    if (prev != null && !from.isBefore(prev.$1) && !to.isAfter(prev.$2)) return;
    final coreGen = _coreLoadGen;
    final rangeGen = ++_rangeLoadGen;
    final services = widget.services;
    try {
      final notes = await services.planNotes(
        from,
        DateTime(to.year, to.month, to.day + 1),
      );
      if (!mounted || coreGen != _coreLoadGen || rangeGen != _rangeLoadGen) {
        return;
      }
      setState(() {
        _notes = notes;
        _notesFailed = false;
        _requestedNotesRange = (from, to, ++_dataRevision);
      });
    } catch (_) {
      if (mounted && coreGen == _coreLoadGen && rangeGen == _rangeLoadGen) {
        setState(() => _notesFailed = true);
      }
    }
  }

  Map<DateTime, List<PlanAgendaEntry>> _buildByDay(
    List<PlanModuleDue> moduleDues, {
    required DateTime from,
    required DateTime to,
  }) {
    final prefs = widget.services.preferences;
    final now = _now;
    final nowMinute =
        (now.year * 100000000) +
        (now.month * 1000000) +
        (now.day * 10000) +
        (now.hour * 100) +
        now.minute;
    final key = (
      from,
      to,
      _dataRevision,
      identityHashCode(moduleDues),
      moduleDues.length,
      prefs.dailyNudge,
      prefs.dailyNudgeMinutes,
      prefs.dailyNudgeMemories,
      nowMinute,
    );
    if (_byDayCacheKey == key && _byDayCache != null) return _byDayCache!;
    final Map<DateTime, List<PlanAgendaEntry>> built;
    if (_commitments.isEmpty &&
        _scheduledNotes.isEmpty &&
        _notes.isEmpty &&
        moduleDues.isEmpty &&
        !prefs.dailyNudge) {
      built = const <DateTime, List<PlanAgendaEntry>>{};
    } else {
      built = buildPlanCalendarEntries(
        PlanCalendarData(
          commitments: _commitments,
          moduleDues: moduleDues,
          scheduledNotes: _scheduledNotes,
          reminderNotes: _notes,
          archiveReturns: _notes,
          dailyNudgeEnabled: prefs.dailyNudge,
          dailyNudgeMinutes: prefs.dailyNudgeMinutes,
          dailyNudgeMemories: prefs.dailyNudgeMemories,
        ),
        from: from,
        to: to,
        now: now,
      );
    }
    _byDayCacheKey = key;
    return _byDayCache = built;
  }

  void _selectDay(
    DateTime day, {
    DateTime? ribbonStart,
    bool ensureNotes = true,
  }) {
    final next = DateUtils.dateOnly(day);
    final currentStart = _ribbonStart;
    final nextStart =
        ribbonStart ??
        (next.isBefore(currentStart) ||
                next.isAfter(_offsetDay(currentStart, 6))
            ? _offsetDay(next, -3)
            : currentStart);
    if (next == _selected && nextStart == currentStart) return;
    setState(() {
      _ribbonAnchor = nextStart;
      if (next != _selected) {
        _selected = next;
        _filterKey = null;
        _tomorrowOpen = false;
        _allDayTouched = false;
      }
    });
    if (ensureNotes) unawaited(_ensureNotesForSelected());
  }

  void _stepDay(int direction) => _selectDay(
    _offsetDay(_selected, direction),
    ribbonStart: _offsetDay(_ribbonStart, direction),
  );

  void _jumpToday() {
    _selectDay(_today, ribbonStart: _offsetDay(_today, -3));
    // The fixed bottom calendar remains reachable when the agenda scrolls.
    // Jump to the current day's summary even when today was already selected.
    if (_agendaScroll.hasClients) {
      _agendaScroll.jumpTo(_agendaScroll.position.minScrollExtent);
    }
  }

  String _entryFilterKey(PlanAgendaEntry entry) {
    if (entry.moduleDue case final due?) return 'mod:${due.moduleId}';
    return 'kind:${entry.kind.name}';
  }

  @override
  Widget build(BuildContext context) {
    final (from, to) = _dataWindow();
    return PlanModuleDuesLoader(
      services: widget.services,
      from: from,
      to: to,
      clock: widget.clock,
      builder:
          (context, moduleDues, moduleErrors, modulesLoading, retryModules) {
            final range = _requestedNotesRange;
            final byDay = _buildByDay(moduleDues, from: from, to: to);
            return _buildScaffold(
              context,
              moduleDues: moduleDues,
              moduleErrors: moduleErrors,
              loading:
                  modulesLoading ||
                  (!_notesFailed &&
                      (_resolvedCoreGen != _coreLoadGen ||
                          range == null ||
                          _selected.isBefore(range.$1) ||
                          _selected.isAfter(range.$2))),
              retryModules: retryModules,
              byDay: byDay,
            );
          },
    );
  }

  Widget _buildScaffold(
    BuildContext context, {
    required List<PlanModuleDue> moduleDues,
    required bool moduleErrors,
    required bool loading,
    required VoidCallback retryModules,
    required Map<DateTime, List<PlanAgendaEntry>> byDay,
  }) {
    final l10n = AppLocalizations.of(context);
    final persian = l10n.localeName.startsWith('fa');
    final weekStart = _ribbonStart;
    final monthChipTitle = _monthChipTitle(context, _selected, persian);
    final monthAlt = _showSecondary
        ? planSecondaryMonthLabel(
            weekStart,
            DateTime(weekStart.year, weekStart.month, weekStart.day + 6),
            primarySolar: _solar,
            persian: persian,
          )
        : null;

    final selectedAll = byDay[_selected] ?? const <PlanAgendaEntry>[];
    final availableFilterKeys = {
      for (final e in selectedAll)
        if (!e.isOptional) _entryFilterKey(e),
    };
    final activeFilter =
        _filterKey != null && availableFilterKeys.contains(_filterKey)
        ? _filterKey
        : null;
    final selectedFiltered = [
      for (final e in selectedAll)
        if (!e.isOptional &&
            (activeFilter == null || _entryFilterKey(e) == activeFilter))
          e,
    ];
    final load = planDayLoad(selectedAll);
    final notBefore = DateUtils.isSameDay(_selected, _today)
        ? _now.add(const Duration(minutes: 15))
        : null;
    final conflicts = planDetectConflicts(
      selectedAll,
      day: _selected,
      notBefore: notBefore,
    );
    final overdue = planCollectOverdue(byDay, _now);
    final tomorrow = DateTime(
      _selected.year,
      _selected.month,
      _selected.day + 1,
    );
    final tomorrowEntries = [
      for (final e in byDay[tomorrow] ?? const <PlanAgendaEntry>[])
        if (!e.isOptional && !e.isAdvanceAlert) e,
    ];

    return Scaffold(
      appBar: NexAppBar(
        title: Text(l10n.planTitle),
        actions: [
          NexPopupMenuButton<_HubMenuAction>(
            tooltip: l10n.moreActions,
            onSelected: (action) => unawaited(_openMenuAction(action)),
            itemBuilder: (context) => [
              nexMenuItem(
                value: _HubMenuAction.recurring,
                icon: Icons.event_repeat_outlined,
                label: l10n.plannerManageRecurring,
              ),
              nexMenuItem(
                value: _HubMenuAction.scheduled,
                icon: Icons.schedule_send_outlined,
                label: l10n.plannerManageScheduled,
              ),
              nexMenuItem(
                value: _HubMenuAction.dailyNudge,
                icon: Icons.wb_twilight_outlined,
                label: l10n.nudgeTitle,
              ),
            ],
          ),
        ],
      ),
      bottomNavigationBar: _calendarDock(
        context,
        l10n: l10n,
        byDay: byDay,
        persian: persian,
        monthTitle: monthChipTitle,
        monthSubtitle: monthAlt,
        onOpenMonth: () => unawaited(_openMonthSheet(moduleDues, byDay)),
        onAdd: () => unawaited(_openQuickAdd()),
      ),
      body: NexScrollFrame(
        child: CustomScrollView(
          controller: _agendaScroll,
          slivers: [
            SliverPadding(
              padding: const EdgeInsetsDirectional.fromSTEB(
                NexSpacing.md,
                NexSpacing.xs,
                NexSpacing.md,
                NexSpacing.sm,
              ),
              sliver: SliverList.list(
                children: [
                  _compactPulseRow(
                    context,
                    complete: !loading && !moduleErrors && !_notesFailed,
                    l10n: l10n,
                    load: load,
                    selectedAll: selectedAll,
                    persian: persian,
                  ),
                  if (overdue.totalCount > 0 ||
                      conflicts.isNotEmpty ||
                      moduleErrors ||
                      _notesFailed) ...[
                    const SizedBox(height: NexSpacing.sm),
                    _alertStrip(
                      context,
                      l10n: l10n,
                      overdue: overdue,
                      conflicts: conflicts,
                      moduleErrors: moduleErrors,
                      retryModules: retryModules,
                      byDay: byDay,
                    ),
                  ],
                  if (availableFilterKeys.length >= 2) ...[
                    const SizedBox(height: NexSpacing.sm),
                    _filterRow(context, l10n, selectedAll, activeFilter),
                  ],
                  const SizedBox(height: NexSpacing.sm),
                  if (!_loadedOnce)
                    Padding(
                      padding: const EdgeInsets.symmetric(
                        vertical: NexSpacing.xl,
                      ),
                      child: Center(
                        child: CircularProgressIndicator(
                          value: MediaQuery.disableAnimationsOf(context)
                              ? 0.5
                              : null,
                        ),
                      ),
                    )
                  else
                    NexSegmentSwap(
                      selection: _timelineMode,
                      child: _buildDayBody(
                        context,
                        l10n: l10n,
                        selectedAll: selectedAll,
                        selectedFiltered: selectedFiltered,
                        loading: loading,
                        incomplete: moduleErrors || _notesFailed,
                        conflicts: conflicts,
                      ),
                    ),
                  if (tomorrowEntries.isNotEmpty) ...[
                    const SizedBox(height: NexSpacing.md),
                    _tomorrowPeek(context, l10n, tomorrowEntries),
                  ],
                  const SizedBox(height: NexSpacing.sm),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
