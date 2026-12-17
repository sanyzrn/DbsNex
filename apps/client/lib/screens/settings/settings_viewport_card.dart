part of '../settings_sheet.dart';

/// Rounds the new edge where a Settings home card meets the scroll window,
/// without changing layout or repainting the fixed bars.
class _SettingsViewportCard extends StatelessWidget {
  const _SettingsViewportCard({
    required this.radius,
    required this.padding,
    required this.child,
    this.enabled = true,
  });

  final double radius;
  final EdgeInsetsGeometry padding;
  final Widget child;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    final scroll = enabled ? Scrollable.maybeOf(context) : null;
    return Padding(
      padding: padding,
      child: scroll == null
          ? child
          : Builder(
              builder: (context) => ClipRRect(
                clipper: _SettingsViewportClipper(
                  cardContext: context,
                  radius: radius,
                  position: scroll.position,
                ),
                child: child,
              ),
            ),
    );
  }
}

class _SettingsViewportClipper extends CustomClipper<RRect> {
  const _SettingsViewportClipper({
    required this.cardContext,
    required this.radius,
    required ScrollPosition position,
  }) : super(reclip: position);

  final BuildContext cardContext;
  final double radius;

  @override
  RRect getClip(Size size) {
    final bounds = Offset.zero & size;
    final card = cardContext.findRenderObject();
    final viewport = RenderAbstractViewport.maybeOf(card);
    final viewportBox = viewport is RenderBox ? viewport as RenderBox : null;
    if (card is! RenderBox ||
        !card.attached ||
        viewportBox == null ||
        !viewportBox.hasSize) {
      return RRect.fromRectAndRadius(bounds, Radius.zero);
    }
    final y = card.localToGlobal(Offset.zero, ancestor: viewportBox).dy;
    if (!y.isFinite) return RRect.fromRectAndRadius(bounds, Radius.zero);
    final top = math.max(0.0, -y);
    final bottom = math.min(size.height, viewportBox.size.height - y);
    if (bottom <= top) return RRect.zero;

    // Thin slices stay rounded without doubling back on themselves. The
    // surface underneath still supplies the card's original outer corners.
    final corner = Radius.circular(
      math.min(radius, math.min(size.width, bottom - top) / 2),
    );
    final leading = top > 0 ? corner : Radius.zero;
    final trailing = bottom < size.height ? corner : Radius.zero;
    return RRect.fromRectAndCorners(
      Rect.fromLTRB(0, top, size.width, bottom),
      topLeft: leading,
      topRight: leading,
      bottomLeft: trailing,
      bottomRight: trailing,
    );
  }

  @override
  bool shouldReclip(covariant _SettingsViewportClipper oldClipper) => true;
}
