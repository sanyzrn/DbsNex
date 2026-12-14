import 'package:flutter/material.dart';
import 'package:intl/intl.dart' show DateFormat;
import 'package:nex_core/nex_core.dart';
import 'package:nex_ui/nex_ui.dart';

import '../l10n/app_localizations.dart';
import '../modules/module_segments.dart';
import '../platform/display_date.dart';
import 'plan_agenda_tile.dart';
import 'plan_calendar_model.dart';
import 'plan_calendar_sheets.dart';

part 'plan_calendar_presentation.dart';

/// Nex's Plan calendar: a week or month grid covering everything scheduled in
/// core Nex, type filters, and one chronological agenda for the tapped day.
///
/// Entries come from [buildPlanCalendarEntries], honouring each feature's real
/// records and scheduling rules:
/// - Recurring items via [nexOccurrences] (moves, snoozes, skips, and a
///   distinct advance alert when [NexCommitment.effectiveLead] lands ahead of
///   the actual due time).
/// - Scheduled notes at their timeline arrival time.
/// - One-time and repeating (`daily`/`weekly`) note reminders.
/// - Notes set to return from Archive on a specific date.
/// - Daily Nudge as an optional marker when enabled.
class RecurringCalendar extends StatefulWidget {
  const RecurringCalendar({
    super.key,
    required this.commitments,
    required this.solar,
    required this.onActions,
    this.today,
    this.now,
    this.scheduledNotes = const [],
    this.reminderNotes = const [],
    this.archiveReturns = const [],
    this.loadNotes,
    this.notesRevision = 0,
    this.dailyNudgeEnabled = false,
    this.dailyNudgeMinutes,
    this.dailyNudgeMemories = true,
    this.onOpenCommitment,
    this.onOpenScheduledNote,
    this.onOpenReminderNote,
    this.onOpenArchiveNote,
    this.onOpenDailyNudge,
  });

  final List<NexCommitment> commitments;

  /// Persian (Solar Hijri) months and a Saturday-first week.
  final bool solar;

  /// The recurring item's move/snooze/skip/history sheet (next occurrence).
  final ValueChanged<NexCommitment> onActions;

  /// For tests; the real today otherwise.
  final DateTime? today;

  /// Optional exact clock for tests; defaults to [today] when set, else now.
  final DateTime? now;

  final List<ScheduledNote> scheduledNotes;
  final List<Note> reminderNotes;
  final List<Note> archiveReturns;
  final Future<List<Note>> Function(DateTime from, DateTime until)? loadNotes;
  final int notesRevision;
  final bool dailyNudgeEnabled;
  final int? dailyNudgeMinutes;
  final bool dailyNudgeMemories;

  /// Non-destructive tap handlers opening the original item or its controls.
  final ValueChanged<NexCommitment>? onOpenCommitment;
  final ValueChanged<ScheduledNote>? onOpenScheduledNote;
  final ValueChanged<Note>? onOpenReminderNote;
  final ValueChanged<Note>? onOpenArchiveNote;
  final VoidCallback? onOpenDailyNudge;

  @override
  State<RecurringCalendar> createState() => _RecurringCalendarState();
}

class _RecurringCalendarState extends State<RecurringCalendar> {
  bool _month = true;
  PlanEntryKind? _filter;
  int _periodDirection = 0;
  int _dayDirection = 0;
  (DateTime, DateTime, int)? _requestedRange;
  Future<List<Note>>? _notes;
  late DateTime _anchor = DateUtils.dateOnly(
    widget.today ?? widget.now ?? DateTime.now(),
  );
  late DateTime _selected = _anchor;

  DateTime get _now => widget.now ?? widget.today ?? DateTime.now();
  DateTime get _today => DateUtils.dateOnly(widget.today ?? _now);

  bool get _persianDigits =>
      Localizations.localeOf(context).languageCode == 'fa';

  String _digits(Object value) => nexDigits('$value', persian: _persianDigits);

  @override
  void didUpdateWidget(covariant RecurringCalendar oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.loadNotes != widget.loadNotes) _requestedRange = null;
    if (!widget.dailyNudgeEnabled && _filter == PlanEntryKind.dailyNudge) {
      _filter = null;
    }
  }

  /// The first and last day of what is on screen.
  (DateTime, DateTime) get _range {
    if (!_month) {
      final start = _weekStart(_anchor);
      return (start, DateTime(start.year, start.month, start.day + 6));
    }
    if (widget.solar) {
      final p = nexPersianDate(_anchor);
      final first = nexGregorianDate(p.year, p.month, 1);
      final days = nexPersianMonthDays(p.year, p.month);
      return (first, DateTime(first.year, first.month, first.day + days - 1));
    }
    final first = DateTime(_anchor.year, _anchor.month);
    return (
      first,
      DateTime(
        first.year,
        first.month,
        DateUtils.getDaysInMonth(first.year, first.month),
      ),
    );
  }

  /// Saturday for the Persian calendar, Monday otherwise.
  DateTime _weekStart(DateTime day) {
    final first = widget.solar ? DateTime.saturday : DateTime.monday;
    final back = (day.weekday - first) % 7;
    return DateTime(day.year, day.month, day.day - back);
  }

  void _step(int direction) {
    setState(() {
      _periodDirection = direction;
      if (!_month) {
        _anchor = DateTime(
          _anchor.year,
          _anchor.month,
          _anchor.day + 7 * direction,
        );
      } else if (widget.solar) {
        final p = nexPersianDate(_anchor);
        var month = p.month + direction;
        var year = p.year;
        if (month < 1) {
          month = 12;
          year--;
        } else if (month > 12) {
          month = 1;
          year++;
        }
        _anchor = nexGregorianDate(year, month, 1);
      } else {
        _anchor = DateTime(_anchor.year, _anchor.month + direction);
      }
      _selectDay(_anchor);
    });
  }

  void _selectDay(DateTime day) {
    if (day == _selected) return;
    _dayDirection = day.isAfter(_selected) ? 1 : -1;
    _selected = day;
  }

  void _jumpToToday() {
    final (from, to) = _range;
    setState(() {
      _periodDirection = _today.isBefore(from)
          ? -1
          : (_today.isAfter(to) ? 1 : 0);
      _anchor = _today;
      _selectDay(_today);
    });
  }

  String _title(DateTime start) {
    if (widget.solar) {
      final p = nexPersianDate(start);
      final month = _persianDigits
          ? nexPersianMonthNames[p.month - 1]
          : nexPersianMonthNamesLatin[p.month - 1];
      return '$month ${_digits(p.year)}';
    }
    return _digits(MaterialLocalizations.of(context).formatMonthYear(start));
  }

  int _dayNumber(DateTime day) =>
      widget.solar ? nexPersianDate(day).day : day.day;

  String? _relativeDayTag(BuildContext context, DateTime day) {
    final diff = DateTime.utc(
      day.year,
      day.month,
      day.day,
    ).difference(DateTime.utc(_today.year, _today.month, _today.day)).inDays;
    final l10n = AppLocalizations.of(context);
    if (diff == 0) return l10n.remindDayToday;
    if (diff == 1) return l10n.remindDayTomorrow;
    if (diff == -1) return l10n.timelineGroupYesterday;
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final (from, to) = _range;
    final load = widget.loadNotes;
    if (load == null) return _calendar(context, from, to);
    final request = (from, to, widget.notesRevision);
    if (_requestedRange != request) {
      _requestedRange = request;
      _notes = load(from, DateTime(to.year, to.month, to.day + 1));
    }
    return FutureBuilder(
      future: _notes,
      builder: (context, snapshot) {
        final loading = snapshot.connectionState == ConnectionState.waiting;
        return _calendar(
          context,
          from,
          to,
          notes: loading ? const [] : snapshot.data ?? const [],
          loading: loading,
          failed: snapshot.hasError && !loading,
        );
      },
    );
  }

  Widget _calendar(
    BuildContext context,
    DateTime from,
    DateTime to, {
    List<Note>? notes,
    bool loading = false,
    bool failed = false,
  }) {
    final activeFilter =
        (_filter == PlanEntryKind.dailyNudge && !widget.dailyNudgeEnabled)
        ? null
        : _filter;

    final data = PlanCalendarData(
      commitments: widget.commitments,
      scheduledNotes: widget.scheduledNotes,
      reminderNotes: notes ?? widget.reminderNotes,
      archiveReturns: notes ?? widget.archiveReturns,
      dailyNudgeEnabled: widget.dailyNudgeEnabled,
      dailyNudgeMinutes: widget.dailyNudgeMinutes,
      dailyNudgeMemories: widget.dailyNudgeMemories,
    );
    final allByDay = buildPlanCalendarEntries(
      data,
      from: from,
      to: to,
      now: _now,
    );
    final byDay = filterPlanCalendarEntries(allByDay, activeFilter);
    final countsByKind = countPlanEntriesByKind(allByDay);
    final selectedAll = allByDay[_selected] ?? const <PlanAgendaEntry>[];
    final selectedEntries = byDay[_selected] ?? const <PlanAgendaEntry>[];
    final showTodayJump =
        !DateUtils.isSameDay(_selected, _today) ||
        _today.isBefore(from) ||
        _today.isAfter(to);

    final period = (from, to);
    final calendar = _periodCard(
      context,
      title: _title(from),
      period: period,
      showTodayJump: showTodayJump,
      grid: _grid(context, from, to, byDay, activeFilter),
    );
    final agenda = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _filterStrip(context, countsByKind, activeFilter),
        const SizedBox(height: NexSpacing.md),
        _PlanArrival(
          key: ValueKey(_selected),
          direction: _dayDirection,
          distance: NexSpacing.lg,
          duration: NexMotion.standard,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _agendaHeader(
                context,
                selectedEntries,
                periodStart: from,
                activeFilter: activeFilter,
              ),
              const SizedBox(height: NexSpacing.md),
              if (loading)
                const Center(child: CircularProgressIndicator())
              else if (failed)
                Center(
                  child: TextButton(
                    onPressed: () => setState(() => _requestedRange = null),
                    child: Text(AppLocalizations.of(context).planNotesRetry),
                  ),
                )
              else if (selectedEntries.isEmpty)
                _emptyDay(
                  context,
                  activeFilter: activeFilter,
                  otherCountOnDay: selectedAll.length,
                )
              else
                for (final entry in selectedEntries)
                  PlanAgendaTile(
                    entry: entry,
                    solar: widget.solar,
                    dailyNudgeMemories: widget.dailyNudgeMemories,
                    onTap: _tapHandlerFor(entry),
                    onMoveOrSnooze:
                        entry.kind == PlanEntryKind.recurring &&
                            entry.isNextOccurrence &&
                            entry.commitment != null
                        ? () => widget.onActions(entry.commitment!)
                        : null,
                  ),
            ],
          ),
        ),
      ],
    );

    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth >= 760) {
          return Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(child: calendar),
              const SizedBox(width: NexSpacing.lg),
              Expanded(child: agenda),
            ],
          );
        }
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            calendar,
            const SizedBox(height: NexSpacing.md),
            agenda,
          ],
        );
      },
    );
  }

  Widget _periodCard(
    BuildContext context, {
    required String title,
    required (DateTime, DateTime) period,
    required bool showTodayJump,
    required Widget grid,
  }) {
    final scheme = Theme.of(context).colorScheme;
    final l10n = AppLocalizations.of(context);
    return NexSurface(
      color: scheme.surfaceContainerLow,
      borderRadius: BorderRadius.circular(NexRadius.xl),
      border: BorderSide(color: scheme.outlineVariant),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _PlanPeriodHeading(
            title: _PlanArrival(
              key: ValueKey(period),
              direction: _periodDirection,
              distance: NexSpacing.md,
              duration: NexMotion.standard,
              child: Semantics(
                header: true,
                liveRegion: true,
                child: Text(
                  title,
                  style: Theme.of(context).textTheme.headlineLarge,
                ),
              ),
            ),
            today: IconButton(
              key: const ValueKey('plan-jump-today'),
              tooltip: l10n.remindDayToday,
              icon: const Icon(Icons.today_outlined),
              onPressed: showTodayJump ? _jumpToToday : null,
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(NexSpacing.sm),
            child: Column(
              children: [
                Row(
                  children: [
                    Expanded(
                      child: NexAdaptiveSegments<bool>(
                        segments: [
                          ButtonSegment(
                            value: false,
                            label: Text(l10n.planWeek),
                          ),
                          ButtonSegment(
                            value: true,
                            label: Text(l10n.planMonth),
                          ),
                        ],
                        selected: {_month},
                        onSelectionChanged: (value) => setState(() {
                          _month = value.first;
                          _anchor = _selected;
                          _periodDirection = 0;
                        }),
                      ),
                    ),
                    IconButton(
                      tooltip: l10n.planPreviousPeriod,
                      icon: const Icon(Icons.navigate_before),
                      onPressed: () => _step(-1),
                    ),
                    IconButton(
                      tooltip: l10n.planNextPeriod,
                      icon: const Icon(Icons.navigate_next),
                      onPressed: () => _step(1),
                    ),
                  ],
                ),
                const SizedBox(height: NexSpacing.sm),
                NexAnimatedSize(
                  duration: NexMotion.enter,
                  reverseDuration: NexMotion.exit,
                  child: _PlanArrival(
                    key: ValueKey(period),
                    direction: _periodDirection,
                    distance: NexSpacing.xl,
                    duration: NexMotion.enter,
                    child: grid,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  VoidCallback? _tapHandlerFor(PlanAgendaEntry entry) => switch (entry.kind) {
    PlanEntryKind.recurring => () {
      final commitment = entry.commitment;
      if (commitment == null) return;
      if (widget.onOpenCommitment != null) {
        widget.onOpenCommitment!(commitment);
      } else if (entry.isNextOccurrence) {
        widget.onActions(commitment);
      }
    },
    PlanEntryKind.scheduledNote => () {
      final scheduled = entry.scheduledNote;
      if (scheduled != null) widget.onOpenScheduledNote?.call(scheduled);
    },
    PlanEntryKind.noteReminder => () {
      final note = entry.note;
      if (note != null) widget.onOpenReminderNote?.call(note);
    },
    PlanEntryKind.archiveReturn => () {
      final note = entry.note;
      if (note != null) widget.onOpenArchiveNote?.call(note);
    },
    PlanEntryKind.dailyNudge => widget.onOpenDailyNudge,
  };

  Widget _filterStrip(
    BuildContext context,
    Map<PlanEntryKind, int> counts,
    PlanEntryKind? activeFilter,
  ) {
    final l10n = AppLocalizations.of(context);
    final kinds = [
      PlanEntryKind.recurring,
      PlanEntryKind.scheduledNote,
      PlanEntryKind.noteReminder,
      PlanEntryKind.archiveReturn,
      if (widget.dailyNudgeEnabled) PlanEntryKind.dailyNudge,
    ];
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          PlanFilterChip(
            key: const ValueKey('plan-filter-all'),
            label: l10n.all,
            selected: activeFilter == null,
            color: Theme.of(context).colorScheme.primary,
            onTap: () => setState(() => _filter = null),
          ),
          for (final kind in kinds) ...[
            const SizedBox(width: NexSpacing.xs + 2),
            () {
              final style = nexPlanKindStyle(context, kind);
              final count = counts[kind] ?? 0;
              final showCount = kind != PlanEntryKind.dailyNudge && count > 0;
              return PlanFilterChip(
                key: ValueKey('plan-filter-${kind.name}'),
                label: style.shortLabel,
                badge: showCount ? _digits(count) : null,
                icon: style.icon,
                color: style.color,
                selected: activeFilter == kind,
                onTap: () => setState(
                  () => _filter = activeFilter == kind ? null : kind,
                ),
              );
            }(),
          ],
        ],
      ),
    );
  }

  Widget _agendaHeader(
    BuildContext context,
    List<PlanAgendaEntry> entries, {
    required DateTime periodStart,
    required PlanEntryKind? activeFilter,
  }) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final l10n = AppLocalizations.of(context);
    final relative = _relativeDayTag(context, _selected);
    final concreteCount = planDayMarkerCount(entries, filter: activeFilter);
    final hasOnlyOptional = concreteCount == 0 && entries.isNotEmpty;
    final countLabel = hasOnlyOptional
        ? l10n.planOptional
        : concreteCount == 0
        ? null
        : l10n.planAgendaCount(concreteCount);
    final locale = Localizations.localeOf(context).languageCode;
    final weekday = DateFormat.EEEE(locale).format(_selected);
    final month = _title(_selected);
    final crossesMonth = month != _title(periodStart);
    final date = nexReadableDate(
      _selected,
      solar: widget.solar,
      persian: _persianDigits,
    );
    return Semantics(
      header: true,
      liveRegion: true,
      label: '$weekday, $date',
      child: Row(
        children: [
          ExcludeSemantics(
            child: Container(
              constraints: const BoxConstraints(minWidth: nexMinTapTarget),
              padding: const EdgeInsets.all(NexSpacing.sm),
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: scheme.primaryContainer,
                borderRadius: BorderRadius.circular(NexRadius.md),
              ),
              child: Text(
                _digits(_dayNumber(_selected)),
                style: theme.textTheme.headlineMedium?.copyWith(
                  color: scheme.onPrimaryContainer,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ),
          const SizedBox(width: NexSpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                ExcludeSemantics(
                  child: Text(weekday, style: theme.textTheme.titleLarge),
                ),
                if (crossesMonth)
                  ExcludeSemantics(
                    child: Text(month, style: theme.textTheme.labelMedium),
                  ),
                if (relative != null || countLabel != null)
                  Wrap(
                    spacing: NexSpacing.sm,
                    runSpacing: NexSpacing.xs,
                    children: [
                      if (relative != null)
                        Text(
                          relative,
                          style: theme.textTheme.labelMedium?.copyWith(
                            color: scheme.primary,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      if (countLabel != null)
                        Text(
                          _digits(countLabel),
                          style: theme.textTheme.labelMedium?.copyWith(
                            color: scheme.onSurfaceVariant,
                          ),
                        ),
                    ],
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _emptyDay(
    BuildContext context, {
    required PlanEntryKind? activeFilter,
    required int otherCountOnDay,
  }) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final l10n = AppLocalizations.of(context);
    final message = activeFilter == null
        ? l10n.planNothingScheduled
        : l10n.planNoEntriesOfType;
    return NexSurface(
      color: scheme.surfaceContainerLow,
      padding: const EdgeInsets.symmetric(
        horizontal: NexSpacing.md,
        vertical: NexSpacing.lg,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            message,
            textAlign: TextAlign.center,
            style: theme.textTheme.bodySmall?.copyWith(
              color: scheme.onSurfaceVariant,
            ),
          ),
          if (activeFilter != null && otherCountOnDay > 0) ...[
            const SizedBox(height: NexSpacing.xs),
            TextButton(
              onPressed: () => setState(() => _filter = null),
              child: Text(l10n.planShowAllTypes),
            ),
          ],
        ],
      ),
    );
  }

  Widget _grid(
    BuildContext context,
    DateTime from,
    DateTime to,
    Map<DateTime, List<PlanAgendaEntry>> byDay,
    PlanEntryKind? activeFilter,
  ) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final start = _weekStart(from);
    final days = <DateTime>[
      for (
        var day = start;
        !day.isAfter(to);
        day = DateTime(day.year, day.month, day.day + 1)
      )
        day,
    ];
    while (days.length % 7 != 0) {
      final last = days.last;
      days.add(DateTime(last.year, last.month, last.day + 1));
    }
    final labels = MaterialLocalizations.of(context).narrowWeekdays;
    final firstIndex = widget.solar ? 6 : 1; // narrowWeekdays[0] is Sunday.
    final showRules =
        !context.nexVisualStyle.minimal || MediaQuery.highContrastOf(context);
    final selectedWeek = _weekStart(_selected);
    return Column(
      children: [
        Row(
          children: [
            for (var i = 0; i < 7; i++)
              Expanded(
                child: Center(
                  child: Text(
                    labels[(firstIndex + i) % 7],
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: scheme.onSurfaceVariant,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ),
          ],
        ),
        const SizedBox(height: NexSpacing.xs),
        for (var row = 0; row < days.length ~/ 7; row++) ...[
          if (showRules)
            Divider(height: 1, thickness: 1, color: scheme.outlineVariant),
          AnimatedContainer(
            duration: NexMotion.of(context, NexMotion.standard),
            curve: NexMotion.curve,
            decoration: BoxDecoration(
              color: _month && days[row * 7] == selectedWeek
                  ? Color.alphaBlend(
                      scheme.primaryContainer.withValues(alpha: 0.55),
                      scheme.surfaceContainerLow,
                    )
                  : Colors.transparent,
              borderRadius: BorderRadius.circular(NexRadius.md),
            ),
            child: Row(
              children: [
                for (final day in days.skip(row * 7).take(7))
                  Expanded(
                    child: _cell(
                      context,
                      day,
                      inRange: !day.isBefore(from) && !day.isAfter(to),
                      entries: byDay[day] ?? const <PlanAgendaEntry>[],
                      activeFilter: activeFilter,
                    ),
                  ),
              ],
            ),
          ),
        ],
      ],
    );
  }

  Widget _cell(
    BuildContext context,
    DateTime day, {
    required bool inRange,
    required List<PlanAgendaEntry> entries,
    required PlanEntryKind? activeFilter,
  }) {
    // Days of neighbouring months only complete the grid's first and last
    // rows: blank, like a paper calendar, and not a thing to tap.
    if (!inRange) return const SizedBox.shrink();
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final minimal = context.nexVisualStyle.minimal;
    final isSelected = DateUtils.isSameDay(day, _selected);
    final isToday = DateUtils.isSameDay(day, _today);
    final markerCount = planDayMarkerCount(entries, filter: activeFilter);
    final dots = _cellDots(context, entries, activeFilter, isSelected);

    final Color bg;
    final Color fg;
    if (isSelected) {
      bg = scheme.primary;
      fg = scheme.onPrimary;
    } else if (isToday) {
      bg = scheme.primaryContainer;
      fg = scheme.onPrimaryContainer;
    } else {
      bg = Colors.transparent;
      fg = scheme.onSurface;
    }

    void select() => setState(() => _selectDay(day));
    return Semantics(
      button: true,
      excludeSemantics: true,
      selected: isSelected,
      label: '${_digits(_dayNumber(day))}, ${_digits(markerCount)}',
      onTap: select,
      child: InkWell(
        borderRadius: BorderRadius.circular(NexRadius.md),
        onTap: select,
        child: AnimatedContainer(
          duration: NexMotion.of(context, NexMotion.standard),
          curve: NexMotion.curve,
          constraints: const BoxConstraints(minHeight: nexMinTapTarget),
          margin: const EdgeInsets.symmetric(horizontal: 2),
          decoration: BoxDecoration(
            color: bg,
            borderRadius: BorderRadius.circular(NexRadius.md),
            border:
                (!minimal || MediaQuery.highContrastOf(context)) &&
                    isToday &&
                    !isSelected
                ? Border.all(color: scheme.primary.withValues(alpha: 0.5))
                : null,
          ),
          alignment: Alignment.center,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  _digits(_dayNumber(day)),
                  maxLines: 1,
                  style: theme.textTheme.titleSmall?.copyWith(
                    color: fg,
                    fontWeight: isToday || isSelected ? FontWeight.w700 : null,
                  ),
                ),
              ),
              const SizedBox(height: NexSpacing.xs),
              SizedBox(
                height: NexSpacing.sm,
                child: dots.isEmpty
                    ? null
                    : Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          for (var i = 0; i < dots.length; i++) ...[
                            if (i > 0) const SizedBox(width: 2),
                            dots[i],
                          ],
                        ],
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// Up to 4 distinct category markers for a calendar cell: solid dots for
  /// scheduled entries, hollow ring dots for advance alerts or Daily Nudge.
  List<Widget> _cellDots(
    BuildContext context,
    List<PlanAgendaEntry> entries,
    PlanEntryKind? activeFilter,
    bool isSelected,
  ) {
    if (entries.isEmpty) return const [];
    final scheme = Theme.of(context).colorScheme;
    final seenKinds = <PlanEntryKind, ({bool solid, bool overdue})>{};
    for (final entry in entries) {
      if (entry.isOptional && activeFilter != PlanEntryKind.dailyNudge) {
        continue;
      }
      final prev = seenKinds[entry.kind];
      final solid = !entry.isOptional && !entry.isAdvanceAlert;
      seenKinds[entry.kind] = (
        solid: (prev?.solid ?? false) || solid,
        overdue: (prev?.overdue ?? false) || entry.isOverdue,
      );
    }
    if (seenKinds.isEmpty) return const [];
    final ordered = [
      for (final kind in PlanEntryKind.values)
        if (seenKinds.containsKey(kind)) (kind, seenKinds[kind]!),
    ].take(4);
    return [
      for (final (kind, state) in ordered)
        () {
          final color = isSelected
              ? scheme.onPrimary
              : state.overdue
              ? scheme.error
              : nexPlanKindStyle(context, kind).color;
          return Container(
            width: 5,
            height: 5,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: state.solid ? color : Colors.transparent,
              border: state.solid ? null : Border.all(color: color, width: 1.2),
            ),
          );
        }(),
    ];
  }
}
