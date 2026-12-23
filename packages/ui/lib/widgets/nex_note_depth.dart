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

  // Keep the builder attached across routes. A normal dismissal has already
  // painted progress zero, so detaching must not schedule another Home frame.
  final _driver = ProxyAnimation(kAlwaysDismissedAnimation);
  GlobalKey? _opaqueContent;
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
        route.animation == null ||
        route.animation != _driver.parent ||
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
    GlobalKey? opaqueContent,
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
        _cover = measureCover?.call() ?? Size.zero;
        _opaqueContent = opaqueContent;
        _blurEnabled = blur;
        _depthEnabled = depth;
        _openCurve = curve;
        _reverseCurve = reverseCurve;
        _initialEntry = animation.status == AnimationStatus.forward;
        _lastProgress = animation.value;
        _driver.parent = animation;
      }
    });
    unawaited(
      route.completed.then<void>((_) {
        completed = true;
        if (mounted && identical(_driver.parent, animation)) {
          _opaqueContent = null;
          // Also restores identity if the route was removed mid-transition.
          _driver.parent = kAlwaysDismissedAnimation;
        }
      }),
    );
  }

  /// Called by the clipper at paint, after both overlay entries laid out.
  /// The content sits below the handle, leaving extra corner clearance.
  /// Resolve only translations so scaled/nested pages retain the old bound.
  Rect? _contentBounds() {
    final box = _opaqueContent?.currentContext?.findRenderObject();
    final source = context.findRenderObject();
    if (box is! RenderBox ||
        !box.attached ||
        !box.hasSize ||
        source == null ||
        !source.attached ||
        box.owner != source.owner) {
      return null;
    }
    final origin = MatrixUtils.getAsTranslation(box.getTransformTo(source));
    if (origin == null || !origin.isFinite) return null;
    return origin & box.size;
  }

  @override
  Widget build(BuildContext context) {
    final disableAnimations = MediaQuery.disableAnimationsOf(context);
    final highContrast = MediaQuery.highContrastOf(context);
    return AnimatedBuilder(
      animation: _driver,
      child: RepaintBoundary(child: widget.child),
      builder: (context, child) {
        final animation = _driver;
        final progress = disableAnimations ? 0.0 : animation.value;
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
        // A cancelled drag can switch Flutter to a Split curve. Only the
        // initial rise can rely on the configured opening curve.
        if (animation.status != AnimationStatus.forward ||
            progress < _lastProgress) {
          _initialEntry = false;
        }
        _lastProgress = progress;
        final double coverFraction;
        if (progress >= 1.0) {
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
                        clipper: _ExposedArea(
                          _cover,
                          coverFraction,
                          scale,
                          animation.status == AnimationStatus.reverse &&
                                  _opaqueContent != null
                              ? _contentBounds
                              : null,
                        ),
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
  const _ExposedArea(this.cover, this.progress, this.scale, this.bounds);
  final Rect? Function()? bounds;
  final Size cover;
  final double progress;
  final double scale;

  @override
  Rect getClip(Size size) {
    final full = Offset.zero & size;
    if (cover.width < size.width * scale) return full;
    // A flipped curve is conservative, but can include most of an opaque
    // sheet during pop. Trim only pixels covered by its actual layout.
    // The source's downward lift adds a few more safe pixels of overlap.
    var top = size.height - cover.height * progress;
    final content = bounds?.call();
    final inset = size.width * (1 - scale) / 2;
    if (content != null &&
        content.left <= inset &&
        content.right >= size.width - inset &&
        content.bottom >= size.height &&
        content.top < top) {
      top = content.top;
    }
    final bottom = (top + NexRadius.xl) / scale;
    return Rect.fromLTRB(0, 0, size.width, bottom.clamp(0, size.height));
  }

  @override
  bool shouldReclip(_ExposedArea old) =>
      old.bounds != bounds ||
      old.cover != cover ||
      old.progress != progress ||
      old.scale != scale;
}
