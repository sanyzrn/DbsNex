part of 'capture_sheet.dart';

/// A downward arrow meeting a line of text inside an open input field.
class _CapturePasteIcon extends StatelessWidget {
  const _CapturePasteIcon({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = IconTheme.of(context);
    final color = theme.color ?? Theme.of(context).colorScheme.onSurface;
    return SizedBox.square(
      dimension: 32,
      child: CustomPaint(
        painter: _CapturePastePainter(
          color.withValues(alpha: color.a * (theme.opacity ?? 1)),
        ),
      ),
    );
  }
}

class _CapturePastePainter extends CustomPainter {
  const _CapturePastePainter(this.color);

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(size.width / 24, size.height / 24);
    final stroke = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.8
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    final field = Path()
      ..moveTo(6.75, 9.5)
      ..lineTo(6, 9.5)
      ..quadraticBezierTo(3.5, 9.5, 3.5, 12)
      ..lineTo(3.5, 18.5)
      ..quadraticBezierTo(3.5, 21, 6, 21)
      ..lineTo(18, 21)
      ..quadraticBezierTo(20.5, 21, 20.5, 18.5)
      ..lineTo(20.5, 12)
      ..quadraticBezierTo(20.5, 9.5, 18, 9.5)
      ..lineTo(17.25, 9.5);
    canvas.drawPath(field, stroke);

    final arrow = Path()
      ..moveTo(12, 3)
      ..lineTo(12, 12.75)
      ..moveTo(9, 9.75)
      ..lineTo(12, 12.75)
      ..lineTo(15, 9.75);
    canvas.drawPath(arrow, stroke);
    canvas.drawLine(const Offset(8.5, 17), const Offset(15.5, 17), stroke);
    canvas.restore();
  }

  @override
  bool shouldRepaint(_CapturePastePainter oldDelegate) =>
      oldDelegate.color != color;
}
