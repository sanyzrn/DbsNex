part of 'nex_paragraph_editor.dart';

extension _NexParagraphSelection on _NexParagraphEditorState {
  void _hideToolbars() {
    _androidControls.hideToolbar();
    _iosControls.hideToolbar();
    _contextMenuController.remove();
  }

  Future<void> _copySelection({required bool cut}) async {
    final selection = _absoluteSelection();
    if (selection == null || !selection.isValid || selection.isCollapsed) {
      return;
    }
    final editor = _editor;
    final value = widget.controller.value;
    final text = _knownText.substring(selection.start, selection.end);
    try {
      await Clipboard.setData(ClipboardData(text: text));
    } on PlatformException {
      return;
    }
    if (cut && _canFinishClipboardEdit(editor, value)) {
      editor.execute([const DeleteSelectionRequest(TextAffinity.downstream)]);
    }
  }

  Future<void> _pasteClipboard() async {
    if (widget.readOnly || !widget.enabled) return;
    final editor = _editor;
    final value = widget.controller.value;
    final String? pasted;
    try {
      pasted = (await Clipboard.getData(Clipboard.kTextPlain))?.text;
    } on PlatformException {
      return;
    }
    if (pasted == null ||
        pasted.isEmpty ||
        !_canFinishClipboardEdit(editor, value)) {
      return;
    }
    final selection = _composer.selection;
    final target = selection == null
        ? _positionAt(_knownText.length)
        : selection.normalize(_document).start;
    editor.startTransaction();
    try {
      if (selection != null && !selection.isCollapsed) {
        editor.execute([const DeleteSelectionRequest(TextAffinity.downstream)]);
      }
      editor.execute([
        const ClearComposingRegionRequest(),
        InsertTextRequest(
          documentPosition: _composer.selection?.extent ?? target,
          textToInsert: pasted.contains('\r')
              ? pasted.replaceAll(
                  _NexParagraphEditorState._paragraphBreak,
                  '\n',
                )
              : pasted,
          attributions: const {},
        ),
      ]);
    } finally {
      editor.endTransaction();
    }
  }

  bool _canFinishClipboardEdit(Editor editor, TextEditingValue value) {
    if (!mounted ||
        !identical(editor, _editor) ||
        widget.readOnly ||
        !widget.enabled ||
        !_focus.hasFocus) {
      return false;
    }
    final current = widget.controller.value;
    return current.text == value.text &&
        current.selection == value.selection &&
        (current.composing == value.composing || current.composing.isCollapsed);
  }

  void _selectAll() {
    final first = _document.firstOrNull;
    final last = _document.lastOrNull;
    if (first == null || last == null) return;
    final lastLength = last is TextNode ? last.text.length : 0;
    _editor.execute([
      ChangeSelectionRequest(
        DocumentSelection(
          base: DocumentPosition(
            nodeId: first.id,
            nodePosition: const TextNodePosition(offset: 0),
          ),
          extent: DocumentPosition(
            nodeId: last.id,
            nodePosition: TextNodePosition(offset: lastLength),
          ),
        ),
        SelectionChangeType.expandSelection,
        SelectionReason.userInteraction,
      ),
    ]);
  }

  /// Applies Markdown source edits inside the document's undo history.
  Future<void> _format(NexFormatCommand command) async {
    if (!widget.enabled || widget.readOnly) return;
    final editor = _editor;
    final value = widget.controller.value;
    final selection = value.selection;
    if (!selection.isValid || selection.isCollapsed) return;
    final start = selection.start;
    final end = selection.end;
    NexFormattedText? result;
    switch (command) {
      case NexFormatCommand.bold:
        result = NexTextFormatting.toggleInline(
          value.text,
          start,
          end,
          NexInlineFormat.bold,
        );
      case NexFormatCommand.italic:
        result = NexTextFormatting.toggleInline(
          value.text,
          start,
          end,
          NexInlineFormat.italic,
        );
      case NexFormatCommand.mono:
        result = NexTextFormatting.toggleInline(
          value.text,
          start,
          end,
          NexInlineFormat.mono,
        );
      case NexFormatCommand.strikethrough:
        result = NexTextFormatting.toggleInline(
          value.text,
          start,
          end,
          NexInlineFormat.strikethrough,
        );
      case NexFormatCommand.quote:
        result = NexTextFormatting.toggleQuote(value.text, start, end);
      case NexFormatCommand.link:
        final url = await nexAskForLinkUrl(context);
        if (!mounted ||
            !identical(editor, _editor) ||
            !widget.enabled ||
            widget.readOnly ||
            ModalRoute.of(context)?.isCurrent == false) {
          return;
        }
        _focus.requestFocus();
        if (url == null || url.isEmpty || _knownText != value.text) {
          return;
        }
        result = NexTextFormatting.link(value.text, start, end, url);
      case NexFormatCommand.clear:
        result = NexTextFormatting.clear(value.text, start, end);
    }
    if (result.text == value.text) return;
    final selectionAfter = TextSelection(
      baseOffset: selection.baseOffset > selection.extentOffset
          ? result.end
          : result.start,
      extentOffset: selection.baseOffset > selection.extentOffset
          ? result.start
          : result.end,
    );
    _editor.startTransaction();
    try {
      _replaceText(
        _editor,
        value.text,
        TextEditingValue(text: result.text, selection: selectionAfter),
      );
    } finally {
      _editor.endTransaction();
    }
  }

  List<ContextMenuButtonItem> _buildSelectionMenuItems(BuildContext context) {
    final selection = _composer.selection;
    final hasExpandedSelection = selection != null && !selection.isCollapsed;
    final canEdit = !widget.readOnly && widget.enabled;
    final items = <ContextMenuButtonItem>[
      if (hasExpandedSelection && canEdit)
        ContextMenuButtonItem(
          type: ContextMenuButtonType.cut,
          onPressed: () {
            _hideToolbars();
            unawaited(_copySelection(cut: true));
          },
        ),
      if (hasExpandedSelection)
        ContextMenuButtonItem(
          type: ContextMenuButtonType.copy,
          onPressed: () {
            _hideToolbars();
            unawaited(_copySelection(cut: false));
          },
        ),
      if (canEdit)
        ContextMenuButtonItem(
          type: ContextMenuButtonType.paste,
          onPressed: () {
            _hideToolbars();
            unawaited(_pasteClipboard());
          },
        ),
      if (_knownText.isNotEmpty)
        ContextMenuButtonItem(
          type: ContextMenuButtonType.selectAll,
          onPressed: () {
            _selectAll();
          },
        ),
    ];

    if (widget.formatting && canEdit && hasExpandedSelection) {
      final l10n = Localizations.of<AppLocalizations>(
        context,
        AppLocalizations,
      );
      if (l10n != null) {
        items.addAll(
          nexFormatMenuItems(
            l10n,
            onCommand: (command) {
              _hideToolbars();
              unawaited(_format(command));
            },
          ),
        );
      }
    }
    return items;
  }

  Widget _buildMobileToolbar(
    BuildContext context,
    Key mobileToolbarKey,
    Object focalPoint,
  ) {
    // Super Editor positions the toolbar alongside its selection handles.
    // Give its follower a compact child that fits above or below the selection.
    return ValueListenableBuilder(
      valueListenable: _composer.selectionNotifier,
      builder: (context, _, _) {
        final items = _buildSelectionMenuItems(context);
        if (items.isEmpty) return const SizedBox.shrink();
        final standard = items.where(
          (item) => item.type != ContextMenuButtonType.custom,
        );
        final formatting = items.where(
          (item) => item.type == ContextMenuButtonType.custom,
        );
        final theme = Theme.of(context);
        return TextFieldTapRegion(
          child: Material(
            key: mobileToolbarKey,
            color: theme.colorScheme.surfaceContainerHigh,
            elevation: 5,
            borderRadius: BorderRadius.circular(NexRadius.md),
            child: ConstrainedBox(
              constraints: BoxConstraints(
                maxWidth: math.max(0, MediaQuery.sizeOf(context).width - 24),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Flexible(
                    child: SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      primary: false,
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          for (final item in standard)
                            TextButton(
                              onPressed: item.onPressed,
                              child: Text(
                                AdaptiveTextSelectionToolbar.getButtonLabel(
                                  context,
                                  item,
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                  if (formatting.isNotEmpty)
                    NexPopupMenuButton<ContextMenuButtonItem>(
                      tooltip: Localizations.of<AppLocalizations>(
                        context,
                        AppLocalizations,
                      )?.formatMenu,
                      requestFocus: false,
                      onSelected: (item) => item.onPressed?.call(),
                      itemBuilder: (context) => [
                        for (final item in formatting)
                          nexMenuItem(value: item, label: item.label!),
                      ],
                    ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  void _showDesktopContextMenu(Offset globalPosition) {
    final items = _buildSelectionMenuItems(context);
    if (items.isEmpty) return;
    _contextMenuController.show(
      context: context,
      contextMenuBuilder: (menuContext) =>
          AdaptiveTextSelectionToolbar.buttonItems(
            anchors: TextSelectionToolbarAnchors(primaryAnchor: globalPosition),
            buttonItems: items,
          ),
    );
  }
}
