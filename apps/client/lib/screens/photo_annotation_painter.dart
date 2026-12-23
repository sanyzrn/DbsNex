part of 'photo_annotate_screen.dart';

class _StrokePainter extends CustomPainter {
  _StrokePainter(this.strokes, {super.repaint});

  final List<_Stroke> strokes;
  final Paint _paint = Paint()
    ..strokeCap = StrokeCap.round
    ..strokeJoin = StrokeJoin.round;

  @override
  void paint(Canvas canvas, Size size) {
    for (final stroke in strokes) {
      stroke.draw(canvas, _paint);
    }
  }

  // The strokes grow in place as a finger moves, and [repaint] says when;
  // a new list means marks were added or taken away.
  @override
  bool shouldRepaint(_StrokePainter oldDelegate) => true;
}
