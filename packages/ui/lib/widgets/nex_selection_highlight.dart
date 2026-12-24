import 'package:flutter/foundation.dart' show ValueListenable, listEquals;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart' show SelectionGeometry;

/// Paints a level highlight across font runs on the same visual row.
/// Selection, handles, hit testing and copied content remain Flutter's.
class NexSelectionHighlight extends StatefulWidget {
  const NexSelectionHighlight({super.key, required this.child});

  final Widget child;

  @override
  State<NexSelectionHighlight> createState() => _NexSelectionHighlightState();
}

class _NexSelectionHighlightState extends State<NexSelectionHighlight> {
  final _selection = StaticSelectionContainerDelegate();
  late final _rects = _SelectionRectNotifier(_selection);

  @override
  void dispose() {
    _rects.dispose();
    _selection.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final color =
        DefaultSelectionStyle.of(context).selectionColor ??
        DefaultSelectionStyle.defaultColor;
    return DefaultSelectionStyle.merge(
      selectionColor: Colors.transparent,
      child: SelectionContainer(
        delegate: _selection,
        child: CustomPaint(
          painter: _HighlightPainter(_rects, color),
          child: widget.child,
        ),
      ),
    );
  }
}

/// Only notifies the highlight painter when the painted rects actually change.
/// `SelectionArea` fires a post-mount notification when selectables register
/// even with no active selection; passing that straight to `CustomPainter`
/// forced an extra full-body repaint on Frame 2 of opening a note.
class _SelectionRectNotifier extends ChangeNotifier {
  _SelectionRectNotifier(this._source) {
    _source.addListener(_onChanged);
  }

  final ValueListenable<SelectionGeometry> _source;
  List<Rect> _rects = const [];

  List<Rect> get rects => _rects;

  void _onChanged() {
    final raw = _source.value.selectionRects;
    final next = raw.isEmpty ? const <Rect>[] : nexLevelSelectionRects(raw);
    if (_rects.isEmpty && next.isEmpty) return;
    if (listEquals(_rects, next)) return;
    _rects = next;
    notifyListeners();
  }

  @override
  void dispose() {
    _source.removeListener(_onChanged);
    super.dispose();
  }
}

/// Keep horizontal gaps: a bidi selection can have unselected text between
/// selected runs. Vertical bounds are unified per visual row, overlapping
/// horizontal runs within a row are merged, and adjacent rows are clamped so
/// semi-transparent highlights never overlap and double-paint.
List<Rect> nexLevelSelectionRects(List<Rect> source) {
  final sorted = source.where((r) => !r.isEmpty).toList()
    ..sort((a, b) => a.top.compareTo(b.top));
  final rows = <({double top, double bottom, List<Rect> spans})>[];
  final row = <Rect>[];
  Rect? bounds;

  void flush() {
    final rowBounds = bounds;
    if (rowBounds == null) return;
    row.sort((a, b) => a.left.compareTo(b.left));
    final merged = <Rect>[];
    for (final rect in row) {
      if (merged.isNotEmpty && rect.left < merged.last.right) {
        final last = merged.removeLast();
        merged.add(
          Rect.fromLTRB(
            last.left,
            rowBounds.top,
            rect.right > last.right ? rect.right : last.right,
            rowBounds.bottom,
          ),
        );
      } else {
        merged.add(
          Rect.fromLTRB(rect.left, rowBounds.top, rect.right, rowBounds.bottom),
        );
      }
    }
    rows.add((top: rowBounds.top, bottom: rowBounds.bottom, spans: merged));
    row.clear();
  }

  for (final rect in sorted) {
    // Runs share a row if their vertical centers overlap. Neighboring lines
    // and headings retain their own height and spacing.
    final rowBounds = bounds;
    if (rowBounds != null &&
        (rect.center.dy >= rowBounds.bottom ||
            rect.bottom <= rowBounds.center.dy)) {
      flush();
      bounds = null;
    }
    row.add(rect);
    bounds = bounds?.expandToInclude(rect) ?? rect;
  }
  flush();

  // Clamp adjacent visual rows so tall glyphs or line-height multipliers
  // cannot cause consecutive lines to overlap and double-blend alpha.
  final result = <Rect>[];
  for (var i = 0; i < rows.length; i++) {
    var top = rows[i].top;
    var bottom = rows[i].bottom;
    if (i > 0 && top < rows[i - 1].bottom) {
      top = (rows[i - 1].bottom + top) / 2;
    }
    if (i + 1 < rows.length && bottom > rows[i + 1].top) {
      bottom = (bottom + rows[i + 1].top) / 2;
    }
    if (bottom <= top) continue;
    for (final span in rows[i].spans) {
      result.add(Rect.fromLTRB(span.left, top, span.right, bottom));
    }
  }
  return result;
}

class _HighlightPainter extends CustomPainter {
  _HighlightPainter(this.selection, this.color) : super(repaint: selection);

  final _SelectionRectNotifier selection;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final rects = selection.rects;
    if (rects.isEmpty) return;
    final path = Path();
    for (final rect in rects) {
      path.addRect(rect);
    }
    canvas.drawPath(path, Paint()..color = color);
  }

  @override
  bool shouldRepaint(_HighlightPainter old) =>
      old.selection != selection || old.color != color;
}
