part of '../timeline_screen.dart';

typedef _CardLayout = (bool, NexCardDensity, NexTimelineArrangement);
typedef _CardPose = (Rect, Map<NexCardPart, Rect>, _Words?);
typedef _ReadingAnchor = ({String group, String id, int index, double top});

/// The same first/last paint geometry trick as grid delete, with one clock
/// for the layout controls. No raster readback, overlay tree or second set
/// of cards. An occurrence must be on screen in both layouts to travel.
class _CardMorph {
  _CardMorph(this.screen);

  final TimelineScreenState screen;
  final cards = <_GridTileKey, _RenderMorphCard>{};
  final _origins = <_GridTileKey, _CardPose>{};
  final _moving = <_RenderMorphCard>{};
  _CardLayout? _layout;
  List<_NoteGroup>? _previousGroups;
  List<Note>? _previousNotes;
  String? _previousView;
  bool preservingPins = false;
  Set<String> newlyPinned = const {};
  final _unpin = _UnpinReflow();
  AnimationController? _clock;
  _ReadingAnchor? anchor;
  (_GridTileKey, double)? _lastAnchor;
  int _attempts = 0;
  bool _collecting = false;
  bool rtl = false;
  double _line = 0;
  double _bottom = 0;
  double _rowHeight = 0;
  Map<String, int> _indices = const {};

  double get travel => NexMotion.moveCurve.transform(_clock?.value ?? 1);

  void reset() {
    preservingPins = false;
    anchor = null;
    _indices = const {};
    _collecting = false;
    _origins.clear();
    _clock?.stop();
    for (final card in _moving) {
      card.finish();
    }
    _moving.clear();
  }

  void dispose() => _clock?.dispose();

  // Make room for the next column slightly before the rows come together.
  static Rect path(Rect from, Rect to, double t) {
    final turn = (from.width - to.width).sign * t * (1 - t);
    final across = t + 0.85 * turn;
    final down = t - 0.55 * turn;
    return Rect.fromLTRB(
      ui.lerpDouble(from.left, to.left, across)!,
      ui.lerpDouble(from.top, to.top, down)!,
      ui.lerpDouble(from.right, to.right, across)!,
      ui.lerpDouble(from.bottom, to.bottom, down)!,
    );
  }

  bool _pinsChanged(List<_NoteGroup> groups) {
    newlyPinned = const {};
    _unpin.ids = const {};
    final oldGroups = _previousGroups;
    final oldNotes = _previousNotes;
    final sameView = screen._rowsCache.view == _previousView;
    final notes = screen._model.notes;
    _previousGroups = groups;
    _previousNotes = notes;
    _previousView = screen._rowsCache.view;
    if (!sameView ||
        oldGroups == null ||
        oldNotes == null ||
        identical(oldGroups, groups) ||
        identical(oldNotes, notes)) {
      return false;
    }

    // Pinning moves an existing note between groups.
    final previous = _pinsIn(oldGroups);
    final current = _pinsIn(groups);
    final added = current.difference(previous);
    final removed = previous.difference(current);
    if (added.isNotEmpty) {
      newlyPinned = {
        for (final note in oldNotes)
          if (note.pinnedAt == null && added.contains(note.id)) note.id,
      };
    }
    _unpin.compare(removed, notes);
    return newlyPinned.isNotEmpty || _unpin.ids.isNotEmpty;
  }

  Set<String> _pinsIn(List<_NoteGroup> groups) => {
    for (final group in groups)
      if (group.key == 'pinned') ...group.noteIndices.keys,
  };

  void prepare(List<_NoteGroup> groups, {required bool desktop}) {
    final archive = screen._gridMotion._archiveLayoutPending;
    final context = screen.context;
    final prefs = screen.widget.preferences;
    final density = NexCardDensity.of(context);
    final next = (prefs.timelineGrid, density, prefs.timelineArrangement);
    final before = _layout;
    _layout = desktop ? null : next;
    final pinChanged = _pinsChanged(groups);
    final layoutChanged = next != before;
    final reduce = MediaQuery.disableAnimationsOf(context);
    final keepUnpinMotion = !desktop && !reduce && !layoutChanged;
    _unpin.prepare(screen, groups, enabled: keepUnpinMotion);
    if (reduce && screen._gridMotion.progress < 1) screen._gridMotion.reset();
    if ((desktop || reduce) && _moving.isNotEmpty) reset();
    if (desktop || before == null || cards.isEmpty) return;
    if (!layoutChanged && !pinChanged && !archive) return;
    final animate = layoutChanged && !reduce;

    final line = screen._stickyLine.currentContext?.findRenderObject();
    if (line is! RenderBox || !line.hasSize || !line.attached) return;
    final Object? view = RenderAbstractViewport.maybeOf(line);
    if (view is! RenderBox || !view.hasSize) return;
    final top = line.localToGlobal(Offset.zero).dy;
    _line = top + line.size.height;
    final viewTop = view.localToGlobal(Offset.zero).dy;
    _bottom = viewTop + view.size.height;
    rtl = Directionality.of(context) == TextDirection.rtl;

    // Sample what was actually painted, including any interrupted trip.
    final visible = <(_RenderMorphCard, _CardPose)>[];
    for (final card in cards.values) {
      if (!card.attached || !card.hasSize) continue;
      final rect = card.current;
      if (!onScreen(rect)) continue;
      visible.add((
        card,
        (
          rect,
          animate ? card.landmarks() : <NexCardPart, Rect>{},
          animate ? card.parts[NexCardPart.preview]?.words : null,
        ),
      ));
    }
    reset();
    if (visible.isEmpty) return;
    final regroup = next.$3 != before.$3;
    // Read from the first unobscured row, then the nearest surviving one.
    // Keep the top at the top while the header is still in the page.
    final pin = top <= viewTop + 1 && screen._scroll.offset > 1;
    final last = _lastAnchor;
    double distance(_RenderMorphCard card, Rect r) {
      // When two notes now share a row, reversing must still return to the
      // one that was being read. Real scrolling releases that preference.
      if (last != null &&
          last.$1 == card.identity &&
          last.$2 == screen._scroll.offset) {
        return -1;
      }
      return r.top < _line - 0.5 ? _bottom - r.top : r.top - _line;
    }

    visible.sort((a, b) {
      final order = distance(a.$1, a.$2.$1).compareTo(distance(b.$1, b.$2.$1));
      if (order != 0) return order;
      return (rtl ? -1 : 1) * a.$2.$1.left.compareTo(b.$2.$1.left);
    });
    for (final (card, pose) in visible) {
      final (key, id) = card.identity;
      for (final group in groups) {
        if ((!regroup && group.key != key) ||
            (regroup && group.echoes.contains(id)) ||
            screen._model.collapsedGroups.contains(group.key)) {
          continue;
        }
        final index = group.noteIndices[id];
        if (index == null) continue;
        // Animate a single occurrence, but preserve the reader's place
        // even if they've scrolled to this note under its second tag.
        if (animate && (!regroup || card.primary)) {
          _origins[(group.key, id)] = pose;
        }
        if (pin && anchor == null) {
          _indices = group.noteIndices;
          anchor = (
            group: group.key,
            id: id,
            index: index,
            top: math.max(_line, pose.$1.top) - viewTop,
          );
        }
        break;
      }
    }
    final reading = anchor;
    preservingPins = pinChanged && !layoutChanged && reading != null;
    _attempts = 0;
    _rowHeight = screen._listOffsetEstimate(1);
    if (animate && _origins.isNotEmpty) {
      _collecting = true;
      for (final card in cards.values) {
        if (_origins.containsKey(card.identity)) card.invalidate();
      }
      final clock = _clock ??= AnimationController(vsync: screen)
        ..addListener(() {
          for (final card in _moving) {
            card.invalidate();
          }
        })
        ..addStatusListener((status) {
          if (status == AnimationStatus.completed) reset();
        });
      clock.duration = NexMotion.slow;
      unawaited(clock.forward(from: 0));
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      preservingPins = false;
      _collecting = false;
      // Even a zero-duration removal above the cache can update the
      // SliverAnimatedList indices on the following frame.
      if (archive && !prefs.timelineGrid && anchor != null) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (identical(anchor, reading)) anchor = null;
        });
      } else {
        anchor = null;
      }
      _indices = const {};
      _origins.clear();
      if (!screen.mounted) return;
      _lastAnchor = reading != null && screen._scroll.hasClients
          ? ((reading.group, reading.id), screen._scroll.offset)
          : null;
      screen._updateStickyDay();
    });
  }

  bool onScreen(Rect r) =>
      r.isFinite && !r.isEmpty && r.bottom > _line && r.top < _bottom;

  _CardPose? begin(_RenderMorphCard card, Rect end) {
    if (!_collecting || !onScreen(end)) return null;
    final start = _origins.remove(card.identity);
    if (start == null || start.$1 == end) return null;
    _moving.add(card);
    return start;
  }

  // Correct in layout before paint, estimating until the row is mounted.
  double? alignAnchor(_RenderGroupReveal body) {
    final a = anchor!;
    if (++_attempts > 3) return null;
    final c = body.constraints;
    final card = cards[(a.group, a.id)];
    double y;
    if (card != null && card.hasSize && card.attached) {
      y =
          c.scrollOffset +
          card
              .localToGlobal(Offset(0, card.input.insets.top), ancestor: body)
              .dy;
      anchor = null;
    } else if (body.child case rendering.RenderSliverMainAxisGroup(
      firstChild: rendering.RenderSliverPadding(
        child: rendering.RenderSliverGrid tiles,
      ),
    )) {
      y =
          NexSpacing.xs +
          tiles.gridDelegate
              .getLayout(tiles.constraints)
              .getGeometryForChildIndex(a.index)
              .scrollOffset;
    } else {
      // Readable rows and expanded previews have variable heights. Use
      // a mounted row as a ruler so an estimate can converge even deep
      // inside a day, without measuring the missing notes.
      y = a.index * _rowHeight;
      for (final entry in cards.entries) {
        final (group, id) = entry.key;
        if (group != a.group) continue;
        final index = _indices[id];
        final row = entry.value;
        if (index == null || index == 0 || !row.attached || !row.hasSize) {
          continue;
        }
        final offset =
            c.scrollOffset + row.localToGlobal(Offset.zero, ancestor: body).dy;
        if (offset > 0) {
          y = offset * a.index / index + row.input.insets.top;
          break;
        }
      }
    }
    final target = math.max(0.0, c.precedingScrollExtent + y - a.top);
    final correction = target - screen._scroll.offset;
    return correction.isFinite && correction.abs() > 0.5 ? correction : null;
  }
}

/// A new variable-height list would otherwise start at zero and build
/// every intervening note just to discard it. Keep AnimatedList's own
/// delegate (including delete and Undo) and seed only the first layout.
class _ReadingList extends SliverAnimatedList {
  const _ReadingList({
    super.key,
    required super.itemBuilder,
    required super.initialItemCount,
    required super.findChildIndexCallback,
    required this.fixedPrefix,
  });

  final int Function(NexCardDensity) fixedPrefix;

  @override
  SliverAnimatedListState createState() => _ReadingListState();
}

class _ReadingListState extends SliverAnimatedListState {
  @override
  Widget build(BuildContext context) {
    final list = super.build(context);
    return list is SliverList
        ? _SeededList(
            delegate: list.delegate,
            fixedPrefix: (widget as _ReadingList).fixedPrefix,
          )
        : list;
  }
}

class _SeededList extends SliverList {
  const _SeededList({required super.delegate, required this.fixedPrefix});

  final int Function(NexCardDensity) fixedPrefix;

  @override
  rendering.RenderSliverList createRenderObject(BuildContext context) =>
      _RenderSeededList(
        childManager: context as SliverMultiBoxAdaptorElement,
        fixedPrefix: fixedPrefix,
      );

  @override
  void updateRenderObject(
    BuildContext context,
    _RenderSeededList renderObject,
  ) {
    renderObject.fixedPrefix = fixedPrefix;
  }
}

class _RenderSeededList extends rendering.RenderSliverList {
  _RenderSeededList({required super.childManager, required this.fixedPrefix});

  int Function(NexCardDensity) fixedPrefix;
  (int, double)? _first;
  bool _fresh = true;

  @override
  void performLayout() {
    final body = parent;
    if (_fresh && body is _RenderGroupReveal) {
      _fresh = false;
      final motion = body.morph;
      final reading = motion.anchor;
      final density = motion._layout?.$2;
      if (reading != null && reading.group == body.group) {
        final y = motion._rowHeight * reading.index;
        _first = (reading.index, y);
        final target = math.max(
          0.0,
          constraints.precedingScrollExtent + y - reading.top,
        );
        final correction = target - motion.screen._scroll.offset;
        if (correction.abs() > 0.5) {
          geometry = SliverGeometry(scrollOffsetCorrection: correction);
          return;
        }
      } else if (reading != null && density != null && motion._rowHeight > 0) {
        // The layout pass can reach an entire month above the reading
        // anchor. Skip its known-height rows above the cache instead of
        // building each just to discard it. Variable rows are still measured.
        final cacheStart = constraints.scrollOffset + constraints.cacheOrigin;
        if (cacheStart >= motion._rowHeight) {
          final index = math.min(
            fixedPrefix(density),
            cacheStart ~/ motion._rowHeight,
          );
          if (index > 0) {
            final start = math.min(index, childManager.childCount - 1);
            if (start > 0) _first = (start, start * motion._rowHeight);
          }
        }
      }
    }
    super.performLayout();
  }

  @override
  bool addInitialChild({int index = 0, double layoutOffset = 0}) {
    final first = _first;
    _first = null;
    return super.addInitialChild(
      index: first?.$1 ?? index,
      layoutOffset: first?.$2 ?? layoutOffset,
    );
  }
}

class _MorphCard extends SingleChildRenderObjectWidget {
  const _MorphCard({
    required this.motion,
    required this.identity,
    required this.primary,
    required this.insets,
    required this.radius,
    required super.child,
  });
  final _CardMorph motion;
  final _GridTileKey identity;
  final bool primary;
  final EdgeInsets insets;
  final double radius;

  @override
  _RenderMorphCard createRenderObject(BuildContext context) =>
      _RenderMorphCard(this);

  @override
  void updateRenderObject(
    BuildContext context,
    _RenderMorphCard renderObject,
  ) => renderObject.update(this);
}

class _RenderMorphCard extends rendering.RenderProxyBox {
  _RenderMorphCard(this.input);

  _MorphCard input;
  _CardMorph get motion => input.motion;
  _GridTileKey get identity => input.identity;
  bool get primary => input.primary;
  final parts = <NexCardPart, _RenderMorphPart>{};
  _CardPose? _from;
  Rect? _painted;
  Rect get face => input.insets.deflateRect(Offset.zero & size);
  Rect get current => (_painted ?? face).shift(localToGlobal(Offset.zero));

  Map<NexCardPart, Rect> landmarks() => {
    for (final part in parts.values)
      if (part.hasSize) part.kind: part.painted ?? part.slot,
  };

  void update(_MorphCard next) {
    if (identity != next.identity && attached) {
      finish();
      _unregister();
      next.motion.cards[next.identity] = this;
    }
    input = next;
  }

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    motion.cards[identity] = this;
  }

  void _unregister() {
    if (identical(motion.cards[identity], this)) motion.cards.remove(identity);
    motion._moving.remove(this);
    _from = null;
    _painted = null;
  }

  @override
  void detach() {
    _unregister();
    super.detach();
  }

  final _transformLayer = rendering.LayerHandle<rendering.TransformLayer>();

  @override
  void dispose() {
    _transformLayer.layer = null;
    super.dispose();
  }

  void invalidate({bool semantics = false}) {
    markNeedsPaint();
    if (semantics) markNeedsSemanticsUpdate();
    for (final part in parts.values) {
      part.markNeedsPaint();
    }
  }

  void finish() {
    _from = null;
    _painted = null;
    _transformLayer.layer = null;
    for (final part in parts.values) {
      part.clear();
    }
    invalidate(semantics: true);
  }

  Matrix4 get matrix {
    final target = face;
    final r = _painted!;
    return Matrix4.identity()
      ..translateByDouble(r.left, r.top, 0, 1)
      ..scaleByDouble(r.width / target.width, r.height / target.height, 1, 1)
      ..translateByDouble(-target.left, -target.top, 0, 1);
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    if (motion._collecting && _from == null) {
      final origin = localToGlobal(Offset.zero);
      final end = face.shift(origin);
      if (motion.begin(this, end) case final start?) {
        _from = (start.$1.shift(-origin), start.$2, start.$3);
      }
    }
    final start = _from;
    if (start == null || face.isEmpty) {
      layer = null;
      _transformLayer.layer = null;
      super.paint(context, offset);
      return;
    }
    final r = _painted = _CardMorph.path(start.$1, face, motion.travel);
    if (start.$1.size == face.size) {
      layer = null;
      _transformLayer.layer = null;
      super.paint(context, offset + r.topLeft - face.topLeft);
      return;
    }
    final clip = RRect.fromRectAndRadius(r, Radius.circular(input.radius));
    layer = context.pushClipRRect(
      needsCompositing,
      offset,
      r,
      clip,
      _paintFace,
      oldLayer: layer as rendering.ClipRRectLayer?,
    );
  }

  void _paintFace(PaintingContext context, Offset offset) {
    _transformLayer.layer = context.pushTransform(
      needsCompositing,
      offset,
      matrix,
      super.paint,
      oldLayer: _transformLayer.layer,
    );
  }

  @override
  void applyPaintTransform(RenderBox child, Matrix4 transform) {
    if (_painted != null) transform.multiply(matrix);
  }

  @override
  bool hitTest(rendering.BoxHitTestResult result, {required Offset position}) =>
      _from == null && super.hitTest(result, position: position);
}
