part of '../timeline_screen.dart';

typedef _GridTileKey = (String group, String note);

/// A FLIP pass for explicit deletes and Undo. SliverGrid keeps doing its
/// normal lazy layout; only mounted tiles' paint positions are interpolated.
class _GridMotion extends ChangeNotifier {
  _GridMotion(this.screen);

  final TimelineScreenState screen;
  final rowLayouts = Expando<NexGridRows>();
  NexGridRowSizing? rowSizing;
  final tiles = <_GridTileKey, _RenderGridMotionTile>{};
  final _pending = <String, bool>{};
  final _origins = <_GridTileKey, Offset>{};
  final _arriving = <String>{};
  final _departures = <({Rect rect, ui.Image image})>[];
  AnimationController? _clock;
  int epoch = 0;
  double _scrollStart = 0;
  double _clipTop = 0;

  double get progress => _clock?.value ?? 1;
  double get travel =>
      const Interval(0.12, 1, curve: NexMotion.curve).transform(progress);

  void arm(Iterable<String> ids, {required bool restoring}) {
    final context = screen.context;
    if (!screen.widget.preferences.timelineGrid ||
        NexDesktopScope.isDesktop(context) ||
        screen._searching ||
        NexMotion.of(context, NexMotion.enter) == Duration.zero) {
      return;
    }
    for (final id in ids) {
      _pending[id] = restoring;
    }
  }

  void notesChanged() {
    if (_pending.isEmpty) return;
    final available = {
      for (final note in screen._model.all ?? const <Note>[]) note.id,
    };
    final changed = <String, bool>{
      for (final entry in _pending.entries)
        if (available.contains(entry.key) == entry.value)
          entry.key: entry.value,
    };
    if (changed.isEmpty) return;
    for (final id in changed.keys) {
      _pending.remove(id);
    }
    final context = screen.context;
    final duration = NexMotion.of(context, NexMotion.enter);
    if (duration == Duration.zero ||
        screen._searching ||
        tiles.isEmpty ||
        !screen.widget.preferences.timelineGrid ||
        (screen._scroll.hasClients &&
            screen._scroll.position.isScrollingNotifier.value)) {
      return;
    }

    _clearFrames();
    _scrollStart = screen._scroll.hasClients ? screen._scroll.offset : 0;
    _clipTop = 0;
    _arriving
      ..clear()
      ..addAll(changed.keys.where((id) => changed[id]!));
    final ratio = MediaQuery.devicePixelRatioOf(context).clamp(1.0, 1.5);
    for (final MapEntry(key: key, value: tile) in tiles.entries) {
      if (!tile.attached || !tile.hasSize) continue;
      final ancestor = RenderAbstractViewport.maybeOf(tile);
      if (ancestor == null || ancestor is! RenderBox) continue;
      final viewport = ancestor as RenderBox;
      if (!viewport.hasSize) continue;
      final origin = tile.localToGlobal(tile.shift);
      final topLeft = viewport.globalToLocal(origin);
      if (!topLeft.isFinite) continue;
      final rect = topLeft & tile.size;
      final view = Offset.zero & viewport.size;
      if (!view.inflate(tile.size.height).overlaps(rect)) continue;
      _origins[key] = origin;
      final boundary = tile.child;
      if (changed[key.$2] == false &&
          view.overlaps(rect) &&
          _departures.length < 8 &&
          boundary is _RenderLastFrame) {
        // Best effort only: a tile that has not painted can still be deleted.
        try {
          if (boundary.lastFrame(ratio) case final image?) {
            final sticky = screen._stickyLine.currentContext
                ?.findRenderObject();
            if (sticky is RenderBox && sticky.hasSize) {
              _clipTop = viewport
                  .globalToLocal(
                    sticky.localToGlobal(Offset(0, sticky.size.height)),
                  )
                  .dy;
            }
            _departures.add((rect: rect, image: image));
          }
        } catch (_) {
          // A backend that cannot snapshot still gets the survivor reflow.
        }
      }
    }
    final clock = _clock ??= _createClock();
    // Mid-flight edits start at the cards' current paint positions.
    epoch++;
    clock.duration = duration;
    unawaited(clock.forward(from: 0));
  }

  AnimationController _createClock() => AnimationController(vsync: screen)
    ..addListener(notifyListeners)
    ..addStatusListener((status) {
      if (status == AnimationStatus.completed) _clearFrames();
    });

  void _clearFrames() {
    _origins.clear();
    _arriving.clear();
    for (final frame in _departures) {
      frame.image.dispose();
    }
    _departures.clear();
  }

  @override
  void dispose() {
    _clock?.dispose();
    _clearFrames();
    super.dispose();
  }
}

class _GridMotionTile extends SingleChildRenderObjectWidget {
  _GridMotionTile({
    required this.motion,
    required this.identity,
    required Widget tile,
  }) : super(
         key: ValueKey(identity.$2),
         child: _LastFrame(child: tile),
       );

  final _GridMotion motion;
  final _GridTileKey identity;

  @override
  _RenderGridMotionTile createRenderObject(BuildContext context) =>
      _RenderGridMotionTile(motion, identity);
}

class _RenderGridMotionTile extends rendering.RenderProxyBox {
  _RenderGridMotionTile(this.motion, this.identity);

  final _GridMotion motion;
  final _GridTileKey identity;
  int _paintedEpoch = -1;
  Offset _delta = Offset.zero;
  Offset get shift => _paintedEpoch == motion.epoch
      ? _delta * (1 - motion.travel)
      : Offset.zero;
  bool get _arriving => motion._arriving.contains(identity.$2);

  void _tick() {
    if (_delta != Offset.zero ||
        _arriving ||
        (_paintedEpoch != motion.epoch &&
            motion._origins.containsKey(identity))) {
      markNeedsPaint();
      markNeedsSemanticsUpdate();
    }
  }

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    motion.tiles[identity] = this;
    motion.addListener(_tick);
  }

  @override
  void detach() {
    motion.removeListener(_tick);
    if (identical(motion.tiles[identity], this)) motion.tiles.remove(identity);
    super.detach();
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    final child = this.child;
    if (child == null) return;
    if (_paintedEpoch != motion.epoch) {
      _paintedEpoch = motion.epoch;
      final origin = motion._origins[identity];
      _delta = origin == null
          ? Offset.zero
          : origin - localToGlobal(Offset.zero);
      if (!_delta.isFinite) _delta = Offset.zero;
    }
    if (motion.progress == 1) _delta = Offset.zero;
    if (_arriving && motion.progress < 1) {
      final alpha = (255 * motion.travel).round();
      if (alpha > 0) {
        context.pushOpacity(offset + shift, alpha, (context, at) {
          context.paintChild(child, at);
        });
      }
    } else {
      context.paintChild(child, offset + shift);
    }
  }

  @override
  void applyPaintTransform(RenderBox child, rendering.Matrix4 transform) {
    final offset = shift;
    transform.translateByDouble(offset.dx, offset.dy, 0, 1);
  }

  @override
  bool hitTest(rendering.BoxHitTestResult result, {required Offset position}) {
    // A tile in transit should not open at its still-invisible destination.
    if (motion.progress < 1 && (shift != Offset.zero || _arriving)) {
      return false;
    }
    return super.hitTest(result, position: position);
  }
}

class _GridDeparturePainter extends CustomPainter {
  _GridDeparturePainter(this.motion) : super(repaint: motion);

  final _GridMotion motion;

  @override
  void paint(Canvas canvas, Size size) {
    if (motion._departures.isEmpty || motion.progress >= 0.64) return;
    final opacity = 1 - Curves.easeOut.transform(motion.progress / 0.64);
    final paint = Paint()
      ..color = Colors.white.withValues(alpha: opacity)
      ..filterQuality = FilterQuality.low;
    canvas.save();
    final top = motion._clipTop.clamp(0.0, size.height);
    canvas.clipRect(Rect.fromLTRB(0, top, size.width, size.height));
    final scroll = motion.screen._scroll;
    final dy = scroll.hasClients ? motion._scrollStart - scroll.offset : 0.0;
    for (final frame in motion._departures) {
      final base = frame.rect.translate(0, dy);
      final rect = Rect.lerp(base, base.deflate(4), 1 - opacity)!;
      canvas.drawImageRect(
        frame.image,
        Rect.fromLTWH(
          0,
          0,
          frame.image.width.toDouble(),
          frame.image.height.toDouble(),
        ),
        rect,
        paint,
      );
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_GridDeparturePainter oldDelegate) =>
      !identical(oldDelegate.motion, motion);
}
