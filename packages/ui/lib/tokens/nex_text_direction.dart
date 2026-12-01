import 'package:flutter/material.dart';

import '../widgets/nex_selectable_lines.dart';
import '../widgets/nex_selection_menu.dart';

/// The direction a piece of user text should be laid out in.
///
/// The app's own direction follows the *interface* language, so a Persian note
/// captured while the UI is in English used to render left-aligned even though
/// its glyphs shaped correctly — the text was right in itself and wrong on the
/// page. Direction here is a property of the content, not of the locale.
///
/// **The first strong character decides, and nothing after it.** This used to
/// ask `Bidi.detectRtlDirectionality`, which counts: it answers "right to
/// left" once enough of the string is right-to-left, on a ratio. That is a
/// reasonable guess about a finished sentence and the wrong question entirely
/// about one being typed, because the answer changes underneath the writer.
/// Start a note in English, add Persian, and at some unannounced keystroke the
/// whole box — English included — swung to the right. The same note then
/// landed on the timeline aligned one way or the other depending on how much
/// of each language it happened to contain.
///
/// First-strong is the rule Unicode itself specifies for this (UAX #9, P2/P3)
/// and what `dir="auto"` does on the web. Its virtue here is not accuracy so
/// much as *stability*: once the first letter is down the answer is fixed, so
/// nothing moves while you write.
///
/// Returns null when the text carries no strong directional character (a photo
/// note, a number, an empty body), leaving the ambient direction in place.
TextDirection? nexDirectionOf(String? text) {
  final value = text;
  if (value == null || value.isEmpty) return null;
  return _firstStrongDirectionIn(value, 0, value.length);
}

/// The direction a finished block of text reads in: whichever script its own
/// words are mostly written in.
///
/// [nexDirectionOf] answers from the first strong character, and that stays
/// the right rule for a field being typed into: once the first letter is down
/// the answer cannot move underneath the writer. It is the wrong rule for a
/// block that is already written. «Nex را باز کن و یادداشت را بخوان» opens
/// with an English product name and is a Persian sentence; the first-strong
/// answer lays it out left to right, so the paragraph sits on the wrong side
/// of a Persian page. Counting puts it back where it belongs.
///
/// The count is of letters, not of characters: digits, punctuation, spaces,
/// URLs and emoji carry no direction and are skipped, exactly as they are by
/// [nexDirectionOf]. Combining marks and Arabic-Indic digits are neutral for
/// the same reasons spelled out on [_directionOfRune].
///
/// A tie falls back to the first strong character, so the answer is still
/// decided by the text alone and still stable for the same words. Returns
/// null when the text carries no strong character at all — a number, an
/// empty block, a line of punctuation — which leaves the caller's direction
/// in place.
TextDirection? nexDominantDirectionOf(String? text) {
  final value = text;
  if (value == null || value.isEmpty) return null;
  var rightToLeft = 0;
  var leftToRight = 0;
  TextDirection? firstStrong;
  for (final rune in value.runes) {
    final direction = _directionOfRune(rune);
    if (direction == null) continue;
    firstStrong ??= direction;
    if (direction == TextDirection.rtl) {
      rightToLeft++;
    } else {
      leftToRight++;
    }
  }
  if (rightToLeft == leftToRight) return firstStrong;
  return rightToLeft > leftToRight ? TextDirection.rtl : TextDirection.ltr;
}

/// The paragraph a caret is in: its bounds and its own direction.
///
/// [start] is the offset of the paragraph's first character and [end] the
/// offset of the newline that ends it — the text's length for the last one.
/// A caret on a newline belongs to the paragraph before it, as it always has,
/// so [end] is a caret position this paragraph owns too.
///
/// [direction] is the paragraph's own first strong letter and, when it
/// carries none — it is empty, or a number, or punctuation — the nearest
/// paragraph before it that does, then the nearest after, so the answer does
/// not flip while a paragraph is still being started. Null only when no
/// paragraph in the field carries a direction at all.
///
/// The bounds are part of the answer because a field can hold onto them: a
/// selection dragged inside one paragraph asks the same question again and
/// again, and a caller that knows the paragraph has not changed does not need
/// to scan for it. That is what keeps a handle drag free of the note's length
/// — see `NexAutoDirection`.
typedef NexCaretParagraph = ({int start, int end, TextDirection? direction});

/// The paragraph [caret] is in, and the direction it should be laid out in.
///
/// This is the editing twin of [nexDirectionOf]: reading asks a finished
/// block of text for one direction, and editing asks the paragraph the caret
/// is in for the direction the field should lay out in. It is also the rule
/// Android's own editor gave every paragraph (`TEXT_DIRECTION_FIRST_STRONG`,
/// resolved per paragraph, alignment to the paragraph's own start), which a
/// single `TextField` cannot reproduce for a whole field at once — so the
/// field follows the paragraph being written, and every paragraph is right
/// in its turn.
///
/// Only the caret's paragraph and the neighbours it falls back through are
/// read. It used to build the start offset of every paragraph first, which
/// made a keystroke in a long note cost the note's whole length; a paragraph
/// is found by the two newlines around it instead, and the text between them
/// is scanned once.
NexCaretParagraph nexCaretParagraphOf(String text, int caret) {
  if (text.isEmpty) return (start: 0, end: 0, direction: null);
  final offset = caret.clamp(0, text.length);
  final start = offset == 0 ? 0 : text.lastIndexOf('\n', offset - 1) + 1;
  final stop = text.indexOf('\n', start);
  final end = stop < 0 ? text.length : stop;
  final own = _firstStrongDirectionIn(text, start, end);
  if (own != null) return (start: start, end: end, direction: own);

  // Backwards first, then forwards: a paragraph being started reads as a
  // continuation of the one above it, and only the first paragraph of a
  // field takes its direction from below.
  var previousEnd = start - 1;
  while (previousEnd >= 0) {
    final previousStart = previousEnd == 0
        ? 0
        : text.lastIndexOf('\n', previousEnd - 1) + 1;
    final direction = _firstStrongDirectionIn(text, previousStart, previousEnd);
    if (direction != null) {
      return (start: start, end: end, direction: direction);
    }
    previousEnd = previousStart - 1;
  }

  var nextStart = end + 1;
  while (nextStart <= text.length) {
    final stop = text.indexOf('\n', nextStart);
    final nextEnd = stop < 0 ? text.length : stop;
    final direction = _firstStrongDirectionIn(text, nextStart, nextEnd);
    if (direction != null) {
      return (start: start, end: end, direction: direction);
    }
    if (nextEnd >= text.length) break;
    nextStart = nextEnd + 1;
  }
  return (start: start, end: end, direction: null);
}

/// The direction of the paragraph a caret is in.
///
/// See [nexCaretParagraphOf] for the rule and the bounds.
TextDirection? nexCaretDirectionOf(String text, int caret) =>
    nexCaretParagraphOf(text, caret).direction;

/// The direction of the first strong character in `text[start, stop)`, or
/// null when that range carries none.
///
/// Reads code units in place: no substring is made, so a paragraph of any
/// length costs nothing beyond the characters until its first strong letter.
/// A surrogate pair is read as the one rune it is; a lone surrogate carries
/// no direction.
TextDirection? _firstStrongDirectionIn(String text, int start, int stop) {
  for (var i = start; i < stop; i++) {
    final unit = text.codeUnitAt(i);
    if (unit >= 0xD800 && unit <= 0xDBFF) {
      if (i + 1 < stop) {
        final low = text.codeUnitAt(i + 1);
        if (low >= 0xDC00 && low <= 0xDFFF) {
          final rune = 0x10000 + ((unit - 0xD800) << 10) + (low - 0xDC00);
          i += 1;
          final direction = _directionOfRune(rune);
          if (direction != null) return direction;
        }
      }
      continue;
    }
    if (unit >= 0xDC00 && unit <= 0xDFFF) continue;
    final direction = _directionOfRune(unit);
    if (direction != null) return direction;
  }
  return null;
}

/// The direction one character carries, or null if it carries none.
///
/// Neutral characters — digits, punctuation, spaces, emoji — deliberately
/// answer null rather than "left to right": "12:30" is not an English string,
/// and forcing it would misplace it inside a right-to-left card.
TextDirection? _directionOfRune(int rune) {
  // Arabic-Indic and Persian digits, and the number signs that go with them.
  //
  // They live inside the Arabic block, so the range below swept them up as
  // strong right-to-left — which contradicted the paragraph above this
  // function ("a number… leaves the ambient direction in place") and UAX #9
  // itself: P2 looks only at *strong* characters, and Unicode gives these
  // bidi class AN or EN. `"۱۲۳ abc"` is a left-to-right string that answered
  // rtl purely because its first character was a Persian digit, and a phone
  // number or a price at the start of a note flipped the whole paragraph in
  // the English UI. In the Persian one the ambient was already rtl, which is
  // why this went unnoticed.
  //
  // The explicit direction marks come first, because they exist for exactly
  // this question. LRM and RLM are invisible characters whose whole job is
  // to say "left to right" or "right to left" — other apps insert them to
  // pin a paragraph's direction, and pasted text often starts with one. LRM
  // sits outside every range below and was ignored; RLM and ALM were
  // answered only by accident of where they live.
  if (rune == 0x200E) return TextDirection.ltr; // LEFT-TO-RIGHT MARK
  if (rune == 0x200F || rune == 0x061C) return TextDirection.rtl; // RLM, ALM

  // Then the characters inside the right-to-left blocks that are not strong
  // at all, which the range below would otherwise sweep up as rtl.
  //
  // This used to say the combining marks could be left out because "none of
  // them can legitimately begin a string". An independent audit supplied the
  // case: text pasted from elsewhere can begin with a harakah or an Arabic
  // comma, and `، hello` answered rtl, laying an English sentence out right
  // to left. UAX #9 gives the comma class CS and the marks class NSM; P2
  // skips both, and so does this now.
  if (rune == 0x060C || // ARABIC COMMA (CS)
      (rune >= 0x0591 && rune <= 0x05BD) || // Hebrew points and accents
      rune == 0x05BF ||
      rune == 0x05C1 ||
      rune == 0x05C2 ||
      rune == 0x05C4 ||
      rune == 0x05C5 ||
      rune == 0x05C7 ||
      (rune >= 0x0610 && rune <= 0x061A) || // Arabic honorific marks
      (rune >= 0x064B && rune <= 0x065F) || // harakat: fatha, damma, kasra…
      rune == 0x0670 || // superscript alef
      rune == 0x0609 || // ARABIC-INDIC PER MILLE SIGN (ET)
      rune == 0x060A || // ARABIC-INDIC PER TEN THOUSAND SIGN (ET)
      (rune >= 0x06D6 && rune <= 0x06DC) || // Quranic annotation marks
      (rune >= 0x06DF && rune <= 0x06E4) ||
      rune == 0x06E9 || // ARABIC PLACE OF SAJDAH (ON)
      rune == 0x06E7 ||
      rune == 0x06E8 ||
      (rune >= 0x06EA && rune <= 0x06ED)) {
    return null;
  }

  if ((rune >= 0x0660 && rune <= 0x0669) || // Arabic-Indic digits ٠-٩
      (rune >= 0x06F0 && rune <= 0x06F9) || // Persian digits ۰-۹
      (rune >= 0x0600 && rune <= 0x0605) || // Arabic number signs
      (rune >= 0x066A && rune <= 0x066C) || // percent, decimal, thousands
      rune == 0x06DD) {
    return null;
  }
  // Hebrew, Arabic, Syriac, Thaana, NKo, Samaritan, Mandaic and the Arabic
  // presentation forms.
  if ((rune >= 0x0590 && rune <= 0x08FF) ||
      (rune >= 0xFB1D && rune <= 0xFDFF) ||
      (rune >= 0xFE70 && rune <= 0xFEFF)) {
    return TextDirection.rtl;
  }
  // The right-to-left scripts written outside the Arabic and Hebrew blocks.
  // They used to answer null — "no direction" — so a note opening in Adlam,
  // Yezidi, Phoenician or an Arabic mathematical letter inherited the
  // interface's direction instead of its own. The ranges are scripts, not a
  // blanket range, because the same planes hold left-to-right scripts
  // (Cypriot, Linear B, Deseret) that must not be swept in.
  if ((rune >= 0x10840 && rune <= 0x1085F) || // Imperial Aramaic
      (rune >= 0x10860 && rune <= 0x1087F) || // Palmyrene
      (rune >= 0x10880 && rune <= 0x108AF) || // Nabataean
      (rune >= 0x108E0 && rune <= 0x108FF) || // Hatran
      (rune >= 0x10900 && rune <= 0x1091F) || // Phoenician
      (rune >= 0x10920 && rune <= 0x1093F) || // Lydian
      (rune >= 0x10A00 && rune <= 0x10A5F) || // Kharoshthi
      (rune >= 0x10A60 && rune <= 0x10A7F) || // Old South Arabian
      (rune >= 0x10A80 && rune <= 0x10A9F) || // Old North Arabian
      (rune >= 0x10AC0 && rune <= 0x10AFF) || // Manichaean
      (rune >= 0x10B00 && rune <= 0x10B3F) || // Avestan
      (rune >= 0x10B40 && rune <= 0x10B5F) || // Inscriptional Parthian
      (rune >= 0x10B60 && rune <= 0x10B7F) || // Inscriptional Pahlavi
      (rune >= 0x10B80 && rune <= 0x10BAF) || // Psalter Pahlavi
      (rune >= 0x10C00 && rune <= 0x10C4F) || // Old Turkic
      (rune >= 0x10C80 && rune <= 0x10CFF) || // Old Hungarian
      (rune >= 0x10D00 && rune <= 0x10D3F) || // Hanifi Rohingya
      (rune >= 0x10E80 && rune <= 0x10EBF) || // Yezidi
      (rune >= 0x10EC0 && rune <= 0x10EFF) || // Arabic Extended-C
      (rune >= 0x10F00 && rune <= 0x10F2F) || // Old Sogdian
      (rune >= 0x10F30 && rune <= 0x10F6F) || // Sogdian
      (rune >= 0x10FB0 && rune <= 0x10FDF) || // Chorasmian
      (rune >= 0x10FE0 && rune <= 0x10FFF) || // Elymaic
      (rune >= 0x1E800 && rune <= 0x1E8DF) || // Mende Kikakui
      (rune >= 0x1E900 && rune <= 0x1E95F) || // Adlam
      (rune >= 0x1EE00 && rune <= 0x1EEFF)) {
    // Arabic mathematical alphabetic symbols
    return TextDirection.rtl;
  }
  // Latin, then Latin supplements and IPA, then Greek/Cyrillic/Armenian.
  if ((rune >= 0x0041 && rune <= 0x005A) ||
      (rune >= 0x0061 && rune <= 0x007A) ||
      (rune >= 0x00C0 && rune <= 0x02AF) ||
      (rune >= 0x0370 && rune <= 0x058F)) {
    return TextDirection.ltr;
  }
  // Devanagari through Greek Extended, then CJK and Hangul.
  if ((rune >= 0x0900 && rune <= 0x1FFF) ||
      (rune >= 0x2E80 && rune <= 0xD7FF)) {
    return TextDirection.ltr;
  }
  return null;
}

/// Lays [child] out in the direction [text] itself implies.
///
/// A no-op when the text has no direction of its own.
class NexTextDirection extends StatelessWidget {
  const NexTextDirection({super.key, required this.text, required this.child});

  final String? text;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final direction = nexDirectionOf(text);
    if (direction == null) return child;
    return Directionality(textDirection: direction, child: child);
  }
}

/// A clamped preview of lines in more than one direction.
///
/// Each line keeps its own direction, and the row budget is handed out in
/// reading order: the first line takes as many rows as it wraps to, the next
/// whatever is left, and so on — measured, not guessed, so a long first
/// paragraph fills the preview on its own the way it would in one language.
class _MixedPreview extends StatelessWidget {
  const _MixedPreview(this.lines, this.directions, this.style, this.budget);

  final List<String> lines;

  /// Each line's resolved direction, aligned with [lines] — see
  /// [_resolveLineDirections].
  final List<TextDirection> directions;
  final TextStyle? style;
  final int budget;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final base = DefaultTextStyle.of(context).style.merge(style);
      final scaler = MediaQuery.textScalerOf(context);
      // A blank line is a row that says nothing: in a clamped preview it is
      // budget spent on air. (The small budgets filter these before they get
      // here; larger ones did not.)
      final words = <({String line, TextDirection direction})>[
        for (var i = 0; i < lines.length; i++)
          if (lines[i].trim().isNotEmpty)
            (line: lines[i], direction: directions[i]),
      ];
      var left = budget;
      final children = <Widget>[];
      for (var i = 0; i < words.length; i++) {
        final line = words[i].line;
        if (left <= 0) break;
        final painter = TextPainter(
          text: TextSpan(text: line, style: base),
          textDirection: words[i].direction,
          textScaler: scaler,
          maxLines: left,
        )..layout(maxWidth: constraints.maxWidth);
        final rows = painter.computeLineMetrics().length.clamp(1, left);
        final cutItself = painter.didExceedMaxLines;
        painter.dispose();
        // The last line of the budget says when there is more after it: a
        // preview that simply stops reads as the note's ending. A line the
        // budget cut mid-sentence already wears its own ellipsis — this is
        // only for the line that finished exactly as the money ran out.
        final moreRemain = i + 1 < words.length && rows == left && !cutItself;
        children.add(
          _DirectionalLine(
            moreRemain ? '$line\u2026' : line,
            style,
            rows: rows,
            direction: words[i].direction,
          ),
        );
        left -= rows;
      }
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: children,
      );
    },
  );
}

class _DirectionalLine extends StatelessWidget {
  const _DirectionalLine(this.text, this.style, {this.rows, this.direction});

  final String text;
  final TextStyle? style;

  /// The direction this line was resolved to. A line with no strong
  /// character of its own inherits the nearest line before it, exactly as the
  /// editor lays the same paragraph — see [_resolveLineDirections].
  final TextDirection? direction;

  /// How many rows this line may take when it is part of a clamped preview,
  /// ending in an ellipsis past them; null lets it wrap freely.
  final int? rows;

  @override
  Widget build(BuildContext context) {
    final resolved = direction ?? nexDirectionOf(text);
    // [Directionality] rather than the `textDirection` argument alone.
    // The argument lays the glyphs out; everything *attached* to the
    // paragraph — the selection handles, the magnifier, the menu over a
    // selection — is resolved against the ambient direction, which is the
    // interface language's. So a Persian line inside an English interface
    // drew its two handles the wrong way round, and dragging one to widen
    // the selection moved the wrong end of it. The same fix the fields got
    // in [NexAutoDirection], for the same reason.
    return Directionality(
      textDirection: resolved ?? Directionality.of(context),
      child: Text(
        text.isEmpty ? '\u200B' : text,
        style: style,
        maxLines: rows,
        overflow: rows != null ? TextOverflow.ellipsis : null,
        textDirection: resolved,
        textAlign: resolved == TextDirection.rtl
            ? TextAlign.right
            : resolved == TextDirection.ltr
            ? TextAlign.left
            : TextAlign.start,
      ),
    );
  }
}

/// The direction each line of a mixed note reads in.
///
/// The same rule the editor gives a paragraph: its own first strong
/// character, else the nearest line before it, else the first strong line
/// anywhere (for the lines that lead it), else the surface's own direction.
/// A line of digits between a Persian line and an English one therefore
/// stays on the side the paragraph before it was written on, instead of
/// following the interface language and disagreeing with the editor.
List<TextDirection> _resolveLineDirections(
  List<String> lines,
  TextDirection ambient,
) {
  final own = [for (final line in lines) nexDirectionOf(line)];
  TextDirection? first;
  for (final direction in own) {
    first ??= direction;
  }
  final leading = first ?? ambient;
  TextDirection? previous;
  final resolved = <TextDirection>[];
  for (final direction in own) {
    previous = direction ?? previous;
    resolved.add(previous ?? leading);
  }
  return resolved;
}

/// How a [NexTextSurface] takes up room.
enum NexTextFit {
  /// The full width available, each line in its own direction when they
  /// disagree: note bodies, previews, anything read as a block.
  block,

  /// As wide as the words, in one direction for the whole text: a checklist
  /// line, a headline, a chat bubble. A bubble drawn full width would make
  /// every short reply as wide as the screen.
  hug,
}

/// The one way Nex draws the user's own words (W4.1).
///
/// Direction, alignment, selection and the selection menu for every piece of
/// text a person wrote or will read as theirs — note bodies, previews,
/// checklist lines, headlines, translations, chat turns. The bug waves of
/// 1.17–1.21 (text direction, per-line direction, handles on the wrong ends,
/// the selection menu) were each one surface doing this its own way; a
/// surface that uses this cannot get them wrong.
///
/// Only the paragraph turns. Wrapping a whole card or sheet in a
/// [Directionality] also moves its icons, dates and buttons, so a Persian note
/// came out mirrored against everything around it — the text was right and the
/// layout was wrong. Direction belongs to the text; the surface keeps the
/// direction the interface language gives it.
class NexTextSurface extends StatelessWidget {
  const NexTextSurface(
    this.text, {
    super.key,
    this.style,
    this.maxLines,
    this.selectable = false,
    this.fit = NexTextFit.block,
  });

  /// One line of the user's text, as wide as it is and ellipsised past
  /// [maxLines]: a checklist item, a link's headline.
  const NexTextSurface.line(
    this.text, {
    super.key,
    this.style,
    this.maxLines = 1,
  }) : selectable = false,
       fit = NexTextFit.hug;

  final String text;
  final TextStyle? style;
  final int? maxLines;
  final NexTextFit fit;

  /// Whether a finger can take hold of these words.
  ///
  /// A `Text` cannot be selected at all — not by long press, not by double
  /// tap, no handles, nothing. That is Flutter's design and not a bug, but it
  /// is invisible from the outside: on a phone, a paragraph that does not
  /// answer a long press does not read as "this app has not implemented
  /// selection here", it reads as "selection in this app is broken". Nex
  /// renders most of what a person *reads* through this widget, so most of
  /// what a person reads could not be copied out of.
  ///
  /// True wraps the block in a [SelectionArea], which is what brings the long
  /// press, the double tap, the handles, the magnifier and Copy. The area
  /// rather than a `SelectableText` on purpose: `SelectableText` handles
  /// every gesture itself and dispatches none of them onward, so a tappable
  /// link or `code` span inside the same paragraph would stop answering — the
  /// same reason [NexMarkdown] is given an area from outside rather than made
  /// selectable from within.
  ///
  /// Off by default, because a timeline card is not a reading surface: it
  /// lives inside a swipe recognizer and a tap that opens the note, and a
  /// long press that starts selecting a preview is a long press that did not
  /// open the thing it was on. Selection belongs where the text is being
  /// read.
  final bool selectable;

  @override
  Widget build(BuildContext context) {
    final body = _body(context);
    return selectable
        // The app's own menu, not Flutter's default one — see
        // [nexSelectionMenu].
        ? NexSelectionArea(child: body)
        : body;
  }

  Widget _body(BuildContext context) {
    if (fit == NexTextFit.hug) return _hugged();
    if (text.contains('\n')) {
      // Per line when the lines disagree, clamped or not. It used to be per
      // line only when nothing was clamping, and that exception was a bug:
      // one direction over a
      // block of several lines is the *first* line's direction imposed on all
      // of them, so a note that opens in English lays its Persian lines out
      // left to right and a note that opens in Persian pushes its English
      // ones to the right. Which one looks wrong depends on which language
      // the note happens to start in, which is why it only ever happened
      // "sometimes".
      //
      // A budget is spent in source lines here rather than in wrapped ones.
      // That is a real difference — a single long line used to be allowed to
      // wrap into the whole budget — and it is the right one for a preview:
      // the first three lines of somebody's note tell you more about it than
      // the first three rows of its first sentence.
      final all = text.split('\n');
      // In a short preview a blank line is a row that says nothing, so it is
      // dropped there; with room to spare it is the gap between paragraphs
      // the writer put in, and it stays.
      final lines = maxLines != null && maxLines! <= 3
          ? all.where((line) => line.trim().isNotEmpty).toList()
          : all;
      if (lines.isEmpty) return _paragraph(null);
      // Split only when the lines actually disagree. A note written wholly in
      // one language is one paragraph, and saying so matters once the text
      // can be selected: a column of separate paragraphs is a column of
      // separate selectables, so dragging a handle down through it has to
      // hand the selection from one to the next, which is the stuttering that
      // made selecting a Persian note feel like work. Nothing about the
      // layout changes — every line had the same direction anyway.
      //
      // Only when nothing is clamping, because the budget above is spent in
      // source lines and a single [Text] would spend it in wrapped ones.
      final directions = <TextDirection>{};
      for (final line in lines) {
        final direction = nexDirectionOf(line);
        if (direction != null) directions.add(direction);
      }
      if (directions.length <= 1) {
        // One language throughout: one paragraph, and a clamped budget is
        // spent in wrapped rows. It used to be spent one source line per
        // row, so a two-line preview of three long paragraphs showed the
        // first row of the first and the first row of the second — two
        // half-sentences that read as nonsense. Now the first paragraph
        // runs on into the second row the way a reader would read it.
        return _paragraph(
          directions.isEmpty ? null : directions.first,
          lines.join('\n'),
        );
      }
      // Each line keeps its own direction, and a line with no direction of
      // its own (digits, punctuation, an empty line) follows the nearest
      // line before it — the same rule the editor lays that paragraph by.
      // Without this the reading surface and the editor disagreed about a
      // neutral line between two scripts.
      final resolved = _resolveLineDirections(
        lines,
        Directionality.of(context),
      );
      if (maxLines != null) {
        return _MixedPreview(lines, resolved, style, maxLines!);
      }
      final shown = lines;
      // One widget per line, so a copy across them needs its line breaks
      // put back — see [NexSelectableLines].
      return NexSelectableLines(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            for (var i = 0; i < shown.length; i++)
              _DirectionalLine(shown[i], style, direction: resolved[i]),
          ],
        ),
      );
    }
    return _paragraph(nexDirectionOf(text));
  }

  /// The whole of [text] in one direction, as wide as its words.
  Widget _hugged() {
    final direction = nexDirectionOf(text);
    return NexTextDirection(
      text: text,
      child: Text(
        text,
        style: style,
        maxLines: maxLines,
        overflow: maxLines == null ? null : TextOverflow.ellipsis,
        textDirection: direction,
        textAlign: direction == TextDirection.rtl
            ? TextAlign.right
            : TextAlign.start,
      ),
    );
  }

  /// The whole of [text] as one paragraph, laid out in [direction].
  ///
  /// A [Directionality] as well as the argument, for the reason spelled out
  /// in [_DirectionalLine]: the argument places the glyphs, and the selection
  /// handles are placed by the ambient direction.
  Widget _paragraph(TextDirection? direction, [String? source]) {
    final body = SizedBox(
      // Full width, so a short right-to-left line reaches the right edge
      // rather than hugging the left one it happens to start at.
      width: double.infinity,
      child: Text(
        source ?? text,
        style: style,
        maxLines: maxLines,
        overflow: maxLines == null ? null : TextOverflow.ellipsis,
        textDirection: direction,
        textAlign: direction == TextDirection.rtl
            ? TextAlign.right
            : TextAlign.start,
      ),
    );
    return direction == null
        ? body
        : Directionality(textDirection: direction, child: body);
  }
}

/// Runs a text field in the direction of the paragraph being typed into.
///
/// A `TextField` takes its direction from the ambient [Directionality] — the
/// interface language — unless it is told otherwise, and the interface
/// language is not what decides here. A Persian sentence typed into a
/// left-to-right field is laid out around the wrong base direction, so it
/// scrambles as it is written and settles the moment it is saved.
///
/// **The paragraph the caret is in decides.** The direction comes from that
/// paragraph's own first strong letter — [nexCaretDirectionOf] — with a
/// paragraph that carries none of its own following the one above it, so
/// starting a new paragraph keeps the side the writing was on. This is what
/// Android's own editor gave every paragraph, and what a single `TextField`
/// cannot give a whole field at once: a field laid out in one direction puts
/// a Persian paragraph in an English note, or an English line in a Persian
/// one, on the wrong side with its punctuation at the wrong end. Here the
/// paragraph being written is always right, in its own direction and on its
/// own side — the field follows the caret. For a selection wider than the
/// caret the anchor decides — the end the selection is *from*, which stays
/// put while the other end is dragged — so a handle dragged into a
/// paragraph in the other language never relayouts the field out from under
/// the finger.
///
/// **It supplies a [Directionality], not just a `textDirection` argument**,
/// and that distinction is the whole reason this is a widget rather than a
/// function call. Setting `textDirection:` on the field turns the *glyphs*
/// and leaves everything built around them resolving against the ambient
/// direction: the decoration's padding, the hint, and — the one that is
/// actually painful — the selection handles, the magnifier and the context
/// menu, which are built from the field's context. Persian text in an
/// English interface got a right-to-left paragraph with a left-to-right
/// selection overlay on top of it, so the handles came up on the wrong ends
/// and dragging one ran the selection the wrong way. Owning the direction
/// for the whole subtree is what makes those agree.
///
/// The builder still receives the direction, because the field should pass it
/// on as `textDirection:` too — with both set they cannot drift, and the
/// argument is what pins the paragraph when the ambient one is inherited from
/// somewhere this widget does not own.
///
/// ```dart
/// NexAutoDirection(
///   controller: controller,
///   builder: (context, direction) => TextField(
///     controller: controller,
///     textDirection: direction,
///     textAlign: TextAlign.start,
///   ),
/// )
/// ```
///
/// A null direction means the caret's paragraph and its neighbours carry none
/// of their own — the text is empty, or numbers only — and the field keeps
/// the ambient one. That is what puts a placeholder at the right edge in
/// Persian and the left in English.
///
/// Three things it is careful about, all learned the hard way:
///
/// - **It rebuilds on a change of direction, not on a change of value.** A
///   `TextEditingController` notifies its listeners when the *selection*
///   moves, not only when the text does — so a `ValueListenableBuilder` on one
///   rebuilds the field on every frame of a handle drag, and a selection being
///   dragged through a widget that is being rebuilt under it is a selection
///   that fights back. Nothing below depends on the value, only on the
///   direction, so that is what is watched.
/// - **The [Directionality] is always there**, carrying the ambient direction
///   when the text has none of its own. Inserting or removing a widget changes
///   the shape of the tree, and the element below it is rebuilt from scratch —
///   which, for a focused field, means losing focus and selection at the
///   moment the first letter is typed, exactly when the direction stops being
///   null.
/// - **A change of direction rebuilds the field in place, not from
///   scratch.** The direction moves with the caret, so crossing into a
///   paragraph written in the other language re-lays the field out around the
///   new base direction — and only then, once, when the answer actually
///   changes. The `TextField` below keeps its element and its state, its
///   focus and its selection; only the layout turns.
/// - **It remembers the paragraph it answered for.** A selection handle
///   dragged inside one paragraph notifies on every frame. The text is the
///   same `String` object for all of those, and the anchor is still inside
///   the remembered bounds, so the answer comes back without reading the
///   note again. A keystroke makes a new string, and only the paragraph it
///   landed in is read.
class NexAutoDirection extends StatefulWidget {
  const NexAutoDirection({
    super.key,
    required this.controller,
    required this.builder,
    this.direction,
  });

  final TextEditingController controller;
  final Widget Function(BuildContext context, TextDirection? direction) builder;

  /// Keeps a fixed direction while preserving the editable widget and focus.
  final TextDirection? direction;

  @override
  State<NexAutoDirection> createState() => _NexAutoDirectionState();
}

class _NexAutoDirectionState extends State<NexAutoDirection> {
  TextDirection? _direction;

  /// The paragraph the last answer was about, and the text it was read from.
  ///
  /// A controller notifies on every selection change, and dragging a
  /// selection handle produces a stream of them inside one paragraph. The
  /// text is the same `String` object for all of those, so identity plus the
  /// paragraph's bounds answers "same paragraph" without reading the note
  /// again. A keystroke makes a new string and reads only the paragraph it
  /// landed in.
  String? _paragraphText;
  NexCaretParagraph? _paragraph;

  @override
  void initState() {
    super.initState();
    _direction = _resolveDirection();
    widget.controller.addListener(_reread);
  }

  @override
  void didUpdateWidget(NexAutoDirection oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller != widget.controller) {
      oldWidget.controller.removeListener(_reread);
      widget.controller.addListener(_reread);
    }
    if (oldWidget.controller != widget.controller ||
        oldWidget.direction != widget.direction) {
      _paragraphText = null;
      _paragraph = null;
      _direction = _resolveDirection();
    }
  }

  @override
  void dispose() {
    widget.controller.removeListener(_reread);
    super.dispose();
  }

  NexCaretParagraph _resolveParagraph() {
    final value = widget.controller.value;
    // The anchor: the end a selection is *from* — the caret itself for a
    // caret, and for a dragged range the end that stays put while the other
    // one is dragged. A field that followed the dragged end would relayout
    // under the finger as it crossed into a paragraph written in the other
    // language; the anchor holds the side the writing is on.
    final anchor = value.selection.isValid ? value.selection.baseOffset : 0;
    final text = value.text;
    final cached = _paragraph;
    if (cached != null &&
        identical(text, _paragraphText) &&
        anchor >= cached.start &&
        anchor <= cached.end) {
      return cached;
    }
    final paragraph = nexCaretParagraphOf(text, anchor);
    _paragraphText = text;
    _paragraph = paragraph;
    return paragraph;
  }

  TextDirection? _resolveDirection() {
    if (widget.direction != null) return widget.direction;
    return _resolveParagraph().direction;
  }

  void _reread() {
    final next = _resolveDirection();
    if (next == _direction) return;
    setState(() => _direction = next);
  }

  @override
  Widget build(BuildContext context) => Directionality(
    textDirection: _direction ?? Directionality.of(context),
    child: Builder(
      // A `Builder`, so the field is built *under* the `Directionality` above
      // and reads it — `context` here is the one this widget was built with,
      // which still carries the old direction.
      builder: (inner) => widget.builder(inner, _direction),
    ),
  );
}
