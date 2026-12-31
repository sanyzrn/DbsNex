part of '../timeline_screen.dart';

typedef _GridTileKey = (String group, String note);

class _GridDeparture {
  _GridDeparture({
    required this.id,
    required this.rect,
    required this.image,
    required this.scrollOrigin,
    this.startOpacity = 1,
    this.startScale = 1,
    this.rebaseScroll = false,
  });

  final String id;
  final Rect rect;
  final ui.Image image;
  double scrollOrigin;
  double baseProgress = 0;
  final double startOpacity;
  final double startScale;
  final bool rebaseScroll;
  bool clampPending = true;
}

/// A FLIP pass for explicit deletes and Undo across phone, tablet, and desktop
/// grids. SliverGrid keeps doing its normal lazy layout; only mounted tiles'
/// paint positions are interpolated while departing snapshots fade behind them.
class _GridMotion extends ChangeNotifier {
  _GridMotion(this.screen) {
    _archiveSubscription = screen.widget.services.archiveTimelineChanges.listen(
      (change) {
        _archivePending.addAll({
          for (final id in change.ids) id: change.visible,
        });
      },
    );
  }

  late final StreamSubscription<({List<String> ids, bool visible})>
  _archiveSubscription;
  final _archivePending = <String, bool>{};
  // Consumed once by the next layout, even with animations disabled.
  bool _archiveLayoutPending = false;

  bool reflowFilter(
    List<_NoteGroup>? before,
    List<Note> after, {
    List<HomeFolder> folders = const [],
  }) {
    if (before == null || NexDesktopScope.isDesktop(screen.context)) {
      return false;
    }
    _archiveLayoutPending = false;
    // A collapsed shelf only showed its preview. The rest of the notes
    // are arrivals when "See all" expands it, even if already loaded.
    final oldIds = {for (final group in before) ...group.noteIndices.keys};
    final newIds = {
      for (final note in after) note.id,
      for (final f in folders) _TimelineRow.folder(f).key,
    };
    final changes = {
      for (final id in oldIds.difference(newIds)) id: false,
      for (final id in newIds.difference(oldIds)) id: true,
    };
    _animateChanges(changes, collection: true, filter: true);
    return true;
  }

  static const double _departSpan = 0.55;
  static const double _departScaleEnd = 0.94;
  static const int _maxDepartures = 12;

  final TimelineScreenState screen;
  final rowLayouts = Expando<NexGridRows>();
  NexGridRowSizing? rowSizing;
  final tiles = <_GridTileKey, _RenderGridMotionTile>{};
  final _pending = <String, bool>{};
  final _listChanges = <String, bool>{};
  var _origins = <_GridTileKey, Offset>{};
  final _arriving = <String>{};
  var _resumedArrivals = <String, ({double opacity, double scale})>{};
  final _departures = <_GridDeparture>[];
  AnimationController? _clock;
  int epoch = 0;
  double _clipTop = 0;
  double? _viewportWidth;
  bool _restoring = false;
  bool _rtl = false;
  int _rankAssignedEpoch = -1;

  bool get _gridActive =>
      screen.widget.preferences.timelineGrid ||
      NexDesktopScope.isDesktop(screen.context);

  double get progress => _clock?.value ?? 1;

  void _invalidateRanks() {
    _rankAssignedEpoch = -1;
  }

  void _ensureRanks() {
    if (_rankAssignedEpoch == epoch) return;
    _rankAssignedEpoch = epoch;
    final moving = <_RenderGridMotionTile>[];
    for (final tile in tiles.values) {
      if (tile._paintedEpoch == epoch && tile._delta != Offset.zero) {
        moving.add(tile);
      }
    }
    moving.sort((a, b) {
      final dy = a._destination.dy.compareTo(b._destination.dy);
      if (dy != 0) return dy;
      return _rtl
          ? b._destination.dx.compareTo(a._destination.dx)
          : a._destination.dx.compareTo(b._destination.dx);
    });
    for (var i = 0; i < moving.length; i++) {
      moving[i]._rank = i;
    }
  }

  double travelFor(int rank) {
    final t = progress;
    if (t >= 1) return 1;
    if (t <= 0) return 0;
    _ensureRanks();
    if (_restoring) {
      final stagger = math.min(rank * 0.02, 0.06);
      final end = math.min(1.0, 0.86 + stagger);
      return Interval(stagger, end, curve: NexMotion.moveCurve).transform(t);
    }
    final stagger = 0.08 + math.min(rank * 0.03, 0.09);
    return Interval(stagger, 1.0, curve: NexMotion.moveCurve).transform(t);
  }

  ({double opacity, double scale}) arrivalOf(String id) {
    final t = progress;
    if (t >= 1) return (opacity: 1.0, scale: 1.0);
    final resumed = _resumedArrivals[id];
    if (resumed != null) {
      final eased = const Interval(
        0.0,
        0.78,
        curve: NexMotion.curve,
      ).transform(t);
      return (
        opacity: ui.lerpDouble(resumed.opacity, 1.0, eased)!,
        scale: ui.lerpDouble(resumed.scale, 1.0, eased)!,
      );
    }
    final eased = const Interval(
      0.18,
      0.92,
      curve: NexMotion.curve,
    ).transform(t);
    return (opacity: eased, scale: ui.lerpDouble(_departScaleEnd, 1.0, eased)!);
  }

  void arm(Iterable<String> ids, {required bool restoring}) {
    if (!screen.mounted) return;
    final context = screen.context;
    if (screen._searching ||
        NexMotion.of(context, NexMotion.morph) == Duration.zero) {
      return;
    }
    for (final id in ids) {
      _pending[id] = restoring;
    }
  }

  void reset() {
    _pending.clear();
    _listChanges.clear();
    _archiveLayoutPending = false;
    _clock?.stop();
    _clock?.value = 1;
    _clearFrames();
    notifyListeners();
  }

  void notesChanged() {
    if ((_pending.isEmpty && _archivePending.isEmpty) || !screen.mounted) {
      return;
    }
    final available = {
      for (final note in screen._model.all ?? const <Note>[]) note.id,
      if (screen._model.groupedHome)
        for (final note in screen._model.homeNotes) note.id,
    };
    final changed = <String, bool>{
      for (final entry in _pending.entries)
        if (available.contains(entry.key) == entry.value)
          entry.key: entry.value,
    };
    final archive = {
      for (final entry in _archivePending.entries)
        if (available.contains(entry.key) == entry.value)
          entry.key: entry.value,
    };
    _archivePending.clear();
    if (changed.isEmpty && archive.isEmpty) return;
    for (final id in changed.keys) {
      _pending.remove(id);
    }
    if (!_gridActive && archive.isEmpty) {
      _listChanges.addAll(changed);
      return;
    }
    _animateChanges({...changed, ...archive}, collection: archive.isNotEmpty);
    if (archive.isNotEmpty && !screen._searching) _archiveLayoutPending = true;
  }

  // The list sliver handles ordinary row edits. It cannot animate its own
  // disappearance, and an Undo at the end of a run looks like silent paging.
  // Use the shared collection transition only at those boundaries.
  void reflowList(List<_NoteGroup>? before, List<_NoteGroup> after) {
    if (_listChanges.isEmpty) return;
    final changes = Map.of(_listChanges);
    _listChanges.clear();
    if (_gridActive ||
        before == null ||
        before.isEmpty ||
        after.isEmpty ||
        screen._searching) {
      return;
    }
    final removedRun = before.any(
      (g) =>
          g.complete &&
          g.count > 0 &&
          g.folders.isEmpty &&
          g.notes.every((n) => changes[n.id] == false),
    );
    final restoredTail = after.any(
      (g) =>
          g.complete &&
          g.notes.isNotEmpty &&
          !g.folders.containsKey(g.count - 1) &&
          changes[g.notes.last.id] == true,
    );
    if (!removedRun && !restoredTail) return;
    _animateChanges(changes, before: before, collection: true);
    _archiveLayoutPending = true;
  }

  /// The original tiles leave like a delete, while the pinned copies have
  /// neither an old origin nor an arrival animation. Layout handles reading
  /// position independently; this pass only interpolates paint positions.
  void reflowPins(_CardMorph morph, List<_NoteGroup> before) {
    final pinned = morph.newlyPinned;
    final unpinned = morph._unpin.ids;
    if (pinned.isEmpty && unpinned.isEmpty) return;
    final hasDeparture = tiles.keys.any(
      (key) => key.$1 == 'pinned'
          ? unpinned.contains(key.$2)
          : pinned.contains(key.$2),
    );
    if (!hasDeparture) return;
    // On unpin, only the surviving tiles/headings move. The returned note
    // has a different group identity: don't snapshot or synthesize a trip
    // for the original pinned tile.
    _animateChanges({for (final id in pinned) id: false}, before: before);
  }

  void _animateChanges(
    Map<String, bool> changed, {
    List<_NoteGroup>? before,
    bool collection = false,
    bool filter = false,
  }) {
    final context = screen.context;
    final duration = NexMotion.of(context, NexMotion.morph);
    if (duration == Duration.zero ||
        screen._searching ||
        (!collection && (tiles.isEmpty || !_gridActive))) {
      reset();
      return;
    }

    RenderBox? viewport;
    for (final tile in tiles.values) {
      if (!tile.attached || !tile.hasSize) continue;
      final Object? ancestor = RenderAbstractViewport.maybeOf(tile);
      if (ancestor is RenderBox && ancestor.hasSize) {
        viewport = ancestor;
        break;
      }
    }
    final marker = screen._stickyLine.currentContext?.findRenderObject();
    if (viewport == null && marker != null && marker.attached) {
      final Object? candidate = RenderAbstractViewport.maybeOf(marker);
      if (candidate is RenderBox && candidate.hasSize) viewport = candidate;
    }
    if (viewport == null) return;

    if (_departures.isNotEmpty &&
        _viewportWidth != null &&
        (_viewportWidth! - viewport.size.width).abs() > 0.5) {
      _clearDepartures();
    }
    _viewportWidth = viewport.size.width;
    _rtl = Directionality.of(context) == TextDirection.rtl;
    final restoring = changed.values.every((v) => v);

    // Advance in-flight departures so rapid deletes keep fading cleanly and
    // mid-flight Undos hand off directly from the ghost's current opacity.
    final currentProgress = progress;
    final resumed = <String, ({double opacity, double scale})>{};
    for (var i = _departures.length - 1; i >= 0; i--) {
      final d = _departures[i];
      final elapsed = (d.baseProgress + currentProgress / _departSpan).clamp(
        0.0,
        1.0,
      );
      if (changed[d.id] == true) {
        final eased = NexMotion.curve.transform(elapsed);
        resumed[d.id] = (
          opacity: ui.lerpDouble(d.startOpacity, 0.0, eased)!.clamp(0.0, 1.0),
          scale: ui.lerpDouble(d.startScale, _departScaleEnd, eased)!,
        );
        d.image.dispose();
        _departures.removeAt(i);
      } else if (elapsed >= 1.0) {
        d.image.dispose();
        _departures.removeAt(i);
      } else {
        d.baseProgress = elapsed;
        d.clampPending = false;
      }
    }

    final emptiedGroups = <String>{};
    if (!restoring) {
      for (final group
          in before ?? screen._rowsCache._groups ?? const <_NoteGroup>[]) {
        if (group.complete &&
            group.count > 0 &&
            group.noteIndices.keys.every((id) => changed[id] == false)) {
          emptiedGroups.add(group.key);
        }
      }
    }

    final currentScroll = screen._scroll.hasClients
        ? screen._scroll.offset
        : 0.0;
    final ratio = MediaQuery.devicePixelRatioOf(context).clamp(1.0, 1.5);
    // Retain at most the former whole-view fade's pixel budget, including
    // images carried over from an interrupted filter or archive transition.
    var budget = _ViewDissolve._pixelBudget;
    for (final frame in _departures) {
      budget -= frame.image.width * frame.image.height;
    }
    final view = Offset.zero & viewport.size;
    final sticky = screen._stickyLine.currentContext?.findRenderObject();
    if (sticky is RenderBox && sticky.hasSize) {
      _clipTop = viewport
          .globalToLocal(sticky.localToGlobal(Offset(0, sticky.size.height)))
          .dy;
    } else {
      _clipTop = 0;
    }

    final origins = <_GridTileKey, Offset>{};
    for (final MapEntry(key: key, value: tile) in tiles.entries) {
      if (!tile.attached || !tile.hasSize) continue;
      final Object? tileViewport = RenderAbstractViewport.maybeOf(tile);
      if (tileViewport is! RenderBox || !tileViewport.hasSize) continue;
      final origin = tile.localToGlobal(tile.shift);
      if (!origin.isFinite) continue;
      final topLeft = tileViewport.globalToLocal(origin);
      if (!topLeft.isFinite) continue;
      if (!filter || view.overlaps(topLeft & tile.size)) origins[key] = origin;

      final isDeletedNote = changed[key.$2] == false;
      final isEmptiedHeading =
          key.$2 == '#heading' && emptiedGroups.contains(key.$1);
      if (!isDeletedNote && !isEmptiedHeading) continue;
      if (isDeletedNote && screen._deleteDust.covers(key)) continue;

      final rect = topLeft & tile.size;
      if (!view.overlaps(rect) || _departures.length >= _maxDepartures) {
        continue;
      }
      final startOpacity = tile.currentOpacity;
      if (startOpacity <= 0.02) continue;
      final boundary = tile.child;
      if (boundary is _RenderLastFrame) {
        // Best effort only: a tile that has not painted can still be deleted.
        try {
          final pixels =
              (tile.size.width * ratio).ceil() *
              (tile.size.height * ratio).ceil();
          if (collection && pixels > budget) continue;
          if (boundary.lastFrame(ratio) case final image?) {
            budget -= image.width * image.height;
            _departures.add(
              _GridDeparture(
                id: isEmptiedHeading ? '#heading:${key.$1}' : key.$2,
                rect: rect,
                image: image,
                scrollOrigin: currentScroll,
                rebaseScroll: filter,
                startOpacity: startOpacity,
                startScale: tile.currentScale,
              ),
            );
          }
        } catch (_) {
          // A backend that cannot snapshot still gets the survivor reflow.
        }
      }
    }

    // Keep the previous easing, stagger and opacity until all current
    // positions have been sampled. A quick reversal uses a different curve.
    _restoring = restoring;
    _rankAssignedEpoch = -1;
    _origins = origins;
    _resumedArrivals = resumed;
    _arriving
      ..clear()
      ..addAll(changed.keys.where((id) => changed[id]!));
    final clock = _clock ??= _createClock();
    epoch++;
    clock.duration = duration;
    unawaited(clock.forward(from: 0));
  }

  AnimationController _createClock() => AnimationController(vsync: screen)
    ..addListener(notifyListeners)
    ..addStatusListener((status) {
      if (status == AnimationStatus.completed) {
        _clearFrames();
        notifyListeners();
      }
    });

  void _clearDeparturesOnResize() {
    if (_departures.isEmpty) return;
    _clearDepartures();
    notifyListeners();
  }

  void _clearDepartures() {
    for (final frame in _departures) {
      frame.image.dispose();
    }
    _departures.clear();
  }

  void _clearFrames() {
    _origins.clear();
    _arriving.clear();
    _resumedArrivals.clear();
    _clearDepartures();
  }

  @override
  void dispose() {
    unawaited(_archiveSubscription.cancel());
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

  @override
  void updateRenderObject(
    BuildContext context,
    _RenderGridMotionTile renderObject,
  ) {
    renderObject.update(motion, identity);
  }
}

class _RenderGridMotionTile extends rendering.RenderProxyBox {
  _RenderGridMotionTile(this.motion, this.identity);

  _GridMotion motion;
  _GridTileKey identity;
  int _paintedEpoch = -1;
  int _rank = 0;
  Offset _delta = Offset.zero;
  Offset _destination = Offset.zero;
  bool _hadArrival = false;
  final _opacityLayer = rendering.LayerHandle<rendering.OpacityLayer>();
  final _transformLayer = rendering.LayerHandle<rendering.TransformLayer>();

  Offset get shift => _paintedEpoch == motion.epoch && _delta != Offset.zero
      ? _delta * (1 - motion.travelFor(_rank))
      : Offset.zero;

  bool get _arriving =>
      motion.progress < 1 &&
      (motion._arriving.contains(identity.$2) ||
          (identity.$2 == '#heading' &&
              motion._restoring &&
              _paintedEpoch == motion.epoch &&
              !motion._origins.containsKey(identity)));

  double get currentOpacity =>
      _arriving ? motion.arrivalOf(identity.$2).opacity : 1.0;

  double get currentScale =>
      _arriving ? motion.arrivalOf(identity.$2).scale : 1.0;

  void update(_GridMotion newMotion, _GridTileKey newIdentity) {
    final motionChanged = !identical(motion, newMotion);
    final identityChanged = identity != newIdentity;
    if (!motionChanged && !identityChanged) return;
    if (attached) {
      if (identical(motion.tiles[identity], this)) {
        motion.tiles.remove(identity);
      }
      if (motionChanged) motion.removeListener(_tick);
    }
    motion = newMotion;
    identity = newIdentity;
    if (attached) {
      motion.tiles[identity] = this;
      if (motionChanged) motion.addListener(_tick);
    }
  }

  void _tick() {
    if (motion.progress == 1) {
      if (_delta != Offset.zero || _hadArrival) {
        _delta = Offset.zero;
        _hadArrival = false;
        markNeedsPaint();
        markNeedsSemanticsUpdate();
      }
      return;
    }
    if (_delta != Offset.zero ||
        _arriving ||
        (_paintedEpoch != motion.epoch &&
            motion._origins.containsKey(identity))) {
      markNeedsPaint();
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
  void dispose() {
    _opacityLayer.layer = null;
    _transformLayer.layer = null;
    super.dispose();
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    final child = this.child;
    if (child == null) return;
    if (_paintedEpoch != motion.epoch) {
      _paintedEpoch = motion.epoch;
      _rank = 0;
      final Object? tileViewport = RenderAbstractViewport.maybeOf(this);
      if (motion._viewportWidth != null &&
          tileViewport is RenderBox &&
          tileViewport.hasSize &&
          (motion._viewportWidth! - tileViewport.size.width).abs() > 0.5) {
        _delta = Offset.zero;
        motion._clearDeparturesOnResize();
      } else {
        final origin = motion._origins[identity];
        _delta = origin == null
            ? Offset.zero
            : origin - localToGlobal(Offset.zero);
        if (!_delta.isFinite || _delta.distanceSquared < 0.25) {
          _delta = Offset.zero;
        }
      }
      _destination = localToGlobal(Offset.zero);
      if (_delta != Offset.zero) {
        motion._invalidateRanks();
      }
    }
    if (motion.progress == 1) {
      _delta = Offset.zero;
      _hadArrival = false;
      _opacityLayer.layer = null;
      _transformLayer.layer = null;
      context.paintChild(child, offset);
      return;
    }
    final at = offset + shift;
    if (_arriving) {
      _hadArrival = true;
      final (:opacity, :scale) = motion.arrivalOf(identity.$2);
      final alpha = (255 * opacity).round().clamp(0, 255);
      if (alpha <= 0) {
        _opacityLayer.layer = null;
        _transformLayer.layer = null;
        return;
      }
      void paintContent(PaintingContext ctx, Offset childOffset) {
        if (alpha < 255) {
          _opacityLayer.layer = ctx.pushOpacity(
            childOffset,
            alpha,
            (c, o) => c.paintChild(child, o),
            oldLayer: _opacityLayer.layer,
          );
        } else {
          _opacityLayer.layer = null;
          ctx.paintChild(child, childOffset);
        }
      }

      if ((scale - 1.0).abs() > 0.0005 && size.width > 0 && size.height > 0) {
        final cx = size.width / 2;
        final cy = size.height / 2;
        final matrix = Matrix4.identity()
          ..translateByDouble(at.dx + cx, at.dy + cy, 0, 1)
          ..scaleByDouble(scale, scale, 1, 1)
          ..translateByDouble(-cx, -cy, 0, 1);
        _transformLayer.layer = context.pushTransform(
          needsCompositing,
          Offset.zero,
          matrix,
          (c, _) => paintContent(c, Offset.zero),
          oldLayer: _transformLayer.layer,
        );
      } else {
        _transformLayer.layer = null;
        paintContent(context, at);
      }
    } else {
      _opacityLayer.layer = null;
      _transformLayer.layer = null;
      context.paintChild(child, at);
    }
  }

  @override
  void applyPaintTransform(RenderBox child, rendering.Matrix4 transform) {
    final offset = shift;
    transform.translateByDouble(offset.dx, offset.dy, 0, 1);
    if (_arriving && motion.progress < 1) {
      final (:opacity, :scale) = motion.arrivalOf(identity.$2);
      if ((scale - 1.0).abs() > 0.0005 && size.width > 0 && size.height > 0) {
        final cx = size.width / 2;
        final cy = size.height / 2;
        transform
          ..translateByDouble(cx, cy, 0, 1)
          ..scaleByDouble(scale, scale, 1, 1)
          ..translateByDouble(-cx, -cy, 0, 1);
      }
    }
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
    if (motion._departures.isEmpty || motion.progress >= 1) return;
    final scroll = motion.screen._scroll;
    final hasScroll = scroll.hasClients;
    final currentScroll = hasScroll ? scroll.offset : 0.0;
    final userScrolling =
        hasScroll && scroll.position.isScrollingNotifier.value;
    canvas.save();
    final top = motion._clipTop.clamp(0.0, size.height);
    canvas.clipRect(Rect.fromLTRB(0, top, size.width, size.height));
    for (final frame in motion._departures) {
      if (frame.clampPending) {
        frame.clampPending = false;
        if (frame.rebaseScroll ||
            (!userScrolling && currentScroll < frame.scrollOrigin)) {
          frame.scrollOrigin = currentScroll;
        }
      }
      final t = (frame.baseProgress + motion.progress / _GridMotion._departSpan)
          .clamp(0.0, 1.0);
      if (t >= 1.0) continue;
      final eased = NexMotion.curve.transform(t);
      final opacity = ui
          .lerpDouble(frame.startOpacity, 0.0, eased)!
          .clamp(0.0, 1.0);
      if (opacity <= 0) continue;
      final scale = ui.lerpDouble(
        frame.startScale,
        _GridMotion._departScaleEnd,
        eased,
      )!;
      final dy = hasScroll ? frame.scrollOrigin - currentScroll : 0.0;
      final base = frame.rect.translate(0, dy);
      final rect = Rect.fromCenter(
        center: base.center,
        width: base.width * scale,
        height: base.height * scale,
      );
      final paint = Paint()
        ..color = Colors.white.withValues(alpha: opacity)
        ..filterQuality = FilterQuality.low;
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
