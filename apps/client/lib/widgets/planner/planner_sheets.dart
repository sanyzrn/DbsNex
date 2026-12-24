import 'dart:async';

import 'package:flutter/material.dart';
import 'package:nex_core/nex_core.dart';
import 'package:nex_ui/nex_ui.dart';

import '../../l10n/app_localizations.dart';
import '../../modules/module_hero.dart';
import '../../modules/module_registry.dart';
import '../../modules/module_segments.dart';
import '../../platform/display_date.dart';
import '../due_label.dart';
import '../nex_dialog.dart';
import '../nex_shelf.dart';
import '../nex_time_picker.dart';
import '../plan_calendar_model.dart';
import '../plan_calendar_sheets.dart';
import 'planner_logic.dart';

/// Shared human-readable headline for any [PlanAgendaEntry], strictly masking
/// sensitive module titles and amounts.
String nexPlanEntryTitle(AppLocalizations l10n, PlanAgendaEntry entry) {
  if (entry.kind == PlanEntryKind.dailyNudge) return l10n.nudgeTitle;
  if (entry.loanDue case final due?) {
    return due.lent ? l10n.planLoanReceivable : l10n.planLoanPayable;
  }
  if (entry.moduleDue case final due?) {
    if (due.isSensitive) {
      return '${due.moduleTitle} · ${l10n.plannerPrivateItem}';
    }
    final label = due.label;
    if (entry.title.isEmpty) return label ?? due.moduleTitle;
    return label == null ? entry.title : '${entry.title} · $label';
  }
  if (entry.title.isNotEmpty) return entry.title;
  final note = entry.note;
  if (note != null) return l10n.noteType(note.type.wireName);
  return l10n.planScheduledNote;
}

/// Shared source accent color (module's own hue when coming from a module).
Color nexPlanEntryColor(BuildContext context, PlanAgendaEntry entry) {
  if (entry.isOverdue) return Theme.of(context).colorScheme.error;
  if (entry.moduleDue case final due?) {
    return nexModuleAccent(context, due.moduleId);
  }
  return nexPlanKindStyle(context, entry.kind).color;
}

/// Shared source icon (module's own icon when coming from a module).
IconData nexPlanEntryIcon(PlanAgendaEntry entry, BuildContext context) {
  if (entry.isAdvanceAlert) return Icons.notifications_none_outlined;
  if (entry.moduleDue case final due?) {
    final mod = nexModulesById[due.moduleId];
    if (mod != null) return mod.icon;
  }
  return nexPlanKindStyle(context, entry.kind).icon;
}

/// Shared short source label for pills and captions.
String nexPlanEntrySourceLabel(BuildContext context, PlanAgendaEntry entry) {
  if (entry.moduleDue case final due?) return due.moduleTitle;
  return nexPlanKindStyle(context, entry.kind).shortLabel;
}

/// Short localized span such as `1h 30m` or `۱ ساعت و ۳۰ دقیقه`.
String nexPlanFormatSpan(AppLocalizations l10n, Duration duration) {
  final persian = l10n.localeName.startsWith('fa');
  final mins = duration.inMinutes;
  if (mins < 60) return l10n.plannerDurationMin(mins);
  final h = mins ~/ 60;
  final m = mins % 60;
  if (persian) {
    final hs = nexDigits('$h', persian: true);
    if (m == 0) return '$hs ساعت';
    return '$hs ساعت و ${nexDigits('$m', persian: true)} دقیقه';
  }
  if (m == 0) return '${h}h';
  return '${h}h ${m}m';
}

/// Explicit confirmation dialog before moving a mutable plan entry.
Future<bool> nexConfirmPlanMove(
  BuildContext context, {
  required String title,
  required DateTime from,
  required DateTime to,
  required bool solar,
}) async {
  final l10n = AppLocalizations.of(context);
  final persian = l10n.localeName.startsWith('fa');
  final fromLabel = nexReadableDate(
    from,
    solar: solar,
    persian: persian,
    time: true,
  );
  final toLabel = nexReadableDate(
    to,
    solar: solar,
    persian: persian,
    time: true,
  );
  final ok = await nexShowDialog<bool>(
    context: context,
    builder: (dialog) => NexAlertDialog(
      title: Text(l10n.plannerRescheduleConfirmTitle),
      content: NexDialogBody(
        child: Text(
          l10n.plannerRescheduleConfirmBody(title, fromLabel, toLabel),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(dialog, false),
          child: Text(l10n.plannerKeepButton),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(dialog, true),
          child: Text(l10n.plannerMoveConfirmButton),
        ),
      ],
    ),
  );
  return ok == true;
}

/// Expandable month calendar sheet used as a navigation compass rather than a
/// dominant top block.
Future<DateTime?> nexShowPlannerMonthSheet(
  BuildContext context, {
  required DateTime selectedDay,
  required DateTime today,
  required bool solar,
  required bool showSecondary,
  required Map<DateTime, List<PlanAgendaEntry>> byDay,
  required Future<Map<DateTime, List<PlanAgendaEntry>>> Function(
    DateTime from,
    DateTime to,
  )
  loadMonth,
}) => nexShowSheet<DateTime>(
  context: context,
  builder: (_) => _PlannerMonthSheet(
    initialSelected: selectedDay,
    today: today,
    solar: solar,
    showSecondary: showSecondary,
    initialByDay: byDay,
    loadMonth: loadMonth,
  ),
);

class _PlannerMonthSheet extends StatefulWidget {
  const _PlannerMonthSheet({
    required this.initialSelected,
    required this.today,
    required this.solar,
    required this.showSecondary,
    required this.initialByDay,
    required this.loadMonth,
  });

  final DateTime initialSelected;
  final DateTime today;
  final bool solar;
  final bool showSecondary;
  final Map<DateTime, List<PlanAgendaEntry>> initialByDay;
  final Future<Map<DateTime, List<PlanAgendaEntry>>> Function(
    DateTime from,
    DateTime to,
  )
  loadMonth;

  @override
  State<_PlannerMonthSheet> createState() => _PlannerMonthSheetState();
}

class _PlannerMonthSheetState extends State<_PlannerMonthSheet> {
  late DateTime _anchor = DateUtils.dateOnly(widget.initialSelected);
  late Map<DateTime, List<PlanAgendaEntry>> _byDay = widget.initialByDay;
  bool _loading = false;

  (DateTime, DateTime) _monthBounds(DateTime anchor) {
    if (widget.solar) {
      final p = nexPersianDate(anchor);
      final first = nexGregorianDate(p.year, p.month, 1);
      final days = nexPersianMonthDays(p.year, p.month);
      return (first, DateTime(first.year, first.month, first.day + days - 1));
    }
    final first = DateTime(anchor.year, anchor.month);
    return (
      first,
      DateTime(
        first.year,
        first.month,
        DateUtils.getDaysInMonth(first.year, first.month),
      ),
    );
  }

  DateTime _weekStart(DateTime day) {
    final first = widget.solar ? DateTime.saturday : DateTime.monday;
    final back = (day.weekday - first) % 7;
    return DateTime(day.year, day.month, day.day - back);
  }

  Future<void> _step(int direction) async {
    DateTime next;
    if (widget.solar) {
      final p = nexPersianDate(_anchor);
      var m = p.month + direction;
      var y = p.year;
      if (m < 1) {
        m = 12;
        y--;
      } else if (m > 12) {
        m = 1;
        y++;
      }
      next = nexGregorianDate(y, m, 1);
    } else {
      next = DateTime(_anchor.year, _anchor.month + direction);
    }
    setState(() {
      _anchor = next;
      _loading = true;
    });
    final (from, to) = _monthBounds(next);
    final loaded = await widget.loadMonth(from, to);
    if (!mounted) return;
    setState(() {
      _byDay = {..._byDay, ...loaded};
      _loading = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final l10n = AppLocalizations.of(context);
    final persian = l10n.localeName.startsWith('fa');
    final (from, to) = _monthBounds(_anchor);
    final monthTitle = widget.solar
        ? '${nexCalendarMonthName(nexPersianDate(from).month, solar: true, persian: persian)} '
              '${nexDigits('${nexPersianDate(from).year}', persian: persian)}'
        : nexDigits(
            MaterialLocalizations.of(context).formatMonthYear(from),
            persian: persian,
          );
    final secondaryHint = widget.showSecondary
        ? planSecondaryMonthLabel(
            from,
            to,
            primarySolar: widget.solar,
            persian: persian,
          )
        : null;
    final start = _weekStart(from);
    final days = <DateTime>[
      for (
        var d = start;
        !d.isAfter(to);
        d = DateTime(d.year, d.month, d.day + 1)
      )
        d,
    ];
    while (days.length % 7 != 0) {
      final last = days.last;
      days.add(DateTime(last.year, last.month, last.day + 1));
    }
    final narrow = MaterialLocalizations.of(context).narrowWeekdays;
    final firstIndex = widget.solar ? 6 : 1;
    final today = DateUtils.dateOnly(widget.today);

    return SingleChildScrollView(
      padding: const EdgeInsetsDirectional.fromSTEB(
        NexSpacing.md,
        NexSpacing.xs,
        NexSpacing.md,
        NexSpacing.lg,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(monthTitle, style: theme.textTheme.titleLarge),
                    if (secondaryHint != null)
                      Text(
                        secondaryHint,
                        style: theme.textTheme.labelMedium?.copyWith(
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                  ],
                ),
              ),
              IconButton(
                tooltip: l10n.planPreviousPeriod,
                icon: const Icon(Icons.navigate_before),
                onPressed: () => unawaited(_step(-1)),
              ),
              IconButton(
                tooltip: l10n.planNextPeriod,
                icon: const Icon(Icons.navigate_next),
                onPressed: () => unawaited(_step(1)),
              ),
            ],
          ),
          const SizedBox(height: NexSpacing.sm),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                ActionChip(
                  label: Text(l10n.plannerJumpToToday),
                  onPressed: () => Navigator.pop(context, today),
                ),
                const SizedBox(width: NexSpacing.sm),
                ActionChip(
                  label: Text(l10n.remindDayTomorrow),
                  onPressed: () => Navigator.pop(
                    context,
                    DateTime(today.year, today.month, today.day + 1),
                  ),
                ),
                const SizedBox(width: NexSpacing.sm),
                ActionChip(
                  label: Text(l10n.plannerNextWeekJump),
                  onPressed: () => Navigator.pop(
                    context,
                    DateTime(today.year, today.month, today.day + 7),
                  ),
                ),
              ],
            ),
          ),
          if (_loading) ...[
            const SizedBox(height: NexSpacing.xs),
            LinearProgressIndicator(
              value: MediaQuery.disableAnimationsOf(context) ? 0.5 : null,
            ),
          ],
          const SizedBox(height: NexSpacing.sm),
          Row(
            children: [
              for (var i = 0; i < 7; i++)
                Expanded(
                  child: Center(
                    child: Text(
                      narrow[(firstIndex + i) % 7],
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
          for (var row = 0; row < days.length ~/ 7; row++)
            Row(
              children: [
                for (final day in days.skip(row * 7).take(7))
                  Expanded(
                    child: _monthCell(
                      context,
                      day,
                      inRange: !day.isBefore(from) && !day.isAfter(to),
                      isSelected: DateUtils.isSameDay(
                        day,
                        widget.initialSelected,
                      ),
                      isToday: DateUtils.isSameDay(day, today),
                      load: planDayLoad(_byDay[day] ?? const []),
                      persian: persian,
                    ),
                  ),
              ],
            ),
        ],
      ),
    );
  }

  Widget _monthCell(
    BuildContext context,
    DateTime day, {
    required bool inRange,
    required bool isSelected,
    required bool isToday,
    required PlanDayLoad load,
    required bool persian,
  }) {
    if (!inRange) return const SizedBox(height: nexMinTapTarget);
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final dayNum = widget.solar ? nexPersianDate(day).day : day.day;
    final dotColor = isSelected
        ? scheme.onPrimary
        : switch (load.level) {
            PlanLoadLevel.busy => NexHue.amber.on(context),
            PlanLoadLevel.balanced => scheme.primary,
            PlanLoadLevel.light => NexHue.teal.on(context),
            PlanLoadLevel.free => Colors.transparent,
          };
    final bg = isSelected
        ? scheme.primary
        : isToday
        ? scheme.primaryContainer
        : load.level == PlanLoadLevel.busy
        ? NexHue.amber.on(context).withValues(alpha: 0.12)
        : Colors.transparent;
    final fg = isSelected
        ? scheme.onPrimary
        : isToday
        ? scheme.onPrimaryContainer
        : scheme.onSurface;
    return Semantics(
      button: true,
      excludeSemantics: true,
      selected: isSelected,
      label:
          '${nexDigits('$dayNum', persian: persian)}, '
          '${nexDigits('${load.totalCount}', persian: persian)}',
      onTap: () => Navigator.pop(context, day),
      child: InkWell(
        borderRadius: BorderRadius.circular(NexRadius.md),
        onTap: () => Navigator.pop(context, day),
        child: Container(
          height: nexMinTapTarget,
          margin: const EdgeInsets.all(2),
          decoration: BoxDecoration(
            color: bg,
            borderRadius: BorderRadius.circular(NexRadius.md),
          ),
          alignment: Alignment.center,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                nexDigits('$dayNum', persian: persian),
                style: theme.textTheme.titleSmall?.copyWith(
                  color: fg,
                  fontWeight: isSelected || isToday ? FontWeight.w700 : null,
                ),
              ),
              const SizedBox(height: 2),
              Container(
                width: 5,
                height: 5,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: load.totalCount > 0 ? dotColor : Colors.transparent,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Choice returned by [nexShowPlannerQuickAddSheet].
enum PlannerQuickAddKind { reminder, recurring, scheduledNote }

class PlannerQuickAddResult {
  const PlannerQuickAddResult({
    required this.kind,
    required this.title,
    required this.when,
    this.repeat = NoteRepeat.once,
  });

  final PlannerQuickAddKind kind;
  final String title;
  final DateTime when;
  final NoteRepeat repeat;
}

/// Fast single-step creator opened by the `+` FAB or a free slot in Timeline.
Future<PlannerQuickAddResult?> nexShowPlannerQuickAddSheet(
  BuildContext context, {
  required DateTime initialDate,
  required TimeOfDay initialTime,
  required bool solar,
  required DateTime now,
}) => nexShowSheet<PlannerQuickAddResult>(
  context: context,
  builder: (_) => _PlannerQuickAddSheet(
    initialDate: initialDate,
    initialTime: initialTime,
    solar: solar,
    now: now,
  ),
);

class _PlannerQuickAddSheet extends StatefulWidget {
  const _PlannerQuickAddSheet({
    required this.initialDate,
    required this.initialTime,
    required this.solar,
    required this.now,
  });

  final DateTime initialDate;
  final TimeOfDay initialTime;
  final bool solar;
  final DateTime now;

  @override
  State<_PlannerQuickAddSheet> createState() => _PlannerQuickAddSheetState();
}

class _PlannerQuickAddSheetState extends State<_PlannerQuickAddSheet> {
  final _controller = TextEditingController();
  late DateTime _day = DateUtils.dateOnly(widget.initialDate);
  late TimeOfDay _time = widget.initialTime;
  PlannerQuickAddKind _kind = PlannerQuickAddKind.reminder;
  NoteRepeat _repeat = NoteRepeat.once;
  bool _manualDate = false;
  bool _manualTime = false;
  bool _manualKind = false;
  String? _error;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  DateTime _effectiveDay(ParsedQuickEntry parsed) =>
      !_manualDate && parsed.day != null ? parsed.day! : _day;

  TimeOfDay _effectiveTime(ParsedQuickEntry parsed) =>
      !_manualTime && parsed.hasTime
      ? TimeOfDay(hour: parsed.hour!, minute: parsed.minute!)
      : _time;

  PlannerQuickAddKind _effectiveKind(ParsedQuickEntry parsed) =>
      !_manualKind && parsed.suggestRecurring
      ? PlannerQuickAddKind.recurring
      : _kind;

  Future<void> _pickDate(DateTime current) async {
    final now = DateTime.now();
    final picked = await nexPickDate(
      context,
      initial: current,
      first: DateTime(now.year - 1),
      last: DateTime(now.year + 5),
      solar: widget.solar,
    );
    if (picked == null || !mounted) return;
    setState(() {
      _day = DateUtils.dateOnly(picked);
      _manualDate = true;
    });
  }

  Future<void> _pickTime(TimeOfDay current) async {
    final picked = await nexPickTime(context, initial: current);
    if (picked == null || !mounted) return;
    setState(() {
      _time = picked;
      _manualTime = true;
    });
  }

  void _submit() {
    final l10n = AppLocalizations.of(context);
    final raw = _controller.text.trim();
    if (raw.isEmpty) {
      setState(() => _error = l10n.plannerQuickAddEmpty);
      return;
    }
    final parsed = planParseQuickEntry(raw, anchorDay: _day, now: widget.now);
    final d = _effectiveDay(parsed);
    final t = _effectiveTime(parsed);
    final kind = _effectiveKind(parsed);
    var when = DateTime(d.year, d.month, d.day, t.hour, t.minute);
    if (kind == PlannerQuickAddKind.scheduledNote &&
        !when.isAfter(DateTime.now())) {
      setState(() => _error = l10n.remindPast);
      return;
    }
    final repeat = parsed.repeat != NoteRepeat.once ? parsed.repeat : _repeat;
    Navigator.pop(
      context,
      PlannerQuickAddResult(
        kind: kind,
        title: raw,
        when: when,
        repeat: kind == PlannerQuickAddKind.reminder ? repeat : NoteRepeat.once,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final l10n = AppLocalizations.of(context);
    final persian = l10n.localeName.startsWith('fa');
    final parsed = planParseQuickEntry(
      _controller.text,
      anchorDay: _day,
      now: widget.now,
    );
    final day = _effectiveDay(parsed);
    final time = _effectiveTime(parsed);
    final kind = _effectiveKind(parsed);
    final dateText = nexReadableDate(
      day,
      solar: widget.solar,
      persian: persian,
    );
    final timeText = nexDigits(
      MaterialLocalizations.of(context).formatTimeOfDay(
        time,
        alwaysUse24HourFormat: MediaQuery.alwaysUse24HourFormatOf(context),
      ),
      persian: persian,
    );

    return SingleChildScrollView(
      padding: EdgeInsetsDirectional.fromSTEB(
        NexSpacing.md,
        NexSpacing.xs,
        NexSpacing.md,
        NexSpacing.md + MediaQuery.viewInsetsOf(context).bottom,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(l10n.plannerQuickAddTitle, style: theme.textTheme.titleLarge),
          const SizedBox(height: NexSpacing.sm),
          NexAutoDirection(
            controller: _controller,
            builder: (context, direction) => TextField(
              key: const ValueKey('planner-quick-add-input'),
              controller: _controller,
              textDirection: direction,
              autofocus: true,
              textInputAction: TextInputAction.done,
              onChanged: (_) => setState(() => _error = null),
              onSubmitted: (_) => _submit(),
              decoration: InputDecoration(
                hintText: l10n.plannerQuickAddHint,
                errorText: _error,
              ),
            ),
          ),
          const SizedBox(height: NexSpacing.sm),
          NexAdaptiveSegments<PlannerQuickAddKind>(
            segments: [
              ButtonSegment(
                value: PlannerQuickAddKind.reminder,
                label: Text(l10n.plannerQuickAddTypeReminder),
              ),
              ButtonSegment(
                value: PlannerQuickAddKind.recurring,
                label: Text(l10n.plannerQuickAddTypeRecurring),
              ),
              ButtonSegment(
                value: PlannerQuickAddKind.scheduledNote,
                label: Text(l10n.plannerQuickAddTypeScheduled),
              ),
            ],
            selected: {kind},
            onSelectionChanged: (next) => setState(() {
              _kind = next.first;
              _manualKind = true;
              _error = null;
            }),
          ),
          const SizedBox(height: NexSpacing.sm),
          Wrap(
            spacing: NexSpacing.sm,
            runSpacing: NexSpacing.xs,
            children: [
              ActionChip(
                avatar: Icon(
                  Icons.event_outlined,
                  size: 16,
                  color: scheme.primary,
                ),
                label: Text(dateText),
                onPressed: () => unawaited(_pickDate(day)),
              ),
              ActionChip(
                avatar: Icon(
                  Icons.schedule_outlined,
                  size: 16,
                  color: scheme.primary,
                ),
                label: Text(timeText),
                onPressed: () => unawaited(_pickTime(time)),
              ),
              if (kind == PlannerQuickAddKind.reminder)
                ActionChip(
                  avatar: Icon(
                    Icons.repeat_outlined,
                    size: 16,
                    color: scheme.onSurfaceVariant,
                  ),
                  label: Text(switch (_repeat) {
                    NoteRepeat.once => l10n.plannerQuickAddRepeatOnce,
                    NoteRepeat.daily => l10n.plannerQuickAddRepeatDaily,
                    NoteRepeat.weekly => l10n.plannerQuickAddRepeatWeekly,
                  }),
                  onPressed: () => setState(() {
                    _repeat = switch (_repeat) {
                      NoteRepeat.once => NoteRepeat.daily,
                      NoteRepeat.daily => NoteRepeat.weekly,
                      NoteRepeat.weekly => NoteRepeat.once,
                    };
                  }),
                ),
            ],
          ),
          const SizedBox(height: NexSpacing.md),
          FilledButton.icon(
            key: const ValueKey('planner-quick-add-submit'),
            onPressed: _submit,
            icon: const Icon(Icons.add),
            label: Text(l10n.plannerQuickAddSubmit),
          ),
        ],
      ),
    );
  }
}

/// Reschedule sheet proposing safe destinations, always gated by explicit
/// confirmation before mutating any record.
Future<DateTime?> nexShowPlannerRescheduleSheet(
  BuildContext context, {
  required PlanAgendaEntry entry,
  required List<PlanAgendaEntry> selectedDayEntries,
  required DateTime now,
  required bool solar,
}) async {
  final l10n = AppLocalizations.of(context);
  final persian = l10n.localeName.startsWith('fa');
  final title = nexPlanEntryTitle(l10n, entry);
  final today = DateUtils.dateOnly(now);
  final plusHour = entry.at.add(const Duration(hours: 1));
  final tonight = DateTime(today.year, today.month, today.day, 20, 30);
  final tomorrow = DateTime(
    today.year,
    today.month,
    today.day + 1,
    entry.at.hour,
    entry.at.minute,
  );
  final nextWeek = DateTime(
    entry.at.year,
    entry.at.month,
    entry.at.day + 7,
    entry.at.hour,
    entry.at.minute,
  );
  final firstFree = planFindFirstFreeSlot(
    selectedDayEntries,
    day: today,
    after: now.add(const Duration(minutes: 15)),
    ignoreEntryId: entry.id,
  );

  final picked = await nexShowSheet<Object>(
    context: context,
    builder: (ctx) {
      final theme = Theme.of(ctx);
      final scheme = theme.colorScheme;
      final options = <(String, DateTime)>[
        (l10n.plannerReschedulePlusHour, plusHour),
        if (tonight.isAfter(now)) (l10n.plannerRescheduleTonight, tonight),
        (l10n.plannerRescheduleTomorrow, tomorrow),
        (l10n.plannerRescheduleNextWeek, nextWeek),
        if (firstFree != null) (l10n.plannerRescheduleFirstFree, firstFree),
      ];
      return SingleChildScrollView(
        padding: const EdgeInsetsDirectional.fromSTEB(
          NexSpacing.md,
          NexSpacing.xs,
          NexSpacing.md,
          NexSpacing.lg,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              l10n.plannerRescheduleTitle,
              style: theme.textTheme.titleLarge,
            ),
            const SizedBox(height: NexSpacing.xs),
            Text(
              title,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              textDirection: nexDirectionOf(title),
              style: theme.textTheme.bodyMedium?.copyWith(
                color: scheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: NexSpacing.sm),
            for (final (label, target) in options)
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: Icon(Icons.schedule_outlined, color: scheme.primary),
                title: Text(label),
                subtitle: Text(
                  nexReadableDate(
                    target,
                    solar: solar,
                    persian: persian,
                    time: true,
                  ),
                ),
                onTap: () => Navigator.pop(ctx, target),
              ),
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: Icon(Icons.event_outlined, color: scheme.primary),
              title: Text(l10n.plannerReschedulePick),
              onTap: () => Navigator.pop(ctx, 'pick'),
            ),
          ],
        ),
      );
    },
  );
  if (!context.mounted || picked == null) return null;

  DateTime? target;
  if (picked is DateTime) {
    target = picked;
  } else if (picked == 'pick') {
    final day = await nexPickDate(
      context,
      initial: entry.at,
      first: DateTime(now.year - 1),
      last: DateTime(now.year + 5),
      solar: solar,
    );
    if (day == null || !context.mounted) return null;
    final time = await nexPickTime(
      context,
      initial: TimeOfDay.fromDateTime(entry.at),
    );
    if (time == null || !context.mounted) return null;
    target = DateTime(day.year, day.month, day.day, time.hour, time.minute);
  }
  if (target == null || !context.mounted) return null;

  final confirmed = await nexConfirmPlanMove(
    context,
    title: title,
    from: entry.at,
    to: target,
    solar: solar,
  );
  return confirmed ? target : null;
}

/// Review sheet for overlapping timed plans. Sensitive/module items are
/// flagged as protected and never auto-shifted.
Future<void> nexShowPlannerConflictSheet(
  BuildContext context, {
  required PlanConflicts conflicts,
  required bool solar,
  required Future<void> Function(PlanAgendaEntry entry, DateTime target)
  onMoveConfirmed,
  required Future<void> Function(PlanAgendaEntry entry) onOpenEntry,
}) => nexShowSheet<void>(
  context: context,
  builder: (ctx) {
    final theme = Theme.of(ctx);
    final scheme = theme.colorScheme;
    final l10n = AppLocalizations.of(ctx);
    final persian = l10n.localeName.startsWith('fa');
    return SingleChildScrollView(
      padding: const EdgeInsetsDirectional.fromSTEB(
        NexSpacing.md,
        NexSpacing.xs,
        NexSpacing.md,
        NexSpacing.lg,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(l10n.plannerConflictTitle, style: theme.textTheme.titleLarge),
          const SizedBox(height: NexSpacing.xs),
          Text(
            l10n.plannerConflictSubtitle,
            style: theme.textTheme.bodySmall?.copyWith(
              color: scheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: NexSpacing.md),
          for (final pair in conflicts.pairs) ...[
            NexSurface(
              color: scheme.surfaceContainerLow,
              borderRadius: BorderRadius.circular(NexRadius.lg),
              padding: const EdgeInsets.all(NexSpacing.md),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _conflictLine(ctx, l10n, pair.first, onOpenEntry),
                  const SizedBox(height: NexSpacing.xs),
                  _conflictLine(ctx, l10n, pair.second, onOpenEntry),
                  const SizedBox(height: NexSpacing.sm),
                  if (pair.movable case final movable?)
                    if (pair.suggestedAt case final target?)
                      Align(
                        alignment: AlignmentDirectional.centerEnd,
                        child: FilledButton.tonalIcon(
                          icon: const Icon(Icons.more_time),
                          label: Text(
                            l10n.plannerConflictMoveAction(
                              nexDueClock(ctx, target),
                            ),
                          ),
                          onPressed: () async {
                            final ok = await nexConfirmPlanMove(
                              ctx,
                              title: nexPlanEntryTitle(l10n, movable),
                              from: movable.at,
                              to: target,
                              solar: solar,
                            );
                            if (!ok || !ctx.mounted) return;
                            Navigator.pop(ctx);
                            await onMoveConfirmed(movable, target);
                          },
                        ),
                      )
                    else
                      Text(
                        l10n.plannerConflictNoSlot,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: scheme.onSurfaceVariant,
                        ),
                      )
                  else
                    Text(
                      l10n.plannerConflictProtected,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: NexHue.amber.on(ctx),
                      ),
                    ),
                  if (pair.suggestedAt case final slot?
                      when pair.movable != null)
                    Padding(
                      padding: const EdgeInsets.only(top: NexSpacing.xs),
                      child: Text(
                        l10n.plannerConflictSuggested(
                          nexReadableDate(
                            slot,
                            solar: solar,
                            persian: persian,
                            time: true,
                          ),
                        ),
                        style: theme.textTheme.labelSmall?.copyWith(
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(height: NexSpacing.sm),
          ],
        ],
      ),
    );
  },
);

Widget _conflictLine(
  BuildContext context,
  AppLocalizations l10n,
  PlanAgendaEntry entry,
  Future<void> Function(PlanAgendaEntry entry) onOpenEntry,
) {
  final scheme = Theme.of(context).colorScheme;
  final title = nexPlanEntryTitle(l10n, entry);
  final protected = isPlanEntrySensitive(entry) || entry.moduleDue != null;
  return InkWell(
    borderRadius: BorderRadius.circular(NexRadius.sm),
    onTap: () {
      Navigator.pop(context);
      unawaited(onOpenEntry(entry));
    },
    child: Padding(
      padding: const EdgeInsets.symmetric(vertical: NexSpacing.xs),
      child: Row(
        children: [
          Icon(
            protected ? Icons.lock_outline : nexPlanEntryIcon(entry, context),
            size: 18,
            color: nexPlanEntryColor(context, entry),
          ),
          const SizedBox(width: NexSpacing.sm),
          Expanded(
            child: Text(
              title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textDirection: nexDirectionOf(title),
              style: Theme.of(context).textTheme.bodyMedium
                  ?.copyWith(fontWeight: FontWeight.w600),
            ),
          ),
          const SizedBox(width: NexSpacing.sm),
          Text(
            nexDueClock(context, entry.at),
            style: Theme.of(context).textTheme.labelMedium
                ?.copyWith(color: scheme.onSurfaceVariant),
          ),
        ],
      ),
    ),
  );
}

/// Overdue review sheet cleanly separating movable core items from protected
/// sensitive/module dates.
Future<void> nexShowPlannerOverdueSheet(
  BuildContext context, {
  required PlanOverdueBuckets buckets,
  required DateTime today,
  required bool solar,
  required Future<void> Function(
    List<PlanAgendaEntry> entries, {
    required bool toTomorrow,
  })
  onBulkMoveConfirmed,
  required Future<void> Function(PlanAgendaEntry entry) onOpenEntry,
}) => nexShowSheet<void>(
  context: context,
  builder: (_) => _PlannerOverdueSheet(
    buckets: buckets,
    today: today,
    solar: solar,
    onBulkMoveConfirmed: onBulkMoveConfirmed,
    onOpenEntry: onOpenEntry,
  ),
);

class _PlannerOverdueSheet extends StatefulWidget {
  const _PlannerOverdueSheet({
    required this.buckets,
    required this.today,
    required this.solar,
    required this.onBulkMoveConfirmed,
    required this.onOpenEntry,
  });

  final PlanOverdueBuckets buckets;
  final DateTime today;
  final bool solar;
  final Future<void> Function(
    List<PlanAgendaEntry> entries, {
    required bool toTomorrow,
  })
  onBulkMoveConfirmed;
  final Future<void> Function(PlanAgendaEntry entry) onOpenEntry;

  @override
  State<_PlannerOverdueSheet> createState() => _PlannerOverdueSheetState();
}

class _PlannerOverdueSheetState extends State<_PlannerOverdueSheet> {
  late final Set<String> _selected = {
    for (final entry in widget.buckets.movable) entry.id,
  };

  Future<void> _moveSelected({required bool toTomorrow}) async {
    final l10n = AppLocalizations.of(context);
    final chosen = [
      for (final entry in widget.buckets.movable)
        if (_selected.contains(entry.id)) entry,
    ];
    if (chosen.isEmpty) return;
    final targetLabel = toTomorrow
        ? l10n.remindDayTomorrow
        : l10n.remindDayToday;
    final ok = await nexShowDialog<bool>(
      context: context,
      builder: (dialog) => NexAlertDialog(
        title: Text(l10n.plannerRescheduleConfirmTitle),
        content: NexDialogBody(
          child: Text(
            l10n.plannerOverdueMoveConfirm(chosen.length, targetLabel),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialog, false),
            child: Text(l10n.cancel),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialog, true),
            child: Text(l10n.plannerMoveConfirmButton),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    Navigator.pop(context);
    await widget.onBulkMoveConfirmed(chosen, toTomorrow: toTomorrow);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final l10n = AppLocalizations.of(context);
    final persian = l10n.localeName.startsWith('fa');
    final (:publicEntries, :privateGroups) = planPartitionPrivacy(
      widget.buckets.protected,
    );

    return SingleChildScrollView(
      padding: const EdgeInsetsDirectional.fromSTEB(
        NexSpacing.md,
        NexSpacing.xs,
        NexSpacing.md,
        NexSpacing.lg,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(l10n.plannerOverdueTitle, style: theme.textTheme.titleLarge),
          const SizedBox(height: NexSpacing.xs),
          Text(
            l10n.plannerOverdueSubtitle,
            style: theme.textTheme.bodySmall?.copyWith(
              color: scheme.onSurfaceVariant,
            ),
          ),
          if (widget.buckets.isEmpty) ...[
            const SizedBox(height: NexSpacing.lg),
            Text(
              l10n.plannerOverdueNone,
              textAlign: TextAlign.center,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: scheme.onSurfaceVariant,
              ),
            ),
          ],
          if (widget.buckets.movable.isNotEmpty) ...[
            const SizedBox(height: NexSpacing.md),
            Text(
              l10n.plannerOverdueMovableHeading,
              style: theme.textTheme.labelLarge?.copyWith(
                color: scheme.onSurfaceVariant,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: NexSpacing.xs),
            for (final entry in widget.buckets.movable)
              CheckboxListTile(
                contentPadding: EdgeInsets.zero,
                value: _selected.contains(entry.id),
                onChanged: (checked) => setState(() {
                  if (checked == true) {
                    _selected.add(entry.id);
                  } else {
                    _selected.remove(entry.id);
                  }
                }),
                title: Text(
                  nexPlanEntryTitle(l10n, entry),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  textDirection: nexDirectionOf(nexPlanEntryTitle(l10n, entry)),
                ),
                subtitle: Text(
                  nexReadableDate(
                    entry.at,
                    solar: widget.solar,
                    persian: persian,
                    time: !entry.isDateOnly,
                  ),
                ),
              ),
            const SizedBox(height: NexSpacing.sm),
            Row(
              children: [
                Expanded(
                  child: FilledButton(
                    onPressed: _selected.isEmpty
                        ? null
                        : () => unawaited(_moveSelected(toTomorrow: false)),
                    child: Text(l10n.plannerOverdueMoveSelectedToday),
                  ),
                ),
                const SizedBox(width: NexSpacing.sm),
                Expanded(
                  child: FilledButton.tonal(
                    onPressed: _selected.isEmpty
                        ? null
                        : () => unawaited(_moveSelected(toTomorrow: true)),
                    child: Text(l10n.plannerOverdueMoveSelectedTomorrow),
                  ),
                ),
              ],
            ),
          ],
          if (widget.buckets.protected.isNotEmpty) ...[
            const SizedBox(height: NexSpacing.lg),
            Text(
              l10n.plannerOverdueProtectedHeading,
              style: theme.textTheme.labelLarge?.copyWith(
                color: scheme.onSurfaceVariant,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: NexSpacing.xs),
            Text(
              l10n.plannerDueSensitiveNote,
              style: theme.textTheme.bodySmall?.copyWith(
                color: scheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: NexSpacing.xs),
            for (final group in privateGroups)
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: Icon(
                  Icons.lock_outline,
                  color: nexModuleAccent(context, group.moduleId),
                ),
                title: Text(group.moduleTitle),
                subtitle: Text(l10n.plannerPrivateCount(group.count)),
                trailing: const Icon(Icons.navigate_next),
                onTap: () {
                  final match = widget.buckets.protected.firstWhere(
                    (e) => e.moduleDue?.moduleId == group.moduleId,
                  );
                  Navigator.pop(context);
                  unawaited(widget.onOpenEntry(match));
                },
              ),
            for (final entry in publicEntries)
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: Icon(
                  nexPlanEntryIcon(entry, context),
                  color: nexPlanEntryColor(context, entry),
                ),
                title: Text(
                  nexPlanEntryTitle(l10n, entry),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  textDirection: nexDirectionOf(nexPlanEntryTitle(l10n, entry)),
                ),
                subtitle: Text(
                  nexReadableDate(
                    entry.at,
                    solar: widget.solar,
                    persian: persian,
                    time: !entry.isDateOnly,
                  ),
                ),
                trailing: const Icon(Icons.navigate_next),
                onTap: () {
                  Navigator.pop(context);
                  unawaited(widget.onOpenEntry(entry));
                },
              ),
          ],
        ],
      ),
    );
  }
}
