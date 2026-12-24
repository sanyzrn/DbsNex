part of 'landscape.dart';

/// Shares the held scene's pixels with the small margin outside Home. No
/// second scene, readback or raster allocation. The sampler is depth-only.
class LandscapeEdges {
  ui.Image? _image;
  ui.ImageShader? _shader;
  double _ratio = 1, _height = 0, _shift = 0, _opacity = 0;
  bool _flip = false;

  void configure({
    required double height,
    required double shift,
    required double opacity,
    required bool flip,
  }) {
    _height = height;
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

  CustomPainter painter(double scale, double dy, double radius) =>
      _SkyEdges(this, scale, dy, radius);
}

class _SkyEdges extends CustomPainter {
  const _SkyEdges(this.scene, this.scale, this.dy, this.radius);

  final LandscapeEdges scene;
  final double scale, dy, radius;

  @override
  void paint(Canvas canvas, Size size) {
    final image = scene._image;
    if (image == null || scene._opacity <= 0 || size.isEmpty) return;
    final width = size.width;
    final dx = width * (1 - scale) / 2;
    final pixel = 1 / scene._ratio;
    final shader = scene._shader ??= ui.ImageShader(
      image,
      TileMode.mirror,
      TileMode.mirror,
      Matrix4.diagonal3Values(pixel, pixel, 1).storage,
      filterQuality: FilterQuality.low,
    );
    final paint = Paint()
      ..shader = shader
      ..color = Colors.white.withValues(alpha: scene._opacity);
    canvas.save();
    // Match the exact transform and parallax of the frozen sky. Mirror its
    // outermost texels back into the gutters, including the rounded corners.
    canvas.translate(scene._flip ? width - dx : dx, dy + scale * scene._shift);
    canvas.scale(scene._flip ? -scale : scale, scale);
    final top = -scene._shift;
    final bottom = top + scene._height;
    final side = dx / scale;
    final outer = Rect.fromLTRB(-side, top - dy / scale, width + side, bottom);
    // One pixel of overlap under the antialiased edge. The inner cutout
    // keeps the center and everything below the header out of the draw.
    final inner = Rect.fromLTRB(pixel, top + pixel, width - pixel, bottom);
    canvas.drawDRRect(
      RRect.fromRectAndRadius(outer, Radius.zero),
      RRect.fromRectAndCorners(
        inner,
        topLeft: Radius.circular(radius),
        topRight: Radius.circular(radius),
      ),
      paint,
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(_SkyEdges old) =>
      scene != old.scene ||
      scale != old.scale ||
      dy != old.dy ||
      radius != old.radius;
}
