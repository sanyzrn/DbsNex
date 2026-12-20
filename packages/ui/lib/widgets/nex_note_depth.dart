import 'dart:async';

import 'package:flutter/material.dart';

import '../tokens/nex_tokens.dart';

/// The source of a note detail transition. Nesting a surface gives the
/// immediate sheet its own effect, independent of the page behind it.
class NexNoteDepthSurface extends StatefulWidget {
  const NexNoteDepthSurface({
    super.key,
    this.transformKey,
    required this.child,
  });

  final Key? transformKey;
  final Widget child;

  @override
  State<NexNoteDepthSurface> createState() => NexNoteDepthSurfaceState();
}

class NexNoteDepthSurfaceState extends State<NexNoteDepthSurface> {
  Animation<double>? _animation;

  static NexNoteDepthSurfaceState? maybeOf(BuildContext context) =>
      context.findAncestorStateOfType<NexNoteDepthSurfaceState>();

  void follow(ModalRoute<dynamic> route) {
    final animation = route.animation;
    if (animation == null) return;
    // The modal builds in the Navigator overlay, not in this surface.
    var completed = false;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && !completed) setState(() => _animation = animation);
    });
    unawaited(
      route.completed.then<void>((_) {
        completed = true;
        if (mounted && identical(_animation, animation)) {
          setState(() => _animation = null);
        }
      }),
    );
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: _animation ?? kAlwaysDismissedAnimation,
    child: RepaintBoundary(child: widget.child),
    builder: (context, child) {
      final t = MediaQuery.disableAnimationsOf(context)
          ? 0.0
          : NexMotion.moveCurve.transform(_animation?.value ?? 0);
      final scale = 1 - .035 * t;
      const offset = (NexSpacing.xs + NexSpacing.sm) / 2;
      const corner = (NexRadius.xl + NexRadius.pill) / 2;
      return ColoredBox(
        color: Theme.of(context).colorScheme.onSurface
            .withValues(alpha: .12 * t),
        child: Transform(
          key: widget.transformKey ?? const ValueKey('note-depth-source'),
          alignment: Alignment.topCenter,
          transform: Matrix4.diagonal3Values(scale, scale, 1)
            ..setEntry(1, 3, offset * t),
          child: ClipRRect(
            clipBehavior: t == 0 ? Clip.none : Clip.antiAlias,
            borderRadius: BorderRadius.circular(corner * t),
            child: child,
          ),
        ),
      );
    },
  );
}
