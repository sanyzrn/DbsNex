import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart' show RenderAbstractViewport;

/// Rounds the new edge where a Nex card meets the scroll window,
/// without changing layout or repainting the fixed bars.
class NexViewportCard extends StatelessWidget {
  const NexViewportCard({
    super.key,
    required this.radius,
    this.padding = EdgeInsets.zero,
    this.paintInsets = EdgeInsets.zero,
    required this.child,
    this.enabled = true,
  });

  final double radius;
  final EdgeInsetsGeometry padding;

  /// Existing gutters inside [child], outside its painted surface.
  final EdgeInsets paintInsets;
  final Widget child;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    final scroll = enabled ? Scrollable.maybeOf(context) : null;
    return Padding(
      padding: padding,
      child: scroll == null || scroll.position.axis != Axis.vertical
          ? child
          : Builder(
              builder: (context) => ClipRRect(
                clipper: _ViewportCardClipper(
                  cardContext: context,
                  radius: radius,
                  paintInsets: paintInsets,
                  position: scroll.position,
                ),
                child: child,
              ),
            ),
    );
  }
}

class _ViewportCardClipper extends CustomClipper<RRect> {
  const _ViewportCardClipper({
    required this.cardContext,
    required this.radius,
    required this.paintInsets,
    required ScrollPosition position,
  }) : super(reclip: position);

  final BuildContext cardContext;
  final double radius;
  final EdgeInsets paintInsets;

  @override
  RRect getClip(Size size) {
    final box = Offset.zero & size;
    final bounds = paintInsets.deflateRect(box);
    // Feel no extra rectangular clip on a complete card, including a shadow
    // or focus highlight already painted just outside its original surface.
    final full = RRect.fromRectAndRadius(box.inflate(radius), Radius.zero);
    final card = cardContext.findRenderObject();
    final viewport = RenderAbstractViewport.maybeOf(card);
    final viewportBox = viewport is RenderBox ? viewport as RenderBox : null;
    if (card is! RenderBox ||
        !card.attached ||
        viewportBox == null ||
        !viewportBox.hasSize) {
      return full;
    }
    final y = card.localToGlobal(Offset.zero, ancestor: viewportBox).dy;
    if (!y.isFinite) return full;
    final top = math.max(bounds.top, -y);
    final bottom = math.min(bounds.bottom, viewportBox.size.height - y);
    if (top == bounds.top && bottom == bounds.bottom) return full;
    if (bottom <= top) return RRect.zero;

    // Thin slices stay rounded without doubling back on themselves. The
    // surface underneath still supplies the card's original outer corners.
    final corner = Radius.circular(
      math.min(radius, math.min(bounds.width, bottom - top) / 2),
    );
    final leading = top > bounds.top ? corner : Radius.zero;
    final trailing = bottom < bounds.bottom ? corner : Radius.zero;
    return RRect.fromRectAndCorners(
      Rect.fromLTRB(bounds.left, top, bounds.right, bottom),
      topLeft: leading,
      topRight: leading,
      bottomLeft: trailing,
      bottomRight: trailing,
    );
  }

  @override
  bool shouldReclip(covariant _ViewportCardClipper oldClipper) => true;
}
