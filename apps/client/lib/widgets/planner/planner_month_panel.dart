part of 'planner_month_sheet.dart';

/// One vertical gesture changes at most one stop. The modal still handles
/// the scrim, safe area and route transition.
class _MonthPanel extends StatefulWidget {
  const _MonthPanel({
    super.key,
    required this.gridHeight,
    required this.header,
    required this.calendar,
    required this.agenda,
    required this.loading,
    required this.incomplete,
    required this.retry,
  });
  final double gridHeight;
  final Widget header;
  final Widget Function(double) calendar;
  final Widget Function() agenda;
  final bool loading, incomplete;
  final VoidCallback retry;

  @override
  State<_MonthPanel> createState() => _MonthPanelState();
}

class _MonthPanelState extends State<_MonthPanel>
    with SingleTickerProviderStateMixin {
  final _scroll = ScrollController(keepScrollOffset: false);
  late final _extent = AnimationController(vsync: this);
  bool _expanded = false, _pulling = false, _startedAtTop = false;
  bool _showAgenda = false;
  double _travel = 1, _drag = 0, _origin = 0;
  bool get _reduce => MediaQuery.disableAnimationsOf(context);

  @override
  void dispose() {
    _scroll.dispose();
    _extent.dispose();
    super.dispose();
  }

  void resetScroll() {
    if (_scroll.hasClients && _scroll.offset != 0) _scroll.jumpTo(0);
  }

  final _scrollingGrid = GlobalKey();
  Widget? _calendar;
  double? _available;

  @override
  void didUpdateWidget(_MonthPanel oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.calendar != widget.calendar) _calendar = null;
  }

  void showAgenda() {
    if (!_expanded) _snap(true);
    final grid = _scrollingGrid.currentContext?.size;
    if (grid == null || !_scroll.hasClients) {
      resetScroll();
      return;
    }
    // On short screens make room for the day action and the first event.
    // The grid remains in the same scroll view, reachable by dragging down.
    final viewport =
        _scroll.position.viewportDimension + (1 - _extent.value) * _travel;
    final room = math.min(
      viewport,
      MediaQuery.textScalerOf(context).scale(170),
    );
    final target = (grid.height + room - viewport).clamp(0.0, grid.height);
    if (_reduce) {
      _scroll.jumpTo(target);
    } else if (target != _scroll.offset) {
      unawaited(
        _scroll.animateTo(
          target,
          duration: NexMotion.enter,
          curve: NexMotion.moveCurve,
        ),
      );
    }
  }

  void _snap(bool expand, {double? releaseVelocity}) {
    final target = expand ? 1.0 : 0.0;
    // Continue a drag immediately. Restarting ease-in here stalls for a few
    // frames, particularly when most of the distance was already dragged.
    final remaining = (target - _extent.value).abs();
    final base = expand ? NexMotion.enter : NexMotion.exit;
    final duration = releaseVelocity == null
        ? base
        : Duration(
            milliseconds: math
                .min(
                  base.inMilliseconds * math.sqrt(remaining),
                  2000 *
                      remaining *
                      _travel /
                      math.max(1.0, releaseVelocity.abs()),
                )
                .round()
                .clamp(80, base.inMilliseconds),
          );
    final curve = releaseVelocity == null
        ? NexMotion.moveCurve
        : Curves.easeOutQuad;
    if (!expand && _scroll.hasClients && _scroll.offset != 0) {
      if (_reduce) {
        resetScroll();
      } else {
        unawaited(_scroll.animateTo(0, duration: duration, curve: curve));
      }
    }
    setState(() {
      _expanded = expand;
      _showAgenda = expand || (!_reduce && _extent.value > 0);
      _pulling = false;
    });
    if (_reduce) {
      _extent.value = target;
    } else {
      unawaited(
        _extent.animateTo(target, duration: duration, curve: curve).then((_) {
          if (mounted && !_expanded && !_pulling && _showAgenda) {
            setState(() => _showAgenda = false);
          }
        }),
      );
    }
  }

  void _begin() {
    _extent.stop();
    _origin = _extent.value;
    _drag = 0;
    _pulling = true;
  }

  void _move(double dy) {
    if (!_pulling) return;
    _drag += dy;
    if (!_showAgenda && _drag < 0 && !_reduce) {
      setState(() => _showAgenda = true);
    }
    if (_reduce) return;
    final progress = _origin - _drag / _travel;
    _extent.value = progress.clamp(0.0, 1.0);
  }

  void _finish([double velocity = 0]) {
    if (!_pulling) return;
    _pulling = false;
    final threshold = (_travel * .22).clamp(32.0, 80.0);
    final downward = _drag > threshold || (velocity > 480 && _drag > 8);
    final upward = _drag < -threshold || (velocity < -480 && _drag < -8);
    if (downward && !_expanded) {
      unawaited(Navigator.maybePop(context));
      return;
    }
    _snap(
      downward
          ? false
          : upward
          ? true
          : _expanded,
      releaseVelocity: velocity,
    );
  }

  // A gesture which started in the middle of the list ends at its top.
  // Only a new, deliberate pull at that boundary may collapse the sheet.
  bool _notice(ScrollNotification n) {
    if (n.depth != 0 || n.metrics.axis != Axis.vertical) {
      return false;
    }
    if (n is ScrollStartNotification && n.dragDetails != null) {
      _startedAtTop = n.metrics.extentBefore <= 0;
    } else if (n is OverscrollNotification &&
        n.dragDetails != null &&
        ((_startedAtTop && n.overscroll < 0) ||
            (!_expanded && n.overscroll > 0))) {
      if (!_pulling) _begin();
      _move(-n.overscroll);
    } else if (n is ScrollUpdateNotification && n.metrics.extentBefore > 0) {
      _startedAtTop = false;
      if (_pulling) _snap(true);
    } else if (n is ScrollEndNotification) {
      _startedAtTop = false;
      if (_pulling) _finish(n.dragDetails?.primaryVelocity ?? 0);
    }
    return false;
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final scale = MediaQuery.textScalerOf(context);
    final titleHeight = math.max(52.0, scale.scale(44) + NexSpacing.sm);
    const handle = 28.0;
    const margin = NexSpacing.md;
    return PopScope<DateTime>(
      canPop: !_expanded,
      onPopInvokedWithResult: (popped, _) {
        if (!popped && _expanded) _snap(false);
      },
      child: LayoutBuilder(
        builder: (context, constraints) {
          final full = constraints.maxHeight;
          final top = math.min(titleHeight, math.max(48.0, full * .12));
          final natural =
              handle + top + NexSpacing.xs + widget.gridHeight + margin;
          final compact = math.min(natural, full * .88);
          _travel = math.max(1.0, full - compact);
          final pinCalendar = compact >= natural && full - natural >= 170;
          final available = compact - handle - top - NexSpacing.xs;
          // Preserve usable rows on very short landscape windows. The
          // compact grid itself can scroll in that case, without the agenda.
          if (_available != available) _calendar = null;
          _available = available;
          final calendar = _calendar ??= RepaintBoundary(
            child: widget.calendar(available),
          );
          final label = _expanded ? l.planMonthCollapse : l.planMonthExpand;
          return AnimatedBuilder(
            animation: _extent,
            builder: (context, child) => SizedBox(
              key: const ValueKey('plan-month-panel'),
              height: compact + _extent.value * _travel,
              child: child,
            ),
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              dragStartBehavior: DragStartBehavior.down,
              onVerticalDragStart: (_) => _begin(),
              onVerticalDragUpdate: (d) => _move(d.primaryDelta ?? 0),
              onVerticalDragEnd: (d) => _finish(d.primaryVelocity ?? 0),
              onVerticalDragCancel: () {
                if (_pulling) _snap(_expanded);
              },
              child: Column(
                children: [
                  if (widget.incomplete && !widget.loading && !_expanded)
                    SizedBox(
                      height: handle,
                      child: TextButton.icon(
                        onPressed: widget.retry,
                        icon: const Icon(Icons.refresh, size: 16),
                        style: TextButton.styleFrom(padding: EdgeInsets.zero),
                        label: FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text(l.planMonthIncomplete),
                        ),
                      ),
                    )
                  else
                    NexSheetHandle(
                      height: handle,
                      label: label,
                      onClose: () => _snap(!_expanded),
                    ),
                  SizedBox(
                    height: top,
                    child: Padding(
                      padding: const EdgeInsetsDirectional.only(
                        start: margin,
                        end: NexSpacing.xs,
                      ),
                      child: widget.header,
                    ),
                  ),
                  SizedBox(
                    key: const ValueKey('plan-month-loading-slot'),
                    height: NexSpacing.xs,
                    child: widget.loading
                        ? LinearProgressIndicator(
                            minHeight: 2,
                            value: _reduce ? .5 : null,
                          )
                        : null,
                  ),
                  if (pinCalendar)
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: margin),
                      child: calendar,
                    ),
                  Expanded(
                    child: NotificationListener<ScrollNotification>(
                      onNotification: _notice,
                      child: CustomScrollView(
                        key: const ValueKey('plan-month-scroll'),
                        controller: _scroll,
                        physics: _expanded
                            ? const ClampingScrollPhysics(
                                parent: AlwaysScrollableScrollPhysics(),
                              )
                            : const ClampingScrollPhysics(),
                        slivers: [
                          if (!pinCalendar)
                            SliverToBoxAdapter(
                              child: Padding(
                                key: _scrollingGrid,
                                padding: const EdgeInsets.symmetric(
                                  horizontal: margin,
                                ),
                                child: calendar,
                              ),
                            ),
                          if (_showAgenda) widget.agenda(),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}

class _MonthHeader extends StatelessWidget {
  const _MonthHeader({
    required this.monthTitle,
    required this.secondaryHint,
    required this.showFilters,
    required this.filtered,
    required this.filters,
    required this.current,
    required this.step,
  });

  final String monthTitle;
  final String? secondaryHint;
  final bool showFilters, filtered;
  final VoidCallback? filters;
  final VoidCallback? current;
  final ValueChanged<int> step;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final theme = Theme.of(context);
    return Row(
      children: [
        Expanded(
          child: CallbackShortcuts(
            bindings: {
              const SingleActivator(LogicalKeyboardKey.pageUp): () => step(-1),
              const SingleActivator(LogicalKeyboardKey.pageDown): () => step(1),
            },
            child: Focus(
              child: Semantics(
                header: true,
                liveRegion: true,
                onIncrease: () => step(1),
                onDecrease: () => step(-1),
                increasedValue: l.planNextPeriod,
                decreasedValue: l.planPreviousPeriod,
                value: monthTitle,
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: AlignmentDirectional.centerStart,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      ExcludeSemantics(
                        child: Text(
                          monthTitle,
                          key: const ValueKey('plan-month-heading'),
                          style: theme.textTheme.titleLarge,
                        ),
                      ),
                      if (secondaryHint case final hint?)
                        Text(
                          hint,
                          style: theme.textTheme.labelMedium?.copyWith(
                            color: theme.colorScheme.onSurfaceVariant,
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
        IgnorePointer(
          ignoring: current == null,
          child: AnimatedSwitcher(
            duration: NexMotion.of(context, NexMotion.fast),
            switchInCurve: Curves.easeOut,
            transitionBuilder: (child, animation) => SizeTransition(
              axis: Axis.horizontal,
              sizeFactor: animation,
              child: FadeTransition(opacity: animation, child: child),
            ),
            child: current == null
                ? const SizedBox.shrink()
                : ConstrainedBox(
                    constraints: BoxConstraints(
                      maxWidth: math.min(
                        172,
                        MediaQuery.sizeOf(context).width * .4,
                      ),
                    ),
                    child: TextButton(
                      key: const ValueKey('plan-month-current'),
                      onPressed: current,
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(Icons.today_outlined, size: 18),
                            const SizedBox(width: NexSpacing.xs),
                            Text(l.planMonthCurrent),
                          ],
                        ),
                      ),
                    ),
                  ),
          ),
        ),
        if (showFilters)
          IconButton(
            key: const ValueKey('plan-month-filters'),
            tooltip: l.filters,
            icon: Badge(
              isLabelVisible: filtered,
              backgroundColor: theme.colorScheme.primary,
              child: const Icon(Icons.tune_rounded, size: 20),
            ),
            onPressed: filters,
          ),
      ],
    );
  }
}
