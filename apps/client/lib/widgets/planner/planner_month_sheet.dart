import 'dart:async';

import 'package:flutter/material.dart';
import 'package:nex_ui/nex_ui.dart';

import '../../l10n/app_localizations.dart';
import '../../platform/display_date.dart';
import '../nex_dialog.dart';
import '../nex_shelf.dart';
import '../plan_calendar_model.dart';
import 'planner_logic.dart';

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
  int _loadGen = 0;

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
    final gen = ++_loadGen;
    setState(() {
      _anchor = next;
      _loading = true;
    });
    final (from, to) = _monthBounds(next);
    try {
      final loaded = await widget.loadMonth(from, to);
      if (!mounted || gen != _loadGen) return;
      setState(() {
        _byDay = {..._byDay, ...loaded};
        _loading = false;
      });
    } catch (_) {
      if (mounted && gen == _loadGen) setState(() => _loading = false);
    }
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
