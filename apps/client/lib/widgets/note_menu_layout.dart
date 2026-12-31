part of 'note_context_menu.dart';

enum _Part { card, menu, submenu }

Rect _menuBounds(MediaQueryData media, Offset anchor) {
  final regions = DisplayFeatureSubScreen.subScreensInBounds(
    Offset.zero & media.size,
    DisplayFeatureSubScreen.avoidBounds(media),
  );
  final region = regions.firstWhere(
    (r) => r.contains(anchor),
    orElse: () => regions.first,
  );
  final safe = media.viewPadding
      .deflateRect(Offset.zero & media.size)
      .intersect(media.viewInsets.deflateRect(Offset.zero & media.size))
      .intersect(media.padding.deflateRect(Offset.zero & media.size))
      .intersect(region);
  // A transient keyboard or window resize can leave no usable sub-screen.
  return (safe.shortestSide < NexSpacing.xl ? region : safe).deflate(
    NexSpacing.sm,
  );
}

/// Measure the actual rows, including wrapped translations and subtitles,
/// before deciding how far the card must travel. Keep a scrollable menu for
/// long custom action lists, and scale an oversized preview as a last resort.
class _NoteMenuLayout extends MultiChildLayoutDelegate {
  _NoteMenuLayout({
    required this.card,
    required this.insets,
    required this.safe,
    required this.above,
    required this.direction,
    required this.pointerX,
    required this.anchorTop,
    required this.progress,
  });

  final Rect card;
  final EdgeInsets insets;
  final Rect safe;
  final bool above;
  final TextDirection direction;
  final double? pointerX;
  final double? anchorTop;
  final double progress;

  @override
  void performLayout(Size size) {
    const gap = NexSpacing.md;
    final height = safe.height - gap;
    final reserve = math.min(card.height, height / 3);
    // On a very narrow split screen the picker overlays the actions.
    // Back still returns to the same parent menu.
    const spacing = NexSpacing.sm;
    final beside = hasChild(_Part.submenu) && safe.width >= 288;
    final actionWidth = beside ? (safe.width - spacing) / 2 : safe.width;
    final menu = layoutChild(
      _Part.menu,
      nexMenuConstraints.enforce(
        BoxConstraints(maxWidth: actionWidth, maxHeight: height - reserve),
      ),
    );
    final scale = math.min(
      1.0,
      math.min(safe.width / card.width, (height - menu.height) / card.height),
    );
    final width = card.width * scale;
    final cardHeight = card.height * scale;
    final top = above ? safe.top + menu.height + gap : safe.top;
    final bottom = above ? safe.bottom : safe.bottom - menu.height - gap;
    final target = Rect.fromLTWH(
      (card.center.dx - width / 2).clamp(
        safe.left,
        math.max(safe.left, safe.right - width),
      ),
      card.top.clamp(top, math.max(top, bottom - cardHeight)),
      width,
      cardHeight,
    );
    final visible = Rect.lerp(card, target, progress)!;
    final outer = (insets * (visible.width / card.width)).inflateRect(visible);
    layoutChild(_Part.card, BoxConstraints.tight(outer.size));
    positionChild(_Part.card, outer.topLeft);
    final rtl = direction == TextDirection.rtl;
    final x = pointerX == null
        ? (rtl ? target.right - menu.width : target.left)
        : card.left - insets.left + pointerX! - (rtl ? menu.width : 0);
    var left = x.clamp(safe.left, math.max(safe.left, safe.right - menu.width));
    final topY = above ? visible.top - gap - menu.height : visible.bottom + gap;
    if (hasChild(_Part.submenu)) {
      final room = beside ? safe.width - menu.width - spacing : safe.width;
      final picker = layoutChild(
        _Part.submenu,
        BoxConstraints.tightFor(width: math.min(room, 224.0))
            .copyWith(maxHeight: safe.height),
      );
      final rightSide = left + menu.width / 2 <= safe.center.dx;
      final pair = menu.width + spacing + picker.width;
      final double pickerX;
      if (!beside) {
        pickerX = safe.center.dx - picker.width / 2;
      } else if (rightSide) {
        left = math.max(safe.left, math.min(left, safe.right - pair));
        pickerX = left + menu.width + spacing;
      } else {
        left = math.max(left, safe.left + picker.width + spacing);
        pickerX = left - spacing - picker.width;
      }
      final y = (anchorTop ?? topY).clamp(
        safe.top,
        math.max(safe.top, safe.bottom - picker.height),
      );
      positionChild(_Part.submenu, Offset(pickerX, y.toDouble()));
    }
    positionChild(_Part.menu, Offset(left.toDouble(), topY));
  }

  @override
  bool shouldRelayout(_NoteMenuLayout oldDelegate) =>
      card != oldDelegate.card ||
      insets != oldDelegate.insets ||
      safe != oldDelegate.safe ||
      above != oldDelegate.above ||
      direction != oldDelegate.direction ||
      pointerX != oldDelegate.pointerX ||
      anchorTop != oldDelegate.anchorTop ||
      progress != oldDelegate.progress;
}

/// Leave thread connectors and gutters behind with the rest of the list.
class _CardClip extends CustomClipper<RRect> {
  const _CardClip(this.insets, this.radius, this.overhang);
  final double overhang;
  final EdgeInsets insets;
  final double radius;

  @override
  RRect getClip(Size size) => RRect.fromRectAndRadius(
    insets.deflateRect(Rect.fromLTWH(0, 0, size.width, size.height + overhang)),
    Radius.circular(radius),
  );

  @override
  bool shouldReclip(_CardClip oldClipper) =>
      insets != oldClipper.insets ||
      radius != oldClipper.radius ||
      overhang != oldClipper.overhang;
}
