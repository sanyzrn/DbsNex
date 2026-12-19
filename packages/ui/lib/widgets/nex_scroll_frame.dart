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
  });

  final Widget child;
  final double cardInset;
  final double cardRadius;

  /// Keep the top square when a pinned header owns the rounded opening.
  final bool roundTop;

  @override
  Widget build(BuildContext context) => ClipPath(
    clipper: _FrameClipper(cardInset, cardRadius, roundTop),
    child: child,
  );
}

class _FrameClipper extends CustomClipper<Path> {
  const _FrameClipper(this.inset, this.radius, this.roundTop);

  final double inset;
  final double radius;
  final bool roundTop;

  @override
  Path getClip(Size size) => nexScrollOpening(
    size,
    cardInset: inset,
    cardRadius: radius,
    top: roundTop,
  );

  @override
  bool shouldReclip(_FrameClipper oldClipper) =>
      inset != oldClipper.inset ||
      radius != oldClipper.radius ||
      roundTop != oldClipper.roundTop;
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
