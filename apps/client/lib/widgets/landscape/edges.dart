part of 'landscape.dart';

/// Shares the held scene's pixels with the small margin outside Home. No
/// second scene, readback or raster allocation. The sampler is depth-only.
class LandscapeEdges {
  ui.Image? _image;
  ui.ImageShader? _shader;
  double _ratio = 1,
      _height = 0,
      _corner = 0,
      _shift = 0,
      _opacity = 0,
      _bleed = 0;
  late Color _base;
  bool _flip = false;
  bool get visible => _opacity > 0;

  void configure({
    required double height,
    required double corner,
    required double shift,
    required double opacity,
    required Color base,
    required bool flip,
  }) {
    _height = height;
    _corner = corner;
    _shift = shift;
    _opacity = opacity;
    _base = base;
    _flip = flip;
  }

  void _hold(ui.Image image, double ratio, double width) {
    if (_image?.isCloneOf(image) == true) return;
    _clear();
    _image = image.clone();
    _ratio = ratio;
    _bleed = width * homeLandscapeBleed / (1 + 2 * homeLandscapeBleed);
  }

  void _clear() {
    _shader?.dispose();
    _shader = null;
    _image?.dispose();
    _image = null;
  }

  // Paint only the newly exposed real terrain into the input of the
  // existing blur pass. The center is painted by the original Home snapshot.
  void paintBlurMargins(Canvas canvas, Size size, double pad) {
    if (_image == null || _opacity <= 0 || pad <= 0) return;
    final bottom = (_height + _corner).clamp(0.0, size.height);
    if (bottom <= 0) return;
    _paintScene(canvas, size.width, Rect.fromLTRB(-pad, 0, 2, bottom));
    _paintScene(
      canvas,
      size.width,
      Rect.fromLTRB(size.width - 2, 0, size.width + pad, bottom),
    );
  }

  void _paintScene(Canvas canvas, double width, Rect rect, {RRect? hole}) {
    final image = _image;
    if (image == null || _opacity <= 0) return;
    final pixel = 1 / _ratio;
    final shader = _shader ??= ui.ImageShader(
      image,
      TileMode.clamp,
      TileMode.clamp,
      Matrix4.diagonal3Values(pixel, pixel, 1).storage,
      filterQuality: FilterQuality.low,
    );
    canvas.save();
    // The wider scene is centered around the original viewport.
    canvas.translate(_flip ? width + _bleed : -_bleed, _shift);
    canvas.scale(_flip ? -1 : 1, 1);
    Rect local(Rect r) => _flip
        ? Rect.fromLTRB(
            width + _bleed - r.right,
            r.top - _shift,
            width + _bleed - r.left,
            r.bottom - _shift,
          )
        : r.shift(Offset(_bleed, -_shift));
    final paint = Paint()..shader = shader;
    if (hole == null) {
      // The clamped Home snapshot already contains the faded sky. Replace
      // it with terrain faded once against the same base, in this draw.
      if (_opacity < 1) {
        paint.colorFilter = ColorFilter.mode(
          _base.withValues(alpha: 1 - _opacity),
          BlendMode.srcOver,
        );
      }
      canvas.drawRect(local(rect), paint);
    } else {
      paint.color = Colors.white.withValues(alpha: _opacity);
      _drawExteriorMargin(
        canvas,
        local(rect),
        local(hole.outerRect),
        hole.tlRadius,
        paint,
      );
    }
    canvas.restore();
  }

  CustomPainter painter(
    double scale,
    double dy,
    double radius,
    NexDepthEdgeBlur? blur,
  ) => _SkyEdges(this, scale, dy, radius, blur);
}

class _SkyEdges extends CustomPainter {
  const _SkyEdges(this.scene, this.scale, this.dy, this.radius, this.blur);

  final LandscapeEdges scene;
  final double scale, dy, radius;
  final NexDepthEdgeBlur? blur;

  @override
  void paint(Canvas canvas, Size size) {
    final image = scene._image;
    if ((image == null && blur == null) ||
        scene._opacity <= 0 ||
        size.isEmpty) {
      return;
    }
    final width = size.width;
    final dx = width * (1 - scale) / 2;
    final side = dx / scale;
    final pixel = 1 / scene._ratio;
    // The lower corners of the Home header extend past its nominal bottom.
    // Keep the extension through those corners, not a straight cut above them.
    final bottom = (scene._height + scene._corner).clamp(0.0, size.height);
    if (bottom <= pixel || width <= 2 * pixel) return;
    final outer = Rect.fromLTRB(-side, -dy / scale, width + side, bottom);
    final inner = Rect.fromLTRB(pixel, pixel, width - pixel, bottom);

    canvas.save();
    // Both layers use exactly the same page coordinates as the transformed
    // Home. Their overlap is hidden beneath the antialiased rounded frame.
    canvas.translate(dx, dy);
    canvas.scale(scale, scale);
    if (image != null && (blur?.opacity ?? 0) < 1) {
      scene._paintScene(
        canvas,
        width,
        outer,
        hole: RRect.fromRectAndCorners(
          inner,
          topLeft: Radius.circular(radius),
          topRight: Radius.circular(radius),
        ),
      );
    }
    final cached = blur;
    if (cached != null) {
      // Sample the real exterior strip of the composite cached blur.
      // The interior still uses its existing painter, opacity and clipping.
      final sx = size.width / cached.logicalSize.width;
      final sy = size.height / cached.logicalSize.height;
      canvas.scale(sx, sy);
      Rect rescale(Rect rect) => Rect.fromLTRB(
        rect.left / sx,
        rect.top / sy,
        rect.right / sx,
        rect.bottom / sy,
      );
      _drawExteriorMargin(
        canvas,
        rescale(outer),
        rescale(inner),
        Radius.elliptical(radius / sx, radius / sy),
        Paint()
          ..shader = cached.shader
          ..color = Colors.white.withValues(alpha: cached.opacity),
      );
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_SkyEdges old) =>
      scene != old.scene ||
      scale != old.scale ||
      dy != old.dy ||
      radius != old.radius ||
      blur != old.blur;
}

/// Paints `outer \ inner` (where [inner] has rounded top corners and square
/// bottom corners) as three disjoint edge rects plus two small corner
/// spandrels. Avoids a full-width `drawDRRect` stencil pass on Impeller while
/// shading identical pixels with zero overlap.
void _drawExteriorMargin(
  Canvas canvas,
  Rect outer,
  Rect inner,
  Radius corner,
  Paint paint,
) {
  if (inner.top > outer.top) {
    canvas.drawRect(
      Rect.fromLTRB(outer.left, outer.top, outer.right, inner.top),
      paint,
    );
  }
  if (inner.left > outer.left) {
    canvas.drawRect(
      Rect.fromLTRB(outer.left, inner.top, inner.left, outer.bottom),
      paint,
    );
  }
  if (outer.right > inner.right) {
    canvas.drawRect(
      Rect.fromLTRB(inner.right, inner.top, outer.right, outer.bottom),
      paint,
    );
  }
  final rx = min(corner.x, inner.width / 2);
  final ry = min(corner.y, inner.height);
  if (rx <= 0 || ry <= 0) return;
  final arc = Radius.elliptical(rx, ry);
  final spandrels = Path()
    ..moveTo(inner.left, inner.top)
    ..lineTo(inner.left + rx, inner.top)
    ..arcToPoint(
      Offset(inner.left, inner.top + ry),
      radius: arc,
      clockwise: false,
    )
    ..close()
    ..moveTo(inner.right, inner.top)
    ..lineTo(inner.right, inner.top + ry)
    ..arcToPoint(
      Offset(inner.right - rx, inner.top),
      radius: arc,
      clockwise: false,
    )
    ..close();
  canvas.drawPath(spandrels, paint);
}
