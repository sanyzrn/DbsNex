import 'package:flutter/material.dart';
import 'package:nex_ui/nex_ui.dart';

/// One full capsule. Intensity shows the entire neutral-to-accent ramp;
/// radius fills the segment between minimum and the current thumb. Both use
/// the actual Slider track geometry and direction, with no second gesture
/// recognizer, layers, or per-frame widget animation.
class NexCapsuleTrack extends SliderTrackShape with BaseSliderTrackShape {
  const NexCapsuleTrack({required this.ramp});

  final bool ramp;

  @override
  void paint(
    PaintingContext context,
    Offset offset, {
    required RenderBox parentBox,
    required SliderThemeData sliderTheme,
    required Animation<double> enableAnimation,
    required Offset thumbCenter,
    Offset? secondaryOffset,
    bool isEnabled = false,
    bool isDiscrete = false,
    required TextDirection textDirection,
  }) {
    final track = getPreferredRect(
      parentBox: parentBox,
      offset: offset,
      sliderTheme: sliderTheme,
      isEnabled: isEnabled,
      isDiscrete: isDiscrete,
    );
    if (track.isEmpty) return;
    final capsule = RRect.fromRectAndRadius(
      track,
      Radius.circular(track.height / 2),
    );
    final inactive = ColorTween(
      begin: sliderTheme.disabledInactiveTrackColor,
      end: sliderTheme.inactiveTrackColor,
    ).evaluate(enableAnimation)!;
    final active = ColorTween(
      begin: sliderTheme.disabledActiveTrackColor,
      end: sliderTheme.activeTrackColor,
    ).evaluate(enableAnimation)!;
    final canvas = context.canvas;
    if (ramp) {
      final rampPaint = Paint()
        ..shader = LinearGradient(
          begin: AlignmentDirectional.centerStart,
          end: AlignmentDirectional.centerEnd,
          colors: [inactive, active],
        ).createShader(track, textDirection: textDirection);
      canvas.drawRRect(capsule, rampPaint);
      return;
    }
    canvas.drawRRect(capsule, Paint()..color = inactive);
    final split = thumbCenter.dx.clamp(track.left, track.right).toDouble();
    canvas.save();
    canvas.clipRRect(capsule);
    canvas.drawRect(
      textDirection == TextDirection.ltr
          ? Rect.fromLTRB(track.left, track.top, split, track.bottom)
          : Rect.fromLTRB(split, track.top, track.right, track.bottom),
      Paint()..color = active,
    );
    canvas.restore();
  }
}

/// Small white rounded handle, with a quiet grip and hard-edged shadow.
/// Its drawing is compact but the enclosing native slider is 48dp high.
class NexCapsuleThumb extends SliderComponentShape {
  const NexCapsuleThumb({
    required this.outline,
    required this.grip,
    required this.shadow,
  });

  final Color outline;
  final Color grip;
  final Color shadow;

  @override
  Size getPreferredSize(bool isEnabled, bool isDiscrete) => const Size(24, 28);

  @override
  void paint(
    PaintingContext context,
    Offset center, {
    required Animation<double> activationAnimation,
    required Animation<double> enableAnimation,
    required bool isDiscrete,
    required TextPainter labelPainter,
    required RenderBox parentBox,
    required SliderThemeData sliderTheme,
    required TextDirection textDirection,
    required double value,
    required double textScaleFactor,
    required Size sizeWithOverflow,
  }) {
    final size = getPreferredSize(true, isDiscrete);
    final handle = RRect.fromRectAndRadius(
      Rect.fromCenter(center: center, width: size.width, height: size.height),
      const Radius.circular(NexRadius.sm),
    );
    final canvas = context.canvas;
    canvas.drawRRect(handle.shift(const Offset(0, 2)), Paint()..color = shadow);
    canvas.drawRRect(
      handle,
      Paint()..color = sliderTheme.thumbColor ?? Colors.white,
    );
    canvas.drawRRect(
      handle.deflate(.5),
      Paint()
        ..color = outline
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1,
    );
    canvas.drawLine(
      center - const Offset(0, 4),
      center + const Offset(0, 4),
      Paint()
        ..color = grip
        ..strokeWidth = 2
        ..strokeCap = StrokeCap.round,
    );
  }
}
