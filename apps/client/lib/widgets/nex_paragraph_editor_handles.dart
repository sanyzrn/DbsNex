part of 'nex_paragraph_editor.dart';

/// Uses Super Editor's endpoint leaders and drag delegates. Only the
/// appearance and the handling of taps inside the larger hit area are ours.
extension _NexParagraphHandles on _NexParagraphEditorState {
  DocumentLayout? get _handleLayout => _editor.context
      .findMaybe<DocumentLayoutEditable>(Editor.layoutKey)
      ?.documentLayout;

  void _placeCaretUnderHandle(TapUpDetails details) {
    final layout = _handleLayout;
    if (layout == null || _composer.selection?.isCollapsed != false) return;
    final position = layout.getDocumentPositionAtOffset(
      layout.getDocumentOffsetFromAncestorOffset(details.globalPosition),
    );
    if (position == null) return;
    _hideToolbars();
    _editor.execute([
      ChangeSelectionRequest(
        DocumentSelection.collapsed(position: position),
        SelectionChangeType.collapseSelection,
        SelectionReason.userInteraction,
      ),
      const ClearComposingRegionRequest(),
    ]);
    _androidControls
      ..showCollapsedHandle()
      ..startCollapsedHandleAutoHideCountdown();
  }

  bool _isNearestGrip(Offset global, {required bool upstream}) {
    final selection = _composer.selection;
    final layout = _handleLayout;
    if (selection == null || layout == null) return false;
    final range = selection.normalize(_document);
    final start = layout.getRectForPosition(range.start);
    final end = layout.getRectForPosition(range.end);
    if (start == null || end == null) return true;
    final point =
        layout.getDocumentOffsetFromAncestorOffset(global) -
        const Offset(0, _NexDragHandle.gripCenter);
    final startDistance = (point - start.bottomCenter).distanceSquared;
    final endDistance = (point - end.bottomCenter).distanceSquared;
    return upstream
        ? startDistance < endDistance
        : endDistance <= startDistance;
  }

  Widget _buildExpandedHandles(
    BuildContext context, {
    required Key upstreamHandleKey,
    required LeaderLink upstreamFocalPoint,
    required DocumentHandleGestureDelegate upstreamGestureDelegate,
    required Key downstreamHandleKey,
    required LeaderLink downstreamFocalPoint,
    required DocumentHandleGestureDelegate downstreamGestureDelegate,
    required bool shouldShow,
  }) {
    if (!shouldShow) return const SizedBox.shrink();
    return ValueListenableBuilder(
      valueListenable: _composer.selectionNotifier,
      builder: (context, selection, _) {
        if (selection == null || selection.isCollapsed) {
          return const SizedBox.shrink();
        }
        final color = Theme.of(context).colorScheme.primary;
        return Stack(
          children: [
            _NexDragHandle(
              handleKey: upstreamHandleKey,
              focalPoint: upstreamFocalPoint,
              gestureDelegate: upstreamGestureDelegate,
              color: color,
              onTapUp: _placeCaretUnderHandle,
              hitTest: (point) => _isNearestGrip(point, upstream: true),
            ),
            _NexDragHandle(
              handleKey: downstreamHandleKey,
              focalPoint: downstreamFocalPoint,
              gestureDelegate: downstreamGestureDelegate,
              color: color,
              onTapUp: _placeCaretUnderHandle,
              hitTest: (point) => _isNearestGrip(point, upstream: false),
            ),
          ],
        );
      },
    );
  }
}

/// A symmetric grip shaped like the existing caret handle, with a larger
/// invisible target extending away from the selected line.
class _NexDragHandle extends StatelessWidget {
  const _NexDragHandle({
    required this.handleKey,
    required this.focalPoint,
    required this.gestureDelegate,
    required this.color,
    required this.onTapUp,
    required this.hitTest,
  });

  /// The key belongs to the painted handle, not to the follower: it is the
  /// handle a test or an assistive tool points at.
  final Key handleKey;

  /// The selection edge this handle belongs to.
  final LeaderLink focalPoint;
  final DocumentHandleGestureDelegate gestureDelegate;
  final Color color;

  final GestureTapUpCallback onTapUp;
  final bool Function(Offset) hitTest;

  static const _touchSize = 44.0;
  static const _radius = 10.0;
  static const gripCenter = _radius * math.sqrt2;

  @override
  Widget build(BuildContext context) {
    final gestureSettings = MediaQuery.maybeOf(context)?.gestureSettings;
    return Follower.withOffset(
      link: focalPoint,
      leaderAnchor: Alignment.bottomCenter,
      followerAnchor: Alignment.topCenter,
      showWhenUnlinked: false,
      child: TextFieldTapRegion(
        child: RawGestureDetector(
          behavior: HitTestBehavior.deferToChild,
          gestures: <Type, GestureRecognizerFactory>{
            TapGestureRecognizer:
                GestureRecognizerFactoryWithHandlers<TapGestureRecognizer>(
                  TapGestureRecognizer.new,
                  (TapGestureRecognizer instance) {
                    instance
                      ..onTapDown = gestureDelegate.onTapDown
                      ..onTapUp = onTapUp
                      ..gestureSettings = gestureSettings;
                  },
                ),
            _NexHandlePanGestureRecognizer:
                GestureRecognizerFactoryWithHandlers<
                  _NexHandlePanGestureRecognizer
                >(_NexHandlePanGestureRecognizer.new, (
                  _NexHandlePanGestureRecognizer instance,
                ) {
                  instance
                    ..dragStartBehavior = DragStartBehavior.down
                    ..onStart = gestureDelegate.onPanStart
                    ..onUpdate = gestureDelegate.onPanUpdate
                    ..onEnd = gestureDelegate.onPanEnd
                    ..onCancel = gestureDelegate.onPanCancel
                    ..gestureSettings = gestureSettings;
                }),
          },
          child: SizedBox(
            key: handleKey,
            width: _touchSize,
            height: _touchSize,
            child: Builder(
              builder: (context) => CustomPaint(
                painter: _NexDragHandlePainter(
                  color: color,
                  contains: (local) {
                    final render = context.findRenderObject();
                    return render is RenderBox &&
                        hitTest(render.localToGlobal(local));
                  },
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// A pan recognizer that beats the editor's own drag surface.
///
/// A plain `PanGestureRecognizer` waits for the platform's pan slop and, by
/// then, the document's gesture recognizer has already claimed the drag — the
/// handle moved under the finger but the selection stayed where it was. This
/// accepts at the smaller touch slop, exactly as the editor's built-in handles
/// do, so a drag that begins on a handle belongs to the handle.
class _NexHandlePanGestureRecognizer extends PanGestureRecognizer {
  @override
  bool hasSufficientGlobalDistanceToAccept(
    PointerDeviceKind pointerDeviceKind,
    double? deviceTouchSlop,
  ) =>
      globalDistanceMoved.abs() >
          (deviceTouchSlop ??
              computeHitSlop(pointerDeviceKind, gestureSettings)) ||
      super.hasSufficientGlobalDistanceToAccept(
        pointerDeviceKind,
        deviceTouchSlop,
      );
}

class _NexDragHandlePainter extends CustomPainter {
  const _NexDragHandlePainter({required this.color, required this.contains});

  final Color color;
  final bool Function(Offset) contains;

  @override
  bool hitTest(Offset position) => contains(position);

  @override
  void paint(Canvas canvas, Size size) {
    const radius = _NexDragHandle._radius;
    const round = Radius.circular(radius);
    canvas
      ..save()
      ..translate(size.width / 2, _NexDragHandle.gripCenter)
      ..rotate(-math.pi / 4)
      ..drawRRect(
        RRect.fromRectAndCorners(
          Rect.fromCircle(center: Offset.zero, radius: radius),
          topLeft: round,
          bottomLeft: round,
          bottomRight: round,
        ),
        Paint()..color = color,
      )
      ..restore();
  }

  @override
  bool shouldRepaint(_NexDragHandlePainter old) => old.color != color;
}
