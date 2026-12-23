part of '../timeline_screen.dart';

/// The surface changes aspect ratio, never the glyphs. Each landmark takes
/// the inverse of the paper's stretch, then follows its own reading edge.
class _MorphPart extends SingleChildRenderObjectWidget {
  _MorphPart(this.kind, Widget child)
    : super(key: ValueKey(kind), child: child);
  final NexCardPart kind;
  @override
  _RenderMorphPart createRenderObject(BuildContext context) =>
      _RenderMorphPart(kind);
}

class _RenderMorphPart extends rendering.RenderProxyBox {
  _RenderMorphPart(this.kind);
  final NexCardPart kind;
  late _RenderMorphCard card;
  Rect? painted;
  Rect get slot =>
      (localToGlobal(Offset.zero, ancestor: card.child) - card.face.topLeft) &
      size;

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    RenderObject? node = parent;
    while (node != null && node is! _RenderMorphCard) {
      node = node.parent;
    }
    card = node! as _RenderMorphCard;
    card.parts[kind] = this;
  }

  @override
  void detach() {
    if (identical(card.parts[kind], this)) card.parts.remove(kind);
    clear();
    super.detach();
  }

  Matrix4? _transform;
  _Words? _shown;
  _Words? _end;
  TextPainter? _painter;

  void clear() {
    painted = null;
    _transform = null;
    _shown = _end = null;
    _painter?.dispose();
    _painter = null;
  }

  @override
  void dispose() {
    clear();
    super.dispose();
  }

  // A single paragraph can be rebroken at the moving width without laying
  // out a sliver, running a grid measure or rebuilding a preview each tick.
  // Compound previews keep their own widgets and move as a unit.
  _Words? get words {
    if (_shown != null) return _shown;
    RenderObject? node = child;
    while (node != null && node is! rendering.RenderParagraph) {
      RenderObject? only;
      var count = 0;
      node.visitChildren((child) {
        only = child;
        count++;
      });
      if (count != 1) return null;
      node = only;
    }
    if (node is! rendering.RenderParagraph || !node.hasSize) return null;
    final span = node.text;
    if (span is! TextSpan ||
        span.children != null ||
        span.text == null ||
        span.text!.length > 1000 ||
        span.style == null) {
      return null;
    }
    final top = node.localToGlobal(Offset.zero, ancestor: child).dy;
    return _Words(
      span.text!,
      span.style!,
      node.textDirection,
      node.textScaler,
      node.locale,
      top,
      node.maxLines ?? 1,
    );
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    final paper = card._painted;
    if (paper == null ||
        size.isEmpty ||
        card._from?.$1.size == card.face.size) {
      _transform = null;
      painted = null;
      layer = null;
      super.paint(context, offset);
      return;
    }
    final (origin, parts, text) = card._from!;
    final end = slot;
    final motion = card.motion;
    final t = motion.travel;
    final source =
        parts[kind] ??
        end.shift(Offset(0, origin.height - end.top + NexSpacing.xs));
    final linear = Rect.lerp(origin, card.face, t)!;
    final interpolated = Rect.lerp(source, end, t)!;
    final dw = paper.width - linear.width;
    // The preview rounds the mark on its way from beside it to below it.
    // Both text margins follow the changing surface, including in RTL.
    final arc = kind == NexCardPart.preview
        ? (source.top - end.top).abs() * t * (1 - t)
        : 0.0;
    final box = painted = switch (kind) {
      NexCardPart.preview => Rect.fromLTRB(
        interpolated.left,
        interpolated.top + arc,
        math.max(interpolated.left + 1, interpolated.right + dw),
        interpolated.bottom + arc,
      ),
      NexCardPart.foot => interpolated.shift(
        Offset(motion.rtl ? dw : 0, paper.height - linear.height),
      ),
      _ => interpolated.shift(Offset(motion.rtl ? dw : 0, 0)),
    };
    final sx = paper.width / card.face.width;
    final sy = paper.height / card.face.height;
    if (kind == NexCardPart.preview && text != null) {
      final last = _end ??= words;
      if (last != null && last.value == text.value) {
        final line = _shown = text.lerp(last, t);
        final painter = _painter ??= TextPainter(
          textDirection: line.direction,
          textScaler: line.scaler,
          locale: line.locale,
          ellipsis: 'â€¦',
        );
        painter.text = TextSpan(text: line.value, style: line.style);
        final at = box.topLeft + Offset(0, line.top);
        // Admit another line only once the growing face has room for it.
        // The time and tags slide up through the bottom edge of a tile.
        final foot = card.parts[NexCardPart.foot]?.slot;
        final bottom = foot == null
            ? paper.height
            : ui.lerpDouble(
                    parts[NexCardPart.foot]?.top ??
                        origin.height + NexSpacing.xs,
                    foot.top,
                    t,
                  )! +
                  paper.height -
                  linear.height;
        final fit = ((bottom - at.dy) / painter.preferredLineHeight).floor();
        painter
          ..maxLines = fit.clamp(1, line.lines)
          ..layout(minWidth: box.width, maxWidth: box.width);
        final canvas = context.canvas;
        canvas.save();
        canvas.translate(
          offset.dx + at.dx / sx - end.left,
          offset.dy + at.dy / sy - end.top,
        );
        canvas.scale(1 / sx, 1 / sy);
        painter.paint(canvas, Offset.zero);
        canvas.restore();
        _transform = Matrix4.identity()
          ..translateByDouble(
            box.left / sx - end.left,
            box.top / sy - end.top,
            0,
            1,
          )
          ..scaleByDouble(1 / sx, 1 / sy, 1, 1);
        layer = null;
        return;
      }
    }
    final scale = switch (kind) {
      NexCardPart.mark => box.width / size.width,
      NexCardPart.media => math.max(sx, sy),
      _ => 1.0,
    };
    final alignment = switch (kind) {
      NexCardPart.mark || NexCardPart.media => Alignment.center,
      _ => motion.rtl ? Alignment.topRight : Alignment.topLeft,
    };
    final at = alignment.withinRect(box) - alignment.alongSize(size) * scale;
    final transform = _transform = Matrix4.identity()
      ..translateByDouble(at.dx / sx - end.left, at.dy / sy - end.top, 0, 1)
      ..scaleByDouble(scale / sx, scale / sy, 1, 1);
    layer = context.pushTransform(
      needsCompositing,
      offset,
      transform,
      super.paint,
      oldLayer: layer as rendering.TransformLayer?,
    );
  }

  @override
  void applyPaintTransform(RenderBox child, Matrix4 transform) {
    if (_transform case final m?) transform.multiply(m);
  }
}

class _Words {
  const _Words(
    this.value,
    this.style,
    this.direction,
    this.scaler,
    this.locale,
    this.top,
    this.lines,
  );
  final String value;
  final TextStyle style;
  final TextDirection direction;
  final TextScaler scaler;
  final Locale? locale;
  final double top;
  final int lines;

  _Words lerp(_Words end, double t) => _Words(
    value,
    TextStyle.lerp(style, end.style, t)!,
    direction,
    scaler,
    locale,
    ui.lerpDouble(top, end.top, t)!,
    ui.lerpDouble(lines, end.lines, t)!.round(),
  );
}
