import 'package:flutter/material.dart';
import 'package:nex_core/nex_core.dart';

/// At a bidi junction the last visual glyph may be the first logical
/// character of a run. Only the margins belong to the line itself. Inside
/// the glyphs keep the engine's hit and affinity, snapping split clusters.
TextPosition nexLineHit({
  required String text,
  required Offset point,
  required TextPosition hit,
  required TextDirection direction,
  required Rect Function(int start, int end) bounds,
  required Rect Function(TextPosition position) caret,
  TextRange? line,
}) {
  if (text.isEmpty || hit.offset < 0 || hit.offset > text.length) return hit;
  line ??= _lineAt(text, point.dy, bounds);
  if (line.isValid && !line.isCollapsed && line.end <= text.length) {
    final box = bounds(line.start, line.end);
    if (!box.isEmpty && box.isFinite) {
      final rtl = direction == TextDirection.rtl;
      // Allow half a pixel for fractional advances and pixel snapping.
      final left = point.dx <= box.left + .5;
      final right = point.dx >= box.right - .5;
      if (rtl ? left : right) {
        final wraps = line.end < text.length && text.codeUnitAt(line.end) != 10;
        return TextPosition(
          offset: line.end,
          affinity: wraps ? TextAffinity.upstream : TextAffinity.downstream,
        );
      }
      if (rtl ? right : left) return TextPosition(offset: line.start);
    }
  }
  final start = nexSnapGrapheme(text, hit.offset, upstream: true);
  if (start == hit.offset) return hit;
  final before = TextPosition(offset: start);
  final after = TextPosition(
    offset: nexNextGraphemeEnd(text, start),
    affinity: TextAffinity.upstream,
  );
  double distance(TextPosition position) {
    final rect = caret(position);
    final y = point.dy.clamp(rect.top, rect.bottom).toDouble();
    return (point - Offset(rect.left, y)).distanceSquared;
  }

  final a = distance(before), b = distance(after);
  if (a == b) return hit.affinity == TextAffinity.upstream ? before : after;
  return a < b ? before : after;
}

/// Super Editor exposes selection geometry, but its line endpoints are
/// themselves computed by hit-testing the two margins. Locate the rendered
/// row using monotone vertical positions instead. No paragraph relayout.
TextRange _lineAt(String text, double y, Rect Function(int, int) bounds) {
  final first = bounds(0, nexNextGraphemeEnd(text, 0));
  final last = bounds(nexPreviousGraphemeStart(text, text.length), text.length);
  if (first.isEmpty || last.isEmpty) return TextRange.empty;
  if (first.bottom > last.center.dy) {
    return TextRange(start: 0, end: text.length);
  }
  final target = y.clamp(first.center.dy, last.center.dy);
  int boundary(bool after) {
    var lo = 0, hi = text.length;
    while (lo < hi) {
      final mid = lo + (hi - lo) ~/ 2;
      final start = nexSnapGrapheme(text, mid, upstream: true);
      final end = nexNextGraphemeEnd(text, start);
      final box = bounds(start, end);
      if (box.isEmpty) return -1;
      if ((after ? box.top : box.bottom) <= target) {
        lo = end;
      } else {
        hi = start;
      }
    }
    return lo;
  }

  final start = boundary(false), end = boundary(true);
  return start < 0 || end <= start
      ? TextRange.empty
      : TextRange(start: start, end: end);
}
