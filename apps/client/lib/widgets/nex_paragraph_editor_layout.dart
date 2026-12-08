part of 'nex_paragraph_editor.dart';

/// Resolves every paragraph's direction once, from the paragraphs' own text,
/// and hands it to each paragraph component as it is laid out.
///
/// The map is rebuilt whenever the text changes; a node the map has not seen
/// yet (the second half of a split) falls back to the same neighbour walk for
/// that one node, so a relayout that runs before the map is refreshed is still
/// right — just not cached.
///
/// Super Editor's own paragraph builder decides direction from the paragraph's
/// **first character**: anything outside a right-to-left block answers left to
/// right. That is wrong in both directions for real notes — a paragraph that
/// opens with a product name («Nex را باز کن») would be laid out left to right,
/// and a paragraph of Persian digits («۱۲۳») would be laid out right to left
/// although digits carry no direction at all (UAX #9, classes EN and AN, which
/// P2 skips).
///
/// Nex's rule is the one the rest of the app reads by: the paragraph's own first
/// **strong** character, and when it has none — empty, digits, punctuation — the
/// nearest paragraph before it that does, then the nearest after, then the
/// surface's own direction. It is the rule the field's caret used to follow for
/// only one paragraph at a time; here every paragraph follows it at once, and
/// none of them depends on the caret.
class _NexParagraphComponentBuilder extends ParagraphComponentBuilder {
  _NexParagraphComponentBuilder(this.resolver);

  final _NexDirectionResolver resolver;
  Color highlightColor = Colors.transparent;
  TextStyle textStyle = const TextStyle(fontSize: 16);

  @override
  SingleColumnLayoutComponentViewModel? createViewModel(
    Document document,
    DocumentNode node,
  ) {
    if (node is! ParagraphNode) return null;
    final direction = resolver.directionOf(document, node);
    final source = node.text;
    // This editor displays plain source. Keep engine attributions in the
    // document for editing and undo, but don't let them split a surrogate
    // pair across two identically styled TextSpans in the view.
    final display = source.spans.markers.isEmpty
        ? source
        : AttributedText(
            source.toPlainText(includePlaceholders: false),
            null,
            source.placeholders,
          );
    // Construct the view model directly instead of calling super.createViewModel,
    // which scans every paragraph with Super Editor's own direction heuristic
    // only for us to discard and overwrite it.
    return ParagraphComponentViewModel(
      nodeId: node.id,
      text: display,
      textStyleBuilder: (_) => textStyle,
      textDirection: direction,
      // Alignment is the paragraph's own side, not the document's: a per-
      // paragraph direction with one shared alignment would put a Persian
      // paragraph on the left of an English note, which is the bug this file
      // exists to remove.
      textAlignment: direction == TextDirection.rtl
          ? TextAlign.right
          : TextAlign.left,
      selectionColor: Colors.transparent,
      highlightWhenEmpty: false,
    );
  }

  @override
  Widget? createComponent(
    SingleColumnDocumentComponentContext componentContext,
    SingleColumnLayoutComponentViewModel componentViewModel,
  ) {
    if (componentViewModel is! ParagraphComponentViewModel) return null;
    // Nex paragraphs have no block indentation. Use their text component
    // directly so opening a long note doesn't lay out a row per paragraph.
    final child = _NexTextComponent(
      key: componentContext.componentKey,
      text: componentViewModel.text,
      textStyleBuilder: componentViewModel.textStyleBuilder,
      textDirection: componentViewModel.textDirection,
      textAlign: componentViewModel.textAlignment,
      textScaler: componentViewModel.textScaler,
      underlines: componentViewModel.createUnderlines(),
      selectionColor: Colors.transparent,
    );
    final selection = componentViewModel.selection;
    final context = componentContext.context;
    final text = componentViewModel.text.toPlainText();
    // The highlight is painted from the paragraph's own text. A selection
    // that starts or ends inside a grapheme cluster would paint half a
    // glyph; snap both ends to the same boundaries the editor edits on.
    final snappedSelection = selection == null
        ? null
        : TextSelection(
            baseOffset: nexSnapGrapheme(
              text,
              selection.baseOffset.clamp(0, text.length),
              upstream: true,
            ),
            extentOffset: nexSnapGrapheme(
              text,
              selection.extentOffset.clamp(0, text.length),
              upstream: false,
            ),
            affinity: selection.affinity,
          );
    // Keep the keyed text component in the same parent during handle drags.
    return CustomPaint(
      painter:
          selection == null || selection.isCollapsed || highlightColor.a == 0
          ? null
          : _NexParagraphHighlightPainter(
              text: componentViewModel.text.toPlainText(),
              style: textStyle,
              textDirection: componentViewModel.textDirection,
              textAlign: componentViewModel.textAlignment,
              textScaler:
                  componentViewModel.textScaler ??
                  MediaQuery.textScalerOf(context),
              locale: Localizations.maybeLocaleOf(context),
              selection: snappedSelection!,
              color: highlightColor,
            ),
      child: child,
    );
  }
}

class _NexTextComponent extends TextComponent {
  const _NexTextComponent({
    required super.key,
    required super.text,
    required super.textStyleBuilder,
    required super.textDirection,
    required super.textAlign,
    required super.textScaler,
    required super.underlines,
    required super.selectionColor,
  });

  @override
  TextComponentState createState() => _NexTextComponentState();
}

class _NexTextComponentState extends TextComponentState {
  @override
  TextNodePosition? getPositionAtOffset(Offset localOffset) {
    final hit = super.getPositionAtOffset(localOffset);
    if (hit == null || hit.offset <= 0 || hit.offset >= widget.text.length) {
      return hit;
    }

    final text = widget.text.toPlainText();
    final start = nexSnapGrapheme(text, hit.offset, upstream: true);
    final end = nexNextGraphemeEnd(text, start);
    if (widget.textDirection == TextDirection.rtl &&
        end == text.length &&
        end - start > 1) {
      // Some trailing clusters (e.g. emoji flags) are shaped left to right.
      // A tap in the left margin can resolve to the start of that run.
      final paragraphEnd = TextNodePosition(offset: end);
      final edge = getRectForPosition(paragraphEnd);
      if (localOffset.dx <= edge.left &&
          localOffset.dy >= edge.top &&
          localOffset.dy < edge.bottom) {
        return paragraphEnd;
      }
    }
    if (start == hit.offset) return hit;
    final before = TextNodePosition(offset: start);
    final after = TextNodePosition(
      offset: end,
      affinity: TextAffinity.upstream,
    );

    // Flutter can report a UTF-16 offset inside an emoji even for a tap in
    // the space after it. Affinity alone can snap that hit to the wrong side
    // of an RTL cluster. Use the actual caret edges of the rendered cluster.
    double distanceTo(TextNodePosition position) {
      final rect = getRectForPosition(position);
      final y = localOffset.dy.clamp(rect.top, rect.bottom).toDouble();
      return (localOffset - Offset(rect.left, y)).distanceSquared;
    }

    final beforeDistance = distanceTo(before);
    final afterDistance = distanceTo(after);
    if (beforeDistance == afterDistance) {
      return hit.affinity == TextAffinity.upstream ? before : after;
    }
    return beforeDistance < afterDistance ? before : after;
  }
}

/// The per-document direction cache behind [_NexParagraphComponentBuilder].
///
/// One instance lives as long as the state, so a relayout caused by a
/// selection or a drag reads the map instead of walking the document again.
/// It is rebuilt only when the text changes — once per edit, not once per
/// paragraph and certainly not once per frame.
class _NexDirectionResolver {
  Map<String, TextDirection> directions = const {};
  bool hasStrongDirection = false;

  /// The interface's direction, used only when no paragraph in the document
  /// carries a strong character of its own.
  TextDirection fallback = TextDirection.ltr;

  TextDirection directionOf(Document document, DocumentNode node) =>
      directions[node.id] ?? _walk(document, node);

  TextDirection _walk(Document document, DocumentNode node) {
    final own = _strongDirection(node);
    if (own != null) return own;
    var before = document.getNodeBeforeById(node.id);
    while (before != null) {
      final direction = _strongDirection(before);
      if (direction != null) return direction;
      before = document.getNodeBeforeById(before.id);
    }
    var after = document.getNodeAfterById(node.id);
    while (after != null) {
      final direction = _strongDirection(after);
      if (direction != null) return direction;
      after = document.getNodeAfterById(after.id);
    }
    return fallback;
  }

  static TextDirection? _strongDirection(DocumentNode node) => node is TextNode
      ? nexDirectionOf(nexProseWithoutLinkDestinations(node.text.toPlainText()))
      : null;
}

class _NexParagraphHighlightPainter extends CustomPainter {
  _NexParagraphHighlightPainter({
    required this.text,
    required this.style,
    required this.textDirection,
    required this.textAlign,
    required this.textScaler,
    required this.locale,
    required this.selection,
    required this.color,
  });

  final String text;
  final TextStyle style;
  final TextDirection textDirection;
  final TextAlign textAlign;
  final TextScaler textScaler;
  final Locale? locale;
  final TextSelection selection;
  final Color color;
  late final Paint _paint = Paint()..color = color;

  // The engine also draws a selection if TextComponent.textSelection is set.
  // This painter owns the highlight so only the levelled geometry is painted.
  double? _cachedWidth;
  Path? _cachedPath;

  // The highlight sits above Super Editor's tap recognizer. Let taps reach it
  // even when a selection is painted over the full width of the paragraph.
  @override
  bool hitTest(Offset position) => false;

  @override
  void paint(Canvas canvas, Size size) {
    if (text.isEmpty || !size.width.isFinite || size.width <= 0) return;
    if (_cachedWidth != size.width) {
      _cachedPath = _buildHighlightPath(size.width);
      _cachedWidth = size.width;
    }
    final path = _cachedPath;
    if (path != null) {
      canvas.drawPath(path, _paint);
    }
  }

  Path? _buildHighlightPath(double width) {
    final clamped = TextSelection(
      baseOffset: selection.baseOffset.clamp(0, text.length),
      extentOffset: selection.extentOffset.clamp(0, text.length),
    );
    if (clamped.isCollapsed) return null;
    final painter = TextPainter(
      text: TextSpan(text: text, style: style),
      textDirection: textDirection,
      textAlign: textAlign,
      textScaler: textScaler,
      locale: locale,
    );
    try {
      painter.layout(minWidth: width, maxWidth: width);
      final boxes = painter.getBoxesForSelection(
        clamped,
        boxHeightStyle: BoxHeightStyle.tight,
        boxWidthStyle: BoxWidthStyle.tight,
      );
      if (boxes.isEmpty) return null;
      final rects = nexLevelSelectionRects([
        for (final box in boxes) box.toRect(),
      ]);
      if (rects.isEmpty) return null;
      final path = Path();
      for (final rect in rects) {
        path.addRect(rect);
      }
      return path;
    } finally {
      painter.dispose();
    }
  }

  @override
  bool shouldRepaint(_NexParagraphHighlightPainter old) =>
      old.text != text ||
      old.style != style ||
      old.textDirection != textDirection ||
      old.textAlign != textAlign ||
      old.textScaler != textScaler ||
      old.locale != locale ||
      old.selection != selection ||
      old.color != color;
}
