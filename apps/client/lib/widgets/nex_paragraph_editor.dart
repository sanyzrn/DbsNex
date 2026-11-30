import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' show BoxHeightStyle, BoxWidthStyle;

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart' show RenderProxyBox;
import 'package:flutter/scheduler.dart' show SchedulerPhase;
import 'package:flutter/services.dart';
import 'package:follow_the_leader/follow_the_leader.dart';
import 'package:nex_core/nex_core.dart';
import 'package:nex_ui/nex_ui.dart';
import 'package:nex_ui/widgets/nex_selection_highlight.dart'
    show nexLevelSelectionRects;
import 'package:super_editor/super_editor.dart';

import '../l10n/app_localizations.dart';
import 'nex_caret_movement.dart';
import 'text_format_menu.dart';

part 'nex_paragraph_editor_caret_scroll.dart';
part 'nex_paragraph_editor_edits.dart';
part 'nex_paragraph_editor_format_menu.dart';
part 'nex_paragraph_editor_graphemes.dart';
part 'nex_paragraph_editor_handles.dart';
part 'nex_paragraph_editor_layout.dart';
part 'nex_paragraph_editor_selection.dart';
part 'nex_paragraph_editor_view.dart';

/// Edits a plain string as one document with an independent bidi layout for
/// every paragraph. The document has one IME connection and stores line
/// breaks as newlines in [controller].
///
/// Fields use [InputDecorator] and grow to their wrapped text within their
/// line and parent constraints. The note sheet uses a fill-height viewport.
class NexParagraphEditor extends StatefulWidget {
  const NexParagraphEditor({
    super.key,
    required this.controller,
    this.focusNode,
    this.autofocus = false,
    this.readOnly = false,
    this.enabled = true,
    this.style,
    this.decoration = const InputDecoration(),
    this.asField = false,
    this.expands = false,
    this.minLines,
    this.maxLines,
    this.formatting = false,
    this.onChanged,
    this.onSubmitted,
    this.keyboardType = TextInputType.multiline,
    this.textInputAction = TextInputAction.newline,
    this.textCapitalization = TextCapitalization.sentences,
    this.autocorrect = true,
    this.enableSuggestions = true,
    this.enableIMEPersonalizedLearning = true,
    this.maxLength,
  });

  /// The plain text being edited, and where the caret is in it.
  ///
  /// Absolute offsets into the whole string — the same contract every
  /// `TextEditingController` in the app already has.
  final TextEditingController controller;

  final FocusNode? focusNode;
  final bool autofocus;

  /// Shows the document but takes no input: no IME connection, no caret.
  ///
  /// The AI rewrite uses it while it is working; the text underneath does not
  /// change, and a key pressed during it cannot change it either.
  final bool readOnly;

  /// False dims the field and takes no input, as a disabled `TextField` does.
  final bool enabled;

  final TextStyle? style;

  /// The field's frame: hint, helper, error, borders and padding.
  ///
  /// The engine draws the text; this draws what a `TextField` would draw
  /// around it, through the same `InputDecorator`, so the theme's borders,
  /// hints and colours arrive unchanged.
  final InputDecoration decoration;

  /// The line box: at least [minLines] tall, and with [maxLines] set, no
  /// taller — the text scrolls inside after that.
  final bool asField;
  final bool expands;
  final int? minLines;
  final int? maxLines;

  /// Bold, italic, monospace, strikethrough, quote, link and clear, integrated
  /// into the contextual text selection menu — see [NexTextFormatting].
  final bool formatting;

  /// Called with the joined text whenever the document changes.
  final ValueChanged<String>? onChanged;
  final ValueChanged<String>? onSubmitted;
  final TextInputType keyboardType;
  final TextInputAction textInputAction;
  final TextCapitalization textCapitalization;
  final bool autocorrect;
  final bool enableSuggestions;
  final bool enableIMEPersonalizedLearning;
  final int? maxLength;

  @override
  State<NexParagraphEditor> createState() => _NexParagraphEditorState();
}

class _NexParagraphEditorState extends State<NexParagraphEditor>
    with WidgetsBindingObserver {
  late MutableDocument _document;
  late MutableDocumentComposer _composer;
  late Editor _editor;

  static int _nextInputId = 0;
  final _inputRole = 'nex-prose-${_nextInputId++}';
  final _resolver = _NexDirectionResolver();
  late final _paragraphBuilder = _NexParagraphComponentBuilder(_resolver);
  late final _builders = [_paragraphBuilder];
  late final _ime = _NexImeActions(_submit);
  late SuperEditorAndroidControlsController _androidControls;
  late SuperEditorIosControlsController _iosControls;
  Color? _controlsColor;
  late final List<SuperEditorKeyboardAction> _keyboardActions;
  final _contextMenuController = ContextMenuController();
  final _localFocus = FocusNode(debugLabel: 'Nex prose editor');
  FocusNode get _focus => widget.focusNode ?? _localFocus;

  /// The node [_focus] answered with when the listener was added. A widget
  /// may swap its focus node; the old one must stop hearing from this state.
  FocusNode? _watchedFocus;

  TextStyle? _lastStyle;
  Stylesheet? _stylesheet;
  _FieldHeightCache? _heightCache;

  /// The first line's baseline, measured once per style, scale, locale and
  /// direction rather than on every keystroke. `InputDecorator` asks for it
  /// while laying the hint out.
  TextStyle? _baselineStyle;
  TextScaler? _baselineScaler;
  Locale? _baselineLocale;
  TextDirection? _baselineDirection;
  double? _baselineValue;

  bool get _isField =>
      widget.asField || widget.minLines != null || widget.maxLines != null;

  late final _scroll = _NexCaretScrollController(
    deferAutoScroll: () =>
        _caretRevealQueued &&
        WidgetsBinding.instance.schedulerPhase ==
            SchedulerPhase.postFrameCallbacks,
  );
  bool _caretRevealPending = false;
  bool _caretRevealQueued = false;

  /// Why a selection changed when the caller set it rather than a finger.
  ///
  /// The engine treats a user interaction differently from a programmatic
  /// selection — it puts the selection toolbar and the drag handles up for the
  /// one, and leaves them down for the other, exactly as a `TextField` does.
  /// An AI rewrite, a recovered draft and the sheet restoring its caret are
  /// the other.
  static const String _controllerSelection = 'nexControllerSelection';

  /// The text the document currently stands for. Compared against the
  /// controller's text to tell an external write from the echo of our own.
  String _knownText = '';

  /// How many documents this state has built. Node ids only have to be unique
  /// within one document, but a generation keeps them from repeating in
  /// diagnostics and in any listener that outlives a rebuild.
  int _generation = 0;

  /// True while this widget is writing the controller, so the controller's
  /// own notification is not mistaken for an external edit.
  bool _writingController = false;

  /// True while the document is being rebuilt from an external write, so the
  /// composer's clears and restores are not written back over the caret the
  /// caller asked for.
  bool _rebuilding = false;

  /// True while a selection is being moved onto a grapheme boundary. The
  /// composer notifies its listeners synchronously, and the correction must
  /// not look like a second selection change.
  bool _snappingSelection = false;

  /// Lets the selection menus update independently of the editor tree.
  final _clipboardHasText = ValueNotifier(false);
  int _clipboardRequest = 0;
  bool _selectionExpanded = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _keyboardActions = [
      _handleEnter,
      _handleClipboardShortcut,
      _handleFormatShortcut,
      _handleHorizontalArrow,
      for (final action in defaultImeKeyboardActions)
        if (action != cmdBToToggleBold && action != cmdIToToggleItalics) action,
    ];
    _build(widget.controller.text, widget.controller.selection);
    widget.controller.addListener(_onControllerChanged);
    _watchFocus();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && _focus.hasFocus) {
      _askClipboard();
    }
  }

  void _watchFocus() {
    if (identical(_watchedFocus, _focus)) return;
    _watchedFocus?.removeListener(_onFocusChanged);
    _watchedFocus = _focus;
    _watchedFocus!.addListener(_onFocusChanged);
    if (_controlsColor != null) _onFocusChanged();
  }

  void _onFocusChanged() {
    if (!mounted || _controlsColor == null) return;
    _syncMobileCaretVisibility();
    if (_focus.hasFocus) {
      _askClipboard();
      _queueCaretReveal();
      return;
    }
    _cancelCaretReveal();
    _hideControls();
  }

  void _syncMobileCaretVisibility() {
    if (_focus.hasFocus) {
      _androidControls
        ..allowSelectionHandles()
        ..blinkCaret();
      _iosControls
        ..allowSelectionHandles()
        ..blinkCaret();
      return;
    }

    // The mobile handle layers also paint the caret. Gate both layers on
    // focus so the editor can keep the selection without showing a caret.
    _androidControls
      ..doNotBlinkCaret()
      ..preventSelectionHandles();
    _iosControls
      ..doNotBlinkCaret()
      ..preventSelectionHandles();
  }

  @override
  void didChangeMetrics() => _queueCaretReveal();

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final color = Theme.of(context).colorScheme.primary;
    if (color == _controlsColor) return;
    if (_controlsColor != null) {
      final android = _androidControls;
      final ios = _iosControls;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        android.dispose();
        ios.dispose();
      });
    }
    _controlsColor = color;
    _androidControls = SuperEditorAndroidControlsController(
      controlsColor: color,
      toolbarBuilder: _buildMobileToolbar,
      // Direction-neutral handles: the platform's pair assumes left-to-right
      // and looks reversed over Persian text (see the handles part).
      expandedHandlesBuilder: _buildExpandedHandles,
    );
    _iosControls = SuperEditorIosControlsController(
      handleColor: color,
      toolbarBuilder: _buildMobileToolbar,
    );
    _syncMobileCaretVisibility();
  }

  @override
  void didUpdateWidget(NexParagraphEditor oldWidget) {
    super.didUpdateWidget(oldWidget);
    if ((widget.readOnly && !oldWidget.readOnly) ||
        (!widget.enabled && oldWidget.enabled)) {
      _cancelCaretReveal();
      if (!widget.enabled && _focus.hasFocus) {
        _focus.unfocus();
      }
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && (widget.readOnly || !widget.enabled)) _hideControls();
      });
    }
    if (oldWidget.focusNode != widget.focusNode) _watchFocus();
    if (oldWidget.controller != widget.controller) {
      oldWidget.controller.removeListener(_onControllerChanged);
      widget.controller.addListener(_onControllerChanged);
      _heightCache = null;
      _tearDown(replacing: true);
      _build(widget.controller.text, widget.controller.selection);
      _queueCaretReveal();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _contextMenuController.remove();
    _watchedFocus?.removeListener(_onFocusChanged);
    widget.controller.removeListener(_onControllerChanged);
    _cancelCaretReveal();
    _scroll.dispose();
    if (_controlsColor != null) {
      _androidControls.dispose();
      _iosControls.dispose();
    }
    _clipboardHasText.dispose();
    _tearDown();
    _localFocus.dispose();
    super.dispose();
  }

  void _tearDown({bool replacing = false}) {
    final document = _document;
    final composer = _composer;
    final editor = _editor;
    document.removeListener(_onDocumentChanged);
    composer.selectionNotifier.removeListener(_snapComposerSelection);
    composer.selectionNotifier.removeListener(_onComposerChanged);
    composer.composingRegion.removeListener(_onCompositionChanged);
    void disposeEditor() {
      editor.dispose();
      document.dispose();
      composer.dispose();
    }

    if (replacing) {
      // The previous view and IME detach their listeners during this frame.
      WidgetsBinding.instance.addPostFrameCallback((_) => disposeEditor());
    } else {
      disposeEditor();
    }
  }

  /// Builds a fresh document and editor for [text], with the caret at
  /// [selection] (or at the end when it does not point anywhere).
  ///
  /// Resolves per-paragraph directions in the same single pass that creates
  /// the paragraph nodes so opening long notes avoids a second full scan.
  void _build(String text, TextSelection? selection) {
    final generation = ++_generation;
    // One contract for the note: paragraphs joined by `\n`. A CRLF or CR
    // from a Windows clipboard, a .docx reader or an old draft is normalized
    // before the nodes are built, and the controller is told the same text so
    // its offsets and the document's agree from the first frame.
    final normalized = _normalizeLineEndings(text, selection);
    if (normalized.$1 != text) {
      final controller = widget.controller;
      final originalText = text;
      final value = TextEditingValue(
        text: normalized.$1,
        selection:
            normalized.$2 ??
            TextSelection.collapsed(offset: normalized.$1.length),
      );
      if (_isInBuildPhase) {
        // A controller write notifies the sheet's own listener, which calls
        // setState. That is illegal while this widget is being built, so the
        // normalization waits one frame; the document is already normalized.
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (!mounted ||
              _generation != generation ||
              widget.controller != controller ||
              controller.text != originalText) {
            return;
          }
          _syncController(value);
        });
      } else {
        _syncController(value);
      }
      text = normalized.$1;
      selection = normalized.$2;
    }
    final lines = text.split('\n');
    // MutableDocument replays history into this same list on undo.
    final nodes = <DocumentNode>[];
    final directions = <String, TextDirection>{};
    final leadingNeutralIds = <String>[];
    TextDirection? previous;
    TextDirection? first;
    for (var i = 0; i < lines.length; i++) {
      final line = lines[i];
      final id = 'nex-$generation-$i';
      nodes.add(ParagraphNode(id: id, text: AttributedText(line)));
      previous = nexDirectionOf(line) ?? previous;
      if (previous == null) {
        leadingNeutralIds.add(id);
      } else {
        first ??= previous;
        directions[id] = previous;
      }
    }
    final leadingDirection = first ?? _resolver.fallback;
    for (final id in leadingNeutralIds) {
      directions[id] = leadingDirection;
    }
    _document = MutableDocument(nodes: nodes);
    _composer = MutableDocumentComposer();
    _editor = createDefaultDocumentEditor(
      document: _document,
      composer: _composer,
      isHistoryEnabled: true,
    );
    _installGraphemeSafety();
    // All paragraphs remain plain source, including Markdown, URLs and dashes.
    _editor.reactionPipeline
      ..clear()
      ..add(FunctionalEditReaction(modifyContent: _normalizeEdit));
    _knownText = text;
    _resolver
      ..hasStrongDirection = first != null
      ..directions = directions;
    _document.addListener(_onDocumentChanged);
    // The composer's own listeners hear about composing regions and
    // interaction mode; the selection is published on its notifier. Listening
    // to the composer alone would leave the controller's caret where it was
    // while a finger moved the editor's.
    _composer.selectionNotifier.addListener(_snapComposerSelection);
    _composer.selectionNotifier.addListener(_onComposerChanged);
    _composer.composingRegion.addListener(_onCompositionChanged);
    final caret = selection != null && selection.isValid
        ? selection
        : TextSelection.collapsed(offset: text.length);
    _applySelection(caret);
  }

  /// Adopts [selection] as the document's selection without treating it as a
  /// user interaction.
  void _applySelection(TextSelection selection) {
    _rebuilding = true;
    final DocumentSelection mappedSelection;
    if (selection.isCollapsed) {
      // A collapsed caret keeps its affinity: upstream snaps to the cluster's
      // start, downstream to its end.
      mappedSelection = DocumentSelection.collapsed(
        position: _positionAt(
          selection.extentOffset,
          affinity: selection.affinity,
        ),
      );
    } else {
      // An expanded selection is a range, not two independent carets. Its
      // first edge snaps upstream and its last edge downstream, so a drag
      // that begins inside a Persian letter + harakah includes the cluster
      // instead of cutting it — in either drag direction.
      final start = _positionAt(
        selection.start,
        affinity: TextAffinity.upstream,
      );
      final end = _positionAt(selection.end, affinity: TextAffinity.downstream);
      final baseIsStart = selection.baseOffset == selection.start;
      mappedSelection = baseIsStart
          ? DocumentSelection(base: start, extent: end)
          : DocumentSelection(base: end, extent: start);
    }
    _composer.setSelectionWithReason(mappedSelection, _controllerSelection);
    _rebuilding = false;
    // The mapping may have moved the caret onto a grapheme boundary. Publish
    // that correction to the controller too: otherwise the app reads the old,
    // invalid offset while the engine edits from the snapped one, and the next
    // formatting or copy command uses a different place than the caret shows.
    if (_isInBuildPhase) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        _syncSelectionToController();
      });
    } else {
      _syncSelectionToController();
    }
  }

  bool get _isInBuildPhase =>
      WidgetsBinding.instance.schedulerPhase ==
      SchedulerPhase.persistentCallbacks;

  void _syncSelectionToController() {
    final current = widget.controller.value;
    // The document's fallback caret is internal until the controller has a
    // selection. Publishing it on mount can mark an untouched form as edited.
    if (!current.selection.isValid) return;
    final mapped = _absoluteSelection();
    if (mapped != null && mapped != current.selection) {
      _syncController(current.copyWith(selection: mapped));
    }
  }

  /// Rebuilds the document after an external write — an AI rewrite, a
  /// recovered draft, the sheet's undo. The engine's keyboard state is
  /// replaced with it; the controller already holds the truth.
  void _rebuildFromController() {
    final text = widget.controller.text;
    if (text == _knownText) {
      // Selection-only change: follow it in the document instead of
      // rebuilding, which would drop the composition and the scroll position.
      final selection = widget.controller.selection;
      if (selection.isValid) {
        final before = _composer.selection;
        _applySelection(selection);
        if (_composer.selection != before) _queueCaretReveal();
      }
      return;
    }
    _heightCache = null;
    setState(() {
      _tearDown(replacing: true);
      _build(text, widget.controller.selection);
    });
    _queueCaretReveal();
  }

  void _onControllerChanged() {
    if (_writingController) return;
    _rebuildFromController();
  }

  void _onDocumentChanged(DocumentChangeLog changeLog) {
    final text = _join(_document);
    if (text == _knownText) return;
    _knownText = text;
    _heightCache = null;
    _resolver.directions = _resolveDirections();
    if (_composer.selection == null && _focus.hasFocus) {
      // Undo can reset the composer to its checkpoint with no caret.
      final extent = widget.controller.selection.extentOffset;
      _applySelection(
        TextSelection.collapsed(
          offset: extent < 0 ? text.length : extent.clamp(0, text.length),
        ),
      );
    }
    _writeController(text);
    _queueCaretReveal();
    widget.onChanged?.call(text);
    if (_isField) setState(() {});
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
      previous = _NexDirectionResolver._strongDirection(node) ?? previous;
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

  void _onComposerChanged() {
    if (_rebuilding) return;
    final selection = _absoluteSelection();
    if (selection == null) {
      _selectionExpanded = false;
      return;
    }
    final expanded = !selection.isCollapsed;
    if (expanded && !_selectionExpanded) _askClipboard();
    _selectionExpanded = expanded;
    if (selection.end > widget.controller.text.length ||
        selection == widget.controller.selection) {
      return;
    }
    _syncController(widget.controller.value.copyWith(selection: selection));
  }

  void _onCompositionChanged() {
    if (_rebuilding) return;
    final current = widget.controller.value;
    final composing = _absoluteComposing();
    if (composing != current.composing &&
        composing.end <= current.text.length) {
      _syncController(current.copyWith(composing: composing));
    }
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
    _writingController = true;
    try {
      widget.controller.value = value;
    } finally {
      _writingController = false;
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

  static String _join(Document document) => document
      .map((node) => node is TextNode ? node.text.toPlainText() : '')
      .join('\n');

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
  (int?, int?) _offsetsOf(
    DocumentPosition first,
    DocumentPosition second, {
    bool range = false,
  }) {
    final sameNode = first.nodeId == second.nodeId;
    int? firstOffset;
    int? secondOffset;
    var offset = 0;
    for (final node in _document) {
      final length = node is TextNode ? node.text.length : 0;
      if (firstOffset == null && node.id == first.nodeId) {
        final text = node is TextNode ? node.text.toPlainText() : '';
        final position = first.nodePosition;
        final inParagraph = position is TextNodePosition
            ? nexSnapGrapheme(
                text,
                position.offset.clamp(0, length),
                upstream: range
                    ? true
                    : position.affinity == TextAffinity.upstream,
              )
            : 0;
        firstOffset = offset + inParagraph;
        if (sameNode) {
          final secondPosition = second.nodePosition;
          final secondInParagraph = secondPosition is TextNodePosition
              ? nexSnapGrapheme(
                  text,
                  secondPosition.offset.clamp(0, length),
                  upstream: range
                      ? false
                      : secondPosition.affinity == TextAffinity.upstream,
                )
              : 0;
          return (firstOffset, offset + secondInParagraph);
        }
      }
      if (secondOffset == null && node.id == second.nodeId) {
        final text = node is TextNode ? node.text.toPlainText() : '';
        final position = second.nodePosition;
        final inParagraph = position is TextNodePosition
            ? nexSnapGrapheme(
                text,
                position.offset.clamp(0, length),
                upstream: range
                    ? false
                    : position.affinity == TextAffinity.upstream,
              )
            : 0;
        secondOffset = offset + inParagraph;
      }
      if (firstOffset != null && secondOffset != null) {
        return (firstOffset, secondOffset);
      }
      offset += length + 1;
    }
    return (firstOffset, secondOffset);
  }

  @override
  Widget build(BuildContext context) => _buildEditor(context);
}
