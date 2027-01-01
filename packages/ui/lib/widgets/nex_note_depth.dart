import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/scheduler.dart';

import '../tokens/nex_tokens.dart';

part 'nex_note_depth_layer.dart';

/// Shared bounds for both experiments; the shipping value is unchanged.
const nexDefaultDepthBlurSigma = 2.5;
const nexMinDepthBlurSigma = 0.5;
const nexMaxDepthBlurSigma = 8.0;

double nexNormalizeDepthBlurSigma(double value) => value.isFinite
    ? value.clamp(nexMinDepthBlurSigma, nexMaxDepthBlurSigma).toDouble()
    : nexDefaultDepthBlurSigma;

/// The already blurred Home texture, sampled outside a receding frame.
/// It is owned by the depth surface, never recaptured by the edge painter.
typedef NexDepthEdgeBlur = ({
  ui.ImageShader shader,
  Size logicalSize,
  double opacity,
});

/// The source of a note detail transition. Nesting a surface gives the
/// immediate sheet its own effect, independent of the page behind it.
class NexNoteDepthSurface extends StatefulWidget {
  const NexNoteDepthSurface({
    super.key,
    this.transformKey,
    this.edgePainter,
    this.edgeSnapshotPainter,
    this.edgeSnapshotEnabled,
    required this.child,
  });

  final Key? transformKey;

  /// Optional continuation of a page background outside its receding frame.
  final CustomPainter Function(
    double scale,
    double dy,
    double radius,
    NexDepthEdgeBlur? blur,
  )?
  edgePainter;

  /// Adds genuine offscreen background pixels to the same blur capture.
  final void Function(Canvas canvas, Size logicalSize, double pad)?
  edgeSnapshotPainter;
  final bool Function()? edgeSnapshotEnabled;
  final Widget child;

  @override
  State<NexNoteDepthSurface> createState() => NexNoteDepthSurfaceState();
}

class NexNoteDepthSurfaceState extends State<NexNoteDepthSurface>
    with WidgetsBindingObserver {
  /// A gaussian of a fraction of a pixel softens nothing a person can see.
  /// Below this sigma the blur layer is left out of the frame entirely.
  static const _visibleBlurSigma = 0.1;

  /// At sigma 2.5 logical px, a 1.0x logical snapshot preserves >40 dB PSNR
  /// against native-DPR live BackdropFilter while cutting pixel count by ~7.6x
  /// on 2.75x displays (~1.3 MiB vs ~9.6 MiB) and blurring once instead of on
  /// every animation frame.
  static const _maxBlurPixelRatio = 1.0;

  /// Minimum spacing between settled background recaptures when an underlying
  /// animation (such as a button ripple) repaints on consecutive frames.
  static const _settledRefreshCooldown = Duration(milliseconds: 120);

  static final _identity = Matrix4.identity();

  // Keep the builder attached across routes. A normal dismissal has already
  // painted progress zero, so detaching must not schedule another Home frame.
  final _driver = ProxyAnimation(kAlwaysDismissedAnimation);
  final _boundaryKey = GlobalKey();
  bool _observing = false;
  GlobalKey? _opaqueContent;
  Size _cover = Size.zero;
  bool _blurEnabled = true;
  bool _liveBlur = false;
  bool _gradualBlur = true;
  double _blurSigma = nexDefaultDepthBlurSigma;
  Color? _localScrim;
  bool _depthEnabled = true;
  Curve _openCurve = NexMotion.curve;
  Curve? _reverseCurve;

  /// True only during the sheet's uninterrupted initial forward rise, before
  /// settling, reversing, or dragging. Once false, forward snaps (such as a
  /// cancelled swipe) follow Flutter's `Split` curve which starts at raw
  /// `progress`, never at the opening curve's transform.
  bool _initialEntry = false;
  double _lastProgress = 0.0;

  ui.Image? _blurredImage;
  // Only the exposed bounds change layout during the transition. Let the
  // painter follow focus directly, keeping the texture subtree mounted.
  Widget? _blurLayer;
  ui.ImageShader? _blurredEdgeShader;
  int _capturedPad = 0;
  Size? _capturedSize;
  double _capturedPixelRatio = 1.0;
  Object? _capturedThemeKey;
  int _paintEpoch = 0;
  int _capturedEpoch = -1;
  Duration? _lastCaptureTimeStamp;
  Timer? _trailingRefresh;
  int _followGeneration = 0;
  bool _refreshScheduled = false;
  bool _lowMemory = false;
  int _debugBlurCaptureCount = 0;

  @visibleForTesting
  bool get debugHasCachedBlur => _blurredImage != null;

  @visibleForTesting
  int get debugBlurCaptureCount => _debugBlurCaptureCount;

  @visibleForTesting
  Size? get debugCachedBlurSize => _capturedSize;

  @override
  void dispose() {
    if (_observing) WidgetsBinding.instance.removeObserver(this);
    _disposeBlurredImage();
    super.dispose();
  }

  @override
  void didHaveMemoryPressure() {
    _lowMemory = true;
    if (_blurredImage != null) {
      _disposeBlurredImage();
      if (mounted && _driver.value > 0) setState(() {});
    }
  }

  void _disposeBlurredImage() {
    _trailingRefresh?.cancel();
    _trailingRefresh = null;
    final previous = _blurredImage;
    _blurredEdgeShader?.dispose();
    _blurredEdgeShader = null;
    _capturedPad = 0;
    _blurLayer = null;
    _blurredImage = null;
    _capturedSize = null;
    _capturedThemeKey = null;
    _capturedEpoch = -1;
    _lastCaptureTimeStamp = null;
    previous?.dispose();
  }

  Object _themeKeyOf(BuildContext context) {
    final theme = Theme.of(context);
    return (
      theme.brightness,
      theme.colorScheme.surface.toARGB32(),
      theme.scaffoldBackgroundColor.toARGB32(),
    );
  }

  void _onChildPainted(_DepthLayer layer) {
    final nested = !layer.fullPaint;
    _paintEpoch++;
    if (_blurredImage == null || !_driver.isCompleted || _lowMemory) return;
    if (nested) {
      if (_refreshScheduled) {
        layer.checkPresentation();
        return;
      }
      // Ripples and scrolling layers can repaint long after the route has
      // settled. Sample their final state only after the burst goes quiet.
      _queueTrailingRefresh(_settledRefreshCooldown);
      return;
    }
    final elapsed =
        WidgetsBinding.instance.currentFrameTimeStamp - _lastCaptureTimeStamp!;
    if (elapsed < _settledRefreshCooldown) {
      _queueTrailingRefresh(_settledRefreshCooldown - elapsed);
    } else {
      _scheduleBlurRefresh();
    }
  }

  void _queueTrailingRefresh(Duration delay) {
    _trailingRefresh?.cancel();
    _trailingRefresh = Timer(delay, () {
      _trailingRefresh = null;
      if (!mounted ||
          !_driver.isCompleted ||
          _blurredImage == null ||
          _paintEpoch == _capturedEpoch) {
        return;
      }
      _scheduleBlurRefresh();
      // Timers can expire at idle. A post-frame callback by itself won't
      // request the frame that runs it.
      WidgetsBinding.instance.ensureVisualUpdate();
    });
  }

  void _scheduleBlurRefresh() {
    if (_refreshScheduled) return;
    _refreshScheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _refreshScheduled = false;
      if (!mounted ||
          !_blurEnabled ||
          _liveBlur ||
          _lowMemory ||
          _driver.isDismissed ||
          _driver.status == AnimationStatus.reverse ||
          MediaQuery.disableAnimationsOf(context) ||
          MediaQuery.highContrastOf(context)) {
        return;
      }
      final targetScale = _targetBlurPixelRatio(context);
      final targetTheme = _themeKeyOf(context);
      final boundary = _boundary();
      if (boundary == null || !boundary.hasSize || boundary.size.isEmpty) {
        return;
      }
      final sizeChanged = boundary.size != _capturedSize;
      if (_blurredImage == null ||
          _paintEpoch != _capturedEpoch ||
          _capturedPixelRatio != targetScale ||
          _capturedThemeKey != targetTheme ||
          sizeChanged) {
        if (_captureBlurredSnapshot(targetScale, targetTheme)) {
          setState(() {});
        }
      }
    });
  }

  RenderRepaintBoundary? _boundary() {
    final ro = _boundaryKey.currentContext?.findRenderObject();
    return ro is RenderRepaintBoundary && ro.attached ? ro : null;
  }

  double _targetBlurPixelRatio(BuildContext context) {
    final dpr = MediaQuery.devicePixelRatioOf(context);
    return math.min(dpr, _maxBlurPixelRatio).clamp(0.5, _maxBlurPixelRatio);
  }

  /// Captures the source surface once at [_maxBlurPixelRatio] and pre-blurs it
  /// at [_blurSigma]. Subsequent open, settle, drag, cancel, and close
  /// frames composite this texture directly without per-frame BackdropFilter
  /// readbacks or blur shaders.
  bool _captureBlurredSnapshot(double pixelRatio, Object themeKey) {
    if (!_blurEnabled || _liveBlur) return false;
    final boundary = _boundary();
    if (boundary == null || !boundary.hasSize || boundary.size.isEmpty) {
      return false;
    }
    if (kDebugMode && boundary.debugNeedsPaint) {
      _scheduleBlurRefresh();
      return false;
    }
    ui.Image? raw;
    ui.Image? blurred;
    ui.Picture? picture;
    ui.ImageShader? rawShader;
    try {
      raw = boundary.toImageSync(pixelRatio: pixelRatio);
      final width = raw.width;
      final height = raw.height;
      if (width <= 0 || height <= 0) {
        return false;
      }
      final sigma = _blurSigma * pixelRatio;
      final extend =
          _depthEnabled &&
          widget.edgeSnapshotPainter != null &&
          (widget.edgeSnapshotEnabled?.call() ?? true);
      final pad = extend ? (width * .04).ceil() : 0;
      final expandedWidth = width + 2 * pad;
      final bounds = Rect.fromLTWH(
        0,
        0,
        expandedWidth.toDouble(),
        height.toDouble(),
      );
      final recorder = ui.PictureRecorder();
      final canvas = Canvas(recorder, bounds);
      final filter = Paint()
        ..imageFilter = ui.ImageFilter.blur(
          sigmaX: sigma,
          sigmaY: sigma,
          tileMode: ui.TileMode.clamp,
        );
      if (extend) {
        // Assemble the true overscan and Home in the same picture before
        // applying one blur. No additional readback or per-frame filtering.
        canvas.saveLayer(bounds, filter);
        canvas.translate(pad.toDouble(), 0);
        rawShader = ui.ImageShader(
          raw,
          ui.TileMode.clamp,
          ui.TileMode.clamp,
          _identity.storage,
          filterQuality: FilterQuality.low,
        );
        canvas.drawRect(
          Rect.fromLTWH(
            -pad.toDouble(),
            0,
            expandedWidth.toDouble(),
            height.toDouble(),
          ),
          Paint()..shader = rawShader,
        );
        canvas.scale(pixelRatio);
        widget.edgeSnapshotPainter!(canvas, boundary.size, pad / pixelRatio);
        canvas.restore();
      } else {
        canvas.drawImage(raw, Offset.zero, filter);
      }
      picture = recorder.endRecording();
      blurred = picture.toImageSync(expandedWidth, height);
      final matrix = Matrix4.diagonal3Values(1 / pixelRatio, 1 / pixelRatio, 1)
        ..setTranslationRaw(-pad / pixelRatio, 0, 0);
      final edgeShader = widget.edgePainter == null
          ? null
          : ui.ImageShader(
              blurred,
              ui.TileMode.clamp,
              ui.TileMode.clamp,
              matrix.storage,
              filterQuality: FilterQuality.low,
            );
      _trailingRefresh?.cancel();
      _trailingRefresh = null;
      final previous = _blurredImage;
      _blurredEdgeShader?.dispose();
      _blurredEdgeShader = edgeShader;
      _capturedPad = pad;
      _blurLayer = null;
      _blurredImage = blurred;
      blurred = null;
      _capturedSize = boundary.size;
      _capturedPixelRatio = pixelRatio;
      _capturedThemeKey = themeKey;
      _capturedEpoch = _paintEpoch;
      _lastCaptureTimeStamp = WidgetsBinding.instance.currentFrameTimeStamp;
      _debugBlurCaptureCount++;
      previous?.dispose();
      return true;
    } catch (_) {
      return false;
    } finally {
      picture?.dispose();
      rawShader?.dispose();
      raw?.dispose();
      blurred?.dispose();
    }
  }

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
    Color? localScrim,
    bool blur = true,
    bool liveBlur = false,
    bool gradualBlur = true,
    double blurSigma = nexDefaultDepthBlurSigma,
    bool depth = true,
    Curve curve = NexMotion.curve,
    Curve? reverseCurve,
  }) {
    final animation = route.animation;
    if (animation == null) return;
    if (!_observing) {
      _observing = true;
      WidgetsBinding.instance.addObserver(this);
    }
    // The modal builds in the Navigator overlay, not in this surface.
    // Attach the animation and read the laid-out cover in one post-frame pass
    // so the surface does not rebuild twice on the opening frame, and capture
    // the pre-blurred backdrop after Frame 1 has already finished painting.
    final generation = ++_followGeneration;
    var completed = false;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && !completed && generation == _followGeneration) {
        _lowMemory = false;
        _cover = measureCover?.call() ?? Size.zero;
        _opaqueContent = opaqueContent;
        _localScrim = localScrim;
        final normalizedSigma = nexNormalizeDepthBlurSigma(blurSigma);
        final blurChanged =
            _liveBlur != liveBlur ||
            _gradualBlur != gradualBlur ||
            _blurSigma != normalizedSigma;
        _blurEnabled = blur;
        _liveBlur = liveBlur;
        _gradualBlur = gradualBlur;
        _blurSigma = normalizedSigma;
        _depthEnabled = depth;
        _openCurve = curve;
        _reverseCurve = reverseCurve;
        _initialEntry = animation.status == AnimationStatus.forward;
        _lastProgress = animation.value;
        // Always release any prior route's cached texture (e.g. rapid close +
        // reopen) and defer fresh capture off Frame 1 so opening the sheet
        // never competes with snapshot rasterization.
        if (!identical(_driver.parent, animation)) {
          _disposeBlurredImage();
        } else if (!blur ||
            liveBlur ||
            blurChanged ||
            MediaQuery.disableAnimationsOf(context) ||
            MediaQuery.highContrastOf(context)) {
          _disposeBlurredImage();
        }
        _driver.parent = animation;
      }
    });
    unawaited(
      route.completed.then<void>((_) {
        completed = true;
        if (mounted && identical(_driver.parent, animation)) {
          _opaqueContent = null;
          _disposeBlurredImage();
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

  Widget _wrapSurface({
    required Matrix4 transform,
    required double radius,
    required Widget child,
    CustomClipper<Rect>? sourceClip,
    CustomPainter? edgePainter,
  }) {
    final surface = Transform(
      key: widget.transformKey ?? const ValueKey('note-depth-source'),
      alignment: Alignment.topCenter,
      transform: transform,
      child: ClipRRect(
        clipBehavior: radius > 0
            ? Clip.antiAlias
            : sourceClip == null
            ? Clip.none
            : Clip.hardEdge,
        clipper: radius > 0 || sourceClip != null
            ? _DepthOutline(radius, sourceClip)
            : null,
        child: child,
      ),
    );
    return widget.edgePainter == null
        ? surface
        : CustomPaint(painter: edgePainter, child: surface);
  }

  @override
  Widget build(BuildContext context) {
    final source = _DepthBoundary(
      key: _boundaryKey,
      onPaint: _onChildPainted,
      child: widget.child,
    );
    // Keep the content widgets stable while only the outline and transform
    // change. Local scrims and live filters still follow every tick.
    Widget contents([Widget? overlay, Color? scrim]) => Stack(
      fit: StackFit.passthrough,
      clipBehavior: Clip.none,
      children: [
        source,
        if (overlay != null)
          Positioned.fill(child: IgnorePointer(child: overlay)),
        if (scrim != null)
          Positioned.fill(
            child: IgnorePointer(
              child: ColoredBox(
                key: const ValueKey('note-local-scrim'),
                color: scrim,
              ),
            ),
          ),
      ],
    );
    final plain = contents();
    Widget? lastOverlay;
    Widget? combined;
    return AnimatedBuilder(
      animation: _driver,
      child: plain,
      builder: (context, child) {
        final animation = _driver;
        if (animation.value == 0.0 && _blurredImage == null) {
          combined = lastOverlay = null;
          _lastProgress = 0.0;
          return _wrapSurface(transform: _identity, radius: 0, child: child!);
        }
        final disableAnimations = MediaQuery.disableAnimationsOf(context);
        final highContrast = MediaQuery.highContrastOf(context);
        if ((disableAnimations || highContrast) && _blurredImage != null) {
          _disposeBlurredImage();
        }
        final progress = disableAnimations ? 0.0 : animation.value;
        // Start the retreat on the sheet's ease-out curve, so its movement
        // settles together with the panel. Keep focus gradual while most of
        // the background is still exposed, when blur has the most work to do.
        final lift = _openCurve.transform(progress);
        final focus = NexMotion.moveCurve.transform(progress);
        final blurFocus = _gradualBlur ? focus : (progress > 0 ? 1.0 : 0.0);
        final sigma = _blurSigma * blurFocus;
        final retreat = _depthEnabled ? lift : 0.0;
        final scale = 1 - .035 * retreat;
        const offset = (NexSpacing.xs + NexSpacing.sm) / 2;
        const corner = (NexRadius.xl + NexRadius.pill) / 2;
        final blur =
            _blurEnabled && sigma >= _visibleBlurSigma && !highContrast;
        if (_blurEnabled &&
            !_liveBlur &&
            !highContrast &&
            !disableAnimations &&
            !_lowMemory) {
          final targetScale = _targetBlurPixelRatio(context);
          final targetTheme = _themeKeyOf(context);
          if (_blurredImage != null &&
              (_capturedPixelRatio != targetScale ||
                  _capturedThemeKey != targetTheme)) {
            _scheduleBlurRefresh();
          }
          final boundary = _boundary();
          final sizeChanged =
              boundary != null &&
              boundary.hasSize &&
              boundary.size != _capturedSize;
          if (blur && _blurredImage == null) {
            // A large frame jump reached visible sigma before Frame 2's
            // post-frame capture ran: capture from the already-painted layer
            // now, falling back to BackdropFilter for one frame if dirty.
            _captureBlurredSnapshot(targetScale, targetTheme);
          } else if ((progress > 0 && _blurredImage == null) ||
              (blur && sizeChanged)) {
            _scheduleBlurRefresh();
          } else if (blur &&
              animation.isCompleted &&
              _paintEpoch != _capturedEpoch &&
              _trailingRefresh == null) {
            // A change during the rise or a cancelled drag may have been
            // the last paint. Catch it once the route has settled.
            _queueTrailingRefresh(_settledRefreshCooldown);
          }
        }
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
        final exposedClip = _ExposedArea(
          _cover,
          coverFraction,
          scale,
          animation.status == AnimationStatus.reverse && _opaqueContent != null
              ? _contentBounds
              : null,
        );
        final clipSource = (retreat > 0 || blur) && _opaqueContent != null;
        final cached = _blurredImage;
        final capturedSize = _capturedSize;
        Widget? overlay;
        if (blur) {
          final texture = cached != null && capturedSize != null
              ? (_blurLayer ??= RepaintBoundary(
                  child: CustomPaint(
                    key: const ValueKey('note-depth-blur'),
                    painter: _BlurredBackdropPainter(
                      image: cached,
                      logicalSize: capturedSize,
                      pixelRatio: _capturedPixelRatio,
                      pad: _capturedPad,
                      animation: _driver,
                      gradual: _gradualBlur,
                    ),
                    child: const SizedBox.expand(),
                  ),
                ))
              : BackdropFilter(
                  key: const ValueKey('note-depth-blur'),
                  filter: ui.ImageFilter.blur(
                    sigmaX: sigma,
                    sigmaY: sigma,
                    tileMode: ui.TileMode.clamp,
                  ),
                  child: const SizedBox.expand(),
                );
          // A translucent sheet only bounds the blur. Its live source must
          // remain visible underneath the full sheet.
          overlay = clipSource
              ? texture
              : ClipRect(clipper: exposedClip, child: texture);
        }
        final scrim = focus > 0 && !highContrast
            ? _localScrim?.withValues(alpha: (_localScrim?.a ?? 0) * focus)
            : null;
        final Widget stack;
        if (scrim == null && overlay == null) {
          combined = lastOverlay = null;
          stack = child!;
        } else if (scrim == null && identical(overlay, _blurLayer)) {
          if (!identical(overlay, lastOverlay)) {
            combined = contents(overlay);
            lastOverlay = overlay;
          }
          stack = combined!;
        } else {
          stack = contents(overlay, scrim);
        }
        final edges = widget.edgePainter;
        return _wrapSurface(
          transform: Matrix4.diagonal3Values(scale, scale, 1)
            ..setEntry(1, 3, offset * retreat),
          radius: corner * retreat,
          sourceClip: clipSource ? exposedClip : null,
          edgePainter: edges == null || retreat == 0
              ? null
              : edges(
                  scale,
                  offset * retreat,
                  corner * retreat,
                  blur && _blurredEdgeShader != null && capturedSize != null
                      ? (
                          shader: _blurredEdgeShader!,
                          logicalSize: capturedSize,
                          opacity: blurFocus,
                        )
                      : null,
                ),
          child: stack,
        );
      },
    );
  }
}
