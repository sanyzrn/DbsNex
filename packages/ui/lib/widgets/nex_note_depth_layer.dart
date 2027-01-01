part of 'nex_note_depth.dart';

/// Paints the pre-blurred backdrop image clipped to the exposed strip, fading
/// its alpha with the transition's focus curve in a single textured draw call.
class _BlurredBackdropPainter extends CustomPainter {
  _BlurredBackdropPainter({
    required this.image,
    required this.logicalSize,
    required this.pixelRatio,
    required this.pad,
    required this.animation,
    required this.gradual,
  }) : super(repaint: animation);

  final ui.Image image;
  final Size logicalSize;
  final double pixelRatio;
  final int pad;
  final Animation<double> animation;
  final bool gradual;

  @override
  void paint(Canvas canvas, Size size) {
    final srcWidth = math.min(
      (image.width - 2 * pad).toDouble(),
      logicalSize.width * pixelRatio,
    );
    final srcHeight = math.min(
      image.height.toDouble(),
      logicalSize.height * pixelRatio,
    );
    if (srcWidth <= 0 || srcHeight <= 0 || size.isEmpty) return;
    // The 1.0x blurred texture is always upscaled on HiDPI displays; bilinear
    // filtering avoids generating an unused GPU mipmap pyramid on Frame 2.
    final paint = Paint()..filterQuality = FilterQuality.low;
    final opacity = gradual
        ? NexMotion.moveCurve.transform(animation.value)
        : (animation.value > 0 ? 1.0 : 0.0);
    if (opacity < 1.0) {
      paint.color = Color.fromRGBO(255, 255, 255, opacity.clamp(0.0, 1.0));
    }
    canvas.drawImageRect(
      image,
      Rect.fromLTWH(pad.toDouble(), 0, srcWidth, srcHeight),
      Offset.zero & size,
      paint,
    );
  }

  @override
  bool shouldRepaint(_BlurredBackdropPainter old) =>
      !identical(old.image, image) ||
      old.logicalSize != logicalSize ||
      old.pixelRatio != pixelRatio ||
      old.pad != pad ||
      old.animation != animation ||
      old.gradual != gradual;
}

/// Nested boundaries (e.g. a card or app bar) can repaint independently.
/// Observe scene composition on the existing source layer. Unchanged,
/// retained subtrees skip [OffsetLayer.addToScene].
class _DepthBoundary extends RepaintBoundary {
  const _DepthBoundary({
    super.key,
    required this.onPaint,
    required super.child,
  });

  final ValueChanged<_DepthLayer> onPaint;

  @override
  RenderRepaintBoundary createRenderObject(BuildContext context) =>
      _DepthRenderBoundary(onPaint);
}

class _DepthRenderBoundary extends RenderRepaintBoundary {
  _DepthRenderBoundary(this.onPaint);

  final ValueChanged<_DepthLayer> onPaint;

  @override
  void paint(PaintingContext context, Offset offset) {
    (layer! as _DepthLayer).fullPaint = true;
    super.paint(context, offset);
  }

  @override
  OffsetLayer updateCompositedLayer({required OffsetLayer? oldLayer}) =>
      oldLayer ?? _DepthLayer(onPaint);
}

class _DepthLayer extends OffsetLayer {
  _DepthLayer(this.onPaint);

  bool fullPaint = false;

  final ValueChanged<_DepthLayer> onPaint;

  // A FollowerLayer disables retained rendering even when nothing changes.
  // If the refresh frame itself recomposed a nested layer, distinguish
  // presenting that refresh from a new paint. No tree walk on normal frames.
  List<PictureLayer>? _presenting;

  void checkPresentation() {
    final pictures = <PictureLayer>[];
    if (!_collect(this, pictures)) return;
    _presenting = pictures;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _presenting = null);
    });
  }

  static bool _collect(ContainerLayer root, List<PictureLayer> pictures) {
    var follower = false;
    for (
      Layer? layer = root.firstChild;
      layer != null;
      layer = layer.nextSibling
    ) {
      if (layer is PictureLayer) pictures.add(layer);
      if (layer is FollowerLayer) follower = true;
      if (layer is ContainerLayer && _collect(layer, pictures)) follower = true;
    }
    return follower;
  }

  @override
  void addToScene(ui.SceneBuilder builder) {
    super.addToScene(builder);
    if (WidgetsBinding.instance.schedulerPhase !=
        SchedulerPhase.persistentCallbacks) {
      return;
    }
    final previous = _presenting;
    _presenting = null;
    if (previous != null && !fullPaint) {
      final current = <PictureLayer>[];
      if (_collect(this, current) && listEquals(previous, current)) return;
    }
    onPaint(this);
    fullPaint = false;
  }
}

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

/// Intersect the moving corners and the exposed band in one retained layer.
/// A full-width opaque sheet hides the bottom corners once the cut is above
/// them. While the cut crosses a corner, keep the full rounded outline and
/// overdraw at most the corner band rather than flatten a visible arc.
class _DepthOutline extends CustomClipper<RRect> {
  const _DepthOutline(this.radius, this.exposed);

  final double radius;
  final CustomClipper<Rect>? exposed;

  @override
  RRect getClip(Size size) {
    final full = Offset.zero & size;
    final corner = Radius.circular(radius);
    final cut = exposed?.getClip(size) ?? full;
    if (cut.bottom >= size.height - radius || cut.height < radius * 2) {
      return RRect.fromRectAndRadius(full, corner);
    }
    return RRect.fromRectAndCorners(cut, topLeft: corner, topRight: corner);
  }

  @override
  bool shouldReclip(_DepthOutline old) =>
      old.radius != radius || old.exposed != exposed;
}
