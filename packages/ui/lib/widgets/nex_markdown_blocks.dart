part of 'nex_markdown.dart';

/// Keep the package's block decoration and use its parsed language tag.
class _NexFencedCodeBuilder extends MarkdownElementBuilder {
  _NexFencedCodeBuilder({
    required this.style,
    required this.padding,
    required this.documentDirection,
    required this.onCopy,
  });

  final TextStyle? style;
  final EdgeInsets? padding;
  final TextDirection documentDirection;
  final void Function(String)? onCopy;

  @override
  Widget? visitElementAfterWithContext(
    BuildContext context,
    md.Element element,
    TextStyle? preferredStyle,
    TextStyle? parentStyle,
  ) {
    final children = element.children;
    final codeNode = children?.firstOrNull;
    final language = codeNode is md.Element
        ? codeNode.attributes['class']?.toLowerCase()
        : null;
    final plainText = const {
      'language-text',
      'language-plain',
      'language-plaintext',
      'language-plain-text',
      'language-txt',
    }.contains(language);
    // Read the `code` child when present so footnote backrefs appended to
    // `<pre>` by the parser never leak into the displayed or copied block.
    // Drop just the parser's terminal newline, not spaces, tabs or blank lines
    // inside either kind of block. Copy exactly the same payload.
    final content = codeNode is md.Element && codeNode.tag == 'code'
        ? codeNode.textContent
        : element.textContent;
    final text = content.endsWith('\n')
        ? content.substring(0, content.length - 1)
        : content;
    return _NexFencedCode(
      text: text,
      style: style,
      padding: padding ?? EdgeInsets.zero,
      direction: plainText
          ? nexDominantDirectionOf(text) ?? documentDirection
          : TextDirection.ltr,
      plainText: plainText,
      onCopy: onCopy,
    );
  }
}

/// Let code scroll independently, with a copy button outside that scroll.
class _NexFencedCode extends StatefulWidget {
  const _NexFencedCode({
    required this.text,
    required this.style,
    required this.padding,
    required this.direction,
    required this.plainText,
    required this.onCopy,
  });

  final String text;
  final TextStyle? style;
  final EdgeInsets padding;
  final TextDirection direction;
  final bool plainText;
  final void Function(String)? onCopy;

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
  Widget build(BuildContext context) {
    final direction = widget.direction;
    final text = Text(
      widget.text,
      style: widget.style,
      textDirection: direction,
      textAlign: direction == TextDirection.rtl
          ? TextAlign.right
          : TextAlign.left,
      softWrap: widget.plainText,
    );
    final body = widget.plainText
        ? Padding(padding: widget.padding, child: text)
        : Scrollbar(
            controller: _scroll,
            child: SingleChildScrollView(
              controller: _scroll,
              scrollDirection: Axis.horizontal,
              padding: widget.padding,
              child: text,
            ),
          );
    final onCopy = widget.onCopy;
    return Directionality(
      textDirection: direction,
      child: onCopy == null || widget.text.isEmpty
          ? body
          : Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(child: body),
                SelectionContainer.disabled(
                  child: IconButton(
                    tooltip: MaterialLocalizations.of(context).copyButtonLabel,
                    icon: const Icon(Icons.content_copy_outlined),
                    iconSize: 16,
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                    style: IconButton.styleFrom(
                      minimumSize: const Size.square(nexMinTapTarget),
                      visualDensity: VisualDensity.standard,
                    ),
                    onPressed: () => onCopy(widget.text),
                  ),
                ),
              ],
            ),
    );
  }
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
