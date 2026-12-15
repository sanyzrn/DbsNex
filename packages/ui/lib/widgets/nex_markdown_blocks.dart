part of 'nex_markdown.dart';

/// Keep the code's horizontal scrollbar independent of the RTL page scroll.
class _NexFencedCode extends StatefulWidget {
  const _NexFencedCode({
    required this.code,
    required this.style,
    required this.padding,
  });

  final String code;
  final TextStyle? style;
  final EdgeInsets padding;

  @override
  State<_NexFencedCode> createState() => _NexFencedCodeState();
}

class _NexFencedCodeState extends State<_NexFencedCode> {
  final ScrollController _scroll = ScrollController();

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Directionality(
    textDirection: TextDirection.ltr,
    child: Scrollbar(
      controller: _scroll,
      child: SingleChildScrollView(
        controller: _scroll,
        scrollDirection: Axis.horizontal,
        padding: widget.padding,
        child: Text(
          widget.code,
          style: widget.style,
          textDirection: TextDirection.ltr,
          textAlign: TextAlign.left,
          softWrap: false,
        ),
      ),
    ),
  );
}

class _NexMarkdownColumnWidth extends IntrinsicColumnWidth {
  const _NexMarkdownColumnWidth(this.maximum);
  final double maximum;

  @override
  double minIntrinsicWidth(Iterable<RenderBox> cells, double containerWidth) =>
      super
          .minIntrinsicWidth(cells, containerWidth)
          .clamp(0.0, maximum)
          .toDouble();

  @override
  double maxIntrinsicWidth(Iterable<RenderBox> cells, double containerWidth) =>
      super
          .maxIntrinsicWidth(cells, containerWidth)
          .clamp(0.0, maximum)
          .toDouble();
}

/// Hands out one tap recognizer per inline `code` span, released with the
/// widget.
///
/// Only on dispose, not per rebuild: a recognizer is still attached to spans
/// in the tree that produced it, and a re-parse (this renderer re-parses on a
/// dependency change as well as a rebuild) would otherwise dispose one still
/// in use. The cost is a handful of small objects per rebuild of a sheet that
/// rebuilds a handful of times before it closes.
class _NexCodeSpanBuilder {
  /// Set by the widget on every build; null until it has been.
  void Function(String code)? onTap;

  final List<TapGestureRecognizer> _recognizers = <TapGestureRecognizer>[];

  /// A recognizer for a tap on [code], or null when code spans are inert.
  TapGestureRecognizer? recognizerFor(String code) {
    final handler = onTap;
    if (handler == null || code.isEmpty || code.contains('\n')) return null;
    final recognizer = TapGestureRecognizer()..onTap = () => handler(code);
    _recognizers.add(recognizer);
    return recognizer;
  }

  void dispose() {
    for (final recognizer in _recognizers) {
      recognizer.dispose();
    }
    _recognizers.clear();
  }
}
