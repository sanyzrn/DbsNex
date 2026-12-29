import 'package:flutter/material.dart';
import 'package:nex_ui/nex_ui.dart';

/// Clip the fitted pixels, not the letterbox. The frame already owns the
/// decoded image, so this needs no second image stream, decode or layout.
Widget nexRoundedFrame(
  BuildContext context,
  Widget child,
  int? frame,
  bool sync,
) {
  final raw = child is Semantics ? child.child : child;
  if (raw is! RawImage || raw.image == null) return child;
  final image = raw.image!;
  return ClipRRect(
    clipper: NexMediaClip(
      Size(image.width.toDouble(), image.height.toDouble()),
    ),
    child: child,
  );
}

class NexMediaClip extends CustomClipper<RRect> {
  const NexMediaClip(this.source);
  final Size source;

  @override
  RRect getClip(Size size) {
    final fitted = applyBoxFit(BoxFit.contain, source, size);
    final rect = Alignment.center.inscribe(
      fitted.destination,
      Offset.zero & size,
    );
    return RRect.fromRectAndRadius(rect, const Radius.circular(NexRadius.md));
  }

  @override
  bool shouldReclip(NexMediaClip oldClipper) => source != oldClipper.source;
}
