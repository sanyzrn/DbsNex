part of '../timeline_screen.dart';

/// Transient pixels only. Home removes the real note and exposes Undo on
/// the usual frame; the old card never stays in the layout or hit testing.
class _DeleteDust extends ChangeNotifier {
  _DeleteDust(this.screen);

  final TimelineScreenState screen;
  static const _duration = Duration(milliseconds: 540);
  static const _maxCards = 3;
  final patches = <_DustPatch>[];
  late final clock = AnimationController(vsync: screen, duration: _duration)
    ..addStatusListener((status) {
      if (status == AnimationStatus.completed) clear();
    });

  bool covers(_GridTileKey key) => patches.any((patch) => patch.key == key);

  void play(Set<String> ids) {
    final context = screen.context;
    if (screen.widget.locked ||
        screen._searching ||
        NexDesktopScope.isDesktop(context) ||
        MediaQuery.disableAnimationsOf(context) ||
        ModalRoute.of(context)?.isCurrent == false) {
      return;
    }
    final view = screen._dissolve.boundary.currentContext?.findRenderObject();
    if (view is! _RenderLastFrame || !view.hasSize || !view.attached) return;

    final origin = view.localToGlobal(Offset.zero);
    var top = 0.0;
    final line = screen._stickyLine.currentContext?.findRenderObject();
    if (line is RenderBox && line.attached && line.hasSize) {
      top = line.localToGlobal(Offset(0, line.size.height)).dy - origin.dy;
    }
    final clip = Rect.fromLTRB(
      0,
      top.clamp(0, view.size.height).toDouble(),
      view.size.width,
      view.size.height,
    );
    final drift = Directionality.of(context) == TextDirection.rtl ? -1 : 1;
    final next = <_DustPatch>[];
    for (final card in screen._cardMorph.cards.values) {
      if (!ids.contains(card.identity.$2) || !card.attached || !card.hasSize) {
        continue;
      }
      final rect = card.current.shift(-origin).intersect(clip);
      if (!rect.isFinite || rect.width < 12 || rect.height < 12) continue;
      final ui.Image? image;
      try {
        // Rasterize a cropped card at 1x, not a full viewport.
        image = view.lastFrame(1, region: rect);
      } catch (_) {
        // Snapshotting is optional, even if the surface lost its layer.
        continue;
      }
      if (image == null) continue;
      next.add(_DustPatch(card.identity, rect, clip, image, drift));
      if (next.length == _maxCards) break;
    }
    if (next.isEmpty) return;
    // Keep an earlier deletion moving if another card is deleted before it
    // finishes. Each patch continues from its own elapsed progress when the
    // shared clock restarts. Prefer the latest cards when the budget is full.
    final elapsed = clock.value;
    patches.removeWhere((patch) {
      patch.baseProgress += elapsed;
      if (patch.baseProgress < 1) return false;
      patch.image.dispose();
      return true;
    });
    while (patches.length + next.length > _maxCards) {
      patches.removeAt(0).image.dispose();
    }
    patches.addAll(next);
    unawaited(clock.forward(from: 0));
    notifyListeners();
  }

  void clear() {
    if (patches.isEmpty) return;
    clock.stop();
    _discard();
    notifyListeners();
  }

  void _discard() {
    for (final patch in patches) {
      patch.image.dispose();
    }
    patches.clear();
  }

  @override
  void dispose() {
    clock.dispose();
    _discard();
    super.dispose();
  }
}

class _DustPatch {
  _DustPatch(this.key, this.rect, this.clip, this.image, int direction) {
    // At most about 700 grains per card. Deterministic motion keeps adjacent
    // chunks of the same pixels legible for the first split second.
    final step = math.max(
      3,
      math.sqrt(image.width * image.height / 620).ceil(),
    );
    final random = math.Random(47);
    final sx = rect.width / image.width;
    final sy = rect.height / image.height;
    for (var y = 0; y < image.height; y += step) {
      for (var x = 0; x < image.width; x += step) {
        final px = direction == 1 ? x / image.width : 1 - x / image.width;
        grains.add((
          src: Rect.fromLTWH(
            x.toDouble(),
            y.toDouble(),
            math.min(step, image.width - x).toDouble(),
            math.min(step, image.height - y).toDouble(),
          ),
          offset: rect.topLeft + Offset(x * sx, y * sy),
          delay: (1 - px) * .22 + random.nextDouble() * .23,
          drift: Offset(
            direction * (7 + random.nextDouble() * 38),
            (random.nextDouble() - .68) * 56,
          ),
        ));
      }
    }
  }

  final _GridTileKey key;
  final Rect rect;
  final Rect clip;
  final ui.Image image;
  double baseProgress = 0;
  final grains = <({Rect src, Offset offset, double delay, Offset drift})>[];
}

class _DustPainter extends CustomPainter {
  _DustPainter(this.dust) : super(repaint: dust.clock);
  final _DeleteDust dust;

  @override
  void paint(Canvas canvas, Size size) {
    for (final patch in dust.patches) {
      final t = patch.baseProgress + dust.clock.value;
      if (t >= 1) continue;
      final locations = <RSTransform>[];
      final sources = <Rect>[];
      final colors = <Color>[];
      final scale = patch.rect.width / patch.image.width;
      for (final grain in patch.grains) {
        final p = ((t - grain.delay) / (1 - grain.delay)).clamp(0.0, 1.0);
        if (p >= 1) continue;
        final offset = grain.offset + grain.drift * (p * p);
        locations.add(
          RSTransform(scale * (1 - .5 * p), 0, offset.dx, offset.dy),
        );
        sources.add(grain.src);
        colors.add(Color.fromARGB((255 * (1 - p * p)).round(), 255, 255, 255));
      }
      if (sources.isEmpty) continue;
      canvas.save();
      canvas.clipRect(patch.clip);
      canvas.drawAtlas(
        patch.image,
        locations,
        sources,
        colors,
        BlendMode.modulate,
        null,
        Paint()..isAntiAlias = false,
      );
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(_DustPainter old) => true;
}
