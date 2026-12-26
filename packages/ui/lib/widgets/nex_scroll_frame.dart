import 'dart:math' as math;

import 'package:flutter/widgets.dart';

import '../tokens/nex_tokens.dart';

/// The stationary opening follows the cards' outer edges, not the physical
/// window edges. The outer shoulders let the gutters stay open between the
/// two clipped ends, without moving or repadding any of the scroll content.
class NexScrollFrame extends StatelessWidget {
  const NexScrollFrame({
    super.key,
    required this.child,
    this.cardInset = NexSpacing.md,
    this.cardRadius = NexRadius.lg,
    this.roundTop = true,
    this.topRevealFrom,
    this.reclip,
  });

  final Widget child;
  final double cardInset;
  final double cardRadius;

  /// Keep the top square when a pinned header owns the rounded opening.
  final bool roundTop;

  /// A header inside the viewport may occupy the rounded top shoulders.
  /// Reveal those shoulders from its laid-out top edge without moving the
  /// scroll surface. Null keeps the whole opening rounded.
  final double? Function()? topRevealFrom;
  final Listenable? reclip;

  @override
  Widget build(BuildContext context) => ClipPath(
    clipper: _FrameClipper(
      cardInset,
      cardRadius,
      roundTop,
      topRevealFrom,
      reclip,
    ),
    child: child,
  );
}

class _FrameClipper extends CustomClipper<Path> {
  _FrameClipper(
    this.inset,
    this.radius,
    this.roundTop,
    this.topRevealFrom,
    this.revealListenable,
  ) : super(reclip: revealListenable);

  final double inset;
  final double radius;
  final bool roundTop;
  final double? Function()? topRevealFrom;
  final Listenable? revealListenable;

  Size? _cachedSize;
  double? _cachedRevealY;
  Path? _cachedPath;

  @override
  Path getClip(Size size) {
    final headerTop = roundTop ? topRevealFrom?.call() : null;
    final y = headerTop != null && headerTop.isFinite ? headerTop : null;
    final normalDepth = radius + NexRadius.xs;
    final topDepth = math.min(normalDepth, size.height / 2);
    final squareTop = y != null && y <= 0 && topDepth == normalDepth;
    // Normalize to a single sentinel when fully square (-1) or fully rounded
    // (null) so scrolling outside the narrow reveal band reuses one cached Path.
    final effectiveY = squareTop
        ? -1.0
        : (y == null || y >= topDepth)
        ? null
        : y;
    if (_cachedPath != null &&
        _cachedSize == size &&
        _cachedRevealY == effectiveY) {
      return _cachedPath!;
    }
    final path = nexScrollOpening(
      size,
      cardInset: inset,
      cardRadius: radius,
      top: roundTop && !squareTop,
    );
    final result = effectiveY == null || squareTop
        ? path
        : Path.combine(
            PathOperation.union,
            path,
            Path()..addRect(
              Rect.fromLTRB(0, math.max(0, effectiveY), size.width, topDepth),
            ),
          );
    _cachedSize = size;
    _cachedRevealY = effectiveY;
    return _cachedPath = result;
  }

  @override
  bool shouldReclip(_FrameClipper oldClipper) =>
      inset != oldClipper.inset ||
      radius != oldClipper.radius ||
      roundTop != oldClipper.roundTop ||
      topRevealFrom != oldClipper.topRevealFrom ||
      revealListenable != oldClipper.revealListenable;
}

/// Fixed path for the requested viewport edges. It depends on size and
/// design tokens, never scroll offset.
Path nexScrollOpening(
  Size size, {
  required double cardInset,
  required double cardRadius,
  bool top = true,
  bool bottom = true,
}) {
  final width = size.width;
  final depth = size.height / (top && bottom ? 2 : 1);
  final x = math.min(cardInset, width / 2);
  final right = width - x;
  final radius = math.min(cardRadius, math.min((right - x) / 2, depth));
  final shoulder = math.min(NexRadius.xs, math.min(x, depth - radius));
  final y = radius + shoulder;
  final height = size.height;
  final path = Path();
  if (top) {
    path
      ..moveTo(0, y)
      ..lineTo(x - shoulder, y)
      ..quadraticBezierTo(x, y, x, radius)
      ..arcToPoint(Offset(x + radius, 0), radius: Radius.circular(radius))
      ..lineTo(right - radius, 0)
      ..arcToPoint(Offset(right, radius), radius: Radius.circular(radius))
      ..quadraticBezierTo(right, y, right + shoulder, y)
      ..lineTo(width, y);
  } else {
    path
      ..moveTo(0, 0)
      ..lineTo(width, 0);
  }
  if (bottom) {
    path
      ..lineTo(width, height - y)
      ..lineTo(right + shoulder, height - y)
      ..quadraticBezierTo(right, height - y, right, height - radius)
      ..arcToPoint(
        Offset(right - radius, height),
        radius: Radius.circular(radius),
      )
      ..lineTo(x + radius, height)
      ..arcToPoint(Offset(x, height - radius), radius: Radius.circular(radius))
      ..quadraticBezierTo(x, height - y, x - shoulder, height - y)
      ..lineTo(0, height - y);
  } else {
    path
      ..lineTo(width, height)
      ..lineTo(0, height);
  }
  return path..close();
}
