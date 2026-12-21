import 'dart:async';
import 'dart:ui' as ui;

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
  Size _cover = Size.zero;

  // A full-width detail hides the bottom of its source. Use the content
  // alone as a conservative lower bound (excluding the handle and insets).
  void updateCover(ModalRoute<dynamic> route, Size size) {
    if (!mounted ||
        _animation == null ||
        route.animation != _animation ||
        size == _cover) {
      return;
    }
    setState(() => _cover = size);
  }

  static NexNoteDepthSurfaceState? maybeOf(BuildContext context) =>
      context.findAncestorStateOfType<NexNoteDepthSurfaceState>();

  void follow(ModalRoute<dynamic> route) {
    final animation = route.animation;
    if (animation == null) return;
    // The modal builds in the Navigator overlay, not in this surface.
    var completed = false;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && !completed) {
        setState(() {
          _animation = animation;
          _cover = Size.zero;
        });
      }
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
      final progress = MediaQuery.disableAnimationsOf(context)
          ? 0.0
          : _animation?.value ?? 0.0;
      // Start the retreat on the sheet's ease-out curve, so its movement
      // settles together with the panel. Keep focus gradual while most of
      // the background is still exposed, when blur has the most work to do.
      final lift = NexMotion.curve.transform(progress);
      final focus = NexMotion.moveCurve.transform(progress);
      final scale = 1 - .035 * lift;
      const offset = (NexSpacing.xs + NexSpacing.sm) / 2;
      const corner = (NexRadius.xl + NexRadius.pill) / 2;
      final blur = focus > 0 && !MediaQuery.highContrastOf(context);
      // Leave the theme's real backdrop exposed at the edges. Painting a
      // second wash here also tinted transparent pages below their app bar.
      return Transform(
        key: widget.transformKey ?? const ValueKey('note-depth-source'),
        alignment: Alignment.topCenter,
        transform: Matrix4.diagonal3Values(scale, scale, 1)
          ..setEntry(1, 3, offset * lift),
        child: ClipRRect(
          clipBehavior: lift == 0 ? Clip.none : Clip.antiAlias,
          borderRadius: BorderRadius.circular(corner * lift),
          child: Stack(
            fit: StackFit.passthrough,
            clipBehavior: Clip.none,
            children: [
              child!,
              if (blur)
                Positioned.fill(
                  child: IgnorePointer(
                    child: ClipRect(
                      clipper: _ExposedArea(_cover, progress, scale),
                      child: BackdropFilter(
                        key: const ValueKey('note-depth-blur'),
                        filter: ui.ImageFilter.blur(
                          sigmaX: 2.5 * focus,
                          sigmaY: 2.5 * focus,
                          tileMode: ui.TileMode.clamp,
                        ),
                        child: const SizedBox.expand(),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      );
    },
  );
}

/// Keep a little overlap behind the sheet's rounded corners. During a drag
/// the sheet follows raw route progress; on entry its ease-out travels at
/// least that far. Never cut the visible side gutters of a narrow sheet.
class _ExposedArea extends CustomClipper<Rect> {
  const _ExposedArea(this.cover, this.progress, this.scale);
  final Size cover;
  final double progress;
  final double scale;

  @override
  Rect getClip(Size size) {
    final full = Offset.zero & size;
    if (cover.width < size.width * scale) return full;
    final bottom =
        (size.height - cover.height * progress + NexRadius.xl) / scale;
    return Rect.fromLTRB(0, 0, size.width, bottom.clamp(0, size.height));
  }

  @override
  bool shouldReclip(_ExposedArea old) =>
      old.cover != cover || old.progress != progress || old.scale != scale;
}
