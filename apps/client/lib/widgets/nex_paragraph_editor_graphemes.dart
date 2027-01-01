part of 'nex_paragraph_editor.dart';

/// A line break that is not already the document's own `\n` separator, and
/// so must be normalized before the paragraph nodes are built.
///
/// Plain `\n` is deliberately absent: it is the separator itself, and a text
/// that contains only `\n` (or none at all) needs no second pass.
final _foreignLineBreak = RegExp(r'[\r\x0B\x0C\x85\u2028\u2029]');

// Match only unpaired UTF-16 code units. A one-for-one replacement keeps
// offsets supplied by a restored draft, a clipboard or an IME delta valid.
final _unpairedSurrogate = RegExp(
  r'[\uD800-\uDBFF](?![\uDC00-\uDFFF])|(?<![\uD800-\uDBFF])[\uDC00-\uDFFF]',
);

String _wellFormedText(String text) =>
    text.replaceAll(_unpairedSurrogate, '\uFFFD');

/// The plain text the editor holds for [source] once it has opened it.
///
/// The same repair [`NexParagraphEditor`] applies to the text it is mounted
/// with — unpaired surrogate halves become one `U+FFFD` each, and every
/// line-break sequence [nexLineBreaks] recognizes becomes one `\n` — as one
/// pure function, for the surfaces that hand the editor its text and then
/// ask whether the person changed anything. A sheet that compares its
/// controller against the *stored* text reads the editor's own repair of a
/// Windows line ending, or of a broken UTF-16 unit from an old sync, as an
/// edit the person never made: an untouched note asked about unsaved
/// changes and left a recovery draft behind that described nothing.
///
/// This is deliberately the text-only twin of `_normalizeEditorValue`:
/// seeding a controller with this makes the editor's own opening pass a
/// no-op, so no post-mount write-back and no phantom change notification
/// happen at all.
String nexNormalizedEditorText(String source) =>
    _wellFormedText(source).replaceAll(nexLineBreaks, '\n');

/// Keeps every document position on a grapheme-cluster boundary, and the
/// document's text on the one line-break contract.
///
/// The editor's own contract is UTF-16 offsets, and Super Editor's default
/// commands trust the composer's selection to be a place where a caret can
/// sit. That trust is wrong for a controller offset that came from a saved
/// draft, a search hit, a deep link or a platform IME that counts code units:
/// in «كِتاب» offset 1 is between a letter and its harakah, and in a family
/// emoji it is inside a ZWJ sequence. Deleting there used to cut the cluster
/// and leave a lone combining mark or a lone surrogate — the unreadable
/// character this file exists to remove.
///
/// Two layers defend the boundary:
///
/// 1. `_positionAt` and `_offsetsOf`, below, snap controller ↔ document
///    mapping, so a selection that arrives from app code cannot start inside
///    a cluster.
/// 2. The request handlers snap every selection, range and insertion
///    position again at the point a command is chosen. That covers the paths
///    that never pass through `_positionAt`: `DocumentImeSerializer` mapping
///    an Android delta, a drag handle, and a direct `composer` selection.
///
/// The delete-character commands are replaced rather than wrapped because
/// their default implementation asks `getCharacterStartBounds` for the
/// cluster *before* the caret. When the caret is inside a cluster that answer
/// is the cluster's start, and the command deletes start..caret — exactly the
/// cut this file prevents. The replacement deletes the whole cluster instead.
///
/// The line-break half of the contract is here for the same reason: the
/// document has one paragraph per line and joins them with `\n`, so a break
/// that arrives as anything else — `\r`, a CRLF pair, a U+2028 from a web
/// clipboard — is normalized to `\n` before the nodes are built, and every
/// break left inside a node by an edit is split out by the same
/// `nexLineBreaks` set.
extension _NexParagraphGraphemes on NexParagraphEditorState {
  void _installGraphemeSafety() {
    // The first handler that answers a request wins, so these go in front of
    // Super Editor's defaults. Each one returns null for every other request.
    _editor.requestHandlers.insertAll(0, [
      (editor, request) => request is ChangeSelectionRequest
          ? _snapChangeSelection(editor, request)
          : null,
      (editor, request) => request is DeleteContentRequest
          ? _snapDeleteContent(editor, request)
          : null,
      (editor, request) => request is DeleteSelectionRequest
          ? _NexDeleteSelectionCommand(
              editor.context.composer.selection,
              request.affinity,
            )
          : null,
      (editor, request) => request is DeleteUpstreamCharacterRequest
          ? _NexDeleteUpstreamCharacterCommand(
              editor.context.composer.selection,
            )
          : null,
      (editor, request) => request is DeleteDownstreamCharacterRequest
          ? _NexDeleteDownstreamCharacterCommand(
              editor.context.composer.selection,
            )
          : null,
      (editor, request) => request is InsertTextRequest
          ? _snapInsertText(editor, request)
          : null,
      (editor, request) => request is InsertPlainTextAtCaretRequest
          ? _repairInsertAtCaret(editor, request)
          : null,
      (editor, request) => request is _NexReplaceSelectionRequest
          ? _NexReplaceSelectionCommand(
              editor.context.composer.selection,
              request.replacement,
            )
          : null,
      (editor, request) => request is InsertAttributedTextRequest
          ? _snapInsertAttributedText(editor, request)
          : null,
      (editor, request) => request is ChangeComposingRegionRequest
          ? _snapComposingRegion(editor, request)
          : null,
    ]);
  }

  EditCommand? _snapChangeSelection(
    Editor editor,
    ChangeSelectionRequest request,
  ) {
    final selection = request.newSelection;
    if (selection == null) return null;
    final snapped = _snapDocumentSelection(editor.context.document, selection);
    if (snapped == selection) return null;
    return ChangeSelectionCommand(
      snapped,
      request.changeType,
      request.reason,
      notifyListeners: request.notifyListeners,
    );
  }

  EditCommand? _snapDeleteContent(Editor editor, DeleteContentRequest request) {
    final snapped = _snapDocumentRange(
      editor.context.document,
      request.documentRange,
    );
    if (snapped == request.documentRange) return null;
    return DeleteContentCommand(documentRange: snapped);
  }

  EditCommand? _snapInsertText(Editor editor, InsertTextRequest request) {
    final position = request.documentPosition.nodePosition;
    final upstream =
        position is TextNodePosition &&
        position.affinity == TextAffinity.upstream;
    final snapped = _snapDocumentPosition(
      editor.context.document,
      request.documentPosition,
      upstream: upstream,
    );
    final text = _wellFormedText(request.textToInsert);
    if (snapped == request.documentPosition && text == request.textToInsert) {
      return null;
    }
    return InsertTextCommand(
      documentPosition: snapped,
      textToInsert: text,
      attributions: request.attributions,
      createdAt: request.createdAt,
    );
  }

  EditCommand? _repairInsertAtCaret(
    Editor editor,
    InsertPlainTextAtCaretRequest request,
  ) {
    final text = _wellFormedText(request.plainText);
    if (text == request.plainText) return null;
    return InsertPlainTextAtCaretCommand(
      text,
      attributions: editor.composer.preferences.currentAttributions,
      createdAt: request.createdAt,
    );
  }

  EditCommand? _snapInsertAttributedText(
    Editor editor,
    InsertAttributedTextRequest request,
  ) {
    final position = request.documentPosition.nodePosition;
    final upstream =
        position is TextNodePosition &&
        position.affinity == TextAffinity.upstream;
    final snapped = _snapDocumentPosition(
      editor.context.document,
      request.documentPosition,
      upstream: upstream,
    );
    final incoming = request.textToInsert;
    final plain = incoming.toPlainText(includePlaceholders: false);
    final text = _wellFormedText(plain);
    if (snapped == request.documentPosition && text == plain) return null;
    return InsertAttributedTextCommand(
      documentPosition: snapped,
      textToInsert: text == plain
          ? incoming
          : AttributedText(text, incoming.spans.copy(), incoming.placeholders),
      createdAt: request.createdAt,
    );
  }

  EditCommand? _snapComposingRegion(
    Editor editor,
    ChangeComposingRegionRequest request,
  ) {
    final region = request.composingRegion;
    if (region == null) return null;
    final snapped = _snapDocumentRange(editor.context.document, region);
    if (snapped == region) return null;
    return ChangeComposingRegionCommand(snapped);
  }

  /// Moves the composer's own selection onto a boundary.
  ///
  /// `ChangeSelectionRequest` is handled above, but a drag, a tap or a test can
  /// call `composer.setSelectionWithReason` directly. This listener runs before
  /// the editor's own controller sync, so the controller never sees the
  /// intermediate, invalid selection.
  void _snapComposerSelection() {
    if (_snappingSelection) return;
    final selection = _composer.selection;
    if (selection == null) return;
    final snapped = _snapDocumentSelection(_document, selection);
    if (snapped == selection) return;
    _snappingSelection = true;
    try {
      _composer.setSelectionWithReason(
        snapped,
        _composer.latestSelectionChangeReason ??
            SelectionReason.userInteraction,
      );
    } finally {
      _snappingSelection = false;
    }
  }

  /// Where [offset] sits in the document: the paragraph it is in, and how far
  /// into that paragraph.
  ///
  /// The offset is snapped to a grapheme boundary in that paragraph. A
  /// controller offset can come from anywhere — a restored draft, a deep link,
  /// a search hit — and an offset inside a Persian letter + harakah or an
  /// emoji sequence is not a place a caret can sit. Snapping here is what
  /// keeps the delete and insert commands from cutting the cluster.
  DocumentPosition _positionAt(
    int offset, {
    TextAffinity affinity = TextAffinity.downstream,
  }) {
    var remaining = math.max(0, offset);
    for (final node in _document) {
      final length = node is TextNode ? node.text.length : 0;
      if (remaining <= length) {
        final text = node is TextNode ? node.text.toPlainText() : '';
        return DocumentPosition(
          nodeId: node.id,
          nodePosition: TextNodePosition(
            offset: nexSnapGrapheme(
              text,
              remaining,
              upstream: affinity == TextAffinity.upstream,
            ),
            affinity: affinity,
          ),
        );
      }
      remaining -= length + 1;
    }
    final last = _document.lastOrNull;
    return DocumentPosition(
      nodeId: last?.id ?? '',
      nodePosition: TextNodePosition(
        offset: last is TextNode ? last.text.length : 0,
      ),
    );
  }

  /// Resolves two document positions to absolute offsets in a single walk,
  /// short-circuiting as soon as both nodes have been visited.
  ///
  /// A position that skipped the snapping the request handlers and the
  /// composer listener apply is snapped here, defensively: by its affinity
  /// for a caret, and outward for a range — the range's earlier edge snaps
  /// upstream and its later edge downstream, whichever of the two is the base.
  /// Snapping the base upstream because it is the base, rather than because
  /// it is the earlier edge, would cut the clusters at both ends of a
  /// reversed selection instead of including them.
  (int?, int?) _offsetsOf(
    DocumentPosition first,
    DocumentPosition second, {
    bool range = false,
  }) {
    final sameNode = first.nodeId == second.nodeId;
    int? firstNodeStart;
    int? secondNodeStart;
    int firstInParagraph = 0;
    int secondInParagraph = 0;
    String? firstText;
    String? secondText;
    var offset = 0;
    for (final node in _document) {
      final length = node is TextNode ? node.text.length : 0;
      if (firstNodeStart == null && node.id == first.nodeId) {
        final position = first.nodePosition;
        firstNodeStart = offset;
        firstText = node is TextNode ? node.text.toPlainText() : '';
        if (position is TextNodePosition) {
          firstInParagraph = position.offset.clamp(0, length);
        }
        if (sameNode) {
          final other = second.nodePosition;
          secondNodeStart = offset;
          secondText = firstText;
          if (other is TextNodePosition) {
            secondInParagraph = other.offset.clamp(0, length);
          }
          break;
        }
      } else if (secondNodeStart == null && node.id == second.nodeId) {
        final position = second.nodePosition;
        secondNodeStart = offset;
        secondText = node is TextNode ? node.text.toPlainText() : '';
        if (position is TextNodePosition) {
          secondInParagraph = position.offset.clamp(0, length);
        }
      }
      if (firstNodeStart != null && secondNodeStart != null) break;
      offset += length + 1;
    }
    if (firstNodeStart == null || secondNodeStart == null) {
      return (null, null);
    }
    final firstIsEarlier =
        firstNodeStart < secondNodeStart ||
        (firstNodeStart == secondNodeStart &&
            firstInParagraph <= secondInParagraph);
    return (
      firstNodeStart +
          nexSnapGrapheme(
            firstText!,
            firstInParagraph,
            upstream: !range ? _isUpstream(first) : firstIsEarlier,
          ),
      secondNodeStart +
          nexSnapGrapheme(
            secondText!,
            secondInParagraph,
            upstream: !range ? _isUpstream(second) : !firstIsEarlier,
          ),
    );
  }

  /// Mirrors external composition without replacing the view or its history.
  void _applyComposition(TextRange composing) {
    final previous = _rebuilding;
    _rebuilding = true;
    try {
      _composer.setComposingRegion(
        composing.isValid &&
                !composing.isCollapsed &&
                composing.end <= _knownText.length
            ? DocumentRange(
                start: _positionAt(
                  composing.start,
                  affinity: TextAffinity.upstream,
                ),
                end: _positionAt(composing.end),
              )
            : null,
      );
    } finally {
      _rebuilding = previous;
    }
  }

  TextRange _absoluteComposing() {
    final range = _composer.composingRegion.value;
    if (range == null) return TextRange.empty;
    final (start, end) = _offsetsOf(
      range.start,
      range.end,
      range: !range.isCollapsed,
    );
    return start == null || end == null
        ? TextRange.empty
        : TextRange(start: math.min(start, end), end: math.max(start, end));
  }

  /// Repairs malformed UTF-16 and maps selections through line-ending changes.
  ///
  /// A note can arrive from a Windows clipboard, a `.docx` reader or an old
  /// draft with Unicode line separators. The document model has one node per
  /// paragraph and joins nodes with `\n`. Normalizing here keeps controller
  /// offsets and paragraph boundaries in agreement from the first frame.
  TextEditingValue _normalizeEditorValue(TextEditingValue value) {
    final text = _wellFormedText(value.text);
    if (!_foreignLineBreak.hasMatch(text)) {
      return text == value.text ? value : value.copyWith(text: text);
    }

    final buffer = StringBuffer();
    // One entry per old code unit, plus one for the end. Every code unit of
    // a multi-unit sequence (a CRLF pair) maps to the same new line break, at
    // the positions a caret can occupy on either side of it.
    final oldToNew = <int>[];
    final breaks = nexLineBreaks.allMatches(text).toList();
    var next = 0;
    var i = 0;
    while (i < text.length) {
      final match = next < breaks.length ? breaks[next] : null;
      if (match != null && match.start == i) {
        oldToNew.add(buffer.length);
        buffer.write('\n');
        for (var extra = match.end - match.start - 1; extra > 0; extra--) {
          oldToNew.add(buffer.length);
        }
        i = match.end;
        next++;
        continue;
      }
      oldToNew.add(buffer.length);
      buffer.writeCharCode(text.codeUnitAt(i));
      i += 1;
    }
    oldToNew.add(buffer.length);

    int map(int offset) => oldToNew[offset.clamp(0, oldToNew.length - 1)];
    final selection = value.selection;
    final normalizedSelection = !selection.isValid
        ? selection
        : TextSelection(
            baseOffset: map(selection.baseOffset),
            extentOffset: map(selection.extentOffset),
            affinity: selection.affinity,
            isDirectional: selection.isDirectional,
          );
    final composing = value.composing;
    return TextEditingValue(
      text: buffer.toString(),
      selection: normalizedSelection,
      composing: value.isComposingRangeValid
          ? TextRange(start: map(composing.start), end: map(composing.end))
          : TextRange.empty,
    );
  }
}

// Controller changes can move the selection outside the undo log. Keep the
// range at request time so replay acts on the same text after an undo/redo.
/// `DeleteSelectionCommand` with the selection snapped first.
///
/// The default command deletes whatever range the composer holds. An expanded
/// range that starts or ends inside a grapheme cluster would cut it, so this
/// command moves both ends out to the cluster boundary and then runs the
/// default deletion.
class _NexDeleteSelectionCommand extends EditCommand {
  const _NexDeleteSelectionCommand(this.originalSelection, this.affinity);

  final DocumentSelection? originalSelection;

  final TextAffinity affinity;

  @override
  HistoryBehavior get historyBehavior => HistoryBehavior.undoable;

  @override
  String describe() => 'Delete selection (grapheme-safe)';

  @override
  void execute(EditContext context, CommandExecutor executor) {
    final selection = originalSelection;
    if (selection == null) return;
    final snapped = _snapDocumentSelection(context.document, selection);
    if (snapped != context.composer.selection) {
      executor.executeCommand(
        ChangeSelectionCommand(
          snapped,
          SelectionChangeType.expandSelection,
          SelectionReason.contentChange,
        ),
      );
    }
    DeleteSelectionCommand(affinity: affinity).execute(context, executor);
  }
}

/// Ask the editor to replace the current selection with [replacement].
class _NexReplaceSelectionRequest implements EditRequest {
  const _NexReplaceSelectionRequest(this.replacement);

  final String replacement;
}

/// Deletes the current selection and inserts [replacement] at the caret.
///
/// One command, so a replacement that crosses a paragraph boundary is a single
/// transaction: the controller and the app's `onChanged` see the final text,
/// not the text with the old span removed and the new one not yet inserted.
class _NexReplaceSelectionCommand extends EditCommand {
  const _NexReplaceSelectionCommand(this.originalSelection, this.replacement);

  final DocumentSelection? originalSelection;

  final String replacement;

  @override
  HistoryBehavior get historyBehavior => HistoryBehavior.undoable;

  @override
  String describe() => 'Replace selection (grapheme-safe)';

  @override
  void execute(EditContext context, CommandExecutor executor) {
    final selection = originalSelection;
    if (selection == null) return;
    final composer = context.composer;
    if (selection != composer.selection) {
      executor.executeCommand(
        ChangeSelectionCommand(
          selection,
          SelectionChangeType.placeCaret,
          SelectionReason.contentChange,
        ),
      );
    }
    // A replacement is a new edit, not the next step of the composition the
    // person was in the middle of. Leaving the old composing region behind
    // kept the IME replacing text that was no longer there.
    if (composer.composingRegion.value != null) {
      executor.executeCommand(ChangeComposingRegionCommand(null));
    }
    if (!selection.isCollapsed) {
      DeleteSelectionCommand(affinity: TextAffinity.upstream)
          .execute(context, executor);
    }
    if (replacement.isEmpty) return;
    final caret = composer.selection?.extent;
    if (caret == null || caret.nodePosition is! TextNodePosition) return;
    executor.executeCommand(
      InsertTextCommand(
        documentPosition: caret,
        textToInsert: _wellFormedText(replacement),
        attributions: const {},
      ),
    );
  }
}

/// Backspace that removes the whole grapheme cluster at the caret.
class _NexDeleteUpstreamCharacterCommand extends EditCommand {
  const _NexDeleteUpstreamCharacterCommand(this.originalSelection);

  final DocumentSelection? originalSelection;

  @override
  HistoryBehavior get historyBehavior => HistoryBehavior.undoable;

  @override
  String describe() => 'Delete upstream grapheme cluster';

  @override
  void execute(EditContext context, CommandExecutor executor) {
    final selection = originalSelection;
    if (selection == null || !selection.isCollapsed) return;
    final node = context.document.getNodeById(selection.extent.nodeId);
    if (node is! TextNode) return;
    final text = node.text.toPlainText();
    final offset = (selection.extent.nodePosition as TextNodePosition).offset;
    if (offset <= 0 || offset > text.length) return;

    // At a boundary this is the cluster before the caret; inside a cluster it
    // is that cluster's start, and `end` is its end — never the caret offset.
    final start = nexPreviousGraphemeStart(text, offset);
    final end = nexNextGraphemeEnd(text, start);
    executor
      ..executeCommand(
        DeleteContentCommand(documentRange: node.selectionBetween(start, end)),
      )
      ..executeCommand(
        ChangeSelectionCommand(
          node.selectionAt(start),
          SelectionChangeType.deleteContent,
          SelectionReason.userInteraction,
        ),
      )
      ..executeCommand(ChangeComposingRegionCommand(null));
  }
}

/// Delete that removes the whole grapheme cluster after the caret.
class _NexDeleteDownstreamCharacterCommand extends EditCommand {
  const _NexDeleteDownstreamCharacterCommand(this.originalSelection);

  final DocumentSelection? originalSelection;

  @override
  HistoryBehavior get historyBehavior => HistoryBehavior.undoable;

  @override
  String describe() => 'Delete downstream grapheme cluster';

  @override
  void execute(EditContext context, CommandExecutor executor) {
    final selection = originalSelection;
    if (selection == null || !selection.isCollapsed) return;
    final node = context.document.getNodeById(selection.extent.nodeId);
    if (node is! TextNode) return;
    final text = node.text.toPlainText();
    final offset = (selection.extent.nodePosition as TextNodePosition).offset;
    if (offset < 0 || offset >= text.length) return;

    final end = nexNextGraphemeEnd(text, offset);
    final start = nexPreviousGraphemeStart(text, end);
    executor
      ..executeCommand(
        DeleteContentCommand(documentRange: node.selectionBetween(start, end)),
      )
      ..executeCommand(
        ChangeSelectionCommand(
          node.selectionAt(start),
          SelectionChangeType.deleteContent,
          SelectionReason.userInteraction,
        ),
      )
      // The content before the caret changed and the caret may have moved
      // onto the deleted cluster's start, so a composing region from before
      // the deletion can now point past the text. Clear it, exactly as the
      // upstream twin does after its deletion.
      ..executeCommand(ChangeComposingRegionCommand(null));
  }
}

DocumentSelection _snapDocumentSelection(
  Document document,
  DocumentSelection selection,
) {
  if (selection.isCollapsed) {
    return DocumentSelection.collapsed(
      position: _snapDocumentPosition(
        document,
        selection.extent,
        upstream: _isUpstream(selection.extent),
      ),
    );
  }
  // An expanded selection is a range. Snap its first edge upstream and its
  // last edge downstream so the whole cluster at either end is included,
  // then restore the original base/extent direction.
  final normalized = selection.normalize(document);
  final start = _snapDocumentPosition(
    document,
    normalized.start,
    upstream: true,
  );
  final end = _snapDocumentPosition(document, normalized.end, upstream: false);
  final baseIsStart = selection.base == normalized.start;
  return DocumentSelection(
    base: baseIsStart ? start : end,
    extent: baseIsStart ? end : start,
  );
}

DocumentRange _snapDocumentRange(Document document, DocumentRange range) {
  final snapped = _snapDocumentSelection(
    document,
    DocumentSelection(base: range.start, extent: range.end),
  );
  return DocumentRange(start: snapped.base, end: snapped.extent);
}

DocumentPosition _snapDocumentPosition(
  Document document,
  DocumentPosition position, {
  required bool upstream,
}) {
  final nodePosition = position.nodePosition;
  if (nodePosition is! TextNodePosition) return position;
  final node = document.getNodeById(position.nodeId);
  if (node is! TextNode) return position;
  final text = node.text.toPlainText();
  final offset = nexSnapGrapheme(
    text,
    nodePosition.offset.clamp(0, text.length),
    upstream: upstream,
  );
  if (offset == nodePosition.offset) return position;
  return DocumentPosition(
    nodeId: position.nodeId,
    nodePosition: TextNodePosition(
      offset: offset,
      affinity: nodePosition.affinity,
    ),
  );
}

bool _isUpstream(DocumentPosition position) =>
    position.nodePosition is TextNodePosition &&
    (position.nodePosition as TextNodePosition).affinity ==
        TextAffinity.upstream;
