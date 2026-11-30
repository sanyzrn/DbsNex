part of 'nex_paragraph_editor.dart';

class _FieldHeightCache {
  const _FieldHeightCache({
    required this.text,
    required this.maxWidth,
    required this.style,
    required this.textScaler,
    required this.locale,
    required this.fallback,
    required this.minLines,
    required this.maxLines,
    required this.maxHeightConstraint,
    required this.height,
  });

  final String text;
  final double maxWidth;
  final TextStyle style;
  final TextScaler textScaler;
  final Locale? locale;
  final TextDirection fallback;
  final int minLines;
  final int? maxLines;
  final double maxHeightConstraint;
  final double height;

  bool matches({
    required String text,
    required double maxWidth,
    required TextStyle style,
    required TextScaler textScaler,
    required Locale? locale,
    required TextDirection fallback,
    required int minLines,
    required int? maxLines,
    required double maxHeightConstraint,
  }) =>
      identical(this.text, text) &&
      this.maxWidth == maxWidth &&
      this.style == style &&
      this.textScaler == textScaler &&
      this.locale == locale &&
      this.fallback == fallback &&
      this.minLines == minLines &&
      this.maxLines == maxLines &&
      this.maxHeightConstraint == maxHeightConstraint;
}

/// Suppresses Super Editor's post-layout jump while Nex owns the reveal.
/// Handle drags and pointer scrolling use the view's normal scroll behavior.
class _NexCaretScrollController extends ScrollController {
  _NexCaretScrollController({required this.deferAutoScroll});

  final bool Function() deferAutoScroll;

  @override
  ScrollPosition createScrollPosition(
    ScrollPhysics physics,
    ScrollContext context,
    ScrollPosition? oldPosition,
  ) => _NexCaretScrollPosition(
    physics: physics,
    context: context,
    initialPixels: initialScrollOffset,
    keepScrollOffset: keepScrollOffset,
    oldPosition: oldPosition,
    deferAutoScroll: deferAutoScroll,
  );
}

class _NexCaretScrollPosition extends ScrollPositionWithSingleContext {
  _NexCaretScrollPosition({
    required super.physics,
    required super.context,
    required super.initialPixels,
    required super.keepScrollOffset,
    required super.oldPosition,
    required this.deferAutoScroll,
  });

  final bool Function() deferAutoScroll;

  @override
  void jumpTo(double value) {
    if (!deferAutoScroll()) super.jumpTo(value);
  }

  @override
  Future<void> animateTo(
    double to, {
    required Duration duration,
    required Curve curve,
  }) async {
    if (!deferAutoScroll()) {
      await super.animateTo(to, duration: duration, curve: curve);
    }
  }
}

extension _NexParagraphEditorView on _NexParagraphEditorState {
  void _queueCaretReveal() {
    if (!_focus.hasFocus || widget.readOnly || !widget.enabled) return;
    _caretRevealPending = true;
    if (_caretRevealQueued) return;
    _caretRevealQueued = true;
    final binding = WidgetsBinding.instance;
    binding.addPostFrameCallback((_) {
      // Super Editor uses post-frame callbacks to reveal selections with
      // touch-handle clearance. Keep those jumps off this viewport while
      // laying out the edit, then reveal once before the next frame paints.
      scheduleMicrotask(() {
        _caretRevealQueued = false;
        if (!mounted || !_caretRevealPending) return;
        _caretRevealPending = false;
        _revealCaret();
      });
    });
    binding.ensureVisualUpdate();
  }

  void _cancelCaretReveal() => _caretRevealPending = false;

  void _revealCaret() {
    if (!_focus.hasFocus ||
        widget.readOnly ||
        !widget.enabled ||
        !_scroll.hasClients) {
      return;
    }
    final position = _scroll.position;
    if (!position.hasContentDimensions ||
        !position.hasViewportDimension ||
        position.maxScrollExtent <= position.minScrollExtent) {
      return;
    }
    final layout = _handleLayout;
    final extent = _composer.selection?.extent;
    final viewport = position.context.storageContext.findRenderObject();
    if (layout == null ||
        extent == null ||
        viewport is! RenderBox ||
        !viewport.attached ||
        !viewport.hasSize) {
      return;
    }
    final caret = layout.getRectForPosition(extent);
    if (caret == null || !caret.isFinite || caret.height <= 0) return;

    final top = viewport
        .globalToLocal(layout.getGlobalOffsetFromDocumentOffset(caret.topLeft))
        .dy;
    final bottom = viewport
        .globalToLocal(
          layout.getGlobalOffsetFromDocumentOffset(caret.bottomRight),
        )
        .dy;
    if (!top.isFinite || !bottom.isFinite) return;
    final height = position.viewportDimension;
    final margin = math.min(
      NexSpacing.sm,
      math.max(0.0, (height - bottom + top) / 2),
    );
    final double delta;
    if (top < margin) {
      delta = top - margin;
    } else if (bottom > height - margin) {
      delta = bottom - height + margin;
    } else {
      return;
    }
    final target = (position.pixels + delta).clamp(
      position.minScrollExtent,
      position.maxScrollExtent,
    );
    if ((target - position.pixels).abs() > 0.5) position.jumpTo(target);
  }

  /// Runs the existing keyboard actions in order and reveals a moved caret.
  /// A boundary arrow that moves nothing leaves no pending scroll work.
  ExecutionInstruction _handleEditorKey({
    required SuperEditorContext editContext,
    required KeyEvent keyEvent,
  }) {
    final isArrow =
        (keyEvent is KeyDownEvent || keyEvent is KeyRepeatEvent) &&
        switch (keyEvent.logicalKey) {
          LogicalKeyboardKey.arrowUp ||
          LogicalKeyboardKey.arrowDown ||
          LogicalKeyboardKey.arrowLeft ||
          LogicalKeyboardKey.arrowRight => true,
          _ => false,
        };
    final before = isArrow ? _composer.selection : null;
    var result = ExecutionInstruction.continueExecution;
    for (final action in _keyboardActions) {
      result = action(editContext: editContext, keyEvent: keyEvent);
      if (result != ExecutionInstruction.continueExecution) break;
    }
    if (isArrow && _composer.selection != before) _queueCaretReveal();
    return result;
  }

  double _fieldHeight(
    BuildContext context,
    BoxConstraints constraints,
    TextStyle style,
  ) {
    final minLines = widget.minLines ?? 1;
    final maxLines = widget.maxLines;
    final textScaler = MediaQuery.textScalerOf(context);
    final locale = Localizations.maybeLocaleOf(context);
    final cached = _heightCache;
    if (cached != null &&
        cached.matches(
          text: _knownText,
          maxWidth: constraints.maxWidth,
          style: style,
          textScaler: textScaler,
          locale: locale,
          fallback: _resolver.fallback,
          minLines: minLines,
          maxLines: maxLines,
          maxHeightConstraint: constraints.maxHeight,
        )) {
      return cached.height;
    }
    final painter = TextPainter(
      textDirection: _resolver.fallback,
      textScaler: textScaler,
      locale: locale,
    );
    try {
      painter.text = TextSpan(text: ' ', style: style);
      final preferredLineHeight = painter.preferredLineHeight;
      final minHeight = minLines * preferredLineHeight;
      final maxHeight = math.max(
        minHeight,
        math.min(
          constraints.maxHeight,
          maxLines == null ? double.infinity : maxLines * preferredLineHeight,
        ),
      );
      var totalHeight = 0.0;
      for (final node in _document) {
        if (node is! TextNode) continue;
        painter
          ..text = TextSpan(text: node.text.toPlainText(), style: style)
          ..textDirection = _resolver.directionOf(_document, node)
          ..layout(maxWidth: constraints.maxWidth);
        totalHeight += math.max(painter.height, preferredLineHeight);
        if (totalHeight >= maxHeight) {
          break;
        }
      }
      final measured = totalHeight.clamp(minHeight, maxHeight);
      _heightCache = _FieldHeightCache(
        text: _knownText,
        maxWidth: constraints.maxWidth,
        style: style,
        textScaler: textScaler,
        locale: locale,
        fallback: _resolver.fallback,
        minLines: minLines,
        maxLines: maxLines,
        maxHeightConstraint: constraints.maxHeight,
        height: measured,
      );
      return measured;
    } finally {
      painter.dispose();
    }
  }

  /// The distance from the top of the editor's box to the first line's
  /// alphabetic baseline.
  ///
  /// The empty paragraph is laid out with the same style and text scale as
  /// the field, so a space measures exactly the line the caret stands on.
  double _firstLineBaseline(BuildContext context, TextStyle style) {
    final first = _document.firstOrNull;
    final direction = first == null
        ? _resolver.fallback
        : _resolver.directionOf(_document, first);
    final scaler = MediaQuery.textScalerOf(context);
    final locale = Localizations.maybeLocaleOf(context);
    if (_baselineStyle == style &&
        _baselineScaler == scaler &&
        _baselineLocale == locale &&
        _baselineDirection == direction &&
        _baselineValue != null) {
      return _baselineValue!;
    }
    final painter = TextPainter(
      text: TextSpan(text: ' ', style: style),
      textDirection: direction,
      textScaler: scaler,
      locale: locale,
    );
    try {
      painter.layout();
      final baseline = painter.computeDistanceToActualBaseline(
        TextBaseline.alphabetic,
      );
      _baselineStyle = style;
      _baselineScaler = scaler;
      _baselineLocale = locale;
      _baselineDirection = direction;
      _baselineValue = baseline;
      return baseline;
    } finally {
      painter.dispose();
    }
  }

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
            key != LogicalKeyboardKey.arrowRight) ||
        keyboard.isControlPressed ||
        keyboard.isAltPressed ||
        keyboard.isMetaPressed) {
      return pass;
    }
    final selection = _composer.selection;
    if (selection == null || _composer.composingRegion.value != null) {
      return pass;
    }
    final extent = selection.extent;
    final position = extent.nodePosition;
    final component = editContext.documentLayout.getComponentByNodeId(
      extent.nodeId,
    );
    final node = _document.getNodeById(extent.nodeId);
    if (position is! TextNodePosition || component == null || node == null) {
      return pass;
    }

    Rect rectForCaret(TextPosition caret) =>
        component.getRectForPosition(TextNodePosition.fromTextPosition(caret));

    final forward = key == LogicalKeyboardKey.arrowRight;
    final expand = keyboard.isShiftPressed;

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
      // At a line edge, continue in this paragraph's reading order.
      final downstream =
          forward ==
          (_resolver.directionOf(_document, node) == TextDirection.ltr);
      final moved = downstream
          ? editContext.commonOps.moveCaretDownstream(expand: expand)
          : editContext.commonOps.moveCaretUpstream(expand: expand);
      return moved ? ExecutionInstruction.haltExecution : pass;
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

  /// Minimal single-rule stylesheet for plain-text paragraphs.
  ///
  /// Avoids `defaultStylesheet`'s ~15 rich-block rules and attribution styler,
  /// cutting per-paragraph style evaluation cost on long notes.
  Stylesheet _stylesheetFor(TextStyle style) {
    if (_lastStyle == style && _stylesheet != null) return _stylesheet!;
    _lastStyle = style;
    return _stylesheet = Stylesheet(
      rules: [
        StyleRule(
          BlockSelector.all,
          (document, node) => {
            Styles.padding: const CascadingPadding.symmetric(
              horizontal: 0,
              vertical: 0,
            ),
            Styles.textStyle: style,
          },
        ),
      ],
      inlineTextStyler: (attributions, existingStyle) => existingStyle,
    );
  }

  Widget _buildEditor(BuildContext context) {
    final theme = Theme.of(context);
    final body =
        theme.textTheme.bodyLarge?.merge(widget.style) ??
        widget.style ??
        const TextStyle(fontSize: 16);
    final style = body.copyWith(
      color: widget.enabled
          ? widget.style?.color ?? theme.colorScheme.onSurface
          : theme.disabledColor,
      height: body.height ?? 1.5,
    );
    final direction = Directionality.of(context);
    final fallbackChanged = _resolver.fallback != direction;
    _resolver.fallback = direction;
    if (fallbackChanged && !_resolver.hasStrongDirection) {
      _resolver.directions = _resolveDirections();
    }
    final highlightColor = theme.colorScheme.primary.withValues(alpha: 0.22);
    _paragraphBuilder
      ..highlightColor = highlightColor
      ..textStyle = style;
    final stylesheet = _stylesheetFor(style);
    // A custom layer paints the paragraph selection once.
    const selectionStyle = SelectionStyles(
      selectionColor: Colors.transparent,
      highlightEmptyTextBlocks: false,
    );
    final Widget content;
    if (widget.readOnly || !widget.enabled) {
      // No IME connection at all: a key pressed while the document is only
      // being shown has nowhere to arrive, so it cannot edit the text that is
      // about to be replaced.
      content = SuperReader(
        editor: _editor,
        stylesheet: stylesheet,
        componentBuilders: _builders,
        selectionStyle: selectionStyle,
      );
    } else {
      content = SuperEditorIosControlsScope(
        controller: _iosControls,
        child: SuperEditorAndroidControlsScope(
          controller: _androidControls,
          child: GestureDetector(
            behavior: HitTestBehavior.translucent,
            // The secondary-click listener is not an accessible tap target.
            excludeFromSemantics: true,
            onSecondaryTapUp: (details) =>
                _showDesktopContextMenu(details.globalPosition),
            child: SuperEditor(
              editor: _editor,
              focusNode: _focus,
              autofocus: widget.autofocus,
              inputRole: _inputRole,
              scrollController: _scroll,
              shrinkWrap: false,
              documentOverlayBuilders: [
                const SuperEditorIosToolbarFocalPointDocumentLayerBuilder(),
                const SuperEditorIosHandlesDocumentLayerBuilder(),
                const SuperEditorAndroidToolbarFocalPointDocumentLayerBuilder(),
                const SuperEditorAndroidHandlesDocumentLayerBuilder(),
                // Only the focused field draws a caret. An inactive editor
                // keeps its selection in the controller, but has no caret
                // and no blink timer while another field has the keyboard.
                _NexCaretOverlayBuilder(
                  focusNode: _focus,
                  caretStyle: CaretStyle(
                    width: 2,
                    color: theme.colorScheme.primary,
                    borderRadius: BorderRadius.circular(NexRadius.xs),
                  ),
                ),
              ],
              imeConfiguration: _NexImeConfiguration(
                inputType: widget.keyboardType,
                capitalization: widget.textCapitalization,
                personalizedLearning: widget.enableIMEPersonalizedLearning,
                enableAutocorrect: widget.autocorrect,
                enableSuggestions: widget.enableSuggestions,
                keyboardBrightness: theme.brightness,
                keyboardActionButton: widget.textInputAction,
              ),
              imeOverrides: _ime,
              keyboardActions: [_handleEditorKey],
              componentBuilders: _builders,
              stylesheet: stylesheet,
              selectionStyle: selectionStyle,
            ),
          ),
        ),
      );
    }
    final editorBody = Listener(
      onPointerDown: (_) => _cancelCaretReveal(),
      onPointerPanZoomStart: (_) => _cancelCaretReveal(),
      onPointerSignal: (event) {
        if (event is PointerScrollEvent) _cancelCaretReveal();
      },
      child: ClipRect(child: content),
    );
    if (!_isField) return TextFieldTapRegion(child: editorBody);

    final decorated = ListenableBuilder(
      listenable: _focus,
      builder: (context, child) {
        final text = widget.controller.text;
        final maxLength = widget.maxLength;
        final decoration =
            maxLength == null ||
                widget.decoration.counter != null ||
                widget.decoration.counterText != null
            ? widget.decoration
            : widget.decoration.copyWith(
                counterText: maxLength == TextField.noMaxLength
                    ? '${text.characters.length}'
                    : '${text.characters.length}/$maxLength',
              );
        return InputDecorator(
          decoration: decoration
              .copyWith(enabled: widget.enabled)
              .applyDefaults(InputDecorationTheme.of(context)),
          isEmpty: text.isEmpty,
          isFocused: _focus.hasFocus,
          baseStyle: style,
          textAlignVertical: TextAlignVertical.top,
          child: child,
        );
      },
      child: LayoutBuilder(
        builder: (context, constraints) {
          // Super Editor otherwise treats the nearest vertical scrollable as
          // its own sliver viewport. A field owns its scrolling even inside
          // a form, so isolate its viewport from the form's scroll position.
          final viewport = switch (Scrollable.maybeOf(context)?.axisDirection) {
            AxisDirection.up || AxisDirection.down => SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              physics: const NeverScrollableScrollPhysics(),
              primary: false,
              child: SizedBox(width: constraints.maxWidth, child: editorBody),
            ),
            _ => editorBody,
          };
          return SizedBox(
            height: widget.expands && constraints.hasBoundedHeight
                ? constraints.maxHeight
                : _fieldHeight(context, constraints, style),
            // `InputDecorator` places the hint (and any label or prefix) by
            // lining it up with the input's own text baseline. A `TextField`
            // reports that baseline through its render editable; the document
            // engine's box reports none, so the decorator fell back to the
            // box's bottom edge — the placeholder sat a line below the caret it
            // was supposed to sit on. See [_NexTextFieldBaseline].
            child: _NexTextFieldBaseline(
              baseline: _firstLineBaseline(context, style),
              child: viewport,
            ),
          );
        },
      ),
    );
    return Semantics(
      label: widget.decoration.labelText ?? widget.decoration.hintText,
      textField: true,
      readOnly: widget.readOnly,
      enabled: widget.enabled,
      value: widget.controller.text,
      onTap: widget.enabled && !widget.readOnly ? _focus.requestFocus : null,
      onSetText: widget.readOnly || !widget.enabled
          ? null
          : (text) {
              _focus.requestFocus();
              _editor.startTransaction();
              try {
                _replaceText(
                  _editor,
                  _knownText,
                  TextEditingValue(
                    text: text,
                    selection: TextSelection.collapsed(offset: text.length),
                  ),
                );
              } finally {
                _editor.endTransaction();
              }
            },
      child: TextFieldTapRegion(
        child: GestureDetector(
          // The field's padding and outline also bring up the keyboard.
          behavior: HitTestBehavior.translucent,
          excludeFromSemantics: true,
          onTap: widget.enabled && !widget.readOnly
              ? _focus.requestFocus
              : null,
          child: decorated,
        ),
      ),
    );
  }
}

/// Draws the caret only while [focusNode] holds the keyboard.
///
/// The layer stays in the document's overlay list — swapping an overlay
/// builder in and out while focus moves tears an element out mid-frame — but
/// an inactive editor's layer is an empty box. That also disposes the blink
/// controller, so an unfocused field neither paints a caret nor ticks one.
class _NexCaretOverlayBuilder implements SuperEditorLayerBuilder {
  const _NexCaretOverlayBuilder({
    required this.focusNode,
    required this.caretStyle,
  });

  final FocusNode focusNode;
  final CaretStyle caretStyle;

  @override
  ContentLayerWidget build(
    BuildContext context,
    SuperEditorContext editContext,
  ) => _NexCaretLayer(
    focusNode: focusNode,
    composer: editContext.composer,
    documentLayout: editContext.documentLayout,
    caretStyle: caretStyle,
  );
}

class _NexCaretLayer extends ContentLayerStatelessWidget {
  const _NexCaretLayer({
    required this.focusNode,
    required this.composer,
    required this.documentLayout,
    required this.caretStyle,
  });

  final FocusNode focusNode;
  final DocumentComposer composer;
  final DocumentLayout documentLayout;
  final CaretStyle caretStyle;

  @override
  Widget doBuild(
    BuildContext context,
    Element? contentElement,
    RenderObject? contentLayout,
  ) => ListenableBuilder(
    listenable: focusNode,
    builder: (context, _) => focusNode.hasFocus
        ? CaretDocumentOverlay(
            composer: composer,
            documentLayoutResolver: () => documentLayout,
            caretStyle: caretStyle,
            displayCaretWithExpandedSelection: false,
          )
        : const SizedBox.shrink(),
  );
}

/// Reports the first text line's baseline to an enclosing [InputDecorator],
/// as a `TextField`'s render editable does.
///
/// `InputDecorator` is what draws the field's hint and lines any label or
/// prefix up with the text. It asks its child for a baseline
/// (`RenderBox.computeDistanceToActualBaseline`); when the answer is null it
/// substitutes the bottom of the child box, which is how a multiline editor's
/// placeholder ended up a line below the caret in the capture sheet. This
/// proxy layers the answer over whatever Super Editor laid out and leaves
/// layout, painting and hit testing alone.
class _NexTextFieldBaseline extends SingleChildRenderObjectWidget {
  const _NexTextFieldBaseline({required this.baseline, required super.child});

  final double baseline;

  @override
  _RenderNexTextFieldBaseline createRenderObject(BuildContext context) =>
      _RenderNexTextFieldBaseline(baseline);

  @override
  void updateRenderObject(
    BuildContext context,
    _RenderNexTextFieldBaseline renderObject,
  ) {
    renderObject.baseline = baseline;
  }
}

class _RenderNexTextFieldBaseline extends RenderProxyBox {
  _RenderNexTextFieldBaseline(this._baseline);

  double _baseline;

  set baseline(double value) {
    if (value == _baseline) return;
    _baseline = value;
    markNeedsLayout();
  }

  @override
  double? computeDistanceToActualBaseline(TextBaseline baseline) => _baseline;

  @override
  double? computeDryBaseline(
    covariant BoxConstraints constraints,
    TextBaseline baseline,
  ) => _baseline;
}

class _NexImeActions extends DeltaTextInputClientDecorator {
  _NexImeActions(this.onAction);

  final ValueChanged<TextInputAction> onAction;

  @override
  void performAction(TextInputAction action) {
    super.performAction(action);
    onAction(action);
  }
}

class _NexImeConfiguration extends SuperEditorImeConfiguration {
  const _NexImeConfiguration({
    required this.inputType,
    required this.capitalization,
    required this.personalizedLearning,
    required super.enableAutocorrect,
    required super.enableSuggestions,
    required super.keyboardBrightness,
    required super.keyboardActionButton,
  });

  final TextInputType inputType;
  final TextCapitalization capitalization;
  final bool personalizedLearning;

  @override
  TextInputConfiguration toTextInputConfiguration({required int viewId}) =>
      super
          .toTextInputConfiguration(viewId: viewId)
          .copyWith(
            inputType: inputType,
            textCapitalization: capitalization,
            enableIMEPersonalizedLearning: personalizedLearning,
          );

  @override
  bool operator ==(Object other) =>
      other is _NexImeConfiguration &&
      super == other &&
      inputType == other.inputType &&
      capitalization == other.capitalization &&
      personalizedLearning == other.personalizedLearning;

  @override
  int get hashCode => Object.hash(
    super.hashCode,
    inputType,
    capitalization,
    personalizedLearning,
  );
}
