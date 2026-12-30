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

  void _snap(bool expand) {
    if (!expand) resetScroll();
    setState(() {
      _expanded = expand;
      _showAgenda = expand || (!_reduce && _extent.value > 0);
      _pulling = false;
    });
    final target = expand ? 1.0 : 0.0;
    if (_reduce) {
      _extent.value = target;
    } else {
      unawaited(
        _extent
            .animateTo(
              target,
              duration: expand ? NexMotion.enter : NexMotion.exit,
              curve: NexMotion.moveCurve,
            )
            .then((_) {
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
          final calendar = widget.calendar(available);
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
