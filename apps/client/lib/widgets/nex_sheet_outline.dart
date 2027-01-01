import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:nex_ui/nex_ui.dart';

/// Only the upper edge and rounded top corners of the sheet, with the same
/// one-pixel, subtle accent as the last-viewed card. No layout or hit changes.
class NexSheetOutline extends StatelessWidget {
  const NexSheetOutline({
    super.key,
    required this.child,
    this.enabled = true,
    this.panel = false,
  });

  final Widget child;
  final bool enabled;
  final bool panel;

  @override
  Widget build(BuildContext context) {
    if (!enabled) return child;
    return CustomPaint(
      key: const ValueKey('nex-picked-sheet-outline'),
      foregroundPainter: NexSheetTopOutlinePainter(
        side: nexLastViewedEdge(Theme.of(context).colorScheme),
        radius: panel ? NexRadius.lg : NexRadius.xl,
      ),
      child: child,
    );
  }
}

/// Paint inside the surface bounds, following the existing corner radius.
class NexSheetTopOutlinePainter extends CustomPainter {
  const NexSheetTopOutlinePainter({required this.side, required this.radius});

  final BorderSide side;
  final double radius;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.width <= side.width || size.height <= side.width) return;
    final inset = side.width / 2;
    final right = size.width - inset;
    final r = math.max(
      0.0,
      math.min(
        radius - inset,
        math.min(size.width / 2 - inset, size.height - inset),
      ),
    );
    final path = Path()..moveTo(inset, inset + r);
    if (r > 0) {
      path.arcToPoint(Offset(inset + r, inset), radius: Radius.circular(r));
    }
    path.lineTo(right - r, inset);
    if (r > 0) {
      path.arcToPoint(Offset(right, inset + r), radius: Radius.circular(r));
    }
    canvas.drawPath(
      path,
      Paint()
        ..color = side.color
        ..strokeWidth = side.width
        ..style = PaintingStyle.stroke,
    );
  }

  @override
  bool shouldRepaint(NexSheetTopOutlinePainter oldDelegate) =>
      side != oldDelegate.side || radius != oldDelegate.radius;
}
