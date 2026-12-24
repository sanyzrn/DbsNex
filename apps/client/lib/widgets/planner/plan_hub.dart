import 'dart:async';

import 'package:flutter/material.dart';
import 'package:intl/intl.dart' show DateFormat;
import 'package:nex_core/nex_core.dart';
import 'package:nex_ui/nex_ui.dart';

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
import '../feature_label.dart';
import '../module_peek.dart';
import '../nex_banner.dart';
import '../nex_shelf.dart';
import '../plan_calendar_model.dart';
import '../plan_calendar_sheets.dart';
import 'planner_logic.dart';
import 'planner_module_loader.dart';
import 'planner_sheets.dart';
import 'planner_timeline_view.dart';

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
  });

  final NexServices services;
  final String? initialPlanEntryId;
  final DateTime Function()? clock;

  @override
  State<PlanHub> createState() => _PlanHubState();
}

class _PlanHubState extends State<PlanHub> with WidgetsBindingObserver {
  DateTime get _now => widget.clock?.call() ?? DateTime.now();
  DateTime get _today => DateUtils.dateOnly(_now);

  late DateTime _selected = _today;
  bool _timelineMode = false;
  String? _filterKey; // 'all' (null), 'kind:<name>', or 'mod:<id>'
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

  Timer? _minuteTick;
  StreamSubscription<void>? _planChanges;

  bool get _solar => widget.services.solarCalendar;
  bool get _showSecondary => widget.services.preferences.showSecondaryCalendar;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    widget.services.preferences.addListener(_onPrefsChanged);
    _planChanges = widget.services.planChanges.listen(
      (_) => unawaited(_reloadCore()),
    );
    _startClock();
    unawaited(_reloadCore());
  }

  void _startClock() {
    _minuteTick?.cancel();
    if (widget.clock != null) return;
    _minuteTick = Timer.periodic(const Duration(minutes: 1), (_) {
      if (mounted) setState(() {});
    });
  }

  void _onPrefsChanged() {
    if (mounted) setState(() {});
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
    unawaited(_planChanges?.cancel());
    widget.services.preferences.removeListener(_onPrefsChanged);
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  DateTime _weekStart(DateTime day) {
    final first = _solar ? DateTime.saturday : DateTime.monday;
    final back = (day.weekday - first) % 7;
    return DateTime(day.year, day.month, day.day - back);
  }

  /// Window spanning overdue lookback (60 days) and upcoming horizon so the
  /// week ribbon, overdue review, and tomorrow peek all share one fast read.
  (DateTime, DateTime) _dataWindow() {
    final today = _today;
    final weekStart = _weekStart(_selected);
    final weekEnd = DateTime(
      weekStart.year,
      weekStart.month,
      weekStart.day + 7,
    );
    final overdueStart = DateTime(today.year, today.month, today.day - 60);
    final horizonEnd = DateTime(today.year, today.month, today.day + 35);
    final from = weekStart.isBefore(overdueStart) ? weekStart : overdueStart;
    final to = weekEnd.isAfter(horizonEnd) ? weekEnd : horizonEnd;
    return (from, to);
  }

  Future<void> _reloadCore() async {
    final services = widget.services;
    try {
      await services.releaseDueNotes();
      final (from, to) = _dataWindow();
      final (commitments, scheduled, notes) = await (
        services.commitments(),
        services.scheduledNotes(),
        services.planNotes(from, DateTime(to.year, to.month, to.day + 1)),
      ).wait;
      if (!mounted) return;
      setState(() {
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
      if (!mounted) return;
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
    try {
      final notes = await widget.services.planNotes(
        from,
        DateTime(to.year, to.month, to.day + 1),
      );
      if (!mounted) return;
      setState(() {
        _notes = notes;
        _notesFailed = false;
        _requestedNotesRange = (from, to, _dataRevision);
      });
    } catch (_) {
      if (mounted) setState(() => _notesFailed = true);
    }
  }

  Future<void> _openInitialPlanEntry() async {
    final id = widget.initialPlanEntryId;
    if (!mounted || id == null) return;
    final prefs = widget.services.preferences;
    if (prefs.appLockEnabled && prefs.appLockClosed) return;
    final now = _now;
    final day = PlanWidgetSnapshot.day(now);
    final data = await PlanWidgetSnapshot.load(
      widget.services,
      from: day,
      until: PlanWidgetSnapshot.day(day, 1),
    );
    if (!mounted || ModalRoute.of(context)?.isCurrent != true) return;
    final entries = buildPlanCalendarEntries(
      data,
      from: day,
      to: day,
      now: now,
    );
    final entry = entries[day]?.where((e) => e.id == id).firstOrNull;
    if (entry != null) await _openEntry(entry);
  }

  Map<DateTime, List<PlanAgendaEntry>> _buildByDay(
    List<PlanModuleDue> moduleDues, {
    required DateTime from,
    required DateTime to,
  }) => buildPlanCalendarEntries(
    PlanCalendarData(
      commitments: _commitments,
      moduleDues: moduleDues,
      scheduledNotes: _scheduledNotes,
      reminderNotes: _notes,
      archiveReturns: _notes,
      dailyNudgeEnabled: widget.services.preferences.dailyNudge,
      dailyNudgeMinutes: widget.services.preferences.dailyNudgeMinutes,
      dailyNudgeMemories: widget.services.preferences.dailyNudgeMemories,
    ),
    from: from,
    to: to,
    now: _now,
  );

  void _selectDay(DateTime day) {
    final next = DateUtils.dateOnly(day);
    if (next == _selected) return;
    setState(() {
      _selected = next;
      _filterKey = null;
      _allDayTouched = false;
    });
    unawaited(_ensureNotesForSelected());
  }

  void _stepWeek(int direction) {
    _selectDay(
      DateTime(_selected.year, _selected.month, _selected.day + 7 * direction),
    );
  }

  String _entryFilterKey(PlanAgendaEntry entry) {
    if (entry.moduleDue case final due?) return 'mod:${due.moduleId}';
    return 'kind:${entry.kind.name}';
  }

  Future<void> _openMenuAction(_HubMenuAction action) async {
    switch (action) {
      case _HubMenuAction.recurring:
        await RecurringScreen.show(context, services: widget.services);
      case _HubMenuAction.scheduled:
        await Navigator.of(context).push<void>(
          NexPageRoute<void>(
            builder: (_) => ScheduledScreen(services: widget.services),
          ),
        );
      case _HubMenuAction.dailyNudge:
        await nexShowDailyNudgeSheet(
          context,
          services: widget.services,
          preferences: widget.services.preferences,
        );
    }
    if (mounted) await _reloadCore();
  }

  Future<void> _openEntry(PlanAgendaEntry entry) async {
    switch (entry.kind) {
      case PlanEntryKind.recurring:
        final c = entry.commitment;
        if (c == null) return;
        final saved = await CommitmentEditor.show(
          context,
          existing: c,
          services: widget.services,
        );
        if (saved == true && mounted) await _reloadCore();
      case PlanEntryKind.scheduledNote:
        final s = entry.scheduledNote;
        if (s == null) return;
        final changed = await nexShowScheduledNoteSheet(
          context,
          services: widget.services,
          note: s,
        );
        if (changed && mounted) await _reloadCore();
      case PlanEntryKind.noteReminder:
      case PlanEntryKind.archiveReturn:
        final n = entry.note;
        if (n == null) return;
        await nexOpenPlanNote(context, services: widget.services, note: n);
        if (mounted) await _reloadCore();
      case PlanEntryKind.dailyNudge:
        await nexShowDailyNudgeSheet(
          context,
          services: widget.services,
          preferences: widget.services.preferences,
        );
      case PlanEntryKind.loanDue:
        break;
      case PlanEntryKind.moduleDue:
        final due = entry.moduleDue;
        if (due == null) return;
        await nexOpenModuleNotification(
          context,
          target: NexModuleTarget(
            due.moduleId,
            kind: due.recordKind,
            id: due.recordId,
          ),
          services: widget.services,
          preferences: widget.services.preferences,
        );
    }
  }

  Future<void> _openPrivateGroup(PlanPrivateGroup group) async {
    final mod = nexModulesById[group.moduleId];
    if (mod is NexStoredModule) {
      await nexShowModulePeek(
        context,
        module: mod,
        services: widget.services,
        preferences: widget.services.preferences,
      );
    }
  }

  Future<void> _openQuickAdd({TimeOfDay? presetTime}) async {
    final now = _now;
    final defaultTime =
        presetTime ??
        (DateUtils.isSameDay(_selected, now)
            ? TimeOfDay(hour: (now.hour + 1).clamp(8, 22), minute: 0)
            : const TimeOfDay(hour: 10, minute: 0));
    final result = await nexShowPlannerQuickAddSheet(
      context,
      initialDate: _selected,
      initialTime: defaultTime,
      solar: _solar,
      now: now,
    );
    if (result == null || !mounted || _working) return;
    _working = true;
    try {
      final services = widget.services;
      final when = result.when;
      switch (result.kind) {
        case PlannerQuickAddKind.reminder:
          final note = await services.captureText(result.title);
          if (note != null) {
            await services.setDueAt(
              note.id,
              when.toUtc(),
              repeat: result.repeat,
            );
          }
        case PlannerQuickAddKind.recurring:
          final id = 'plan-${DateTime.now().microsecondsSinceEpoch}';
          final stamp = DateTime.now();
          await services.saveCommitment(
            NexCommitment(
              id: id,
              title: result.title,
              cadence: result.repeat == NoteRepeat.weekly
                  ? NexCadence.weeks
                  : NexCadence.days,
              every: 1,
              dueAt: when,
              lead: Duration.zero,
              createdAt: stamp,
              updatedAt: stamp,
            ),
          );
        case PlannerQuickAddKind.scheduledNote:
          final note = await services.captureText(result.title);
          if (note != null) {
            await services.scheduleNote(note.id, when.toUtc());
          }
      }
      final day = DateUtils.dateOnly(when);
      if (mounted) {
        setState(() => _selected = day);
        nexShowBanner(
          context,
          message: AppLocalizations.of(context).plannerQuickAddSaved,
        );
      }
      await _reloadCore();
    } catch (_) {
      if (mounted) {
        nexShowBanner(
          context,
          message: AppLocalizations.of(context).captureFailed,
          kind: NexBannerKind.failed,
        );
      }
    } finally {
      _working = false;
    }
  }

  Future<void> _toggleDone(PlanAgendaEntry entry) async {
    if (_working) return;
    final services = widget.services;
    final l10n = AppLocalizations.of(context);
    final now = _now;

    if (entry.kind == PlanEntryKind.recurring &&
        entry.isNextOccurrence &&
        entry.commitment != null) {
      final before = entry.commitment!;
      if (!before.canComplete(now)) {
        nexShowBanner(
          context,
          message: nexLabel(
            context,
            'Done opens ${nexDueExact(context, before.completionOpensAt, solarCalendar: _solar)}',
            'ثبت انجام از ${nexDueExact(context, before.completionOpensAt, solarCalendar: _solar)} ممکن است',
          ),
        );
        return;
      }
      _working = true;
      try {
        final saved = await services.markCommitmentMet(before.id, at: now);
        await _reloadCore();
        if (!mounted || saved == null) return;
        nexShowBanner(
          context,
          message: nexLabel(
            context,
            'Recurring item updated',
            'تعهد به‌روز شد',
          ),
          actionLabel: l10n.undo,
          onAction: () => unawaited(_restoreCommitment(before, saved.rev)),
        );
      } finally {
        _working = false;
      }
      return;
    }

    if (entry.kind == PlanEntryKind.noteReminder && entry.note != null) {
      final note = entry.note!;
      _working = true;
      try {
        await services.worker.markReminderAcked(note.id, now.toUtc());
        if (note.dueRepeat == NoteRepeat.once) {
          await services.reminders.cancel(note.id);
        }
        if (note.dueClears) {
          await services.clearAnswered(note.id, done: true, note: note);
        }
        await services.refreshTimeline();
        await _reloadCore();
        if (!mounted) return;
        nexShowBanner(context, message: l10n.planReminderDone);
      } finally {
        _working = false;
      }
    }
  }

  Future<void> _restoreCommitment(NexCommitment before, int expectedRev) async {
    final latest = (await widget.services.commitments())
        .where((c) => c.id == before.id)
        .firstOrNull;
    if (latest == null || latest.rev != expectedRev) return;
    await widget.services.saveCommitment(
      NexCommitment(
        id: before.id,
        title: before.title,
        cadence: before.cadence,
        every: before.every,
        dueAt: before.dueAt,
        createdAt: before.createdAt,
        updatedAt: DateTime.now(),
        lead: before.lead,
        windowStart: before.windowStart,
        windowEnd: before.windowEnd,
        lastMetAt: before.lastMetAt,
        metToday: before.metToday,
        metTodayOn: before.metTodayOn,
        paused: before.paused,
        notify: before.notify,
        details: before.details,
        rev: latest.rev + 1,
      ),
    );
    await _reloadCore();
  }

  /// Applies a user-confirmed move for a single mutable core entry.
  Future<void> _applyMove(
    PlanAgendaEntry entry,
    DateTime target, {
    bool showBanner = true,
  }) async {
    final services = widget.services;
    final l10n = AppLocalizations.of(context);
    final persian = l10n.localeName.startsWith('fa');
    final previousAt = entry.at;

    switch (entry.kind) {
      case PlanEntryKind.recurring:
        final before = entry.commitment;
        if (before == null || !entry.isNextOccurrence) return;
        final saved = await services.saveCommitment(
          before.copyWith(
            dueAt: target,
            updatedAt: DateTime.now(),
            details: {
              ...before.details,
              'scheduledDue': before.scheduledDue.toIso8601String(),
            },
          ),
        );
        if (showBanner && mounted) {
          nexShowBanner(
            context,
            message: l10n.plannerConflictMoved(
              nexReadableDate(
                target,
                solar: _solar,
                persian: persian,
                time: true,
              ),
            ),
            actionLabel: l10n.undo,
            onAction: () => unawaited(_restoreCommitment(before, saved.rev)),
          );
        }
      case PlanEntryKind.scheduledNote:
        final s = entry.scheduledNote;
        if (s == null) return;
        if (!target.isAfter(DateTime.now())) {
          if (mounted) {
            nexShowBanner(
              context,
              message: l10n.remindPast,
              kind: NexBannerKind.failed,
            );
          }
          return;
        }
        await services.rescheduleNote(s.id, target.toUtc());
        if (showBanner && mounted) {
          nexShowBanner(
            context,
            message: l10n.plannerConflictMoved(
              nexReadableDate(
                target,
                solar: _solar,
                persian: persian,
                time: true,
              ),
            ),
            actionLabel: l10n.undo,
            onAction: () => unawaited(
              services
                  .rescheduleNote(s.id, previousAt.toUtc())
                  .then((_) => _reloadCore()),
            ),
          );
        }
      case PlanEntryKind.noteReminder:
        final n = entry.note;
        if (n == null) return;
        await services.setDueAt(
          n.id,
          target.toUtc(),
          repeat: n.dueRepeat,
          clears: n.dueClears,
        );
        if (showBanner && mounted) {
          nexShowBanner(
            context,
            message: l10n.plannerConflictMoved(
              nexReadableDate(
                target,
                solar: _solar,
                persian: persian,
                time: true,
              ),
            ),
            actionLabel: l10n.undo,
            onAction: () => unawaited(
              services
                  .setDueAt(
                    n.id,
                    previousAt.toUtc(),
                    repeat: n.dueRepeat,
                    clears: n.dueClears,
                  )
                  .then((_) => _reloadCore()),
            ),
          );
        }
      case PlanEntryKind.archiveReturn:
      case PlanEntryKind.dailyNudge:
      case PlanEntryKind.loanDue:
      case PlanEntryKind.moduleDue:
        return;
    }
    await _reloadCore();
  }

  Future<void> _moveEntryFlow(
    PlanAgendaEntry entry,
    List<PlanAgendaEntry> dayEntries,
  ) async {
    if (!canMoveEntryIndividually(entry)) return;
    final target = await nexShowPlannerRescheduleSheet(
      context,
      entry: entry,
      selectedDayEntries: dayEntries,
      now: _now,
      solar: _solar,
    );
    if (target == null || !mounted) return;
    await _applyMove(entry, target);
  }

  Future<void> _bulkMoveOverdue(
    List<PlanAgendaEntry> entries, {
    required bool toTomorrow,
    required Map<DateTime, List<PlanAgendaEntry>> byDay,
  }) async {
    // Defense in depth: re-check sensitivity and mutability before moving.
    final safe = [
      for (final e in entries)
        if (canRescheduleInBulk(e)) e,
    ];
    if (safe.isEmpty) return;
    final targetDay = toTomorrow
        ? DateTime(_today.year, _today.month, _today.day + 1)
        : _today;
    final occupied = List<PlanAgendaEntry>.of(byDay[targetDay] ?? const []);
    var movedCount = 0;
    for (final entry in safe) {
      final after = toTomorrow
          ? DateTime(targetDay.year, targetDay.month, targetDay.day, 9)
          : _now.add(const Duration(minutes: 15));
      final slot = planFindFirstFreeSlot(
        occupied,
        day: targetDay,
        after: after,
      );
      final target =
          slot ??
          DateTime(
            targetDay.year,
            targetDay.month,
            targetDay.day,
            entry.at.hour.clamp(9, 20),
            entry.at.minute,
          );
      await _applyMove(entry, target, showBanner: false);
      occupied.add(
        PlanAgendaEntry(
          id: 'reserved:${entry.id}',
          kind: entry.kind,
          at: target,
          title: '',
        ),
      );
      movedCount++;
    }
    if (!mounted || movedCount == 0) return;
    nexShowBanner(
      context,
      message: AppLocalizations.of(context).plannerOverdueMoved(movedCount),
    );
  }

  Future<void> _openMonthSheet(
    List<PlanModuleDue> moduleDues,
    Map<DateTime, List<PlanAgendaEntry>> byDay,
  ) async {
    final picked = await nexShowPlannerMonthSheet(
      context,
      selectedDay: _selected,
      today: _today,
      solar: _solar,
      showSecondary: _showSecondary,
      byDay: byDay,
      loadMonth: (from, to) async {
        final notes = await widget.services.planNotes(
          from,
          DateTime(to.year, to.month, to.day + 1),
        );
        return buildPlanCalendarEntries(
          PlanCalendarData(
            commitments: _commitments,
            moduleDues: moduleDues,
            scheduledNotes: _scheduledNotes,
            reminderNotes: notes,
            archiveReturns: notes,
            dailyNudgeEnabled: widget.services.preferences.dailyNudge,
            dailyNudgeMinutes: widget.services.preferences.dailyNudgeMinutes,
          ),
          from: from,
          to: to,
          now: _now,
        );
      },
    );
    if (picked != null && mounted) _selectDay(picked);
  }

  @override
  Widget build(BuildContext context) {
    final (from, to) = _dataWindow();
    return PlanModuleDuesLoader(
      services: widget.services,
      from: from,
      to: to,
      builder: (context, moduleDues, moduleErrors, retryModules) {
        final byDay = _buildByDay(moduleDues, from: from, to: to);
        return _buildScaffold(
          context,
          moduleDues: moduleDues,
          moduleErrors: moduleErrors,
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
    required VoidCallback retryModules,
    required Map<DateTime, List<PlanAgendaEntry>> byDay,
  }) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final l10n = AppLocalizations.of(context);
    final persian = l10n.localeName.startsWith('fa');
    final monthChipTitle = _monthChipTitle(context, _selected, persian);
    final monthAlt = _showSecondary
        ? planSecondaryMonthLabel(
            _weekStart(_selected),
            DateTime(
              _weekStart(_selected).year,
              _weekStart(_selected).month,
              _weekStart(_selected).day + 6,
            ),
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
    final conflicts = planDetectConflicts(selectedAll, day: _selected);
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
          Tooltip(
            message: l10n.plannerExpandCalendar,
            child: InkWell(
              key: const ValueKey('plan-month-button'),
              borderRadius: BorderRadius.circular(NexRadius.pill),
              onTap: () => unawaited(_openMonthSheet(moduleDues, byDay)),
              child: ConstrainedBox(
                constraints: const BoxConstraints(minHeight: 40),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: NexSpacing.sm + 2,
                    vertical: NexSpacing.xs,
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.calendar_month_outlined,
                        size: 18,
                        color: scheme.primary,
                      ),
                      const SizedBox(width: NexSpacing.xs),
                      Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            monthChipTitle,
                            style: theme.textTheme.labelMedium?.copyWith(
                              fontWeight: FontWeight.w700,
                              color: scheme.onSurface,
                            ),
                          ),
                          if (monthAlt != null)
                            Text(
                              monthAlt,
                              style: theme.textTheme.labelSmall?.copyWith(
                                color: scheme.onSurfaceVariant,
                                height: 1.0,
                              ),
                            ),
                        ],
                      ),
                      const SizedBox(width: 2),
                      Icon(
                        Icons.expand_more,
                        size: 18,
                        color: scheme.onSurfaceVariant,
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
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
      floatingActionButton: FloatingActionButton(
        key: const ValueKey('plan-quick-add-fab'),
        heroTag: null,
        tooltip: l10n.plannerQuickAddTitle,
        onPressed: () => unawaited(_openQuickAdd()),
        child: const Icon(Icons.add),
      ),
      body: NexScrollFrame(
        child: CustomScrollView(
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
                  _weekRibbon(context, byDay, persian),
                  const SizedBox(height: NexSpacing.sm),
                  _compactPulseRow(
                    context,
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
                        conflicts: conflicts,
                      ),
                    ),
                  const SizedBox(height: NexSpacing.md),
                  _tomorrowPeek(context, l10n, tomorrow, tomorrowEntries),
                  SizedBox(height: nexFabClearance + nexBottomInset(context)),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  String _monthChipTitle(BuildContext context, DateTime day, bool persian) {
    if (_solar) {
      final p = nexPersianDate(day);
      return '${nexCalendarMonthName(p.month, solar: true, persian: persian)} '
          '${nexDigits('${p.year}', persian: persian)}';
    }
    return nexDigits(
      MaterialLocalizations.of(context).formatMonthYear(day),
      persian: persian,
    );
  }

  Widget _weekRibbon(
    BuildContext context,
    Map<DateTime, List<PlanAgendaEntry>> byDay,
    bool persian,
  ) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final start = _weekStart(_selected);
    final days = [
      for (var i = 0; i < 7; i++)
        DateTime(start.year, start.month, start.day + i),
    ];
    final labels = MaterialLocalizations.of(context).narrowWeekdays;
    final firstIndex = _solar ? 6 : 1;
    final isRtl = Directionality.of(context) == TextDirection.rtl;

    return GestureDetector(
      key: const ValueKey('plan-week-ribbon'),
      behavior: HitTestBehavior.opaque,
      onHorizontalDragEnd: (details) {
        final v = details.primaryVelocity ?? 0;
        if (v.abs() < 160) return;
        final forward = isRtl ? v > 0 : v < 0;
        _stepWeek(forward ? 1 : -1);
      },
      child: Row(
        children: [
          for (var i = 0; i < days.length; i++)
            Expanded(
              child: _ribbonCell(
                context,
                day: days[i],
                weekday: labels[(firstIndex + i) % 7],
                entries: byDay[days[i]] ?? const [],
                persian: persian,
                scheme: scheme,
                theme: theme,
              ),
            ),
        ],
      ),
    );
  }

  Widget _ribbonCell(
    BuildContext context, {
    required DateTime day,
    required String weekday,
    required List<PlanAgendaEntry> entries,
    required bool persian,
    required ColorScheme scheme,
    required ThemeData theme,
  }) {
    final isSelected = DateUtils.isSameDay(day, _selected);
    final isToday = DateUtils.isSameDay(day, _today);
    final load = planDayLoad(entries);
    final hasConflict = planDetectConflicts(entries, day: day).isNotEmpty;
    final num = _solar ? nexPersianDate(day).day : day.day;
    final bg = isSelected
        ? scheme.primary
        : isToday
        ? scheme.primaryContainer
        : Colors.transparent;
    final fg = isSelected
        ? scheme.onPrimary
        : isToday
        ? scheme.onPrimaryContainer
        : scheme.onSurface;
    final barColor = isSelected
        ? scheme.onPrimary
        : hasConflict || load.level == PlanLoadLevel.busy
        ? NexHue.amber.on(context)
        : load.level == PlanLoadLevel.light
        ? NexHue.teal.on(context)
        : scheme.primary;

    return Semantics(
      button: true,
      excludeSemantics: true,
      selected: isSelected,
      label:
          '${nexDigits('$num', persian: persian)}, '
          '${nexDigits('${load.totalCount}', persian: persian)}',
      onTap: () => _selectDay(day),
      child: InkWell(
        borderRadius: BorderRadius.circular(NexRadius.md),
        onTap: () => _selectDay(day),
        child: AnimatedContainer(
          duration: NexMotion.of(context, NexMotion.standard),
          curve: NexMotion.curve,
          constraints: const BoxConstraints(minHeight: nexMinTapTarget),
          margin: const EdgeInsets.symmetric(horizontal: 2),
          padding: const EdgeInsets.symmetric(vertical: NexSpacing.xs + 2),
          decoration: BoxDecoration(
            color: bg,
            borderRadius: BorderRadius.circular(NexRadius.md),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                weekday,
                style: theme.textTheme.labelSmall?.copyWith(
                  color: fg.withValues(alpha: isSelected ? 0.85 : 0.65),
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                nexDigits('$num', persian: persian),
                style: theme.textTheme.titleSmall?.copyWith(
                  color: fg,
                  fontWeight: isSelected || isToday ? FontWeight.w700 : null,
                ),
              ),
              const SizedBox(height: 3),
              SizedBox(
                width: 22,
                height: 3,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: isSelected
                        ? scheme.onPrimary.withValues(alpha: 0.28)
                        : scheme.outlineVariant.withValues(
                            alpha: load.totalCount > 0 ? 0.35 : 0,
                          ),
                    borderRadius: BorderRadius.circular(NexRadius.pill),
                  ),
                  child: load.totalCount == 0
                      ? null
                      : FractionallySizedBox(
                          alignment: AlignmentDirectional.centerStart,
                          widthFactor: load.barRatio,
                          child: DecoratedBox(
                            decoration: BoxDecoration(
                              color: barColor,
                              borderRadius: BorderRadius.circular(
                                NexRadius.pill,
                              ),
                            ),
                          ),
                        ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _compactPulseRow(
    BuildContext context, {
    required AppLocalizations l10n,
    required PlanDayLoad load,
    required List<PlanAgendaEntry> selectedAll,
    required bool persian,
  }) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final locale = Localizations.localeOf(context).languageCode;
    final weekday = DateFormat.EEEE(locale).format(_selected);
    final primaryNum = _solar ? nexPersianDate(_selected).day : _selected.day;
    final primaryMonth = _solar
        ? nexCalendarMonthName(
            nexPersianDate(_selected).month,
            solar: true,
            persian: persian,
          )
        : nexCalendarMonthName(_selected.month, solar: false, persian: persian);
    final secondary = _showSecondary
        ? planSecondaryDateLabel(
            _selected,
            primarySolar: _solar,
            persian: persian,
          )
        : null;
    final loadText = switch (load.level) {
      PlanLoadLevel.free => l10n.plannerLoadFree,
      PlanLoadLevel.light => l10n.plannerLoadLight,
      PlanLoadLevel.balanced => l10n.plannerLoadBalanced,
      PlanLoadLevel.busy => l10n.plannerLoadHeavy,
    };
    final loadColor = switch (load.level) {
      PlanLoadLevel.free || PlanLoadLevel.light => NexHue.teal.on(context),
      PlanLoadLevel.balanced => scheme.primary,
      PlanLoadLevel.busy => NexHue.amber.on(context),
    };
    final nextUp = planNextUp(selectedAll, _now, selectedDay: _selected);
    final showToday = !DateUtils.isSameDay(_selected, _today);

    final lensSwitch = NexAdaptiveSegments<bool>(
      key: const ValueKey('plan-lens-toggle'),
      segments: [
        ButtonSegment(value: false, label: Text(l10n.plannerViewFlow)),
        ButtonSegment(value: true, label: Text(l10n.plannerViewTimeline)),
      ],
      selected: {_timelineMode},
      onSelectionChanged: (next) => setState(() => _timelineMode = next.first),
    );

    final headerInfo = Row(
      children: [
        Semantics(
          label: l10n.plannerProgressLabel(load.doneCount, load.totalCount),
          child: SizedBox(
            width: 34,
            height: 34,
            child: Stack(
              alignment: Alignment.center,
              children: [
                CircularProgressIndicator(
                  value: load.totalCount == 0 ? 0 : load.progress,
                  strokeWidth: 3,
                  backgroundColor: scheme.outlineVariant.withValues(alpha: 0.4),
                  color: loadColor,
                ),
                Text(
                  nexDigits(
                    load.totalCount == 0
                        ? '0'
                        : '${load.doneCount}/${load.totalCount}',
                    persian: persian,
                  ),
                  style: theme.textTheme.labelSmall?.copyWith(
                    fontWeight: FontWeight.w700,
                    color: scheme.onSurface,
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(width: NexSpacing.sm + 2),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Flexible(
                    child: Text(
                      '$weekday${persian ? '، ' : ', '}${nexDigits('$primaryNum', persian: persian)} $primaryMonth',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  const SizedBox(width: NexSpacing.xs + 2),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: NexSpacing.xs + 2,
                      vertical: 1,
                    ),
                    decoration: BoxDecoration(
                      color: loadColor.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(NexRadius.pill),
                    ),
                    child: Text(
                      loadText,
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: loadColor,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
              if (secondary != null || showToday)
                Row(
                  children: [
                    if (secondary != null)
                      Flexible(
                        child: Text(
                          secondary,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.labelSmall?.copyWith(
                            color: scheme.onSurfaceVariant,
                          ),
                        ),
                      ),
                    if (showToday) ...[
                      if (secondary != null)
                        const SizedBox(width: NexSpacing.sm),
                      InkWell(
                        key: const ValueKey('plan-jump-today'),
                        borderRadius: BorderRadius.circular(NexRadius.pill),
                        onTap: () => _selectDay(_today),
                        child: Text(
                          l10n.plannerJumpToToday,
                          style: theme.textTheme.labelSmall?.copyWith(
                            color: scheme.primary,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
            ],
          ),
        ),
      ],
    );

    return NexSurface(
      color: scheme.surfaceContainerLow,
      borderRadius: BorderRadius.circular(NexRadius.lg),
      padding: const EdgeInsets.all(NexSpacing.sm + 2),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          headerInfo,
          const SizedBox(height: NexSpacing.sm),
          Row(
            children: [
              Expanded(
                child: nextUp == null
                    ? Text(
                        l10n.plannerNoTimedItems,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.labelSmall?.copyWith(
                          color: scheme.onSurfaceVariant,
                        ),
                      )
                    : InkWell(
                        borderRadius: BorderRadius.circular(NexRadius.sm),
                        onTap: () => unawaited(_openEntry(nextUp)),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            vertical: NexSpacing.xs,
                          ),
                          child: Row(
                            children: [
                              Container(
                                width: 6,
                                height: 6,
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  color: scheme.primary,
                                ),
                              ),
                              const SizedBox(width: NexSpacing.xs + 2),
                              Expanded(
                                child: Text(
                                  '${l10n.plannerNextUp}: '
                                  '${nexDueClock(context, nextUp.at)} · '
                                  '${nexPlanEntryTitle(l10n, nextUp)}',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  textDirection: nexDirectionOf(
                                    nexPlanEntryTitle(l10n, nextUp),
                                  ),
                                  style: theme.textTheme.labelMedium?.copyWith(
                                    color: scheme.primary,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
              ),
              const SizedBox(width: NexSpacing.sm),
              SizedBox(width: 152, child: lensSwitch),
            ],
          ),
        ],
      ),
    );
  }

  Widget _alertStrip(
    BuildContext context, {
    required AppLocalizations l10n,
    required PlanOverdueBuckets overdue,
    required PlanConflicts conflicts,
    required bool moduleErrors,
    required VoidCallback retryModules,
    required Map<DateTime, List<PlanAgendaEntry>> byDay,
  }) {
    final scheme = Theme.of(context).colorScheme;
    final amber = NexHue.amber.on(context);
    return Wrap(
      spacing: NexSpacing.sm,
      runSpacing: NexSpacing.xs,
      children: [
        if (overdue.totalCount > 0)
          ActionChip(
            key: const ValueKey('plan-overdue-pill'),
            avatar: Icon(Icons.history_outlined, size: 16, color: scheme.error),
            backgroundColor: scheme.errorContainer,
            label: Text(
              l10n.plannerOverdueCount(overdue.totalCount),
              style: TextStyle(color: scheme.onErrorContainer),
            ),
            onPressed: () => unawaited(
              nexShowPlannerOverdueSheet(
                context,
                buckets: overdue,
                today: _today,
                solar: _solar,
                onBulkMoveConfirmed: (entries, {required toTomorrow}) =>
                    _bulkMoveOverdue(
                      entries,
                      toTomorrow: toTomorrow,
                      byDay: byDay,
                    ),
                onOpenEntry: _openEntry,
              ),
            ),
          ),
        if (conflicts.isNotEmpty)
          ActionChip(
            key: const ValueKey('plan-conflict-pill'),
            avatar: Icon(Icons.warning_amber_rounded, size: 16, color: amber),
            backgroundColor: amber.withValues(alpha: 0.14),
            label: Text(
              l10n.plannerConflictCount(conflicts.pairs.length),
              style: TextStyle(color: amber),
            ),
            onPressed: () => unawaited(
              nexShowPlannerConflictSheet(
                context,
                conflicts: conflicts,
                solar: _solar,
                onMoveConfirmed: (entry, target) => _applyMove(entry, target),
                onOpenEntry: _openEntry,
              ),
            ),
          ),
        if (_notesFailed)
          ActionChip(
            avatar: Icon(Icons.refresh, size: 16, color: scheme.onSurface),
            label: Text(l10n.planNotesRetry),
            onPressed: () => unawaited(_reloadCore()),
          ),
        if (moduleErrors)
          ActionChip(
            avatar: Icon(Icons.refresh, size: 16, color: scheme.onSurface),
            label: Text(l10n.plannerModulesRetry),
            onPressed: retryModules,
          ),
      ],
    );
  }

  Widget _filterRow(
    BuildContext context,
    AppLocalizations l10n,
    List<PlanAgendaEntry> selectedAll,
    String? activeFilter,
  ) {
    final keys = <String>[];
    final seen = <String>{};
    for (final e in selectedAll) {
      if (e.isOptional) continue;
      final k = _entryFilterKey(e);
      if (seen.add(k)) keys.add(k);
    }
    final scheme = Theme.of(context).colorScheme;
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          ChoiceChip(
            key: const ValueKey('plan-filter-all'),
            label: Text(l10n.all),
            selected: activeFilter == null,
            onSelected: (_) => setState(() => _filterKey = null),
          ),
          for (final key in keys) ...[
            const SizedBox(width: NexSpacing.xs + 2),
            () {
              final sample = selectedAll.firstWhere(
                (e) => !e.isOptional && _entryFilterKey(e) == key,
              );
              final label = nexPlanEntrySourceLabel(context, sample);
              final color = sample.moduleDue != null
                  ? nexModuleAccent(context, sample.moduleDue!.moduleId)
                  : nexPlanKindStyle(context, sample.kind).color;
              final selected = activeFilter == key;
              return ChoiceChip(
                key: ValueKey('plan-filter-$key'),
                avatar: Icon(
                  nexPlanEntryIcon(sample, context),
                  size: 15,
                  color: selected ? scheme.onPrimaryContainer : color,
                ),
                label: Text(label),
                selected: selected,
                onSelected: (_) =>
                    setState(() => _filterKey = selected ? null : key),
              );
            }(),
          ],
        ],
      ),
    );
  }

  Widget _buildDayBody(
    BuildContext context, {
    required AppLocalizations l10n,
    required List<PlanAgendaEntry> selectedAll,
    required List<PlanAgendaEntry> selectedFiltered,
    required PlanConflicts conflicts,
  }) {
    final allDayEntries = [
      for (final e in selectedFiltered)
        if (isPlanAllDay(e)) e,
    ];
    final timedEntries = [
      for (final e in selectedFiltered)
        if (!isPlanAllDay(e)) e,
    ];
    final (:publicEntries, :privateGroups) = planPartitionPrivacy(timedEntries);
    final allDayPart = planPartitionPrivacy(allDayEntries);
    final allDayTotal =
        allDayPart.publicEntries.length + allDayPart.privateGroups.length;
    final showAllDay = _allDayTouched ? _allDayExpanded : allDayTotal <= 3;

    final allDayTray = allDayTotal == 0
        ? const SizedBox.shrink()
        : Padding(
            padding: const EdgeInsets.only(bottom: NexSpacing.sm),
            child: _allDaySection(
              context,
              l10n: l10n,
              publicEntries: allDayPart.publicEntries,
              privateGroups: allDayPart.privateGroups,
              expanded: showAllDay,
            ),
          );

    if (_timelineMode) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          allDayTray,
          PlannerTimelineView(
            day: _selected,
            now: _now,
            entries: timedEntries,
            conflictIds: conflicts.entryIds,
            onOpenEntry: (e) => unawaited(_openEntry(e)),
            onOpenPrivateGroup: (g) => unawaited(_openPrivateGroup(g)),
            onToggleDone: (e) => unawaited(_toggleDone(e)),
            onMoveEntry: (e) => unawaited(_moveEntryFlow(e, selectedAll)),
            onAddAtSlot: (slot) => unawaited(_openQuickAdd(presetTime: slot)),
          ),
        ],
      );
    }

    if (timedEntries.isEmpty && allDayTotal == 0) {
      return _emptyState(context, l10n);
    }

    final morning = [
      for (final e in publicEntries)
        if (e.at.hour < 12) e,
    ];
    final afternoon = [
      for (final e in publicEntries)
        if (e.at.hour >= 12 && e.at.hour < 17) e,
    ];
    final evening = [
      for (final e in publicEntries)
        if (e.at.hour >= 17) e,
    ];

    Widget group(String label, List<PlanAgendaEntry> list) {
      if (list.isEmpty) return const SizedBox.shrink();
      return Padding(
        padding: const EdgeInsets.only(bottom: NexSpacing.sm),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsetsDirectional.only(
                start: NexSpacing.xs,
                bottom: NexSpacing.xs,
              ),
              child: Text(
                label,
                style: Theme.of(context).textTheme.labelMedium?.copyWith(
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            for (final e in list)
              Padding(
                padding: const EdgeInsets.only(bottom: NexSpacing.xs + 2),
                child: _flowRow(
                  context,
                  l10n: l10n,
                  entry: e,
                  hasConflict: conflicts.entryIds.contains(e.id) && !e.isDone,
                  dayEntries: selectedAll,
                ),
              ),
          ],
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        allDayTray,
        for (final g in privateGroups)
          Padding(
            padding: const EdgeInsets.only(bottom: NexSpacing.xs + 2),
            child: _privateRow(context, l10n, g, showTime: true),
          ),
        group(l10n.plannerMorning, morning),
        group(l10n.plannerAfternoon, afternoon),
        group(l10n.plannerEvening, evening),
      ],
    );
  }

  Widget _allDaySection(
    BuildContext context, {
    required AppLocalizations l10n,
    required List<PlanAgendaEntry> publicEntries,
    required List<PlanPrivateGroup> privateGroups,
    required bool expanded,
  }) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final total = publicEntries.length + privateGroups.length;
    return NexSurface(
      color: scheme.surfaceContainerLow,
      borderRadius: BorderRadius.circular(NexRadius.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          InkWell(
            key: const ValueKey('plan-allday-toggle'),
            borderRadius: BorderRadius.circular(NexRadius.lg),
            onTap: () => setState(() {
              _allDayTouched = true;
              _allDayExpanded = !expanded;
            }),
            child: Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: NexSpacing.md,
                vertical: NexSpacing.sm + 2,
              ),
              child: Row(
                children: [
                  Icon(Icons.widgets_outlined, size: 16, color: scheme.primary),
                  const SizedBox(width: NexSpacing.sm),
                  Expanded(
                    child: Text(
                      l10n.plannerAllDayModules,
                      style: theme.textTheme.labelLarge?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  Text(
                    nexDigits(
                      '$total',
                      persian: l10n.localeName.startsWith('fa'),
                    ),
                    style: theme.textTheme.labelMedium?.copyWith(
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(width: NexSpacing.xs),
                  Icon(
                    expanded ? Icons.expand_less : Icons.expand_more,
                    size: 18,
                    color: scheme.onSurfaceVariant,
                  ),
                ],
              ),
            ),
          ),
          NexAnimatedSize(
            duration: NexMotion.standard,
            reverseDuration: NexMotion.exit,
            child: !expanded
                ? const SizedBox.shrink()
                : Padding(
                    padding: const EdgeInsetsDirectional.fromSTEB(
                      NexSpacing.sm,
                      0,
                      NexSpacing.sm,
                      NexSpacing.sm,
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        for (final g in privateGroups)
                          Padding(
                            padding: const EdgeInsets.only(top: NexSpacing.xs),
                            child: _privateRow(
                              context,
                              l10n,
                              g,
                              showTime: false,
                            ),
                          ),
                        for (final e in publicEntries)
                          Padding(
                            padding: const EdgeInsets.only(top: NexSpacing.xs),
                            child: _flowRow(
                              context,
                              l10n: l10n,
                              entry: e,
                              hasConflict: false,
                              dayEntries: const [],
                            ),
                          ),
                      ],
                    ),
                  ),
          ),
        ],
      ),
    );
  }

  Widget _flowRow(
    BuildContext context, {
    required AppLocalizations l10n,
    required PlanAgendaEntry entry,
    required bool hasConflict,
    required List<PlanAgendaEntry> dayEntries,
  }) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final accent = hasConflict
        ? NexHue.amber.on(context)
        : nexPlanEntryColor(context, entry);
    final title = nexPlanEntryTitle(l10n, entry);
    final sourceLabel = nexPlanEntrySourceLabel(context, entry);
    final canComplete =
        !entry.isDone &&
        !entry.isAdvanceAlert &&
        ((entry.kind == PlanEntryKind.recurring &&
                entry.isNextOccurrence &&
                entry.commitment != null) ||
            (entry.kind == PlanEntryKind.noteReminder && entry.note != null));
    final canMove = canMoveEntryIndividually(entry);

    return NexSurface(
      key: ValueKey('plan-entry-${entry.id}'),
      color: hasConflict
          ? accent.withValues(alpha: 0.1)
          : scheme.surfaceContainerLow,
      borderRadius: BorderRadius.circular(NexRadius.lg),
      child: InkWell(
        borderRadius: BorderRadius.circular(NexRadius.lg),
        onTap: () => unawaited(_openEntry(entry)),
        child: Padding(
          padding: const EdgeInsetsDirectional.fromSTEB(
            NexSpacing.sm,
            NexSpacing.sm,
            NexSpacing.sm,
            NexSpacing.sm,
          ),
          child: Row(
            children: [
              if (canComplete)
                Semantics(
                  button: true,
                  label: l10n.plannerActionDone,
                  child: InkWell(
                    borderRadius: BorderRadius.circular(NexRadius.pill),
                    onTap: () => unawaited(_toggleDone(entry)),
                    child: Padding(
                      padding: const EdgeInsets.all(NexSpacing.xs + 2),
                      child: Container(
                        width: 22,
                        height: 22,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          border: Border.all(color: accent, width: 1.8),
                        ),
                      ),
                    ),
                  ),
                )
              else
                Padding(
                  padding: const EdgeInsets.all(NexSpacing.xs + 2),
                  child: Icon(
                    entry.isDone
                        ? Icons.check_circle
                        : nexPlanEntryIcon(entry, context),
                    size: 20,
                    color: entry.isDone ? scheme.onSurfaceVariant : accent,
                  ),
                ),
              const SizedBox(width: NexSpacing.xs),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      textDirection: nexDirectionOf(title),
                      style: theme.textTheme.bodyMedium?.copyWith(
                        fontWeight: FontWeight.w600,
                        color: entry.isDone
                            ? scheme.onSurfaceVariant
                            : scheme.onSurface,
                        decoration: entry.isDone
                            ? TextDecoration.lineThrough
                            : null,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Row(
                      children: [
                        Container(
                          width: 6,
                          height: 6,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: accent,
                          ),
                        ),
                        const SizedBox(width: NexSpacing.xs + 2),
                        Flexible(
                          child: Text(
                            entry.isAdvanceAlert
                                ? '$sourceLabel · ${l10n.planAdvanceAlert}'
                                : entry.isSnoozed
                                ? '$sourceLabel · ${l10n.commitmentSnoozed}'
                                : sourceLabel,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.labelSmall?.copyWith(
                              color: scheme.onSurfaceVariant,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              if (!entry.isDateOnly)
                Padding(
                  padding: const EdgeInsetsDirectional.only(
                    start: NexSpacing.sm,
                  ),
                  child: Text(
                    nexDueClock(context, entry.at),
                    style: theme.textTheme.labelMedium?.copyWith(
                      color: hasConflict ? accent : scheme.onSurfaceVariant,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              if (canMove)
                IconButton(
                  tooltip: l10n.planMoveOrSnooze,
                  icon: const Icon(Icons.more_time, size: 20),
                  onPressed: () => unawaited(_moveEntryFlow(entry, dayEntries)),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _privateRow(
    BuildContext context,
    AppLocalizations l10n,
    PlanPrivateGroup group, {
    required bool showTime,
  }) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final accent = nexModuleAccent(context, group.moduleId);
    return NexSurface(
      key: ValueKey('plan-private-${group.moduleId}'),
      color: scheme.surfaceContainerLowest,
      borderRadius: BorderRadius.circular(NexRadius.md),
      child: InkWell(
        borderRadius: BorderRadius.circular(NexRadius.md),
        onTap: () => unawaited(_openPrivateGroup(group)),
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: NexSpacing.sm + 2,
            vertical: NexSpacing.sm,
          ),
          child: Row(
            children: [
              Icon(Icons.lock_outline, size: 18, color: accent),
              const SizedBox(width: NexSpacing.sm),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      group.moduleTitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    Text(
                      l10n.plannerPrivateCount(group.count),
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
              if (showTime && !group.isDateOnly)
                Padding(
                  padding: const EdgeInsetsDirectional.only(end: NexSpacing.xs),
                  child: Text(
                    nexDueClock(context, group.earliestAt),
                    style: theme.textTheme.labelMedium?.copyWith(
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                ),
              Icon(Icons.navigate_next, color: scheme.onSurfaceVariant),
            ],
          ),
        ),
      ),
    );
  }

  Widget _tomorrowPeek(
    BuildContext context,
    AppLocalizations l10n,
    DateTime tomorrow,
    List<PlanAgendaEntry> tomorrowEntries,
  ) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final load = planDayLoad(tomorrowEntries);
    final (:publicEntries, :privateGroups) = planPartitionPrivacy(
      tomorrowEntries,
    );
    final countLabel = tomorrowEntries.isEmpty
        ? l10n.plannerTomorrowEmpty
        : l10n.planAgendaCount(tomorrowEntries.length);

    return NexSurface(
      color: scheme.surfaceContainerLow,
      borderRadius: BorderRadius.circular(NexRadius.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          InkWell(
            key: const ValueKey('plan-tomorrow-toggle'),
            borderRadius: BorderRadius.circular(NexRadius.lg),
            onTap: () => setState(() => _tomorrowOpen = !_tomorrowOpen),
            child: Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: NexSpacing.md,
                vertical: NexSpacing.sm + 2,
              ),
              child: Row(
                children: [
                  Container(
                    width: 8,
                    height: 8,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: load.level == PlanLoadLevel.busy
                          ? NexHue.amber.on(context)
                          : load.level == PlanLoadLevel.free
                          ? scheme.outlineVariant
                          : scheme.primary,
                    ),
                  ),
                  const SizedBox(width: NexSpacing.sm),
                  Expanded(
                    child: Text(
                      l10n.plannerTomorrowPeek,
                      style: theme.textTheme.labelLarge?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  Text(
                    nexDigits(
                      countLabel,
                      persian: l10n.localeName.startsWith('fa'),
                    ),
                    style: theme.textTheme.labelMedium?.copyWith(
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(width: NexSpacing.xs),
                  Icon(
                    _tomorrowOpen ? Icons.expand_less : Icons.expand_more,
                    size: 18,
                    color: scheme.onSurfaceVariant,
                  ),
                ],
              ),
            ),
          ),
          NexAnimatedSize(
            duration: NexMotion.standard,
            reverseDuration: NexMotion.exit,
            child: !_tomorrowOpen
                ? const SizedBox.shrink()
                : Padding(
                    padding: const EdgeInsetsDirectional.fromSTEB(
                      NexSpacing.md,
                      0,
                      NexSpacing.md,
                      NexSpacing.sm,
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        for (final g in privateGroups.take(2))
                          Padding(
                            padding: const EdgeInsets.only(
                              bottom: NexSpacing.xs,
                            ),
                            child: Text(
                              '${g.moduleTitle} · ${l10n.plannerPrivateCount(g.count)}',
                              style: theme.textTheme.bodySmall?.copyWith(
                                color: scheme.onSurfaceVariant,
                              ),
                            ),
                          ),
                        for (final e in publicEntries.take(3))
                          Padding(
                            padding: const EdgeInsets.only(
                              bottom: NexSpacing.xs,
                            ),
                            child: Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    nexPlanEntryTitle(l10n, e),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    textDirection: nexDirectionOf(
                                      nexPlanEntryTitle(l10n, e),
                                    ),
                                    style: theme.textTheme.bodySmall,
                                  ),
                                ),
                                if (!e.isDateOnly)
                                  Text(
                                    nexDueClock(context, e.at),
                                    style: theme.textTheme.labelSmall?.copyWith(
                                      color: scheme.onSurfaceVariant,
                                    ),
                                  ),
                              ],
                            ),
                          ),
                        Align(
                          alignment: AlignmentDirectional.centerEnd,
                          child: TextButton(
                            onPressed: () => _selectDay(tomorrow),
                            child: Text(l10n.plannerTomorrowJump),
                          ),
                        ),
                      ],
                    ),
                  ),
          ),
        ],
      ),
    );
  }

  Widget _emptyState(BuildContext context, AppLocalizations l10n) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return NexSurface(
      color: scheme.surfaceContainerLow,
      borderRadius: BorderRadius.circular(NexRadius.lg),
      padding: const EdgeInsets.all(NexSpacing.lg),
      child: Column(
        children: [
          Icon(
            Icons.wb_sunny_outlined,
            size: 28,
            color: scheme.onSurfaceVariant,
          ),
          const SizedBox(height: NexSpacing.sm),
          Text(
            l10n.plannerQuietDay,
            style: theme.textTheme.titleSmall?.copyWith(
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: NexSpacing.xs),
          Text(
            l10n.plannerQuietDayHint,
            textAlign: TextAlign.center,
            style: theme.textTheme.bodySmall?.copyWith(
              color: scheme.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }
}
