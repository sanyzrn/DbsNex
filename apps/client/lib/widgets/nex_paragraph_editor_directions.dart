part of 'nex_paragraph_editor.dart';

extension _NexParagraphEditorDirections on NexParagraphEditorState {
  /// Recomputes strong direction only for touched nodes; when neither document
  /// structure nor any node's own strong direction changed, skips rebuilding
  /// the map completely (O(1) on ordinary typing inside long notes).
  void _refreshDirections({
    required Set<String> touchedNodes,
    required bool structureChanged,
  }) {
    if (!structureChanged && _resolver.directions.isNotEmpty) {
      var ownChanged = false;
      for (final id in touchedNodes) {
        final node = _document.getNodeById(id);
        if (node == null) {
          ownChanged = true;
          break;
        }
        final cached = _ownDirections[id];
        final plain = node is TextNode ? node.text.toPlainText() : '';
        if (cached != null &&
            node is TextNode &&
            identical(plain, cached.text)) {
          continue;
        }
        final own = _NexDirectionResolver._strongDirection(node);
        _ownDirections[id] = (text: plain, own: own);
        if (cached == null || cached.own != own) ownChanged = true;
      }
      if (!ownChanged) return;
    }
    _resolver.directions = _resolveDirections();
  }

  /// One pass over the paragraphs: each direction is its own, else the nearest
  /// before, else the nearest after, else the surface's.
  ///
  /// Computed once per text change and read by every paragraph while it lays
  /// out, so a selection drag — which relayouts the components — does not walk
  /// the document again.
  Map<String, TextDirection> _resolveDirections() {
    final result = <String, TextDirection>{};
    final leadingNeutralNodes = <String>[];
    TextDirection? previous;
    TextDirection? first;
    for (final node in _document) {
      final cached = _ownDirections[node.id];
      final TextDirection? own;
      if (node is TextNode) {
        final plain = node.text.toPlainText();
        if (cached != null && identical(plain, cached.text)) {
          own = cached.own;
        } else {
          own = _NexDirectionResolver._strongDirection(node);
          _ownDirections[node.id] = (text: plain, own: own);
        }
      } else {
        own = null;
      }
      previous = own ?? previous;
      final direction = previous;
      if (direction == null) {
        leadingNeutralNodes.add(node.id);
      } else {
        first ??= direction;
        result[node.id] = direction;
      }
    }
    final leadingDirection = first ?? _resolver.fallback;
    for (final id in leadingNeutralNodes) {
      result[id] = leadingDirection;
    }
    _resolver.hasStrongDirection = first != null;
    return result;
  }

  void _writeController(String text) {
    final selection =
        _absoluteSelection() ?? TextSelection.collapsed(offset: text.length);
    // A stale composer selection can outlive the text it pointed at by one
    // edit (a multi-node deletion, an undo that removes a paragraph). Never
    // publish an out-of-range selection to the controller: `EditableText`
    // and the app's own offsets trust this value to be inside the text.
    final base = selection.baseOffset.clamp(0, text.length);
    final extent = selection.extentOffset.clamp(0, text.length);
    final composing = _absoluteComposing();
    _syncController(
      TextEditingValue(
        text: text,
        selection: TextSelection(
          baseOffset: base,
          extentOffset: extent,
          affinity: selection.affinity,
        ),
        composing: composing.end <= text.length ? composing : TextRange.empty,
      ),
    );
  }

  void _syncController(TextEditingValue value) {
    final controller = widget.controller;
    // The remaining listeners in this transaction still see the old document.
    // Let the caller's rewrite reach the editor before publishing again.
    if (identical(_controllerToReconcile, controller)) return;
    final wasWriting = _writingController;
    _writingController = true;
    try {
      controller.value = value;
    } finally {
      _writingController = wasWriting;
    }
    // A caller may normalize/rewrite the value synchronously in its listener.
    // Our echo guard must not swallow that external edit. Reconcile after the
    // engine finishes notifying the transaction, so it cannot write stale text
    // over the caller's next edit or dispose a view while it is notifying.
    if (controller.value != value &&
        controller.value != _controllerValueBeingReconciled) {
      _controllerToReconcile = controller;
      scheduleMicrotask(() {
        if (!identical(_controllerToReconcile, controller)) return;
        _controllerToReconcile = null;
        if (mounted && identical(widget.controller, controller)) {
          _controllerValueBeingReconciled = controller.value;
          try {
            _rebuildFromController();
          } finally {
            _controllerValueBeingReconciled = null;
          }
        }
      });
    }
  }

  TextSelection? _absoluteSelection() {
    final selection = _composer.selection;
    if (selection == null) return null;
    final (start, end) = _offsetsOf(
      selection.base,
      selection.extent,
      range: !selection.isCollapsed,
    );
    if (start == null || end == null) return null;
    final extent = selection.extent.nodePosition;
    return TextSelection(
      baseOffset: start,
      extentOffset: end,
      affinity: extent is TextNodePosition
          ? extent.affinity
          : TextAffinity.downstream,
    );
  }
}
