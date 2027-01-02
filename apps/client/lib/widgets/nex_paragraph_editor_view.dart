part of 'nex_paragraph_editor.dart';

/// One paragraph's measured height, kept while nothing it was measured
/// against has changed.
///
/// The old cache was keyed on the whole text and cleared on every edit, so
/// each frame measured every paragraph of the field with a `TextPainter`
/// again. Only the paragraph that changed needs measuring; the rest are the
/// same text at the same width in the same style, and this remembers their
/// answers. (Measured end to end, the field's frame is dominated by the
/// engine's own layout of every paragraph; this removes Nex's share of the
/// repeat work, not the engine's.)
class _MeasuredParagraph {
  const _MeasuredParagraph({
    required this.text,
    required this.width,
    required this.style,
    required this.textScaler,
    required this.locale,
    required this.direction,
    required this.height,
  });

  /// The paragraph's own string, compared by identity: an untouched node
  /// hands back the same `String` object from `toPlainText()`.
  final String text;
  final double width;
  final TextStyle style;
  final TextScaler textScaler;
  final Locale? locale;
  final TextDirection direction;
  final double height;

  bool matches({
    required String text,
    required double width,
    required TextStyle style,
    required TextScaler textScaler,
    required Locale? locale,
    required TextDirection direction,
  }) =>
      identical(this.text, text) &&
      this.width == width &&
      this.style == style &&
      this.textScaler == textScaler &&
      this.locale == locale &&
      this.direction == direction;
}

extension _NexParagraphEditorView on NexParagraphEditorState {
  double _fieldHeight(
    BuildContext context,
    BoxConstraints constraints,
    TextStyle style,
  ) {
    final minLines = widget.minLines ?? 1;
    final maxLines = widget.maxLines;
    final textScaler = MediaQuery.textScalerOf(context);
    final locale = Localizations.maybeLocaleOf(context);
    final maxWidth = constraints.maxWidth;
    final painter = TextPainter(
      textDirection: _resolver.fallback,
      textScaler: textScaler,
      locale: locale,
    );
    try {
      painter.text = TextSpan(text: ' ', style: style);
      final preferredLineHeight = painter.preferredLineHeight;
      final rawMinHeight = minLines * preferredLineHeight;
      final minHeight = constraints.maxHeight.isFinite
          ? math.min(rawMinHeight, constraints.maxHeight)
          : rawMinHeight;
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
        final text = node.text.toPlainText();
        final direction = _resolver.directionOf(_document, node);
        final cached = _paragraphHeights[node.id];
        double height;
        if (cached != null &&
            cached.matches(
              text: text,
              width: maxWidth,
              style: style,
              textScaler: textScaler,
              locale: locale,
              direction: direction,
            )) {
          height = cached.height;
        } else {
          painter
            ..text = TextSpan(text: text, style: style)
            ..textDirection = direction
            ..layout(maxWidth: maxWidth);
          height = math.max(painter.height, preferredLineHeight);
          _paragraphHeights[node.id] = _MeasuredParagraph(
            text: text,
            width: maxWidth,
            style: style,
            textScaler: textScaler,
            locale: locale,
            direction: direction,
            height: height,
          );
        }
        totalHeight += height;
        if (totalHeight >= maxHeight) {
          break;
        }
      }
      return totalHeight.clamp(minHeight, maxHeight);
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
                // The desktop caret follows focus. Mobile carets are painted
                // by their respective handle layers.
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
                images:
                    widget.onImage != null &&
                    widget.enabled &&
                    !widget.readOnly,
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
      onPointerUp: (_) {
        // The first tap can land exactly on the internal fallback caret.
        // That changes no composer state, so its notifier never fires.
        if (widget.controller.selection.isValid) return;
        scheduleMicrotask(() {
          if (mounted &&
              widget.enabled &&
              _focus.hasFocus &&
              !widget.controller.selection.isValid) {
            _onComposerChanged();
          }
        });
      },
      onPointerPanZoomStart: (_) => _cancelCaretReveal(),
      onPointerSignal: (event) {
        if (event is PointerScrollEvent) _cancelCaretReveal();
      },
      child: ClipRect(child: content),
    );
    if (!_isField) return TextFieldTapRegion(child: editorBody);

    // The editor already listens to document edits. Only the surrounding
    // field needs the new height, counter, hint and accessibility value.
    return ListenableBuilder(
      listenable: _fieldRevision,
      child: editorBody,
      builder: (context, child) => _buildField(context, style, child!),
    );
  }

  Widget _buildField(BuildContext context, TextStyle style, Widget editorBody) {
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
            displayCaretWithExpandedSelection: true,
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

class _NexImeConfiguration extends SuperEditorImeConfiguration {
  const _NexImeConfiguration({
    required this.inputType,
    required this.capitalization,
    required this.personalizedLearning,
    required this.images,
    required super.enableAutocorrect,
    required super.enableSuggestions,
    required super.keyboardBrightness,
    required super.keyboardActionButton,
  });

  final TextInputType inputType;
  final TextCapitalization capitalization;
  final bool personalizedLearning;
  final bool images;

  @override
  TextInputConfiguration toTextInputConfiguration({required int viewId}) =>
      super
          .toTextInputConfiguration(viewId: viewId)
          .copyWith(
            allowedMimeTypes: images ? imagePasteTypes : const [],
            inputType: inputType,
            textCapitalization: capitalization,
            enableIMEPersonalizedLearning: personalizedLearning,
          );

  @override
  bool operator ==(Object other) =>
      other is _NexImeConfiguration &&
      super == other &&
      images == other.images &&
      inputType == other.inputType &&
      capitalization == other.capitalization &&
      personalizedLearning == other.personalizedLearning;

  @override
  int get hashCode => Object.hash(
    super.hashCode,
    images,
    inputType,
    capitalization,
    personalizedLearning,
  );
}
