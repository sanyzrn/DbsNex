part of 'plan_hub.dart';

/// The seven visible dates slide together by one cell per deliberate swipe.
/// Drag/settle frames only translate the prebuilt strip, not the whole agenda.
class _PlanWeekRibbon extends StatefulWidget {
  const _PlanWeekRibbon({
    required this.start,
    required this.selected,
    required this.onStep,
    required this.cells,
  });

  final DateTime start;
  final DateTime selected;
  final ValueChanged<int> onStep;
  final List<Widget> cells;

  @override
  State<_PlanWeekRibbon> createState() => _PlanWeekRibbonState();
}

class _PlanWeekRibbonState extends State<_PlanWeekRibbon>
    with SingleTickerProviderStateMixin {
  late final AnimationController _offset = AnimationController(
    vsync: this,
    lowerBound: -1,
    upperBound: 1,
    value: 0,
  );
  double _drag = 0;
  bool _settling = false;
  bool _tracking = false;
  int _gestureGen = 0;

  @override
  void didUpdateWidget(covariant _PlanWeekRibbon oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.start != oldWidget.start ||
        widget.selected != oldWidget.selected) {
      // A day step has committed, or the month/today action changed the
      // window. Reset relative to its new dates before the next paint.
      _gestureGen++;
      _offset.value = 0;
      _drag = 0;
      _settling = false;
      _tracking = false;
    }
  }

  void _begin() {
    _tracking = !_settling;
    if (_tracking) _drag = 0;
  }

  void _update(double delta, double cellWidth) {
    if (!_tracking || cellWidth <= 0) return;
    _drag = (_drag + delta / cellWidth).clamp(-1.0, 1.0).toDouble();
    if (!MediaQuery.disableAnimationsOf(context)) _offset.value = _drag;
  }

  void _finish(double velocity, {bool cancelled = false}) {
    if (!_tracking) return;
    _tracking = false;
    // Distance handles a deliberate slow drag; velocity handles a flick.
    // Both are bounded to one calendar day, regardless of fling strength.
    final physicalDirection = cancelled
        ? 0
        : _drag.abs() >= .35
        ? _drag.sign.toInt()
        : velocity.abs() >= 160 && _drag.abs() >= .05
        ? velocity.sign.toInt()
        : 0;
    final rtl = Directionality.of(context) == TextDirection.rtl;
    final dayStep = rtl ? physicalDirection : -physicalDirection;
    final duration = NexMotion.of(context, NexMotion.standard);
    if (duration == Duration.zero) {
      _offset.value = 0;
      if (dayStep != 0) widget.onStep(dayStep);
      return;
    }
    final gen = ++_gestureGen;
    _settling = true;
    unawaited(
      _offset
          .animateTo(
            physicalDirection.toDouble(),
            duration:
                duration *
                (physicalDirection - _offset.value).abs().clamp(.4, 1.0),
            curve: NexMotion.curve,
          )
          .orCancel
          .then<void>(
            (_) {
              if (!mounted || gen != _gestureGen) return;
              _settling = false;
              if (dayStep != 0) {
                widget.onStep(dayStep);
              } else {
                _offset.value = 0;
              }
            },
            onError: (Object error) {
              // Replacing the ribbon or leaving the planner stops its ticker.
              if (!mounted || gen != _gestureGen) return;
              _settling = false;
            },
          ),
    );
  }

  @override
  void dispose() {
    _gestureGen++;
    _offset.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Listener(
    // Once a drag is accepted, Flutter reports a PointerCancelEvent as
    // onHorizontalDragEnd, even with zero velocity. Intercept the raw
    // cancellation so it always settles back, never changes the day.
    onPointerCancel: (_) => _finish(0, cancelled: true),
    child: GestureDetector(
      key: const ValueKey('plan-week-ribbon'),
      behavior: HitTestBehavior.opaque,
      dragStartBehavior: DragStartBehavior.down,
      onHorizontalDragStart: (_) => _begin(),
      onHorizontalDragUpdate: (details) =>
          _update(details.primaryDelta ?? 0, (context.size?.width ?? 0) / 7),
      onHorizontalDragEnd: (details) => _finish(details.primaryVelocity ?? 0),
      onHorizontalDragCancel: () => _finish(0, cancelled: true),
      child: _RibbonStrip(
        offset: _offset,
        child: Row(children: widget.cells),
      ),
    ),
  );
}

/// Lays out a 9-day row at 9/7 of the viewport width and shifts it by
/// [offset] cell widths during drag/settle without deferring build into
/// `LayoutBuilder` or rebuilding widgets on animation frames.
class _RibbonStrip extends SingleChildRenderObjectWidget {
  const _RibbonStrip({required this.offset, required super.child});

  final Animation<double> offset;

  @override
  _RenderRibbonStrip createRenderObject(BuildContext context) =>
      _RenderRibbonStrip(offset);

  @override
  void updateRenderObject(
    BuildContext context,
    _RenderRibbonStrip renderObject,
  ) {
    renderObject.offset = offset;
  }
}

class _RenderRibbonStrip extends RenderShiftedBox {
  _RenderRibbonStrip(this._offset) : super(null);

  Animation<double> _offset;
  final LayerHandle<ClipRectLayer> _clipHandle = LayerHandle<ClipRectLayer>();

  set offset(Animation<double> value) {
    if (identical(_offset, value)) return;
    if (attached) _offset.removeListener(_onTick);
    _offset = value;
    if (attached) _offset.addListener(_onTick);
    _updateChildOffset();
    markNeedsPaint();
  }

  void _onTick() {
    _updateChildOffset();
    markNeedsPaint();
  }

  void _updateChildOffset() {
    final child = this.child;
    if (child == null || !hasSize) return;
    final cellWidth = size.width / 7;
    (child.parentData! as BoxParentData).offset = Offset(
      (_offset.value - 1) * cellWidth,
      0,
    );
  }

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    _offset.addListener(_onTick);
  }

  @override
  void detach() {
    _offset.removeListener(_onTick);
    super.detach();
  }

  @override
  void dispose() {
    _clipHandle.layer = null;
    super.dispose();
  }

  @override
  void performLayout() {
    final child = this.child;
    final width = constraints.maxWidth;
    if (child == null) {
      size = constraints.smallest;
      return;
    }
    final stripWidth = width * 9 / 7;
    child.layout(
      BoxConstraints(
        minWidth: stripWidth,
        maxWidth: stripWidth,
        minHeight: constraints.minHeight,
        maxHeight: constraints.maxHeight,
      ),
      parentUsesSize: true,
    );
    size = constraints.constrain(Size(width, child.size.height));
    _updateChildOffset();
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    if (child == null || size.isEmpty) {
      _clipHandle.layer = null;
      return;
    }
    _clipHandle.layer = context.pushClipRect(
      needsCompositing,
      offset,
      Offset.zero & size,
      super.paint,
      oldLayer: _clipHandle.layer,
    );
  }

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) {
    if (!(Offset.zero & size).contains(position)) return false;
    return super.hitTestChildren(result, position: position);
  }
}
