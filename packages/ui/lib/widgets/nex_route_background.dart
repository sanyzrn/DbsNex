import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';

/// Supplies the same background and coordinate space to the app and its
/// moving routes. The anchor sits outside the Navigator's transforms.
class NexRouteBackground extends InheritedWidget {
  const NexRouteBackground({
    super.key,
    required this.anchor,
    required this.base,
    required this.painter,
    required super.child,
  });

  final BuildContext anchor;
  final Color base;
  final CustomPainter? painter;

  static Widget surface(
    BuildContext context, {
    required bool moving,
    required Widget child,
  }) {
    final background = context
        .dependOnInheritedWidgetOfExactType<NexRouteBackground>();
    if (background != null) {
      return _RouteBackgroundSurface(
        background: background,
        moving: moving,
        child: child,
      );
    }
    return ColoredBox(
      color: moving ? Theme.of(context).canvasColor : Colors.transparent,
      child: child,
    );
  }

  @override
  bool updateShouldNotify(NexRouteBackground oldWidget) =>
      anchor != oldWidget.anchor ||
      base != oldWidget.base ||
      painter.runtimeType != oldWidget.painter.runtimeType ||
      (painter?.shouldRepaint(oldWidget.painter!) ?? false);
}

class _RouteBackgroundSurface extends SingleChildRenderObjectWidget {
  const _RouteBackgroundSurface({
    required this.background,
    required this.moving,
    required super.child,
  });

  final NexRouteBackground background;
  final bool moving;

  @override
  _RenderRouteBackground createRenderObject(BuildContext context) =>
      _RenderRouteBackground(background, moving);

  @override
  void updateRenderObject(
    BuildContext context,
    _RenderRouteBackground renderObject,
  ) {
    renderObject.update(background, moving);
  }
}

class _RenderRouteBackground extends RenderProxyBox {
  _RenderRouteBackground(this._background, this._moving);

  NexRouteBackground _background;
  bool _moving;

  void update(NexRouteBackground background, bool moving) {
    // A rebuild during the transition can change our paint transform even
    // when the backdrop itself is unchanged.
    if (moving || _moving) markNeedsPaint();
    _background = background;
    _moving = moving;
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    if (_moving) {
      final anchor = _background.anchor.findRenderObject()! as RenderBox;
      final origin = localToGlobal(Offset.zero, ancestor: anchor);
      final bounds = offset & size;
      final canvas = context.canvas;
      canvas.drawRect(bounds, Paint()..color = _background.base);
      canvas.save();
      canvas.clipRect(bounds, doAntiAlias: false);
      // The page moves across the backdrop, but samples the same screen
      // coordinates as the already-mounted background below both routes.
      canvas.translate(offset.dx - origin.dx, offset.dy - origin.dy);
      _background.painter?.paint(canvas, anchor.size);
      canvas.restore();
    }
    super.paint(context, offset);
  }
}
