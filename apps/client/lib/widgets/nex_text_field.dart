import 'dart:async';
import 'dart:ui' show BoxWidthStyle;

import 'package:flutter/cupertino.dart' show CupertinoTextSelectionControls;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:nex_core/nex_core.dart';
import 'package:nex_ui/nex_ui.dart';

import '../platform/image_clipboard.dart';
import 'line_hit.dart';
import 'nex_paragraph_editor.dart';
import 'text_format_menu.dart';

/// Shared input for prose and specialised fields (ADR-037).
///
/// Multiline prose uses one paragraph document and one Flutter IME client.
/// Fixed-direction input, code and private clipboard fields use Flutter's
/// native field with their own keyboard and clipboard policies.
class NexTextField extends StatefulWidget {
  const NexTextField({
    super.key,
    required this.controller,
    this.focusNode,
    this.decoration = const InputDecoration(),
    this.style,
    this.textDirection,
    this.monospace = false,
    this.minLines,
    this.maxLines,
    this.expands = false,
    this.autofocus = false,
    this.enabled = true,
    this.readOnly = false,
    this.keyboardType,
    this.textInputAction,
    this.textCapitalization = TextCapitalization.sentences,
    this.onChanged,
    this.inputFormatters,
    this.onSubmitted,
    this.maxLength,
    this.autocorrect = true,
    this.enableSuggestions = true,
    this.enableIMEPersonalizedLearning = true,
    this.formatting = false,
    this.onCopy,
    this.onImage,
  });

  final TextEditingController controller;
  final ValueChanged<KeyboardInsertedContent>? onImage;
  final FocusNode? focusNode;
  final InputDecoration decoration;
  final TextStyle? style;

  /// A direction the field keeps regardless of what is typed into it.
  ///
  /// Null lets each prose paragraph choose its own direction.
  final TextDirection? textDirection;

  /// Draw a fixed-width face. Code is not prose, and its width is part of
  /// how it reads.
  final bool monospace;

  final int? minLines;

  /// Null grows without limit.
  final int? maxLines;

  /// Fills the height it is given instead of sizing to its text.
  final bool expands;
  final bool autofocus;
  final bool enabled;
  final bool readOnly;

  /// The keys a field asks for.
  ///
  /// Null follows the field's shape: a single-line field gets the ordinary
  /// text keyboard, and a paragraph field the multiline one. Callers that
  /// need digits, a URL or an email address say so.
  final TextInputType? keyboardType;

  /// The keyboard's action key. Null is Done for one line and Newline for a
  /// paragraph, the same rule `TextField` applies, so a title can never grow
  /// a line break that it would then discard.
  final TextInputAction? textInputAction;
  final TextCapitalization textCapitalization;
  final ValueChanged<String>? onChanged;
  final List<TextInputFormatter>? inputFormatters;
  final ValueChanged<String>? onSubmitted;
  final int? maxLength;
  final bool autocorrect;
  final bool enableSuggestions;

  /// False for private fields — the vault — so the keyboard does not learn
  /// from them.
  final bool enableIMEPersonalizedLearning;

  /// Bold, italic and the rest on the selection menu — see
  /// `nexFormatContextMenuBuilder`.
  final bool formatting;

  /// Where Copy and Cut send the selected text instead of the clipboard —
  /// the vault's `PrivateClipboard`, which marks it sensitive and clears it.
  /// Null is the ordinary clipboard. With it set, Share is left off the
  /// selection menu, so what is copied privately cannot leave the app by
  /// the side door.
  final Future<void> Function(String text)? onCopy;

  @override
  State<NexTextField> createState() => _NexTextFieldState();
}

class _NexTextFieldState extends State<NexTextField> {
  /// The formatting menu, made once and kept.
  ///
  /// Not `nexFormatContextMenuBuilder(context)` in `build`: `EditableText`
  /// compares this builder against the previous one **by identity**, and a
  /// fresh closure every rebuild reads as a changed menu. Its answer to that
  /// is to dispose the selection overlay and make a new one after the next
  /// frame — and the selection handles, the magnifier and the toolbar live
  /// in that overlay, with their gesture recognizers. The sheets these fields
  /// sit in rebuild on every keystroke and every frame of the keyboard's
  /// animation, so a handle being dragged was torn away mid-drag.
  late final EditableTextContextMenuBuilder _formatMenu =
      nexFormatContextMenuBuilder(
        context,
        formatting: () => widget.formatting,
        imagePaste: _imagePaste,
      );

  bool get _allowsImages =>
      widget.onImage != null &&
      widget.onCopy == null &&
      widget.enabled &&
      !widget.readOnly;

  ContextMenuButtonItem? _imagePaste(EditableTextState state) {
    if (!_allowsImages || !hasDesktopImage) return null;
    final controller = widget.controller;
    return ContextMenuButtonItem(
      type: ContextMenuButtonType.paste,
      onPressed: () {
        if (!mounted ||
            !state.mounted ||
            !_allowsImages ||
            !identical(widget.controller, controller) ||
            !identical(state.widget.controller, controller)) {
          return;
        }
        state.hideToolbar(false);
        // Availability is only a hint. A new clipboard owner may have
        // replaced the image with ordinary text while the menu was open.
        if (!pasteDesktopImage(widget.onImage)) {
          unawaited(state.pasteText(SelectionChangedCause.toolbar));
        }
      },
    );
  }

  final _nativeKey = GlobalKey();

  bool _isSingleLine(NexTextField field) =>
      !field.expands && field.maxLines == 1;

  TextInputType _keyboardTypeOf(NexTextField field) =>
      field.keyboardType ??
      (_isSingleLine(field) ? TextInputType.text : TextInputType.multiline);

  TextInputAction _actionOf(NexTextField field) =>
      field.textInputAction ??
      (!_isSingleLine(field) &&
              _keyboardTypeOf(field) == TextInputType.multiline
          ? TextInputAction.newline
          : TextInputAction.done);

  bool _usesParagraphs(NexTextField field) =>
      !_isSingleLine(field) &&
      field.textDirection == null &&
      !field.monospace &&
      field.onCopy == null &&
      _keyboardTypeOf(field) == TextInputType.multiline &&
      (field.inputFormatters?.isEmpty ?? true);

  @override
  void didUpdateWidget(NexTextField oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (_usesParagraphs(oldWidget) &&
        !_usesParagraphs(widget) &&
        widget.focusNode?.hasFocus == true) {
      // The capture composer keeps its FocusNode when switching to Code.
      // EditableText needs an explicit request because focus was already
      // granted, so it won't get a second focus-change notification.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted || widget.focusNode?.hasFocus != true) return;
        _editable(_nativeKey.currentContext as Element?)?.requestKeyboard();
      });
    }
  }

  EditableTextState? _editable(Element? element) {
    if (element is StatefulElement && element.state is EditableTextState) {
      return element.state as EditableTextState;
    }
    EditableTextState? found;
    element?.visitChildren((child) {
      found ??= _editable(child);
    });
    return found;
  }

  Offset? _down;

  // Run only for a recognized tap, after Flutter's own gesture handler.
  // Long press, selection drag and composition stay with EditableText.
  void _resolveTap() {
    final point = _down;
    _down = null;
    final state = _editable(_nativeKey.currentContext as Element?);
    if (point == null || state == null) return;
    final value = state.textEditingValue;
    if (!value.selection.isCollapsed ||
        !value.composing.isCollapsed ||
        value.text.isEmpty) {
      return;
    }
    _correctHit(state, point);
  }

  late final _materialHandles = _MaterialHandles(_drag);
  late final _cupertinoHandles = _CupertinoHandles(_drag);

  void _drag(PointerMoveEvent event) {
    // Let the framework resolve the line, handle crossing and scrolling.
    // Only reconsider the horizontal hit of the endpoint it actually moved.
    scheduleMicrotask(() {
      if (!mounted) return;
      final state = _editable(_nativeKey.currentContext as Element?);
      if (state == null || !state.mounted) return;
      final value = state.textEditingValue;
      final selection = value.selection;
      if (!selection.isValid ||
          !value.composing.isCollapsed ||
          value.text.isEmpty) {
        return;
      }
      final render = state.renderEditable;
      final points = render.getEndpointsForSelection(selection);
      if (points.isEmpty) return;
      final local = render.globalToLocal(event.position);
      final closest = points.reduce(
        (a, b) =>
            (a.point - local).distanceSquared <
                (b.point - local).distanceSquared
            ? a
            : b,
      );
      final point = render.localToGlobal(
        Offset(local.dx, closest.point.dy - render.preferredLineHeight / 2),
      );
      _correctHit(state, point, drag: true);
    });
  }

  void _correctHit(EditableTextState state, Offset point, {bool drag = false}) {
    final render = state.renderEditable;
    final value = state.textEditingValue;
    final hit = render.getPositionForPoint(point);
    if (hit.offset < 0 || hit.offset > value.text.length) return;
    final result = nexLineHit(
      text: value.text,
      point: render.globalToLocal(point),
      hit: hit,
      direction: render.textDirection,
      line: render.getLineAtOffset(hit),
      bounds: (start, end) {
        final boxes = render.getBoxesForSelection(
          TextSelection(baseOffset: start, extentOffset: end),
        );
        if (boxes.isEmpty) return Rect.zero;
        return boxes
            .map((b) => b.toRect())
            .reduce((a, b) => a.expandToInclude(b));
      },
      caret: render.getLocalRectForCaret,
    );
    if (result == hit) return;
    final old = value.selection;
    TextSelection selection;
    if (old.isCollapsed) {
      selection = TextSelection.fromPosition(result);
    } else if (drag && old.extentOffset == hit.offset) {
      selection = old.copyWith(
        extentOffset: result.offset,
        affinity: result.affinity,
      );
    } else if (drag && old.baseOffset == hit.offset) {
      selection = old.copyWith(baseOffset: result.offset);
    } else {
      return;
    }
    if (selection == old ||
        (!old.isCollapsed &&
            (selection.isCollapsed ||
                selection.isNormalized != old.isNormalized))) {
      return;
    }
    state.userUpdateTextEditingValue(
      value.copyWith(selection: selection),
      drag ? SelectionChangedCause.drag : SelectionChangedCause.tap,
    );
  }

  @override
  Widget build(BuildContext context) {
    if (!_usesParagraphs(widget)) {
      final child = _flutter(context);
      if (!_allowsImages) {
        return child;
      }
      return Shortcuts(
        shortcuts: {
          const SingleActivator(LogicalKeyboardKey.keyV, control: true):
              const PasteTextIntent(SelectionChangedCause.keyboard),
        },
        child: Actions(
          actions: {
            PasteTextIntent: CallbackAction<PasteTextIntent>(
              onInvoke: (intent) {
                if (!pasteDesktopImage(widget.onImage)) {
                  final state = _editable(
                    _nativeKey.currentContext as Element?,
                  );
                  unawaited(state?.pasteText(intent.cause));
                }
                return null;
              },
            ),
          },
          child: child,
        ),
      );
    }

    return NexParagraphEditor(
      onImage: widget.onImage,
      controller: widget.controller,
      focusNode: widget.focusNode,
      asField: true,
      style: widget.style,
      decoration: widget.decoration,
      minLines: widget.minLines,
      maxLines: widget.maxLines,
      expands: widget.expands,
      autofocus: widget.autofocus,
      enabled: widget.enabled,
      readOnly: widget.readOnly,
      keyboardType: _keyboardTypeOf(widget),
      textInputAction: _actionOf(widget),
      textCapitalization: widget.textCapitalization,
      onChanged: widget.onChanged,
      onSubmitted: widget.onSubmitted,
      maxLength: widget.maxLength,
      autocorrect: widget.autocorrect,
      enableSuggestions: widget.enableSuggestions,
      enableIMEPersonalizedLearning: widget.enableIMEPersonalizedLearning,
      formatting: widget.formatting,
    );
  }

  Widget _flutter(BuildContext context) {
    final monoStyle = widget.monospace
        ? NexCodeText.monospaceStyle(
            widget.style ?? Theme.of(context).textTheme.bodyLarge,
          )
        : widget.style;
    Widget field(TextDirection? direction) => TextField(
      key: _nativeKey,
      contentInsertionConfiguration: _allowsImages
          ? ContentInsertionConfiguration(
              allowedMimeTypes: imagePasteTypes,
              onContentInserted: widget.onImage!,
            )
          : null,
      onTap: _resolveTap,
      selectionControls: switch (Theme.of(context).platform) {
        TargetPlatform.android || TargetPlatform.fuchsia => _materialHandles,
        TargetPlatform.iOS => _cupertinoHandles,
        _ => null,
      },
      controller: widget.controller,
      focusNode: widget.focusNode,
      // A fixed-direction field's hint is laid out on the side its text
      // starts, not on the interface's side. `InputDecorator` reads this
      // instead of the ambient direction for exactly that reason. Preserve an
      // explicit hintTextDirection when the caller provided one.
      decoration:
          direction == null || widget.decoration.hintTextDirection != null
          ? widget.decoration
          : widget.decoration.copyWith(hintTextDirection: direction),
      style: monoStyle,
      minLines: widget.expands ? null : widget.minLines,
      maxLines: widget.expands ? null : widget.maxLines,
      expands: widget.expands,
      autofocus: widget.autofocus,
      enabled: widget.enabled,
      readOnly: widget.readOnly,
      keyboardType: _keyboardTypeOf(widget),
      textInputAction: _actionOf(widget),
      textCapitalization: widget.textCapitalization,
      onChanged: widget.onChanged,
      inputFormatters: widget.inputFormatters,
      onSubmitted: widget.onSubmitted,
      maxLength: widget.maxLength,
      autocorrect: widget.autocorrect,
      enableSuggestions: widget.monospace ? false : widget.enableSuggestions,
      // Code is not prose: the keyboard must not turn two hyphens into a
      // dash or straight quotes into curly ones while the person types.
      smartDashesType: widget.monospace ? SmartDashesType.disabled : null,
      smartQuotesType: widget.monospace ? SmartQuotesType.disabled : null,
      enableIMEPersonalizedLearning: widget.enableIMEPersonalizedLearning,
      textDirection: direction,
      textAlign: TextAlign.start,
      textAlignVertical: widget.expands ? TextAlignVertical.top : null,
      // The default paints a double-tapped word's highlight out to the end
      // of the line on right-to-left text.
      selectionWidthStyle: BoxWidthStyle.tight,
      // The handles and the lens are the framework's own — on Android and
      // iOS, from the same laid-out paragraph the field draws. Stated rather
      // than inherited because 2.9.4 removed the native bridge the old
      // editor needed, and a later edit that disables the lens should be
      // visible here. See [NexVisualCaretKeys] for the arrows.
      magnifierConfiguration: TextMagnifier.adaptiveMagnifierConfiguration,
      contextMenuBuilder: widget.onCopy != null
          ? _privateMenu
          : widget.formatting || _allowsImages
          ? _formatMenu
          : nexReadingMenu,
    );
    return NexAutoDirection(
      controller: widget.controller,
      direction: widget.textDirection,
      builder: (context, direction) => NexVisualCaretKeys(
        child: Listener(
          onPointerDown: (event) => _down = event.position,
          child: field(direction),
        ),
      ),
    );
  }

  Widget _privateMenu(BuildContext context, EditableTextState state) =>
      nexPrivateSelectionMenu(
        state,
        copy: widget.onCopy!,
        onChanged: (text) => widget.onChanged?.call(text),
        canCut: () => mounted && widget.enabled && !widget.readOnly,
      );
}

/// Keep private fields' menu limited to editing commands. Copy and Cut use
/// the caller's private clipboard, including its Android sensitive-clip flag.
Widget nexPrivateSelectionMenu(
  EditableTextState state, {
  required Future<void> Function(String) copy,
  required ValueChanged<String> onChanged,
  required bool Function() canCut,
}) => AdaptiveTextSelectionToolbar.buttonItems(
  anchors: state.contextMenuAnchors,
  buttonItems: [
    for (final item in state.contextMenuButtonItems)
      if (item.type == ContextMenuButtonType.copy ||
          item.type == ContextMenuButtonType.cut)
        ContextMenuButtonItem(
          type: item.type,
          label: item.label,
          onPressed: () {
            if (!state.mounted) return;
            state.hideToolbar();
            unawaited(
              nexPrivateCopy(
                state.widget.controller,
                copy,
                cut: item.type == ContextMenuButtonType.cut,
                onChanged: onChanged,
                canCut: canCut,
              ),
            );
          },
        )
      else if (item.type == ContextMenuButtonType.paste ||
          item.type == ContextMenuButtonType.selectAll)
        item,
  ],
);

/// Copies the selection in [controller] through [copy], and for a cut takes
/// it out of the text once the copy has gone through. The text is left as
/// it was when the copy fails, or when the text changed in the meantime.
Future<void> nexPrivateCopy(
  TextEditingController controller,
  Future<void> Function(String text) copy, {
  required bool cut,
  ValueChanged<String>? onChanged,
  TextSelection? selection,
  bool Function()? canCut,
}) async {
  final value = controller.value;
  final range = selection ?? value.selection;
  if (!range.isValid || range.isCollapsed || range.end > value.text.length) {
    return;
  }
  // Copy and cut whole grapheme clusters. A selection that begins inside a
  // Persian letter + harakah or an emoji sequence must not leave half a
  // character in the private note.
  final start = nexSnapGrapheme(value.text, range.start, upstream: true);
  final end = nexSnapGrapheme(value.text, range.end, upstream: false);
  try {
    await copy(value.text.substring(start, end));
  } catch (_) {
    return;
  }
  if (!cut || canCut?.call() == false) return;
  final current = controller.value;
  if (current.text != value.text ||
      current.selection != value.selection ||
      (current.composing != value.composing &&
          !current.composing.isCollapsed)) {
    return;
  }
  final text = value.text.substring(0, start) + value.text.substring(end);
  controller.value = TextEditingValue(
    text: text,
    selection: TextSelection.collapsed(offset: start),
  );
  onChanged?.call(text);
}

/// Gives a message composer the same corner in every themed field state.
InputDecoration nexComposerDecoration(
  BuildContext context, {
  required String hint,
  Color? fill,
  String? counterText,
}) {
  final decoration = Theme.of(context).inputDecorationTheme;
  InputBorder? rounded(InputBorder? border) => border is OutlineInputBorder
      ? border.copyWith(
          borderRadius: const BorderRadius.all(Radius.circular(NexRadius.xl)),
        )
      : border;

  return InputDecoration(
    hintText: hint,
    counterText: counterText,
    filled: fill != null,
    fillColor: fill,
    border: rounded(decoration.border),
    enabledBorder: rounded(decoration.enabledBorder),
    focusedBorder: rounded(decoration.focusedBorder),
    disabledBorder: rounded(decoration.disabledBorder),
    errorBorder: rounded(decoration.errorBorder),
    focusedErrorBorder: rounded(decoration.focusedErrorBorder),
    contentPadding: const EdgeInsets.symmetric(
      horizontal: NexSpacing.md,
      vertical: NexSpacing.sm,
    ),
  );
}

class _MaterialHandles extends MaterialTextSelectionControls
    with TextSelectionHandleControls {
  _MaterialHandles(this.onMove);
  final void Function(PointerMoveEvent) onMove;
  @override
  Widget buildHandle(
    BuildContext context,
    TextSelectionHandleType type,
    double textHeight, [
    VoidCallback? onTap,
  ]) => Listener(
    onPointerMove: onMove,
    child: super.buildHandle(context, type, textHeight, onTap),
  );
}

class _CupertinoHandles extends CupertinoTextSelectionControls
    with TextSelectionHandleControls {
  _CupertinoHandles(this.onMove);
  final void Function(PointerMoveEvent) onMove;
  @override
  Widget buildHandle(
    BuildContext context,
    TextSelectionHandleType type,
    double textHeight, [
    VoidCallback? onTap,
  ]) => Listener(
    onPointerMove: onMove,
    child: super.buildHandle(context, type, textHeight, onTap),
  );
}
