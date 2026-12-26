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
    Listenable? repaint,
    required Widget child,
  }) {
    final background = context
        .dependOnInheritedWidgetOfExactType<NexRouteBackground>();
    if (background != null) {
      return _RouteBackgroundSurface(
        background: background,
        moving: moving,
        repaint: repaint,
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
    required this.repaint,
    required super.child,
  });

  final NexRouteBackground background;
  final bool moving;
  final Listenable? repaint;

  @override
  _RenderRouteBackground createRenderObject(BuildContext context) =>
      _RenderRouteBackground(background, moving, repaint);

  @override
  void updateRenderObject(
    BuildContext context,
    _RenderRouteBackground renderObject,
  ) {
    renderObject.update(background, moving, repaint);
  }
}

class _RenderRouteBackground extends RenderProxyBox {
  _RenderRouteBackground(this._background, this._moving, this._repaint);

  NexRouteBackground _background;
  bool _moving;
  Listenable? _repaint;
  bool _listening = false;

  // Keep patterned backdrop repaints off the ancestor slide/shadow layers.
  @override
  bool get isRepaintBoundary => true;

  bool get _needsTickRepaint =>
      _moving && _background.painter != null && _repaint != null;

  void _syncListener() {
    final want = attached && _needsTickRepaint;
    if (want == _listening) return;
    if (want) {
      _repaint!.addListener(markNeedsPaint);
    } else {
      _repaint?.removeListener(markNeedsPaint);
    }
    _listening = want;
  }

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    _syncListener();
  }

  @override
  void detach() {
    if (_listening) {
      _repaint?.removeListener(markNeedsPaint);
      _listening = false;
    }
    super.detach();
  }

  void update(
    NexRouteBackground background,
    bool moving,
    Listenable? repaint,
  ) {
    final backgroundChanged =
        _background.anchor != background.anchor ||
        _background.base != background.base ||
        _background.painter.runtimeType != background.painter.runtimeType ||
        (background.painter?.shouldRepaint(_background.painter!) ?? false);
    final movingChanged = _moving != moving;
    // A plain solid backdrop is invariant to screen position, so only
    // patterned backdrops need repainting on every drag or slide frame.
    final patternedMove = moving && background.painter != null;
    if (_listening && !identical(_repaint, repaint)) {
      _repaint?.removeListener(markNeedsPaint);
      _listening = false;
    }
    _background = background;
    _moving = moving;
    _repaint = repaint;
    _syncListener();
    if (movingChanged || patternedMove || (moving && backgroundChanged)) {
      markNeedsPaint();
    }
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    if (_moving) {
      final bounds = offset & size;
      final canvas = context.canvas;
      canvas.drawRect(bounds, Paint()..color = _background.base);
      final painter = _background.painter;
      if (painter != null) {
        final anchor = _background.anchor.findRenderObject()! as RenderBox;
        final origin = localToGlobal(Offset.zero, ancestor: anchor);
        canvas.save();
        canvas.clipRect(bounds, doAntiAlias: false);
        // The page moves across the backdrop, but samples the same screen
        // coordinates as the already-mounted background below both routes.
        canvas.translate(offset.dx - origin.dx, offset.dy - origin.dy);
        painter.paint(canvas, anchor.size);
        canvas.restore();
      }
    }
    super.paint(context, offset);
  }
}
