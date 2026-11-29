part of 'nex_paragraph_editor.dart';

final _paragraphBreak = RegExp(r'\r\n?|\n');

extension _NexParagraphEdits on _NexParagraphEditorState {
  void _normalizeEdit(
    EditContext context,
    RequestDispatcher dispatcher,
    List<EditEvent> changes,
  ) {
    // A multiline IME replacement or a soft newline can put a literal
    // newline inside a Super Editor node. Split it before layout or IME
    // serialization so all insertion paths have the same paragraph model.
    final changedIds = changes
        .whereType<DocumentEdit>()
        .map((event) => event.change)
        .whereType<NodeDocumentChange>()
        .map((change) => change.nodeId)
        .toSet();
    if (changedIds.isEmpty) return;
    _normalizeParagraphs(dispatcher, changedIds);
    _enforceLength(dispatcher);
  }

  void _normalizeParagraphs(
    RequestDispatcher dispatcher,
    Iterable<String> changedIds,
  ) {
    final breaks = <String, List<RegExpMatch>>{};
    for (final id in changedIds) {
      final node = _document.getNodeById(id);
      if (node is! ParagraphNode) continue;
      final matches = _paragraphBreak
          .allMatches(node.text.toPlainText())
          .toList();
      if (matches.isNotEmpty) breaks[id] = matches;
    }
    if (breaks.isEmpty) return;
    final selection = _absoluteSelection();
    final composing = _absoluteComposing();
    final removed = <int>[];
    if (breaks.values.any(
      (matches) => matches.any((m) => m.end - m.start == 2),
    )) {
      var offset = 0;
      for (final node in _document) {
        for (final match in breaks[node.id] ?? const <RegExpMatch>[]) {
          if (match.end - match.start == 2) removed.add(offset + match.end - 1);
        }
        offset += (node is TextNode ? node.text.length : 0) + 1;
      }
    }

    // Each separator becomes a single logical newline. Re-anchor offsets
    // originally measured against CRLF pairs before the nodes were split.
    int normalized(int offset) =>
        offset - removed.takeWhile((index) => index < offset).length;
    for (final entry in breaks.entries) {
      _splitParagraph(dispatcher, entry.key, entry.value);
    }
    if (selection != null) {
      _moveSelection(
        dispatcher,
        selection.copyWith(
          baseOffset: normalized(selection.baseOffset),
          extentOffset: normalized(selection.extentOffset),
        ),
      );
    }
    if (composing.isValid) {
      dispatcher.execute([
        ChangeComposingRegionRequest(
          DocumentRange(
            start: _positionAt(normalized(composing.start)),
            end: _positionAt(normalized(composing.end)),
          ),
        ),
      ]);
    }
  }

  void _splitParagraph(
    RequestDispatcher dispatcher,
    String id,
    List<RegExpMatch> breaks,
  ) {
    for (final lineBreak in breaks.reversed) {
      final newId = Editor.createNodeId();
      dispatcher.execute([
        SplitParagraphRequest(
          nodeId: id,
          splitPosition: TextPosition(offset: lineBreak.start),
          newNodeId: newId,
          replicateExistingMetadata: false,
        ),
        DeleteContentRequest(
          documentRange: DocumentRange(
            start: DocumentPosition(
              nodeId: newId,
              nodePosition: const TextNodePosition(offset: 0),
            ),
            end: DocumentPosition(
              nodeId: newId,
              nodePosition: TextNodePosition(
                offset: lineBreak.end - lineBreak.start,
              ),
            ),
          ),
        ),
      ]);
    }
  }

  void _enforceLength(RequestDispatcher dispatcher) {
    final limit = widget.maxLength;
    if (limit == null || limit == TextField.noMaxLength) return;
    final text = _NexParagraphEditorState._join(_document);
    if (text == _knownText || text.characters.length <= limit) return;
    final selection =
        _absoluteSelection() ?? TextSelection.collapsed(offset: text.length);
    final next =
        LengthLimitingTextInputFormatter(
          limit,
          maxLengthEnforcement: MaxLengthEnforcement.enforced,
        ).formatEditUpdate(
          widget.controller.value.copyWith(text: _knownText),
          TextEditingValue(text: text, selection: selection),
        );
    if (next.text != text) _replaceText(dispatcher, text, next);
  }

  void _replaceText(
    RequestDispatcher dispatcher,
    String before,
    TextEditingValue after,
  ) {
    // Match whole graphemes so a shared surrogate or combining mark cannot
    // leave an invalid boundary when the replacement changes an emoji.
    final previous = before.characters.toList();
    final updated = after.text.characters.toList();
    var prefix = 0;
    var start = 0;
    while (prefix < math.min(previous.length, updated.length) &&
        previous[prefix] == updated[prefix]) {
      start += previous[prefix++].length;
    }
    var oldTail = previous.length;
    var newTail = updated.length;
    var oldEnd = before.length;
    var newEnd = after.text.length;
    while (oldTail > prefix &&
        newTail > prefix &&
        previous[oldTail - 1] == updated[newTail - 1]) {
      oldEnd -= previous[--oldTail].length;
      newEnd -= updated[--newTail].length;
    }
    final at = _positionAt(start);
    final replacement = after.text.substring(start, newEnd);
    dispatcher.execute([
      if (oldEnd > start)
        DeleteContentRequest(
          documentRange: DocumentRange(start: at, end: _positionAt(oldEnd)),
        ),
      if (replacement.isNotEmpty)
        InsertTextRequest(
          documentPosition: at,
          textToInsert: replacement,
          attributions: const {},
        ),
    ]);
    final selection = after.selection.isValid
        ? after.selection
        : TextSelection.collapsed(offset: after.text.length);
    _moveSelection(dispatcher, selection);
    // Length enforcement can reach this branch from inside the edit reaction.
    if (_paragraphBreak.hasMatch(replacement)) {
      _normalizeParagraphs(dispatcher, [at.nodeId]);
    }
  }

  void _moveSelection(RequestDispatcher dispatcher, TextSelection selection) {
    dispatcher.execute([
      ChangeSelectionRequest(
        DocumentSelection(
          base: _positionAt(selection.baseOffset),
          extent: _positionAt(
            selection.extentOffset,
            affinity: selection.affinity,
          ),
        ),
        SelectionChangeType.placeCaret,
        _NexParagraphEditorState._controllerSelection,
      ),
    ]);
  }
}
