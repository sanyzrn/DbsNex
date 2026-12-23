part of 'photo_annotate_screen.dart';

sealed class _Mark {
  const _Mark();
}

String _sha256Hex(Uint8List bytes) => sha256.convert(bytes).toString();

class _Stroke extends _Mark {
  _Stroke({required this.color, required this.width}) : points = [];
  final Color color;
  final double width;
  final List<Offset> points;

  Path? _curve;
  int _builtCount = 0;

  void addPoint(Offset point) {
    points.add(point);
    final count = points.length;
    if (count == 2) {
      _curve = Path()..moveTo(points[0].dx, points[0].dy);
      _builtCount = 1;
    } else if (count >= 3) {
      final curve = _curve!;
      final prev = points[count - 2];
      final mid = (prev + point) / 2;
      curve.quadraticBezierTo(prev.dx, prev.dy, mid.dx, mid.dy);
      _builtCount = count - 1;
    }
  }

  void draw(Canvas canvas, Paint paint) {
    final count = points.length;
    if (count == 0) return;
    paint
      ..color = color
      ..strokeWidth = width;
    if (count == 1) {
      paint.style = PaintingStyle.fill;
      canvas.drawCircle(points.first, width / 2, paint);
      return;
    }
    if (_curve == null || _builtCount != count - 1) {
      final curve = Path()..moveTo(points.first.dx, points.first.dy);
      for (var i = 1; i < count - 1; i++) {
        final mid = (points[i] + points[i + 1]) / 2;
        curve.quadraticBezierTo(points[i].dx, points[i].dy, mid.dx, mid.dy);
      }
      _curve = curve;
      _builtCount = count - 1;
    }
    paint.style = PaintingStyle.stroke;
    // Draw the cached curve plus the final short segment to the latest point
    // without copying or rebuilding the whole path on every pan update.
    canvas.drawPath(_curve!, paint);
    final lastMid = count == 2
        ? points.first
        : (points[count - 2] + points[count - 1]) / 2;
    canvas.drawLine(lastMid, points.last, paint);
  }
}

class _TextMark extends _Mark {
  _TextMark({
    required this.text,
    required Offset position,
    required this.color,
    this.size = _defaultTextSize,
  }) : positionNotifier = ValueNotifier<Offset>(position);
  String text;
  final ValueNotifier<Offset> positionNotifier;

  /// Where the middle of the label is: where the finger was.
  Offset get position => positionNotifier.value;
  set position(Offset value) => positionNotifier.value = value;
  final Color color;
  final double size;

  void dispose() => positionNotifier.dispose();
}

const _defaultTextSize = 24.0;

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

class _AnnotationTextDialog extends StatefulWidget {
  const _AnnotationTextDialog({this.initial});

  /// The label's words when one is being changed; null for a new one.
  final String? initial;

  @override
  State<_AnnotationTextDialog> createState() => _AnnotationTextDialogState();
}

class _AnnotationTextDialogState extends State<_AnnotationTextDialog> {
  late final _text = TextEditingController(text: widget.initial);

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return NexAlertDialog(
      content: NexAutoDirection(
        controller: _text,
        builder: (context, direction) => TextField(
          controller: _text,
          autofocus: true,
          textDirection: direction,
          textAlign: TextAlign.start,
          selectionWidthStyle: ui.BoxWidthStyle.tight,
          contextMenuBuilder: nexReadingMenu,
          decoration: InputDecoration(hintText: l10n.annotateTextHint),
        ),
      ),
      actions: [
        // Changing a label can also take it off; an empty answer does too.
        if (widget.initial != null)
          TextButton(
            onPressed: () => Navigator.pop(context, ''),
            child: Text(l10n.annotateDelete),
          ),
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(l10n.cancel),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(context, _text.text),
          child: Text(l10n.save),
        ),
      ],
    );
  }
}
