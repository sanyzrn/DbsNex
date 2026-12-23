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
  /// A gaussian of a fraction of a pixel softens nothing a person can see.
  /// Below this sigma the blur layer is left out of the frame entirely: a
  /// `BackdropFilter` costs a readback and a filter pass of the whole
  /// exposed area even at sigma 0, and the rise's first frames and the
  /// exit's last ones — exactly when the exposed area is largest — would
  /// pay it to move no pixel by a visible amount.
  static const _visibleBlurSigma = 0.1;

  Animation<double>? _animation;
  Size _cover = Size.zero;
  bool _blurEnabled = true;
  bool _depthEnabled = true;
  Curve _openCurve = NexMotion.curve;
  Curve? _reverseCurve;

  /// True only during the sheet's uninterrupted initial forward rise, before
  /// settling, reversing, or dragging. Once false, forward snaps (such as a
  /// cancelled swipe) follow Flutter's `Split` curve which starts at raw
  /// `progress`, never at the opening curve's transform.
  bool _initialEntry = false;
  double _lastProgress = 0.0;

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

  void follow(
    ModalRoute<dynamic> route, {
    Size? Function()? measureCover,
    bool blur = true,
    bool depth = true,
    Curve curve = NexMotion.curve,
    Curve? reverseCurve,
  }) {
    final animation = route.animation;
    if (animation == null) return;
    // The modal builds in the Navigator overlay, not in this surface.
    // Attach the animation and read the laid-out cover in one post-frame pass
    // so the surface does not rebuild twice on the opening frame.
    var completed = false;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && !completed) {
        final measured = measureCover?.call() ?? Size.zero;
        setState(() {
          _animation = animation;
          _cover = measured;
          _blurEnabled = blur;
          _depthEnabled = depth;
          _openCurve = curve;
          _reverseCurve = reverseCurve;
          _initialEntry = animation.status == AnimationStatus.forward;
          _lastProgress = animation.value;
        });
      }
    });
    unawaited(
      route.completed.then<void>((_) {
        completed = true;
        if (mounted && identical(_animation, animation)) {
          setState(() {
            _animation = null;
            _blurEnabled = true;
            _depthEnabled = true;
            _openCurve = NexMotion.curve;
            _reverseCurve = null;
            _initialEntry = false;
            _lastProgress = 0.0;
          });
        }
      }),
    );
  }

  @override
  Widget build(BuildContext context) {
    final disableAnimations = MediaQuery.disableAnimationsOf(context);
    final highContrast = MediaQuery.highContrastOf(context);
    return AnimatedBuilder(
      animation: _animation ?? kAlwaysDismissedAnimation,
      child: RepaintBoundary(child: widget.child),
      builder: (context, child) {
        final animation = _animation;
        final progress = disableAnimations ? 0.0 : animation?.value ?? 0.0;
        // Start the retreat on the sheet's ease-out curve, so its movement
        // settles together with the panel. Keep focus gradual while most of
        // the background is still exposed, when blur has the most work to do.
        final lift = _openCurve.transform(progress);
        final focus = NexMotion.moveCurve.transform(progress);
        final sigma = 2.5 * focus;
        final retreat = _depthEnabled ? lift : 0.0;
        final scale = 1 - .035 * retreat;
        const offset = (NexSpacing.xs + NexSpacing.sm) / 2;
        const corner = (NexRadius.xl + NexRadius.pill) / 2;
        final blur =
            _blurEnabled && sigma >= _visibleBlurSigma && !highContrast;
        // Keep the blur clip strictly at or below the sheet's actual top edge
        // on every frame:
        // - Uninterrupted initial rise uses the opening curve (`lift`).
        // - Closing (`reverse`) uses the reverse sheet curve's `.flipped`,
        //   which falls faster than linear `progress` — both on `pop` and as
        //   a lower bound after swipe-close.
        // - Drags follow raw `progress`, and cancelled swipes use `Split`
        //   which stays `>= progress`.
        if (animation != null) {
          if (animation.status != AnimationStatus.forward ||
              progress < _lastProgress) {
            _initialEntry = false;
          }
          _lastProgress = progress;
        }
        final double coverFraction;
        if (animation == null || progress >= 1.0) {
          coverFraction = progress;
        } else if (_initialEntry &&
            animation.status == AnimationStatus.forward) {
          coverFraction = lift;
        } else if (animation.status == AnimationStatus.reverse) {
          final reverseCurve =
              _reverseCurve ??
              NexMotion.sheet.reverseCurve ??
              Easing.legacyDecelerate;
          coverFraction = reverseCurve.flipped.transform(progress);
        } else {
          coverFraction = progress;
        }
        // Leave the theme's real backdrop exposed at the edges. Painting a
        // second wash here also tinted transparent pages below their app bar.
        return Transform(
          key: widget.transformKey ?? const ValueKey('note-depth-source'),
          alignment: Alignment.topCenter,
          transform: Matrix4.diagonal3Values(scale, scale, 1)
            ..setEntry(1, 3, offset * retreat),
          child: ClipRRect(
            clipBehavior: retreat == 0 ? Clip.none : Clip.antiAlias,
            borderRadius: retreat == 0
                ? BorderRadius.zero
                : BorderRadius.circular(corner * retreat),
            child: Stack(
              fit: StackFit.passthrough,
              clipBehavior: Clip.none,
              children: [
                child!,
                if (blur)
                  Positioned.fill(
                    child: IgnorePointer(
                      child: ClipRect(
                        clipper: _ExposedArea(_cover, coverFraction, scale),
                        child: BackdropFilter(
                          key: const ValueKey('note-depth-blur'),
                          filter: ui.ImageFilter.blur(
                            sigmaX: sigma,
                            sigmaY: sigma,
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
