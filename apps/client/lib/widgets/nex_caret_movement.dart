import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:nex_core/nex_core.dart';

/// Horizontal arrow keys that move where the eye moves.
///
/// Flutter moves the caret in *logical* order: the right arrow always moves
/// to the next character in the string, whichever way the characters are
/// drawn. That is correct for a left-to-right paragraph and backwards for a
/// right-to-left one: in «سلام» the next character is drawn to the left, so
/// the arrow labelled right moved the caret left, and the arrow labelled left
/// moved it right. Every platform's own text view moves by what is seen
/// instead, and so does this.
///
/// The movement is decided by the **laid-out caret geometry**, not by a guess
/// from the script. [RenderEditable.getLocalRectForCaret] says where each
/// candidate sits on screen, and [RenderEditable.getPositionForPoint] answers
/// which character is under a point — the same machinery selection handles
/// use. So a Persian paragraph, an English one, and an English word inside a
/// Persian sentence all move correctly, including the two visual positions a
/// caret can have where a right-to-left run meets a left-to-right one.
///
/// This is the part of AppFlowy's arrow-key handling that is worth having —
/// arrows follow reading direction — done from the framework's own layout
/// rather than from a per-block direction, which cannot see a run inside a
/// paragraph.
///
/// The framework still owns everything else about the keys: word and line
/// movement, vertical movement and every platform shortcut. Only the
/// one-character horizontal move — with Shift held or not — is handled here,
/// and only while the field itself holds the focus.
///
/// At the edge of a line there is no caret to the left or right to move to,
/// so the framework's own intent runs instead and crosses the line the way it
/// always has. Shift is the same move with the selection's other end held.
class NexVisualCaretKeys extends StatelessWidget {
  const NexVisualCaretKeys({super.key, required this.child});

  final Widget child;

  static const Map<ShortcutActivator, Intent> _shortcuts =
      <ShortcutActivator, Intent>{
        SingleActivator(LogicalKeyboardKey.arrowLeft): NexVisualCaretIntent(
          forward: false,
          expand: false,
        ),
        SingleActivator(LogicalKeyboardKey.arrowRight): NexVisualCaretIntent(
          forward: true,
          expand: false,
        ),
        SingleActivator(LogicalKeyboardKey.arrowLeft, shift: true):
            NexVisualCaretIntent(forward: false, expand: true),
        SingleActivator(LogicalKeyboardKey.arrowRight, shift: true):
            NexVisualCaretIntent(forward: true, expand: true),
      };

  @override
  Widget build(BuildContext context) => Shortcuts(
    shortcuts: _shortcuts,
    child: Actions(
      actions: <Type, Action<Intent>>{
        NexVisualCaretIntent: NexVisualCaretAction(),
      },
      child: child,
    ),
  );
}

/// A horizontal caret move toward the visual right or left.
@immutable
class NexVisualCaretIntent extends Intent {
  const NexVisualCaretIntent({required this.forward, required this.expand});

  /// Toward the right edge of the screen, not toward the end of the string.
  final bool forward;

  /// Keep the selection's anchor where it is and move its other end.
  final bool expand;
}

/// Moves the focused editor's caret by [nexVisualCaretTarget].
///
/// The field's own `EditableTextState` is found from the primary focus, which
/// is inside the field this widget wraps. Nothing is rebuilt and the keyboard
/// is not touched: the same editor keeps its focus and only its selection
/// moves, so a key repeat cannot make the field blink.
class NexVisualCaretAction extends Action<NexVisualCaretIntent> {
  @override
  Object? invoke(NexVisualCaretIntent intent) {
    final focusContext = FocusManager.instance.primaryFocus?.context;
    if (focusContext == null || !focusContext.mounted) return null;
    final state = focusContext.findAncestorStateOfType<EditableTextState>();
    if (state == null) return null;
    final editable = state.renderEditable;
    if (!editable.attached || !editable.hasSize) return null;
    final value = state.textEditingValue;
    final selection = value.selection;
    if (!selection.isValid || !state.widget.selectionEnabled) return null;
    if (value.composing.isValid && !value.composing.isCollapsed) {
      return Actions.maybeInvoke(
        focusContext,
        ExtendSelectionByCharacterIntent(
          forward: _logicalForward(state, intent.forward),
          collapseSelection: !intent.expand,
        ),
      );
    }

    // A plain arrow over a selection collapses it to the side the arrow
    // points at. Flutter collapses to the logical end, which in a
    // right-to-left paragraph is the *left* end of the selection — the
    // opposite side from the key that was pressed.
    if (!intent.expand && !selection.isCollapsed) {
      final edge = _visualSelectionEdge(
        editable,
        selection,
        forward: intent.forward,
      );
      if (edge != null) {
        _write(state, value, TextSelection.fromPosition(edge));
        return null;
      }
      // A selection that spans visual lines has no one side of the screen to
      // collapse toward: its start and end can both be on the right of one
      // line and the left of another. Collapse by reading order instead —
      // the framework's own collapse — with the visible direction mapped to
      // the logical one for this field's base direction.
      return Actions.maybeInvoke(
        focusContext,
        ExtendSelectionByCharacterIntent(
          forward: _logicalForward(state, intent.forward),
          collapseSelection: true,
        ),
      );
    }

    final target = nexVisualCaretTarget(
      editable,
      selection.extent,
      forward: intent.forward,
    );
    if (target == null) {
      // The line has no character in that direction. Let the framework
      // cross the line boundary, in the logical direction the visible one
      // means for a paragraph laid out this way.
      return Actions.maybeInvoke(
        focusContext,
        ExtendSelectionByCharacterIntent(
          forward: _logicalForward(state, intent.forward),
          collapseSelection: !intent.expand,
        ),
      );
    }
    _write(
      state,
      value,
      intent.expand
          ? selection.extendTo(target)
          : TextSelection.fromPosition(target),
    );
    return null;
  }

  void _write(
    EditableTextState state,
    TextEditingValue value,
    TextSelection selection,
  ) {
    // A visual move can land on a code-unit offset inside a grapheme cluster
    // (a Persian letter + harakah, an emoji ZWJ sequence). Snap the selection
    // to the same boundary the layout uses, so the next Backspace deletes a
    // whole character instead of cutting one in half.
    final text = value.text;
    final TextSelection snapped;
    if (selection.isCollapsed) {
      snapped = TextSelection.collapsed(
        offset: nexSnapGrapheme(
          text,
          selection.extentOffset,
          upstream: selection.affinity == TextAffinity.upstream,
        ),
        affinity: selection.affinity,
      );
    } else {
      final start = selection.start;
      final end = selection.end;
      final snappedStart = nexSnapGrapheme(text, start, upstream: true);
      final snappedEnd = nexSnapGrapheme(text, end, upstream: false);
      snapped = TextSelection(
        baseOffset: selection.baseOffset == start ? snappedStart : snappedEnd,
        extentOffset: selection.extentOffset == start
            ? snappedStart
            : snappedEnd,
        affinity: selection.affinity,
      );
    }
    state.userUpdateTextEditingValue(
      value.copyWith(selection: snapped),
      SelectionChangedCause.keyboard,
    );
  }

  /// The logical direction a visible move means for this field.
  ///
  /// Only used where the visible move has nowhere to go — the edge of a line
  /// — so the framework's own line crossing continues in reading order.
  bool _logicalForward(EditableTextState state, bool visualForward) {
    final rightToLeft = state.renderEditable.textDirection == TextDirection.rtl;
    return rightToLeft ? !visualForward : visualForward;
  }
}

/// The caret position one character to the visual right (or left) of [from].
///
/// Null when there is no caret on that side of the line: the edge of a
/// paragraph, an empty line, or a selection that ends there.
///
/// The answer comes from the laid-out text, so it is right for a right-to-left
/// paragraph, a left-to-right one, and every boundary between them. A caret
/// at the join of two directions has two visual positions; the one nearest
/// the move is chosen, which is the one the person sees the caret at.
///
/// A move stays on the line it started on. At a soft wrap the same logical
/// offset has a caret at the end of one line and at the start of the next, and
/// a horizontal move that took the farther one would jump a line without the
/// person asking. When there is no caret on this line in that direction, the
/// line's edge has been reached and the framework crosses it.
@visibleForTesting
TextPosition? nexVisualCaretTarget(
  RenderEditable editable,
  TextPosition from, {
  required bool forward,
}) {
  return nexVisualCaretInLayout(
    from,
    forward: forward,
    rectForCaret: editable.getLocalRectForCaret,
    positionAt: (point) =>
        editable.getPositionForPoint(editable.localToGlobal(point)),
  );
}

/// Steps to the next laid-out caret in either input engine.
TextPosition? nexVisualCaretInLayout(
  TextPosition from, {
  required bool forward,
  required Rect Function(TextPosition) rectForCaret,
  required TextPosition? Function(Offset) positionAt,
}) {
  final current = rectForCaret(from);
  if (!current.isFinite || current.height <= 0) return null;
  final y = current.center.dy;
  final originX = current.left;
  final direction = forward ? 1.0 : -1.0;
  final limit = math.max(96.0, current.height * 4);

  int? offsetAt(double distance) =>
      positionAt(Offset(originX + direction * distance, y))?.offset;

  // A wide glyph or tab can keep returning the original offset for many
  // pixels. Refine each observed transition so coarser probes still land on
  // the first caret, including narrow characters after wide ones.
  var previousDistance = 0.0;
  int? previousOffset = from.offset;
  for (var distance = 1.0; distance <= limit;) {
    final offset = offsetAt(distance);
    if (offset != previousOffset) {
      for (var probe = previousDistance + 1; probe <= distance; probe++) {
        final next = probe == distance ? offset : offsetAt(probe);
        if (next == previousOffset) continue;
        previousOffset = next;
        if (next == null || next == from.offset) continue;
        final target = _nearestCaret(
          rectForCaret,
          next,
          originX: originX,
          line: current,
          forward: forward,
        );
        if (target != null) return target;
      }
    }
    previousDistance = distance;
    distance += distance < 8
        ? 1
        : distance < 24
        ? 2
        : 4;
  }
  return null;
}

/// The word boundary nearest to [from] on screen in the move's direction,
/// or null when the line has none that way.
///
/// Word movement is the other horizontal move that used to run in logical
/// order while the plain arrow beside it ran visually. The boundaries come
/// from the layout's own word breaking — the platform's rules, right for
/// Persian and for identifiers like `flutter_test` — and the chosen one is
/// the nearest caret **on screen** in the direction of the move, on the line
/// the caret is already on.
///
/// The word under the caret and the words either side of it all contribute:
/// from the start of a word, the way back is the end of the word before,
/// which is not a boundary of the word under the caret. When no boundary
/// lies that way on this line, the line's visual edge has been reached and
/// the caller crosses it.
TextPosition? nexVisualWordInLayout(
  TextPosition from, {
  required bool forward,
  required int textLength,
  required TextRange Function(int offset) wordRangeAt,
  required Rect Function(TextPosition) rectForCaret,
}) {
  final origin = rectForCaret(from);
  if (!origin.isFinite || origin.height <= 0) return null;
  final candidates = <int>{};
  for (final probe in {from.offset, from.offset - 1, from.offset + 1}) {
    if (probe < 0 || probe > textLength) continue;
    final range = wordRangeAt(probe);
    if (range.start < 0 || range.end > textLength) continue;
    candidates
      ..add(range.start)
      ..add(range.end);
  }
  candidates.remove(from.offset);

  final onTheWay = <TextPosition>[];
  for (final offset in candidates) {
    for (final affinity in TextAffinity.values) {
      final rect = rectForCaret(
        TextPosition(offset: offset, affinity: affinity),
      );
      if (!rect.isFinite || rect.height <= 0 || !_sameLine(origin, rect)) {
        continue;
      }
      final towards = forward
          ? rect.left > origin.left + _epsilon
          : rect.left < origin.left - _epsilon;
      if (towards) {
        onTheWay.add(TextPosition(offset: offset, affinity: affinity));
      }
    }
  }
  if (onTheWay.isEmpty) return null;
  onTheWay.sort((a, b) {
    final ax = rectForCaret(a).left;
    final bx = rectForCaret(b).left;
    final byPlace = forward ? ax.compareTo(bx) : bx.compareTo(ax);
    if (byPlace != 0) return byPlace;
    // The same screen position from a boundary's two sides: the offset's own
    // caret is the one every other move expects to start from.
    return a.affinity == TextAffinity.downstream ? -1 : 1;
  });
  return onTheWay.first;
}

/// [offset] with the affinity that puts its caret nearest [originX], on the
/// side the move is going and on [line]. Null when neither affinity qualifies.
///
/// Both affinities matter only where directions or lines meet. A logical
/// boundary there has two places on screen — one at each end of the run, or
/// one at the end of a wrapped line and one at the start of the next — and
/// the person means the one the move is heading toward, on the line they are
/// already on.
TextPosition? _nearestCaret(
  Rect Function(TextPosition) rectForCaret,
  int offset, {
  required double originX,
  required Rect line,
  required bool forward,
}) {
  final downstream = rectForCaret(TextPosition(offset: offset));
  final upstream = rectForCaret(
    TextPosition(offset: offset, affinity: TextAffinity.upstream),
  );
  bool onTheWay(double x) =>
      forward ? x > originX + _epsilon : x < originX - _epsilon;
  final candidates = <({double x, TextPosition position})>[
    if (onTheWay(downstream.left) && _sameLine(line, downstream))
      (x: downstream.left, position: TextPosition(offset: offset)),
    if (onTheWay(upstream.left) && _sameLine(line, upstream))
      (
        x: upstream.left,
        position: TextPosition(offset: offset, affinity: TextAffinity.upstream),
      ),
  ];
  if (candidates.isEmpty) return null;
  candidates.sort((a, b) => forward ? a.x.compareTo(b.x) : b.x.compareTo(a.x));
  return candidates.first.position;
}

/// Whether [a] and [b] are drawn on the same visual line.
///
/// Caret rectangles are as tall as their line. The centres of two different
/// lines are at least half a line apart, so half the taller rectangle plus a
/// pixel for rounding is a bound the next line cannot fit inside.
bool _sameLine(Rect a, Rect b) {
  final tolerance = math.max(a.height, b.height) / 2 + 1.0;
  return (a.center.dy - b.center.dy).abs() <= tolerance;
}

const double _epsilon = 0.5;

/// The end of [selection] on the side [forward] points at, or null when the
/// selection spans visual lines and has no one side to collapse toward.
TextPosition? _visualSelectionEdge(
  RenderEditable editable,
  TextSelection selection, {
  required bool forward,
}) {
  return nexVisualSelectionInLayout(
    selection,
    forward: forward,
    rectForCaret: editable.getLocalRectForCaret,
  );
}

/// Resolves the visual edge of a selection in either input engine.
TextPosition? nexVisualSelectionInLayout(
  TextSelection selection, {
  required bool forward,
  required Rect Function(TextPosition) rectForCaret,
}) {
  List<({double x, Rect rect, TextPosition position})> candidatesFor(
    int offset,
  ) {
    final downstream = rectForCaret(TextPosition(offset: offset));
    final upstream = rectForCaret(
      TextPosition(offset: offset, affinity: TextAffinity.upstream),
    );
    return [
      if (downstream.isFinite && downstream.height > 0)
        (
          x: downstream.left,
          rect: downstream,
          position: TextPosition(offset: offset),
        ),
      if (upstream.isFinite && upstream.height > 0)
        (
          x: upstream.left,
          rect: upstream,
          position: TextPosition(
            offset: offset,
            affinity: TextAffinity.upstream,
          ),
        ),
    ];
  }

  final starts = candidatesFor(selection.start);
  final ends = candidatesFor(selection.end);
  // Find same-line affinity pairs first so a selection ending at a soft-wrap
  // boundary (whose downstream caret sits on the next line while its upstream
  // caret stays on the current line) is still recognized as single-line.
  ({double x, TextPosition position})? best;
  for (final s in starts) {
    for (final e in ends) {
      if (!_sameLine(s.rect, e.rect)) continue;
      final winner = forward ? (s.x >= e.x ? s : e) : (s.x <= e.x ? s : e);
      if (best == null || (forward ? winner.x > best.x : winner.x < best.x)) {
        best = (x: winner.x, position: winner.position);
      }
    }
  }
  return best?.position;
}
