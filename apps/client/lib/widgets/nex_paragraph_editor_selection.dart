part of 'nex_paragraph_editor.dart';

extension _NexParagraphSelection on _NexParagraphEditorState {
  void _hideToolbars() {
    if (_controlsColor != null) {
      _androidControls.hideToolbar();
      _iosControls.hideToolbar();
    }
    _contextMenuController.remove();
  }

  void _hideControls() {
    _hideToolbars();
    if (_controlsColor == null) return;
    _androidControls
      ..hideCollapsedHandle()
      ..hideExpandedHandles()
      ..hideMagnifier();
    _iosControls.hideMagnifier();
  }

  Future<void> _copySelection({required bool cut}) async {
    final selection = _absoluteSelection();
    if (selection == null ||
        !selection.isValid ||
        selection.isCollapsed ||
        selection.end > _knownText.length) {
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
    if (!mounted) return;
    _clipboardRequest++;
    _clipboardHasText.value = true;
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
              ? pasted.replaceAll(_paragraphBreak, '\n')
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

  /// Whether the component's own text is the whole document.
  bool get _allSelected {
    final selection = _composer.selection;
    if (selection == null || selection.isCollapsed) return false;
    final normalized = selection.normalize(_document);
    final first = _document.firstOrNull;
    final last = _document.lastOrNull;
    if (first == null || last == null) return false;
    final start = normalized.start.nodePosition;
    final end = normalized.end.nodePosition;
    return normalized.start.nodeId == first.id &&
        start is TextNodePosition &&
        start.offset == 0 &&
        normalized.end.nodeId == last.id &&
        end is TextNodePosition &&
        end.offset == (last is TextNode ? last.text.length : 0);
  }

  /// Queries availability for the toolbar without reading clipboard contents.
  void _askClipboard() {
    if (widget.readOnly || !widget.enabled) return;
    final request = ++_clipboardRequest;
    unawaited(() async {
      var has = false;
      try {
        has = await Clipboard.hasStrings();
      } catch (_) {
        // A clipboard that cannot be asked offers nothing; Paste stays off.
      }
      if (!mounted || request != _clipboardRequest) return;
      _clipboardHasText.value = has;
    }());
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
      // Paste only when the clipboard actually holds words. Android reports
      // the answer without reading the clip, so asking costs no privacy
      // prompt and no "Nex pasted from your clipboard" announcement.
      if (canEdit && _clipboardHasText.value)
        ContextMenuButtonItem(
          type: ContextMenuButtonType.paste,
          onPressed: () {
            _hideToolbars();
            unawaited(_pasteClipboard());
          },
        ),
      // Selecting everything that is already selected is not an action.
      if (_knownText.isNotEmpty && !_allSelected)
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

  /// The compact toolbar above a selection.
  ///
  /// Four editing commands stay visible as icons — no horizontal scrolling,
  /// and no dependency on how wide the words happen to be in a language — and
  /// the seven formatting commands live one tap away in an overflow menu with
  /// the app's own menu surface. The row follows the interface's direction, so
  /// in Persian the first command is on the right, where reading starts.
  Widget _buildMobileToolbar(
    BuildContext context,
    Key mobileToolbarKey,
    Object focalPoint,
  ) {
    // Super Editor positions the toolbar alongside its selection handles.
    // Give its follower a compact child that fits above or below the selection.
    // Listen to both selection and clipboard availability so Paste appears as
    // soon as the async Clipboard.hasStrings() check resolves.
    return ListenableBuilder(
      listenable: Listenable.merge([
        _composer.selectionNotifier,
        _clipboardHasText,
      ]),
      builder: (context, _) {
        final items = _buildSelectionMenuItems(context);
        final standard = [
          for (final item in items)
            if (item.type != ContextMenuButtonType.custom) item,
        ];
        final l10n = Localizations.of<AppLocalizations>(
          context,
          AppLocalizations,
        );
        final canEdit = !widget.readOnly && widget.enabled;
        final selection = _composer.selection;
        final formatting =
            widget.formatting &&
            canEdit &&
            l10n != null &&
            selection != null &&
            !selection.isCollapsed;
        if (standard.isEmpty && !formatting) return const SizedBox.shrink();
        final theme = Theme.of(context);
        return TextFieldTapRegion(
          child: Material(
            key: mobileToolbarKey,
            color: theme.colorScheme.surfaceContainerHigh,
            elevation: 6,
            shadowColor: theme.colorScheme.shadow.withValues(alpha: 0.28),
            clipBehavior: Clip.antiAlias,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(NexRadius.md),
              side: BorderSide(
                color: theme.colorScheme.outlineVariant.withValues(alpha: 0.5),
                width: 0.5,
              ),
            ),
            child: ConstrainedBox(
              constraints: BoxConstraints(
                maxWidth: math.max(0, MediaQuery.sizeOf(context).width - 24),
              ),
              child: Padding(
                padding: const EdgeInsets.all(NexSpacing.xs / 2),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    for (final item in standard)
                      _NexToolbarAction(
                        item: item,
                        label: AdaptiveTextSelectionToolbar.getButtonLabel(
                          context,
                          item,
                        ),
                      ),
                    if (formatting) ...[
                      if (standard.isNotEmpty)
                        Container(
                          width: 1,
                          height: 20,
                          margin: const EdgeInsets.symmetric(
                            horizontal: NexSpacing.xs / 2,
                          ),
                          color: theme.colorScheme.outlineVariant.withValues(
                            alpha: 0.6,
                          ),
                        ),
                      NexPopupMenuButton<NexFormatCommand>(
                        tooltip: l10n.formatMenu,
                        requestFocus: false,
                        onSelected: (command) {
                          _hideToolbars();
                          unawaited(_format(command));
                        },
                        itemBuilder: (context) => [
                          for (final command in NexFormatCommand.values)
                            nexMenuItem(
                              value: command,
                              icon: nexFormatCommandIcon(command),
                              label: nexFormatCommandLabel(l10n, command),
                            ),
                        ],
                        child: SizedBox(
                          width: 40,
                          height: 40,
                          child: Icon(
                            Icons.text_format,
                            size: 20,
                            color: theme.colorScheme.onSurfaceVariant,
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  void _showDesktopContextMenu(Offset globalPosition) {
    _askClipboard();
    if (_buildSelectionMenuItems(context).isEmpty &&
        (widget.readOnly || !widget.enabled)) {
      return;
    }
    _contextMenuController.show(
      context: context,
      contextMenuBuilder: (menuContext) => ListenableBuilder(
        listenable: _clipboardHasText,
        builder: (builderContext, _) {
          final items = _buildSelectionMenuItems(builderContext);
          if (items.isEmpty) return const SizedBox.shrink();
          return AdaptiveTextSelectionToolbar.buttonItems(
            anchors: TextSelectionToolbarAnchors(primaryAnchor: globalPosition),
            buttonItems: items,
          );
        },
      ),
    );
  }
}

/// One icon button on the selection toolbar.
///
/// The platform toolbar draws words and paginates them behind an overflow
/// arrow when the language is long. Icons keep the same four commands in the
/// same place in every language; the label is still spoken by a screen reader
/// and shown on long press.
class _NexToolbarAction extends StatelessWidget {
  const _NexToolbarAction({required this.item, required this.label});

  final ContextMenuButtonItem item;
  final String label;

  IconData get _icon => switch (item.type) {
    ContextMenuButtonType.cut => Icons.content_cut,
    ContextMenuButtonType.copy => Icons.content_copy,
    ContextMenuButtonType.paste => Icons.content_paste,
    ContextMenuButtonType.selectAll => Icons.select_all,
    ContextMenuButtonType.delete => Icons.delete_outline,
    ContextMenuButtonType.share => Icons.ios_share,
    ContextMenuButtonType.searchWeb => Icons.travel_explore,
    ContextMenuButtonType.lookUp => Icons.manage_search,
    _ => Icons.more_horiz,
  };

  @override
  Widget build(BuildContext context) {
    final enabled = item.onPressed != null;
    final color = enabled
        ? Theme.of(context).colorScheme.onSurface
        : Theme.of(context).disabledColor;
    return Tooltip(
      message: label,
      excludeFromSemantics: true,
      child: Semantics(
        button: true,
        enabled: enabled,
        label: label,
        child: InkResponse(
          onTap: item.onPressed,
          radius: 20,
          containedInkWell: true,
          highlightShape: BoxShape.circle,
          child: SizedBox(
            width: 40,
            height: 40,
            child: Icon(_icon, size: 20, color: color),
          ),
        ),
      ),
    );
  }
}
