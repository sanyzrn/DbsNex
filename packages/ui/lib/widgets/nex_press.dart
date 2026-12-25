import 'package:flutter/material.dart';

import '../tokens/nex_tokens.dart';

/// Adds a gentle press response without taking over a control's gestures.
class NexPress extends StatefulWidget {
  const NexPress({super.key, required this.child, this.enabled = true})
    : onTap = null,
      onLongPress = null;

  /// Use gesture arena cancellation when the press owns the tap, so moving
  /// into a scroll releases the feedback before the pointer goes up.
  const NexPress.tappable({
    super.key,
    required this.child,
    required VoidCallback this.onTap,
    this.onLongPress,
  }) : enabled = true;

  final VoidCallback? onTap;
  final VoidCallback? onLongPress;
  final Widget child;
  final bool enabled;
  @override
  State<NexPress> createState() => _NexPressState();
}

class _NexPressState extends State<NexPress>
    with SingleTickerProviderStateMixin {
  AnimationController? _controller;
  double _beginScale = 1.0;
  double _endScale = 1.0;
  int? _pointer;

  double get _currentScale {
    final controller = _controller;
    if (controller == null) return _endScale;
    return _beginScale +
        (_endScale - _beginScale) * NexMotion.curve.transform(controller.value);
  }

  void _animateTo(double target) {
    final duration = NexMotion.of(context, NexMotion.fast);
    if (MediaQuery.disableAnimationsOf(context) || duration == Duration.zero) {
      _controller?.stop();
      const rest = 1.0;
      if (_beginScale != rest || _endScale != rest) {
        setState(() {
          _beginScale = rest;
          _endScale = rest;
        });
      }
      return;
    }
    if (_endScale == target &&
        (_controller == null || !_controller!.isAnimating) &&
        _beginScale == target) {
      return;
    }
    final start = _currentScale;
    final controller = _controller ??= AnimationController(
      vsync: this,
      duration: duration,
    );
    controller.duration = duration;
    setState(() {
      _beginScale = start;
      _endScale = target;
    });
    controller.forward(from: 0.0);
  }

  @override
  void didUpdateWidget(NexPress old) {
    super.didUpdateWidget(old);
    if (!widget.enabled && (_pointer != null || _endScale != 1.0)) {
      _pointer = null;
      _animateTo(1.0);
    }
  }

  @override
  void dispose() {
    _controller?.dispose();
    super.dispose();
  }

  void _release(PointerEvent event) {
    if (mounted && _pointer == event.pointer) {
      _pointer = null;
      _animateTo(1.0);
    }
  }

  @override
  Widget build(BuildContext context) {
    final controller = _controller;
    // Skip AnimatedBuilder + Transform on initial unpressed mounts; allocate
    // them lazily once a press actually starts.
    final feedback = controller == null
        ? widget.child
        : AnimatedBuilder(
            animation: controller,
            child: widget.child,
            builder: (context, child) =>
                Transform.scale(scale: _currentScale, child: child),
          );
    if (widget.onTap != null) {
      return GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: widget.onTap,
        onLongPress: widget.onLongPress,
        onTapDown: (_) => _animateTo(0.97),
        onTapUp: (_) => _animateTo(1),
        onTapCancel: () => _animateTo(1),
        child: feedback,
      );
    }
    return Listener(
      onPointerDown: (event) {
        if (widget.enabled && _pointer == null) {
          _pointer = event.pointer;
          _animateTo(0.97);
        }
      },
      onPointerUp: _release,
      onPointerCancel: _release,
      child: feedback,
    );
  }
}
