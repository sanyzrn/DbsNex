import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/gestures.dart' show DragStartBehavior;
import 'package:flutter/material.dart';
import 'package:intl/intl.dart' show DateFormat;
import 'package:nex_core/nex_core.dart' show NoteRepeat;
import 'package:nex_ui/nex_ui.dart';

import '../../l10n/app_localizations.dart';
import '../../modules/module_registry.dart';
import '../../modules/nex_stored_module.dart';
import '../../platform/display_date.dart';
import '../../platform/nex_services.dart';
import '../due_label.dart';
import '../nex_dialog.dart';
import '../nex_shelf.dart' show NexHue;
import '../plan_calendar_model.dart';
import 'planner_entry_style.dart';
import 'planner_logic.dart';
import 'planner_module_loader.dart';

part 'planner_month_data.dart';
part 'planner_month_agenda.dart';
part 'planner_month_panel.dart';
part 'planner_month_filters.dart';

/// Only choosing a day returns a date to Plan.
Future<DateTime?> nexShowPlannerMonthSheet(
  BuildContext context, {
  NexServices? services,
  DateTime Function()? clock,
  Future<void> Function(PlanAgendaEntry)? openEntry,
  Future<void> Function(PlanPrivateGroup)? openPrivate,
  required DateTime selectedDay,
  required DateTime today,
  required bool solar,
  required bool showSecondary,
  required PlanMonthDays byDay,
  required Future<PlanMonthDays> Function(DateTime from, DateTime to) loadMonth,
}) => nexShowSheet<DateTime>(
  context: context,
  contentHandlesDrag: true,
  builder: (_) => _PlannerMonthSheet(
    services: services,
    clock: clock,
    openEntry: openEntry,
    openPrivate: openPrivate,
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
    required this.services,
    required this.clock,
    required this.openEntry,
    required this.openPrivate,
    required this.initialSelected,
    required this.today,
    required this.solar,
    required this.showSecondary,
    required this.initialByDay,
    required this.loadMonth,
  });

  final NexServices? services;
  final DateTime Function()? clock;
  final Future<void> Function(PlanAgendaEntry)? openEntry;
  final Future<void> Function(PlanPrivateGroup)? openPrivate;
  final DateTime initialSelected;
  final DateTime today;
  final bool solar;
  final bool showSecondary;
  final PlanMonthDays initialByDay;
  final Future<PlanMonthDays> Function(DateTime from, DateTime to) loadMonth;

  @override
  State<_PlannerMonthSheet> createState() => _PlannerMonthSheetState();
}

class _PlannerMonthSheetState extends State<_PlannerMonthSheet>
    with WidgetsBindingObserver {
  // One virtual page per month. PageView's native drag and page snapping
  // keep both months at the same height while the next one enters naturally.
  static const _startPage = 12000;
  static const _pageCount = _startPage * 2 + 1;
  final PageController _pages = PageController(initialPage: _startPage);
  int _page = _startPage;
  DateTime get _anchor => _monthAt(_page);
  late Set<String> _hidden;
  PlanMonthDays _loaded = const {};
  PlanMonthDays _byDay = const {};

  void _project(PlanMonthDays days) {
    _loaded = days;
    _byDay = _visibleMonth(days, _hidden);
    _agenda = null;
  }

  bool _savingFilters = false;

  Future<void> _filters() async {
    await nexShowSheet<void>(
      context: context,
      builder: (_) => _MonthFilters(
        services: widget.services!,
        hidden: _hidden,
        onSave: _saveFilters,
      ),
    );
  }

  // The editor can be dismissed before the write completes. Project the
  // latest loaded month here, independently of the editor's route result.
  Future<bool> _saveFilters(Set<String> choices) async {
    if (!mounted || _savingFilters) return false;
    final hidden = Set<String>.unmodifiable(choices);
    setState(() => _savingFilters = true);
    var saved = false;
    try {
      saved = await widget.services!.preferences.setHiddenMonthSources(hidden);
    } finally {
      if (mounted) {
        setState(() {
          _savingFilters = false;
          if (saved) {
            _hidden = hidden;
            _project(_loaded);
          }
        });
        if (saved) _panel.currentState?.resetScroll();
      }
    }
    return saved;
  }

  List<_MonthRow>? _agenda;
  final _subscriptions = <StreamSubscription<dynamic>>[];
  Timer? _debounce, _minute;
  late DateTime _clockDay;
  bool _background = false;
  bool _incomplete = false, _opening = false;
  final _panel = GlobalKey<_MonthPanelState>();
  DateTime get _now => widget.clock?.call() ?? widget.today;
  bool _loading = false;
  int _loadGen = 0;
  double _reducedDrag = 0;

  @override
  void initState() {
    super.initState();
    final (from, to) = _monthBounds(_anchor);
    _hidden = widget.services?.preferences.hiddenMonthSources ?? const {};
    _project(_monthDays(widget.initialByDay, from, to));
    WidgetsBinding.instance.addObserver(this);
    final services = widget.services;
    if (services != null) {
      services.preferences.addListener(_invalidate);
      _subscriptions.addAll([
        services.planChanges.listen((_) => _invalidate()),
        services.moduleChanges.listen((_) => _invalidate()),
        services.libraryRefreshes.listen((_) => _invalidate()),
        services.cycleChanges.listen((_) => _invalidate()),
      ]);
    }
    if (widget.clock != null) {
      _clockDay = _now;
      _minute = Timer.periodic(const Duration(minutes: 1), (_) {
        if (_opening || _background || !mounted) return;
        final now = _now;
        if (!DateUtils.isSameDay(now, _clockDay)) {
          // A new civil day changes which occurrences modules supply.
          _clockDay = now;
          _invalidate();
        } else if (_panel.currentState?._expanded == true) {
          // Clock labels and deadlines only. Keep the loaded month and rows.
          setState(() {});
        }
      });
    }
    unawaited(_loadCurrent());
  }

  @override
  void dispose() {
    _loadGen++;
    WidgetsBinding.instance.removeObserver(this);
    widget.services?.preferences.removeListener(_invalidate);
    _minute?.cancel();
    _debounce?.cancel();
    for (final sub in _subscriptions) {
      unawaited(sub.cancel());
    }
    _pages.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _background = state != AppLifecycleState.resumed;
    if (_background) {
      _debounce?.cancel();
    } else {
      _clockDay = _now;
      _invalidate();
    }
  }

  void _invalidate() {
    // Returning from details or resuming performs one fresh read.
    if (!mounted || _opening || _background) return;
    ++_loadGen;
    _debounce?.cancel();
    if (!_loading) setState(() => _loading = true);
    _debounce = Timer(NexMotion.fast, () {
      if (mounted) unawaited(_loadCurrent());
    });
  }

  Future<void> _open(_MonthRow row) async {
    if (_opening || _loading) return;
    _opening = true;
    try {
      if (row.group case final group?) {
        await widget.openPrivate?.call(group);
      } else {
        await widget.openEntry?.call(row.entry!);
      }
    } finally {
      _opening = false;
      if (mounted && !_background) await _loadCurrent();
    }
  }

  void _currentMonth() {
    if (!_pages.hasClients) return;
    int number(DateTime d) {
      if (!widget.solar) return d.year * 12 + d.month;
      final p = nexPersianDate(d);
      return p.year * 12 + p.month;
    }

    final delta = number(_now) - number(widget.initialSelected);
    final target = (_startPage + delta).clamp(0, _pageCount - 1);
    if ((target - _page).abs() == 1) {
      _step(target - _page);
    } else {
      _pages.jumpToPage(target);
    }
    _panel.currentState?.resetScroll();
  }

  DateTime _monthAt(int page) {
    final offset = page - _startPage;
    if (!widget.solar) {
      final initial = widget.initialSelected;
      return DateTime(initial.year, initial.month + offset);
    }
    final initial = nexPersianDate(widget.initialSelected);
    final monthIndex = initial.year * 12 + initial.month - 1 + offset;
    return nexGregorianDate(monthIndex ~/ 12, monthIndex % 12 + 1, 1);
  }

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

  void _step(int direction) {
    if (!_pages.hasClients) return;
    final target = (_page + direction).clamp(0, _pageCount - 1).toInt();
    if (target == _page) return;
    final duration = NexMotion.of(context, NexMotion.standard);
    if (duration == Duration.zero) {
      _pages.jumpToPage(target);
    } else {
      unawaited(
        _pages.animateToPage(
          target,
          duration: duration,
          curve: NexMotion.curve,
        ),
      );
    }
  }

  void _onPageChanged(int page) {
    if (page == _page) return;
    _panel.currentState?.resetScroll();
    setState(() {
      _page = page;
      _project(const {});
      _incomplete = false;
    });
    unawaited(_loadCurrent());
  }

  Future<void> _loadCurrent() async {
    _debounce?.cancel();
    final gen = ++_loadGen;
    final (from, to) = _monthBounds(_anchor);
    if (!_loading) setState(() => _loading = true);
    var failed = false;
    PlanMonthDays loaded;
    try {
      loaded = await widget.loadMonth(from, to);
    } on PlanMonthIncomplete catch (partial) {
      failed = true;
      loaded = partial.days;
    } catch (_) {
      failed = true;
      loaded = const {};
    }
    if (!mounted || gen != _loadGen) return;
    setState(() {
      _project(_monthDays(loaded, from, to));
      _loading = false;
      _incomplete = failed;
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
              '${nexDigits('${nexPersianDate(from).year}', persian: true)}'
        : '${nexCalendarMonthName(from.month, solar: false, persian: persian)} ${from.year}';
    final secondaryHint = widget.showSecondary
        ? planSecondaryMonthLabel(
            from,
            to,
            primarySolar: widget.solar,
            persian: persian,
          )
        : null;
    final narrow = MaterialLocalizations.of(context).narrowWeekdays;
    final firstIndex = widget.solar ? 6 : 1;
    final today = DateUtils.dateOnly(_now);

    final scaler = MediaQuery.textScalerOf(context);
    final rowHeight = _rowHeight(theme, scaler);
    final weekHeight = math.max(
      20.0,
      scaler.scale(theme.textTheme.labelSmall?.fontSize ?? 12) * 1.6,
    );
    return _MonthPanel(
      key: _panel,
      gridHeight: rowHeight * 6 + weekHeight + NexSpacing.sm,
      header: Row(
        children: [
          Expanded(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: AlignmentDirectional.centerStart,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    monthTitle,
                    key: const ValueKey('plan-month-heading'),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.titleLarge,
                  ),
                  if (secondaryHint != null)
                    Text(
                      secondaryHint,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.labelMedium?.copyWith(
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                ],
              ),
            ),
          ),
          if (widget.services != null)
            IconButton(
              key: const ValueKey('plan-month-filters'),
              tooltip: l10n.filters,
              icon: Badge(
                isLabelVisible: _hidden.isNotEmpty,
                backgroundColor: scheme.primary,
                child: const Icon(Icons.tune_rounded, size: 20),
              ),
              onPressed: _savingFilters ? null : _filters,
            ),
          IconButton(
            key: const ValueKey('plan-month-current'),
            tooltip: l10n.planMonthCurrent,
            icon: const Icon(Icons.today_outlined, size: 20),
            onPressed: _currentMonth,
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
      loading: _loading,
      incomplete: _incomplete,
      retry: () => unawaited(_loadCurrent()),
      calendar: (available) {
        final week = math.min(weekHeight, math.max(20.0, available * .09));
        final row = math.min(
          rowHeight,
          math.max(40.0, (available - week - NexSpacing.sm) / 6),
        );
        return Column(
          children: [
            const SizedBox(height: NexSpacing.xs),
            SizedBox(
              height: week,
              child: Row(
                children: [
                  for (var i = 0; i < 7; i++)
                    Expanded(
                      child: Center(
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text(
                            narrow[(firstIndex + i) % 7],
                            style: theme.textTheme.labelSmall?.copyWith(
                              color: scheme.onSurfaceVariant,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(height: NexSpacing.xs),
            _monthViewport(
              context,
              today: today,
              persian: persian,
              rowHeight: row,
            ),
          ],
        );
      },
      agenda: () => _MonthAgenda(
        rows: _agenda ??= _monthRows(_byDay),
        loading: _loading,
        incomplete: _incomplete,
        now: _now,
        solar: widget.solar,
        onOpen: _open,
        retry: () => unawaited(_loadCurrent()),
      ),
    );
  }

  // Keep the main numeral prominent within the existing six-row grid.
  TextStyle _primaryDayStyle(ThemeData theme) =>
      theme.textTheme.titleSmall!.copyWith(height: 18 / 16);

  TextStyle _secondaryDayStyle(ThemeData theme) {
    final style = theme.textTheme.labelSmall!;
    return style.copyWith(
      fontSize: ((style.fontSize ?? 12) * .75).roundToDouble(),
      fontWeight: FontWeight.w300,
      fontVariations: const [FontVariation('wght', 300)],
    );
  }

  double _rowHeight(ThemeData theme, TextScaler scaler) {
    final scaled = scaler.scale(theme.textTheme.titleSmall?.fontSize ?? 14);
    double lineHeight(TextStyle style) =>
        scaler.scale(style.fontSize ?? 13) * (style.height ?? 1.4);
    final dateHeight =
        lineHeight(_primaryDayStyle(theme)) +
        (widget.showSecondary
            ? lineHeight(_secondaryDayStyle(theme)) + NexSpacing.xs / 2
            : 0);
    // Keep the existing six-row viewport unless larger accessibility text
    // needs more room for both dates and the agenda indicator.
    return math.max(
      nexMinTapTarget + NexSpacing.xs,
      math.max(scaled * 1.5 + NexSpacing.lg, dateHeight + NexSpacing.md),
    );
  }

  Widget _monthViewport(
    BuildContext context, {
    required DateTime today,
    required bool persian,
    required double rowHeight,
  }) {
    final reduced = MediaQuery.disableAnimationsOf(context);
    final pages = PageView.builder(
      controller: _pages,
      key: const ValueKey('plan-month-page-view'),
      itemCount: _pageCount,
      physics: reduced ? const NeverScrollableScrollPhysics() : null,
      onPageChanged: _onPageChanged,
      itemBuilder: (context, index) => _monthGrid(
        context,
        anchor: _monthAt(index),
        today: today,
        rowHeight: rowHeight,
        persian: persian,
      ),
    );
    // Reduced motion still accepts both swipe directions but changes month
    // in place on release rather than tracking an animated page underneath.
    return SizedBox(
      key: const ValueKey('plan-month-viewport'),
      height: rowHeight * 6,
      child: reduced
          ? GestureDetector(
              behavior: HitTestBehavior.opaque,
              dragStartBehavior: DragStartBehavior.down,
              onHorizontalDragStart: (_) => _reducedDrag = 0,
              onHorizontalDragUpdate: (details) =>
                  _reducedDrag += details.primaryDelta ?? 0,
              onHorizontalDragEnd: (details) {
                final velocity = details.primaryVelocity ?? 0;
                final direction = _reducedDrag.abs() >= nexMinTapTarget
                    ? _reducedDrag.sign.toInt()
                    : velocity.abs() >= 160 &&
                          _reducedDrag.abs() >= NexSpacing.sm
                    ? velocity.sign.toInt()
                    : 0;
                if (direction == 0) return;
                final rtl = Directionality.of(context) == TextDirection.rtl;
                _step(rtl ? direction : -direction);
              },
              child: pages,
            )
          : pages,
    );
  }

  Widget _monthGrid(
    BuildContext context, {
    required DateTime anchor,
    required DateTime today,
    required double rowHeight,
    required bool persian,
  }) {
    final (from, to) = _monthBounds(anchor);
    final start = _weekStart(from);
    // All Gregorian and Jalali months fit the same 42 slots. Entirely empty
    // rows have the same height as occupied rows, and empty cells are inert.
    return Column(
      key: ValueKey('plan-month-grid-${from.toIso8601String()}'),
      children: [
        for (var row = 0; row < 6; row++)
          SizedBox(
            height: rowHeight,
            child: Row(
              children: [
                for (var column = 0; column < 7; column++)
                  () {
                    final day = DateTime(
                      start.year,
                      start.month,
                      start.day + row * 7 + column,
                    );
                    return Expanded(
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
                        hasAlert:
                            _byDay[day]?.any((e) => e.isAdvanceAlert) ?? false,
                        persian: persian,
                      ),
                    );
                  }(),
              ],
            ),
          ),
      ],
    );
  }

  Widget _monthCell(
    BuildContext context,
    DateTime day, {
    required bool inRange,
    required bool isSelected,
    required bool isToday,
    required PlanDayLoad load,
    required bool hasAlert,
    required bool persian,
  }) {
    if (!inRange) return const SizedBox.expand();
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final solarDay = widget.solar || widget.showSecondary
        ? nexDigits('${nexPersianDate(day).day}', persian: true)
        : '';
    final civilDay = '${day.day}';
    final primary = widget.solar ? solarDay : civilDay;
    final secondary = !widget.showSecondary
        ? null
        : widget.solar
        ? civilDay
        : solarDay;
    final l = AppLocalizations.of(context);
    String dateLabel(bool solar) =>
        '${solar ? l.calendarPersian : l.calendarGregorian} ${nexDisplayDate(day, solar: solar, persian: solar)}';
    final dotColor = isSelected
        ? scheme.onPrimary
        : switch (load.level) {
            PlanLoadLevel.busy => NexHue.amber.on(context),
            PlanLoadLevel.balanced => scheme.primary,
            PlanLoadLevel.light => NexHue.teal.on(context),
            PlanLoadLevel.free =>
              hasAlert ? scheme.outline : Colors.transparent,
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
    final number = Text(
      primary,
      style: _primaryDayStyle(theme).copyWith(
        color: fg,
        fontWeight: isSelected || isToday ? FontWeight.w700 : FontWeight.w600,
      ),
    );
    return Semantics(
      key: ValueKey('plan-month-day-${day.toIso8601String()}'),
      button: true,
      excludeSemantics: true,
      selected: isSelected,
      label:
          '${hasAlert ? '${l.planAdvanceAlert}, ' : ''}'
          '${dateLabel(widget.solar)}, '
          '${secondary == null ? '' : '${dateLabel(!widget.solar)}, '}'
          '${nexDigits('${load.totalCount}', persian: persian)}',
      onTap: () => Navigator.pop(context, day),
      child: InkWell(
        borderRadius: BorderRadius.circular(NexRadius.md),
        onTap: () => Navigator.pop(context, day),
        child: Container(
          height: double.infinity,
          margin: const EdgeInsets.all(2),
          decoration: BoxDecoration(
            color: bg,
            borderRadius: BorderRadius.circular(NexRadius.md),
          ),
          alignment: Alignment.center,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Flexible(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      number,
                      if (secondary != null) ...[
                        const SizedBox(height: NexSpacing.xs / 2),
                        Text(
                          secondary,
                          key: ValueKey(
                            'plan-${widget.solar ? 'gregorian' : 'persian'}-${day.toIso8601String()}',
                          ),
                          style: _secondaryDayStyle(theme).copyWith(
                            color: fg.withValues(
                              alpha: isSelected || isToday ? .88 : .70,
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 2),
              Container(
                width: 5,
                height: 5,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: load.totalCount > 0 ? dotColor : Colors.transparent,
                  border: hasAlert && load.totalCount == 0
                      ? Border.all(color: dotColor)
                      : null,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
