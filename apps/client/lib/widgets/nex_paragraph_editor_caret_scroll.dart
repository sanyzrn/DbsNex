part of 'nex_paragraph_editor.dart';

/// Suppresses Super Editor's post-layout jump while Nex owns the reveal.
/// Handle drags and pointer scrolling use the view's normal scroll behavior.
class _NexCaretScrollController extends ScrollController {
  _NexCaretScrollController({
    required this.deferAutoScroll,
    required this.onManualScroll,
  });

  final bool Function() deferAutoScroll;
  final VoidCallback onManualScroll;

  @override
  ScrollPosition createScrollPosition(
    ScrollPhysics physics,
    ScrollContext context,
    ScrollPosition? oldPosition,
  ) => _NexCaretScrollPosition(
    physics: physics,
    context: context,
    initialPixels: initialScrollOffset,
    keepScrollOffset: keepScrollOffset,
    oldPosition: oldPosition,
    deferAutoScroll: deferAutoScroll,
    onManualScroll: onManualScroll,
  );
}

class _NexCaretScrollPosition extends ScrollPositionWithSingleContext {
  _NexCaretScrollPosition({
    required super.physics,
    required super.context,
    required super.initialPixels,
    required super.keepScrollOffset,
    required super.oldPosition,
    required this.deferAutoScroll,
    required this.onManualScroll,
  });

  final bool Function() deferAutoScroll;
  final VoidCallback onManualScroll;

  @override
  void applyUserOffset(double delta) {
    final before = pixels;
    super.applyUserOffset(delta);
    if (pixels != before) onManualScroll();
  }

  @override
  void pointerScroll(double delta) {
    final before = pixels;
    super.pointerScroll(delta);
    if (pixels != before) onManualScroll();
  }

  @override
  void jumpTo(double value) {
    if (!deferAutoScroll()) super.jumpTo(value);
  }

  @override
  Future<void> animateTo(
    double to, {
    required Duration duration,
    required Curve curve,
  }) async {
    if (!deferAutoScroll()) {
      await super.animateTo(to, duration: duration, curve: curve);
    }
  }
}

extension _NexParagraphEditorCaretScroll on NexParagraphEditorState {
  void _onManualScroll() {
    _scrolledAwayFromCaret = true;
    _caretRevealPending = false;
  }

  void _queueCaretReveal({bool fromMetrics = false}) {
    if (!fromMetrics) _scrolledAwayFromCaret = false;
    if ((!_focus.hasFocus || widget.readOnly || !widget.enabled) &&
        !(fromMetrics && _scrolledAwayFromCaret)) {
      return;
    }
    if (fromMetrics) {
      _metricsRevealPending = true;
    } else {
      _caretRevealPending = true;
    }
    if (_caretRevealQueued) return;
    _caretRevealQueued = true;
    final binding = WidgetsBinding.instance;
    binding.addPostFrameCallback((_) {
      // Super Editor's metrics callback reveals the existing selection
      // during this post-frame phase. The scroll position defers that
      // reveal while Nex decides if the caret should move into view.
      // Handle auto-scroll ticks and direct gestures run independently.
      scheduleMicrotask(() {
        _caretRevealQueued = false;
        if (!mounted) return;
        final reveal =
            _caretRevealPending ||
            (_metricsRevealPending && !_scrolledAwayFromCaret);
        _cancelCaretReveal();
        if (reveal) _revealCaret();
      });
    });
    binding.ensureVisualUpdate();
  }

  void _cancelCaretReveal() {
    _caretRevealPending = false;
    _metricsRevealPending = false;
  }

  void _revealCaret() {
    if (!_focus.hasFocus ||
        widget.readOnly ||
        !widget.enabled ||
        !_scroll.hasClients) {
      return;
    }
    final position = _scroll.position;
    if (!position.hasContentDimensions ||
        !position.hasViewportDimension ||
        position.maxScrollExtent <= position.minScrollExtent) {
      return;
    }
    final layout = _handleLayout;
    final extent = _composer.selection?.extent;
    final viewport = position.context.storageContext.findRenderObject();
    if (layout == null ||
        extent == null ||
        viewport is! RenderBox ||
        !viewport.attached ||
        !viewport.hasSize) {
      return;
    }
    final caret = layout.getRectForPosition(extent);
    if (caret == null || !caret.isFinite || caret.height <= 0) return;

    final top = viewport
        .globalToLocal(layout.getGlobalOffsetFromDocumentOffset(caret.topLeft))
        .dy;
    final bottom = viewport
        .globalToLocal(
          layout.getGlobalOffsetFromDocumentOffset(caret.bottomRight),
        )
        .dy;
    if (!top.isFinite || !bottom.isFinite) return;
    final height = position.viewportDimension;
    final margin = math.min(
      NexSpacing.sm,
      math.max(0.0, (height - bottom + top) / 2),
    );
    final double delta;
    if (top < margin) {
      delta = top - margin;
    } else if (bottom > height - margin) {
      delta = bottom - height + margin;
    } else {
      return;
    }
    final target = (position.pixels + delta).clamp(
      position.minScrollExtent,
      position.maxScrollExtent,
    );
    if ((target - position.pixels).abs() > 0.5) position.jumpTo(target);
  }

  /// Runs the existing keyboard actions in order and reveals a moved caret.
  /// A boundary arrow that moves nothing leaves no pending scroll work.
  ExecutionInstruction _handleEditorKey({
    required SuperEditorContext editContext,
    required KeyEvent keyEvent,
  }) {
    final isArrow =
        (keyEvent is KeyDownEvent || keyEvent is KeyRepeatEvent) &&
        switch (keyEvent.logicalKey) {
          LogicalKeyboardKey.arrowUp ||
          LogicalKeyboardKey.arrowDown ||
          LogicalKeyboardKey.arrowLeft ||
          LogicalKeyboardKey.arrowRight => true,
          _ => false,
        };
    final before = isArrow ? _composer.selection : null;
    var result = ExecutionInstruction.continueExecution;
    for (final action in _keyboardActions) {
      result = action(editContext: editContext, keyEvent: keyEvent);
      if (result != ExecutionInstruction.continueExecution) break;
    }
    if (isArrow && _composer.selection != before) _queueCaretReveal();
    return result;
  }
}
