part of 'landscape.dart';

/// Shares the held scene's pixels with the small margin outside Home. No
/// second scene, readback or raster allocation. The sampler is depth-only.
class LandscapeEdges {
  ui.Image? _image;
  ui.ImageShader? _shader;
  double _ratio = 1, _height = 0, _corner = 0, _shift = 0, _opacity = 0;
  bool _flip = false;

  void configure({
    required double height,
    required double corner,
    required double shift,
    required double opacity,
    required bool flip,
  }) {
    _height = height;
    _corner = corner;
    _shift = shift;
    _opacity = opacity;
    _flip = flip;
  }

  void _hold(ui.Image image, double ratio) {
    if (_image?.isCloneOf(image) == true) return;
    _clear();
    _image = image.clone();
    _ratio = ratio;
  }

  void _clear() {
    _shader?.dispose();
    _shader = null;
    _image?.dispose();
    _image = null;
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
    if (bottom <= 0) return;
    final outer = Rect.fromLTRB(-side, -dy / scale, width + side, bottom);
    final inner = Rect.fromLTRB(pixel, pixel, width - pixel, bottom);
    void drawMargin(Rect outer, Rect inner, Radius corner, Paint paint) {
      canvas.drawDRRect(
        RRect.fromRectAndRadius(outer, Radius.zero),
        RRect.fromRectAndCorners(inner, topLeft: corner, topRight: corner),
        paint,
      );
    }

    canvas.save();
    // Both layers use exactly the same page coordinates as the transformed
    // Home. Their overlap is hidden beneath the antialiased rounded frame.
    canvas.translate(dx, dy);
    canvas.scale(scale, scale);
    if (image != null && (blur?.opacity ?? 0) < 1) {
      final shader = scene._shader ??= ui.ImageShader(
        image,
        TileMode.mirror,
        TileMode.mirror,
        Matrix4.diagonal3Values(pixel, pixel, 1).storage,
        filterQuality: FilterQuality.medium,
      );
      canvas.save();
      canvas.translate(scene._flip ? width : 0, scene._shift);
      canvas.scale(scene._flip ? -1 : 1, 1);
      final shift = Offset(0, -scene._shift);
      drawMargin(
        outer.shift(shift),
        inner.shift(shift),
        Radius.circular(radius),
        Paint()
          ..shader = shader
          ..color = Colors.white.withValues(alpha: scene._opacity),
      );
      canvas.restore();
    }
    final cached = blur;
    if (cached != null) {
      // Reflect only the narrow exterior strip of the composite cached blur.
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
      drawMargin(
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
