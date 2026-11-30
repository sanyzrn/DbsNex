/// Grapheme-cluster boundaries for plain text.
///
/// A Dart `String` is a sequence of UTF-16 code units, but a person reads and
/// edits *grapheme clusters*: a Persian letter with its harakah, an emoji with
/// a skin-tone modifier, a family emoji joined with ZWJ, a flag made of two
/// regional indicators. An offset that is valid as a code-unit index can sit
/// inside one of those clusters. Inserting or deleting at such an offset does
/// not edit a character — it cuts one in half, and the leftover combining mark
/// or lone surrogate is what an unreadable glyph (or a `TextSpan` argument
/// error) looks like on screen.
///
/// These helpers are the single place that answers "is this offset a boundary,
/// and if not, which end of the cluster is it?" for the editor and for the
/// plain-text formatting commands. They use the same `characters` package the
/// editing stack uses, so the answer agrees with `String.characters`.
///
/// All offsets are UTF-16 code-unit offsets, because that is what
/// `TextPosition`, `TextSelection` and `AttributedText` use. A surrogate pair
/// is two code units but one cluster; the helpers never return an offset
/// between the two.
library;

import 'package:characters/characters.dart';

/// The boundary of the grapheme cluster that contains [offset].
///
/// Returns [offset] unchanged when it is already a boundary. When [offset]
/// sits inside a cluster, returns the cluster's start for `upstream: true` and
/// its end for `upstream: false`. Offsets outside the string are clamped.
///
/// The affinity chooses which side of the cluster the caller means. A caret
/// mapped from a visual position normally carries one; a caller that has no
/// better answer should pass `upstream: false`, which keeps insertion from
/// splitting the cluster.
int nexSnapGrapheme(String text, int offset, {required bool upstream}) {
  if (offset <= 0) return 0;
  if (offset >= text.length) return text.length;

  // `CharacterRange.at(text, offset, offset)` is empty at a boundary. Inside a
  // cluster it expands to the whole cluster, and its before/after lengths give
  // the cluster's code-unit bounds without walking the string.
  final range = CharacterRange.at(text, offset, offset);
  if (range.isEmpty) return offset;
  return upstream
      ? range.stringBeforeLength
      : text.length - range.stringAfterLength;
}

/// The start of the grapheme cluster that ends at or contains [offset].
///
/// This is the deletion bound for Backspace: at a boundary it is the start of
/// the cluster before the caret; inside a cluster it is that cluster's start,
/// so the whole cluster is deleted rather than cut in half.
int nexPreviousGraphemeStart(String text, int offset) {
  if (offset <= 0) return 0;
  if (offset > text.length) offset = text.length;
  final range = CharacterRange.at(text, offset - 1, offset);
  return range.stringBeforeLength;
}

/// The end of the grapheme cluster that starts at or contains [offset].
///
/// This is the deletion bound for Delete: at a boundary it is the end of the
/// cluster after the caret; inside a cluster it is that cluster's end.
int nexNextGraphemeEnd(String text, int offset) {
  if (offset >= text.length) return text.length;
  if (offset < 0) offset = 0;
  final range = CharacterRange.at(text, offset, offset + 1);
  return text.length - range.stringAfterLength;
}

/// Whether [offset] is a grapheme-cluster boundary in [text].
bool nexIsGraphemeBoundary(String text, int offset) =>
    offset < 0 ||
    offset >= text.length ||
    CharacterRange.at(text, offset, offset).isEmpty;
