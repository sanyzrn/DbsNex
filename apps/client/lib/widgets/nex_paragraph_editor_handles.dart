part of 'nex_paragraph_editor.dart';

/// The selection handles Super Editor shows above a selection.
///
/// Super Editor's own Android handles place the upstream handle on the visual
/// left and the downstream handle on the visual right, and point their corners
/// outward. That is right for left-to-right text and reversed for right-to-left
/// text, where the start of a selection is on the right: the handle for the
/// start sat *inside* the selection, the one for the end outside it, and a
/// finger dragged the selection the way the drawing did not suggest.
///
/// Each circle is centered on its endpoint's visual edge. The 44 × 44 touch
/// target lets a drag start from the same edge the magnifier follows.
extension _NexParagraphHandles on _NexParagraphEditorState {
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
        final (startRtl, endRtl) = _selectionEndpointsRightToLeft(
          context,
          selection.normalize(_document),
        );
        final color = Theme.of(context).colorScheme.primary;
        return Stack(
          children: [
            _NexDragHandle(
              handleKey: upstreamHandleKey,
              focalPoint: upstreamFocalPoint,
              gestureDelegate: upstreamGestureDelegate,
              color: color,
              edge: startRtl ? Alignment.centerRight : Alignment.centerLeft,
            ),
            _NexDragHandle(
              handleKey: downstreamHandleKey,
              focalPoint: downstreamFocalPoint,
              gestureDelegate: downstreamGestureDelegate,
              color: color,
              edge: endRtl ? Alignment.centerLeft : Alignment.centerRight,
            ),
          ],
        );
      },
    );
  }

  /// Whether the normalized start and end of the selection sit in
  /// right-to-left paragraphs, resolved independently per endpoint node.
  (bool, bool) _selectionEndpointsRightToLeft(
    BuildContext context,
    DocumentRange normalized,
  ) {
    final ambientRtl = Directionality.of(context) == TextDirection.rtl;
    bool nodeRtl(String nodeId) {
      final node = _document.getNodeById(nodeId);
      return node == null
          ? ambientRtl
          : _resolver.directionOf(_document, node) == TextDirection.rtl;
    }

    return (nodeRtl(normalized.start.nodeId), nodeRtl(normalized.end.nodeId));
  }
}

/// One drag handle: a direction-neutral ball centred on the selection edge,
/// with a generous 44 × 44 invisible touch area.
class _NexDragHandle extends StatelessWidget {
  const _NexDragHandle({
    required this.handleKey,
    required this.focalPoint,
    required this.gestureDelegate,
    required this.color,
    required this.edge,
  });

  /// The key belongs to the painted handle, not to the follower: it is the
  /// handle a test or an assistive tool points at.
  final Key handleKey;

  /// The selection edge this handle belongs to.
  final LeaderLink focalPoint;
  final DocumentHandleGestureDelegate gestureDelegate;
  final Color color;

  /// The edge of the endpoint's box the handle is centred on.
  final Alignment edge;

  static const _touchSize = 44.0;
  static const _ballRadius = 7.5;

  @override
  Widget build(BuildContext context) {
    final gestureSettings = MediaQuery.maybeOf(context)?.gestureSettings;
    return Follower.withOffset(
      link: focalPoint,
      // The endpoint's edge is the leader; the handle's own centre is the
      // follower, so the ball sits exactly on the boundary it selects — at the
      // line's own height, where it never collides with the toolbar placed
      // above or below the line.
      leaderAnchor: edge,
      followerAnchor: Alignment.center,
      showWhenUnlinked: false,
      child: TextFieldTapRegion(
        child: RawGestureDetector(
          behavior: HitTestBehavior.opaque,
          gestures: <Type, GestureRecognizerFactory>{
            TapGestureRecognizer:
                GestureRecognizerFactoryWithHandlers<TapGestureRecognizer>(
                  TapGestureRecognizer.new,
                  (TapGestureRecognizer instance) {
                    instance
                      ..onTapDown = gestureDelegate.onTapDown
                      ..onTap = gestureDelegate.onTap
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
            child: CustomPaint(painter: _NexDragHandlePainter(color: color)),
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
  const _NexDragHandlePainter({required this.color});

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    // A soft shadow and a light ring separate the ball from the text behind
    // it, on light and dark surfaces alike.
    canvas
      ..drawCircle(
        center.translate(0, 0.75),
        _NexDragHandle._ballRadius + 1,
        Paint()..color = Colors.black.withValues(alpha: 0.16),
      )
      ..drawCircle(
        center,
        _NexDragHandle._ballRadius + 1.5,
        Paint()..color = Colors.white.withValues(alpha: 0.9),
      )
      ..drawCircle(center, _NexDragHandle._ballRadius, Paint()..color = color);
  }

  @override
  bool shouldRepaint(_NexDragHandlePainter old) => old.color != color;
}
