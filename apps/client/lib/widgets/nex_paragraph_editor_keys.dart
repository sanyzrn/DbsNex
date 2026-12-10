part of 'nex_paragraph_editor.dart';

/// The keys a desktop keyboard sends, answered in the order a person
/// expects them: the IME's action button, then the shortcuts — clipboard,
/// formatting, history — then the arrows, with and without a word modifier.
///
/// Super Editor's own defaults run after these for everything they do not
/// answer. What lives here is what Nex does differently from the defaults:
/// the physical-key mapping a Persian layout needs (see [_shortcutKey]), the
/// history it was missing, and arrows that move where the eye moves.
extension _NexParagraphKeys on NexParagraphEditorState {
  void _submit(TextInputAction action) {
    if (action != widget.textInputAction || action == TextInputAction.newline) {
      return;
    }
    if (action == TextInputAction.done ||
        action == TextInputAction.send ||
        action == TextInputAction.go ||
        action == TextInputAction.search) {
      _focus.unfocus();
    } else if (action == TextInputAction.next) {
      _focus.nextFocus();
    } else if (action == TextInputAction.previous) {
      _focus.previousFocus();
    }
    widget.onSubmitted?.call(widget.controller.text);
  }

  static bool _isSubmitAction(TextInputAction action) => switch (action) {
    TextInputAction.done ||
    TextInputAction.send ||
    TextInputAction.go ||
    TextInputAction.search ||
    TextInputAction.next ||
    TextInputAction.previous => true,
    _ => false,
  };

  ExecutionInstruction _handleEnter({
    required SuperEditorContext editContext,
    required KeyEvent keyEvent,
  }) {
    final key = keyEvent.logicalKey;
    final keyboard = HardwareKeyboard.instance;
    if (keyEvent is KeyDownEvent &&
        (key == LogicalKeyboardKey.enter ||
            key == LogicalKeyboardKey.numpadEnter) &&
        !keyboard.isShiftPressed &&
        !keyboard.isControlPressed &&
        !keyboard.isAltPressed &&
        !keyboard.isMetaPressed &&
        _isSubmitAction(widget.textInputAction)) {
      _submit(widget.textInputAction);
      return ExecutionInstruction.haltExecution;
    }
    return ExecutionInstruction.continueExecution;
  }

  ExecutionInstruction _handleFormatShortcut({
    required SuperEditorContext editContext,
    required KeyEvent keyEvent,
  }) {
    if (!widget.formatting || widget.readOnly || !widget.enabled) {
      return ExecutionInstruction.continueExecution;
    }
    if (keyEvent is! KeyDownEvent) {
      return ExecutionInstruction.continueExecution;
    }
    final keyboard = HardwareKeyboard.instance;
    final modifier = keyboard.isControlPressed || keyboard.isMetaPressed;
    if (!modifier || keyboard.isAltPressed || keyboard.isShiftPressed) {
      return ExecutionInstruction.continueExecution;
    }
    final key = _shortcutKey(keyEvent);
    if (key == LogicalKeyboardKey.keyB) {
      unawaited(_format(NexFormatCommand.bold));
      return ExecutionInstruction.haltExecution;
    }
    if (key == LogicalKeyboardKey.keyI) {
      unawaited(_format(NexFormatCommand.italic));
      return ExecutionInstruction.haltExecution;
    }
    return ExecutionInstruction.continueExecution;
  }

  ExecutionInstruction _handleClipboardShortcut({
    required SuperEditorContext editContext,
    required KeyEvent keyEvent,
  }) {
    final keyboard = HardwareKeyboard.instance;
    if (keyEvent is! KeyDownEvent ||
        !(keyboard.isControlPressed || keyboard.isMetaPressed) ||
        keyboard.isShiftPressed ||
        keyboard.isAltPressed) {
      return ExecutionInstruction.continueExecution;
    }
    switch (_shortcutKey(keyEvent)) {
      case LogicalKeyboardKey.keyX:
        if (!widget.readOnly && widget.enabled) {
          unawaited(_copySelection(cut: true));
        }
      case LogicalKeyboardKey.keyC:
        unawaited(_copySelection(cut: false));
      case LogicalKeyboardKey.keyV:
        if (!widget.readOnly && widget.enabled) {
          unawaited(_pasteClipboard());
        }
      default:
        return ExecutionInstruction.continueExecution;
    }
    _hideToolbars();
    return ExecutionInstruction.haltExecution;
  }

  /// Undo and redo from the keyboard, on every layout.
  ///
  /// Super Editor's own handlers look for the *logical* `Z` key, which a
  /// Persian layout never sends: the key in the Z position types «ظ». So on
  /// the one keyboard this app is written for first, Ctrl+Z did nothing. The
  /// physical key answers instead, the same way Cut, Copy and Paste already
  /// do — see [_shortcutKey]. Ctrl+Y is Windows's own redo and is not in
  /// Super Editor's list at all; it is here, and not on Apple, where that
  /// combination is not a convention.
  ExecutionInstruction _handleHistoryShortcut({
    required SuperEditorContext editContext,
    required KeyEvent keyEvent,
  }) {
    const pass = ExecutionInstruction.continueExecution;
    if (keyEvent is! KeyDownEvent && keyEvent is! KeyRepeatEvent) return pass;
    if (widget.readOnly || !widget.enabled) return pass;
    final keyboard = HardwareKeyboard.instance;
    if (keyboard.isAltPressed) return pass;
    if (!keyboard.isControlPressed && !keyboard.isMetaPressed) return pass;
    final key = _shortcutKey(keyEvent);
    if (key == LogicalKeyboardKey.keyZ) {
      if (keyboard.isShiftPressed) {
        redo();
      } else {
        undo();
      }
      return ExecutionInstruction.haltExecution;
    }
    if (key == LogicalKeyboardKey.keyY &&
        !keyboard.isShiftPressed &&
        !_isApplePlatform) {
      redo();
      return ExecutionInstruction.haltExecution;
    }
    return pass;
  }

  /// Cmd+Y is not a redo anywhere Apple makes; Ctrl+Y is everywhere else.
  static bool get _isApplePlatform =>
      foundation.defaultTargetPlatform == foundation.TargetPlatform.macOS ||
      foundation.defaultTargetPlatform == foundation.TargetPlatform.iOS;

  ExecutionInstruction _handleSelectAllShortcut({
    required SuperEditorContext editContext,
    required KeyEvent keyEvent,
  }) {
    final keyboard = HardwareKeyboard.instance;
    if (keyEvent is! KeyDownEvent ||
        !(keyboard.isControlPressed || keyboard.isMetaPressed) ||
        keyboard.isAltPressed ||
        keyboard.isShiftPressed ||
        _shortcutKey(keyEvent) != LogicalKeyboardKey.keyA) {
      return ExecutionInstruction.continueExecution;
    }
    _selectAll();
    return ExecutionInstruction.haltExecution;
  }

  static final _nonLatinLetter = RegExp(
    r'^(?!\p{Script=Latin})\p{L}$',
    unicode: true,
  );

  /// On layouts such as Persian the letter sent for a shortcut can be
  /// non-Latin. Keep the logical key on Latin layouts, including Dvorak.
  static LogicalKeyboardKey _shortcutKey(KeyEvent event) {
    final key = event.logicalKey;
    if (!_nonLatinLetter.hasMatch(key.keyLabel)) return key;
    return switch (event.physicalKey) {
      PhysicalKeyboardKey.keyB => LogicalKeyboardKey.keyB,
      PhysicalKeyboardKey.keyI => LogicalKeyboardKey.keyI,
      PhysicalKeyboardKey.keyX => LogicalKeyboardKey.keyX,
      PhysicalKeyboardKey.keyC => LogicalKeyboardKey.keyC,
      PhysicalKeyboardKey.keyV => LogicalKeyboardKey.keyV,
      PhysicalKeyboardKey.keyZ => LogicalKeyboardKey.keyZ,
      PhysicalKeyboardKey.keyY => LogicalKeyboardKey.keyY,
      PhysicalKeyboardKey.keyA => LogicalKeyboardKey.keyA,
      _ => key,
    };
  }

  ExecutionInstruction _handleHorizontalArrow({
    required SuperEditorContext editContext,
    required KeyEvent keyEvent,
  }) {
    const pass = ExecutionInstruction.continueExecution;
    final key = keyEvent.logicalKey;
    final keyboard = HardwareKeyboard.instance;
    if ((keyEvent is! KeyDownEvent && keyEvent is! KeyRepeatEvent) ||
        (key != LogicalKeyboardKey.arrowLeft &&
            key != LogicalKeyboardKey.arrowRight)) {
      return pass;
    }
    // Ctrl+Arrow is a word on Windows and Linux, Alt+Arrow on Apple; Cmd on
    // Apple is a line and is left to the framework, as every other
    // combination is.
    final wordModifier = _isApplePlatform
        ? keyboard.isAltPressed &&
              !keyboard.isMetaPressed &&
              !keyboard.isControlPressed
        : keyboard.isControlPressed &&
              !keyboard.isAltPressed &&
              !keyboard.isMetaPressed;
    if (!wordModifier &&
        (keyboard.isControlPressed ||
            keyboard.isAltPressed ||
            keyboard.isMetaPressed)) {
      return pass;
    }
    final selection = _composer.selection;
    if (selection == null) {
      return pass;
    }
    final extent = selection.extent;
    final position = extent.nodePosition;
    final component = editContext.documentLayout.getComponentByNodeId(
      extent.nodeId,
    );
    final node = _document.getNodeById(extent.nodeId);
    if (position is! TextNodePosition ||
        component == null ||
        node is! TextNode) {
      return pass;
    }

    Rect rectForCaret(TextPosition caret) =>
        component.getRectForPosition(TextNodePosition.fromTextPosition(caret));

    final forward = key == LogicalKeyboardKey.arrowRight;
    final expand = keyboard.isShiftPressed;

    // A word move from a caret. Over a selection without Shift it is the
    // collapse the plain arrow does, so that falls through to the rules
    // below.
    if (wordModifier && (expand || selection.isCollapsed)) {
      return _handleWordArrow(
        editContext,
        component: component,
        node: node,
        caret: TextNodePosition.fromTextPosition(position),
        forward: forward,
        expand: expand,
      );
    }

    // Use the first selected paragraph's reading order for both drag directions.
    if (!expand &&
        !selection.isCollapsed &&
        selection.base.nodeId != extent.nodeId) {
      final normalized = selection.normalize(_document);
      final first = _document.getNodeById(normalized.start.nodeId) ?? node;
      final downstream =
          forward ==
          (_resolver.directionOf(_document, first) == TextDirection.ltr);
      final targetPos = downstream ? normalized.end : normalized.start;
      _editor.execute([
        ChangeSelectionRequest(
          DocumentSelection.collapsed(position: targetPos),
          SelectionChangeType.collapseSelection,
          SelectionReason.userInteraction,
        ),
        const ClearComposingRegionRequest(),
      ]);
      return ExecutionInstruction.haltExecution;
    }

    TextPosition? target;
    if (selection.isCollapsed || expand) {
      target = nexVisualCaretInLayout(
        position,
        forward: forward,
        rectForCaret: rectForCaret,
        positionAt: (offset) {
          final hit = component.getPositionAtOffset(offset);
          return hit is TextNodePosition ? hit : null;
        },
      );
    } else if (selection.base.nodeId == extent.nodeId &&
        selection.base.nodePosition is TextNodePosition) {
      final base = selection.base.nodePosition as TextNodePosition;
      target = nexVisualSelectionInLayout(
        TextSelection(baseOffset: base.offset, extentOffset: position.offset),
        forward: forward,
        rectForCaret: rectForCaret,
      );
    }

    if (target == null) {
      // At a line edge, continue in reading order. Consume the arrow even
      // at a document boundary, where the stock handler can reverse an RTL move.
      final downstream =
          forward ==
          (_resolver.directionOf(_document, node) == TextDirection.ltr);
      if (downstream) {
        editContext.commonOps.moveCaretDownstream(expand: expand);
      } else {
        editContext.commonOps.moveCaretUpstream(expand: expand);
      }
      if (_composer.composingRegion.value != null) {
        _editor.execute([const ClearComposingRegionRequest()]);
      }
      return ExecutionInstruction.haltExecution;
    }

    final destination = DocumentPosition(
      nodeId: extent.nodeId,
      nodePosition: TextNodePosition.fromTextPosition(target),
    );
    _editor.execute([
      ChangeSelectionRequest(
        expand
            ? selection.expandTo(destination)
            : DocumentSelection.collapsed(position: destination),
        expand ? SelectionChangeType.pushExtent : SelectionChangeType.pushCaret,
        SelectionReason.userInteraction,
      ),
      const ClearComposingRegionRequest(),
    ]);
    return ExecutionInstruction.haltExecution;
  }

  /// One word to the visual right (or left) of [caret], in [node].
  ///
  /// The platform's own rule — skip the separators, then the word — is run
  /// first, in the paragraph's reading order, and kept when its answer lies
  /// on screen the way the arrow points. That is one stop per word, where
  /// every platform puts it. A run that reads the other way inside the
  /// paragraph (an English word in a Persian sentence) sends that answer to
  /// the wrong side of the screen; then the nearest word boundary on screen
  /// is taken instead, from the laid-out text. At the visual edge of the
  /// line the move crosses it in reading order, as the plain arrow does.
  ExecutionInstruction _handleWordArrow(
    SuperEditorContext editContext, {
    required DocumentComponent component,
    required TextNode node,
    required TextPosition caret,
    required bool forward,
    required bool expand,
  }) {
    final text = node.text.toPlainText();
    final origin = component.getRectForPosition(
      TextNodePosition.fromTextPosition(caret),
    );
    if (!origin.isFinite || origin.height <= 0) {
      return ExecutionInstruction.continueExecution;
    }
    // Only the target's own caret counts, not the second position a bidi
    // boundary gives it: at the start of an English run inside Persian, the
    // upstream caret is drawn a whole word away, on the run's other side.
    TextPosition? visuallyTowards(int offset) {
      final rect = component.getRectForPosition(
        TextNodePosition(offset: offset),
      );
      if (!rect.isFinite || rect.height <= 0) return null;
      if ((origin.center.dy - rect.center.dy).abs() >
          math.max(origin.height, rect.height) / 2 + 1) {
        return null;
      }
      final towards = forward
          ? rect.left > origin.left + 0.5
          : rect.left < origin.left - 0.5;
      return towards ? TextPosition(offset: offset) : null;
    }

    TextPosition? target;
    final leftToRight =
        _resolver.directionOf(_document, node) == TextDirection.ltr;
    final ruled = forward == leftToRight
        ? text.moveOffsetDownstreamByWord(caret.offset)
        : text.moveOffsetUpstreamByWord(caret.offset);
    if (ruled != null && ruled != caret.offset) target = visuallyTowards(ruled);

    if (target == null && component is TextComposable) {
      final composable = component as TextComposable;
      target = nexVisualWordInLayout(
        caret,
        forward: forward,
        textLength: text.length,
        wordRangeAt: (offset) {
          final range = composable.getWordSelectionAt(
            TextNodePosition(offset: offset),
          );
          return TextRange(start: range.baseOffset, end: range.extentOffset);
        },
        rectForCaret: (position) => component.getRectForPosition(
          TextNodePosition.fromTextPosition(position),
        ),
      );
    }

    if (target != null) {
      final destination = DocumentPosition(
        nodeId: node.id,
        nodePosition: TextNodePosition.fromTextPosition(target),
      );
      final selection = _composer.selection!;
      _editor.execute([
        ChangeSelectionRequest(
          expand
              ? selection.expandTo(destination)
              : DocumentSelection.collapsed(position: destination),
          expand
              ? SelectionChangeType.pushExtent
              : SelectionChangeType.pushCaret,
          SelectionReason.userInteraction,
        ),
        const ClearComposingRegionRequest(),
      ]);
      return ExecutionInstruction.haltExecution;
    }

    // The visual edge of the line: cross it in reading order, as a plain
    // arrow does, and consume the key even at the document's boundary.
    if (forward == leftToRight) {
      editContext.commonOps.moveCaretDownstream(
        expand: expand,
        movementModifier: MovementModifier.word,
      );
    } else {
      editContext.commonOps.moveCaretUpstream(
        expand: expand,
        movementModifier: MovementModifier.word,
      );
    }
    if (_composer.composingRegion.value != null) {
      _editor.execute([const ClearComposingRegionRequest()]);
    }
    return ExecutionInstruction.haltExecution;
  }
}
