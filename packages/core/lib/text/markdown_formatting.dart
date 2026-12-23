/// Applying and removing the formatting a person can put on their own writing.
///
/// Nex stores a note's body as plain text and always has. That is not a
/// limitation being worked around here, it is the design: search, sync, merge,
/// export and every AI payload read `content` as-is, and a formatting model
/// held in a side table of offsets — which is how a chat app does it — would
/// have to be taught to every one of them. Markdown in the text costs none of
/// that, and a note exported as `.md` is then the same document anywhere else.
///
/// The markers are CommonMark's, not Telegram's, even though Telegram's
/// formatting menu is the shape being copied: `**bold**` and `~~strike~~`,
/// where Telegram writes `*bold*` and `~strike~`. Files and exports are the
/// tie-breaker — a note that leaves this app has to be right in the reader it
/// lands in, and that reader is a CommonMark one.
///
/// Everything here is a pure function from (text, selection) to (text,
/// selection). No controller, no widget, no context: the editing surfaces are
/// three different `TextField`s in two packages, and the interesting part —
/// what happens at the edges of a selection — is exactly the part worth
/// testing without pumping a frame.
library;

import 'code_snippet.dart';
import 'grapheme_boundaries.dart';

/// The inline formats the selection menu offers.
///
/// Underline and spoiler are deliberately absent. CommonMark has no syntax for
/// either, so both would have meant inventing one; underline would then be
/// `<u>` HTML in a plain-text note, and a spoiler in a private notebook hides
/// text from the one person allowed to read it.
enum NexInlineFormat {
  bold('**'),
  italic('_'),
  mono('`'),
  strikethrough('~~');

  const NexInlineFormat(this.marker);

  /// What is written on both sides of the selection.
  ///
  /// Italic is `_` rather than `*` so that bold-inside-italic does not
  /// produce a run of three asterisks whose meaning depends on which parser
  /// reads it.
  final String marker;
}

/// A body of text and where the selection sits in it afterwards.
///
/// The selection is half the answer. A toggle that returns only the new text
/// leaves the caller to guess where the cursor went, and the guess is wrong
/// every time the marker length differs from what was replaced — which is
/// always.
class NexFormattedText {
  const NexFormattedText(this.text, this.start, this.end);

  final String text;
  final int start;
  final int end;

  @override
  bool operator ==(Object other) =>
      other is NexFormattedText &&
      other.text == text &&
      other.start == start &&
      other.end == end;

  @override
  int get hashCode => Object.hash(text, start, end);

  @override
  String toString() => 'NexFormattedText(${_quote(text)}, $start, $end)';

  static String _quote(String value) => "'${value.replaceAll('\n', r'\n')}'";
}

abstract final class NexTextFormatting {
  /// A quote line's marker. Reused rather than recompiled on each call: a
  /// Dart regex literal compiles at every evaluation, and the editor's quote
  /// button should not pay for the compiler on every press.
  static final RegExp _quoteMarker = RegExp(r'^\s{0,3}>\s?');

  /// Wraps the selection in [format]'s markers, or unwraps it if it is already
  /// wrapped.
  ///
  /// Whitespace at the edges of the selection is left outside the markers.
  /// This is not tidiness: `** bold **` is not bold in any CommonMark parser,
  /// it is two asterisks, a word and two more asterisks — and a drag that
  /// overshoots a word by one space is the ordinary way to select one.

  static NexFormattedText toggleInline(
    String text,
    int start,
    int end,
    NexInlineFormat format,
  ) {
    final range = _Range.of(text, start, end);
    if (range.isEmpty) return NexFormattedText(text, range.start, range.end);

    final marker = format.marker;
    final selected = text.substring(range.start, range.end);

    // Already wrapped, with the markers inside the selection.
    if (selected.length > marker.length * 2 &&
        selected.startsWith(marker) &&
        selected.endsWith(marker)) {
      final bare = selected.substring(
        marker.length,
        selected.length - marker.length,
      );
      return NexFormattedText(
        text.replaceRange(range.start, range.end, bare),
        range.start,
        range.start + bare.length,
      );
    }

    // Already wrapped, with the markers just outside it — which is what the
    // selection looks like immediately after this method put them there.
    final before = range.start - marker.length;
    final after = range.end + marker.length;
    if (before >= 0 &&
        after <= text.length &&
        text.substring(before, range.start) == marker &&
        text.substring(range.end, after) == marker) {
      return NexFormattedText(
        text.replaceRange(before, after, selected),
        before,
        before + selected.length,
      );
    }

    return NexFormattedText(
      text.replaceRange(range.start, range.end, '$marker$selected$marker'),
      range.start + marker.length,
      range.end + marker.length,
    );
  }

  /// Turns the selection into a link to [url].
  ///
  /// The selection ends up on the whole link rather than on its label: the
  /// next thing anyone does after making a link by mistake is undo it, and a
  /// selection that covers the label alone makes that a three-step edit.
  static NexFormattedText link(String text, int start, int end, String url) {
    final range = _Range.of(text, start, end);
    final trimmed = url.trim();
    if (range.isEmpty || trimmed.isEmpty) {
      return NexFormattedText(text, range.start, range.end);
    }
    final label = text.substring(range.start, range.end);
    final replacement = '[$label]($trimmed)';
    return NexFormattedText(
      text.replaceRange(range.start, range.end, replacement),
      range.start,
      range.start + replacement.length,
    );
  }

  /// Marks every line the selection touches as a quote, or unmarks them if
  /// they all already are.
  ///
  /// Line-based, not selection-based: `>` is a block marker, and quoting half
  /// of a line produces a line with a `>` in the middle of it and no quote at
  /// all. Selecting one word and asking for a quote quotes that word's line,
  /// which is what every editor does and what anyone asking for it means.
  static NexFormattedText toggleQuote(String text, int start, int end) {
    final range = _Range.of(text, start, end, allowEmpty: true);
    final blockStart = _lineStart(text, range.start);
    // Text selections are half-open. Ending at the next paragraph's start
    // selects the preceding newline, not any of that next paragraph.
    final blockEnd = _lineEnd(text, range.isEmpty ? range.end : range.end - 1);
    final block = text.substring(blockStart, blockEnd);
    final lines = block.split('\n');

    final quoted = _quoteMarker;
    final content = lines.where((line) => line.trim().isNotEmpty);
    final allQuoted = content.isNotEmpty && content.every(quoted.hasMatch);

    final rewritten = [
      for (final line in lines)
        if (allQuoted)
          line.replaceFirst(quoted, '')
        // A blank line inside a quoted block ends the quote in CommonMark, so
        // it is marked too — otherwise asking for one quote produces two.
        else
          '> $line',
    ].join('\n');

    final out = text.replaceRange(blockStart, blockEnd, rewritten);
    return NexFormattedText(out, blockStart, blockStart + rewritten.length);
  }

  /// Removes the formatting this app writes, across the selection.
  ///
  /// Deliberately not a general Markdown stripper: it undoes what the menu
  /// above it can do, so that "Regular" is the exact inverse of the other
  /// buttons and nothing else. A heading someone typed by hand survives, and
  /// should — nobody asked for it to be removed.
  static NexFormattedText clear(String text, int start, int end) {
    final range = _Range.of(text, start, end);
    if (range.isEmpty) return NexFormattedText(text, range.start, range.end);
    final plain = NexMarkdownText.plain(
      text.substring(range.start, range.end),
      headings: false,
    );
    return NexFormattedText(
      text.replaceRange(range.start, range.end, plain),
      range.start,
      range.start + plain.length,
    );
  }

  static int _lineStart(String text, int index) {
    if (index <= 0) return 0;
    return text.lastIndexOf('\n', index - 1) + 1;
  }

  static int _lineEnd(String text, int index) {
    final next = text.indexOf('\n', index);
    return next == -1 ? text.length : next;
  }
}

/// Markdown with its markers taken off.
///
/// Needed the moment a note's body can contain them: a timeline card is a
/// picture of a note, not the note, and a search snippet is an excerpt. Both
/// show a line or two of raw `content`, and both would otherwise show the
/// asterisks — which is precisely the thing rendering was meant to stop.
abstract final class NexMarkdownText {
  /// A link becomes its label, its URL dropped. Used before any marker pass:
  /// the URL inside one is full of characters the passes below would
  /// otherwise chew on.
  static final RegExp _link = RegExp(r'\[([^\]\n]*)\]\([^)\s]*\)');

  /// A quote line's marker, and a heading's.
  static final RegExp _quote = RegExp(r'(^|\n)\s{0,3}>\s?');
  static final RegExp _heading = RegExp(r'(^|\n)\s{0,3}#{1,6}\s+');

  static final RegExp _fence = RegExp(
    r'^ {0,3}(`{3,}|~{3,})([^\r\n]*)(?=\r?$)',
    multiLine: true,
  );
  static final RegExp _inlineCode = RegExp(
    r'(?<!`)(`+)(?!`)([^\n]*?)(?<!`)\1(?!`)',
  );

  /// The unwrapping pattern for each marker [plain] strips, longest marker
  /// first so `**bold**` is not read as two `*` pairs.
  static final Map<String, RegExp> _unwraps = {
    for (final marker in const ['**', '~~', '_', '*'])
      marker: _unwrapPattern(marker),
  };

  static RegExp _unwrapPattern(String marker) {
    final escaped = RegExp.escape(marker);
    // CommonMark's own intraword rule for `_`, and the reason it exists: an
    // underscore between two word characters is not emphasis, it is part of
    // `flutter_test_config`. Without this the stripper would quietly damage
    // text nobody ever formatted.
    //
    // `*` and `_` also require the marked words to touch the markers. A
    // marker with a space just inside it — `2 * 3 * 4`, or `_ 3 _` — is an
    // operator somebody typed, not emphasis, and stripping it deleted the
    // characters. The pattern used to match the whole run between two
    // markers, so the arithmetic lost both operators (and `clear` did the
    // same to a selected expression). A real emphasis span has no space
    // against either marker; `*3*` is still intraword emphasis and is
    // stripped, as CommonMark reads it.
    if (marker == '_') {
      return RegExp(
        r'(?<![\\\p{L}\p{N}\p{M}_])_(?!\s)([^\n_]+?)(?<![\\\s])_(?![\p{L}\p{N}\p{M}_])',
        unicode: true,
      );
    }
    if (marker == '*') {
      return RegExp(r'(?<![\\*])\*(?!\s)([^\n*]+?)(?<![\\\s])\*(?!\*)');
    }
    if (marker == '~~') {
      return RegExp(r'(?<![\\~])~~(?![~\s])([^\n~]+?)(?<![\\\s])~~(?!~)');
    }
    return RegExp('$escaped([^\\n]+?)$escaped');
  }

  /// [source] with the formatting markers removed and the words kept.
  ///
  /// Only paired markers are touched. A lone `*` in prose is an asterisk
  /// somebody typed, and an `_` inside `note_import.dart` is part of a
  /// filename; both survive, because a stripper that ate them would corrupt
  /// text that was never formatted in the first place.
  static String plain(String source, {bool headings = true}) {
    final out = StringBuffer();
    var start = 0;
    Match? opening;
    for (final match in _fence.allMatches(source)) {
      final fence = match[1]!;
      final tail = match[2]!;
      if (opening == null) {
        if (fence.startsWith('`') && tail.contains('`')) continue;
        out.write(_plainProse(source.substring(start, match.start), headings));
        start = match.end;
        if (source.startsWith('\r', start)) start++;
        if (source.startsWith('\n', start)) start++;
        opening = match;
      } else {
        final marker = opening[1]!;
        if (fence[0] != marker[0] ||
            fence.length < marker.length ||
            tail.trim().isNotEmpty) {
          continue;
        }
        out.write(source.substring(start, match.start));
        start = match.end;
        opening = null;
      }
    }
    final rest = source.substring(start);
    out.write(opening == null ? _plainProse(rest, headings) : rest);
    return out.toString();
  }

  /// Keep code opaque while removing any formatting that wraps it.
  static String _plainProse(String source, bool headings) {
    var out = source;
    final code = <String>[];
    var marker = '\uE000';
    while (source.contains(marker)) {
      marker += '\uE000';
    }
    out = out.replaceAllMapped(_inlineCode, (match) {
      final index = code.length;
      code.add(match[2]!);
      return '$marker$index$marker';
    });
    // A link becomes its label. Done first: the URL inside one is full of
    // characters the marker passes below would otherwise chew on.
    out = out.replaceAllMapped(_link, (match) => match[1] ?? '');
    // Longest markers first, so `**bold**` is not read as two `*` pairs.
    for (final marker in const ['**', '~~', '_', '*']) {
      out = _unwrap(out, marker);
    }
    out = out.replaceAllMapped(_quote, (match) => match[1] ?? '');
    if (headings) {
      out = out.replaceAllMapped(_heading, (match) => match[1] ?? '');
    }
    if (code.isEmpty) return out;
    return out.replaceAllMapped(
      RegExp('$marker([0-9]+)$marker'),
      (match) => code[int.parse(match[1]!)],
    );
  }

  /// How much of a note [preview] will ever read.
  ///
  /// A card shows two lines, twelve expanded; a notification and a chat row
  /// show less still; the one surface that shows a note in full — the detail
  /// sheet — is handed the text itself and never asks here. The first pages
  /// of a note are therefore all that a caller can put on a screen, and this
  /// cap is what keeps a 128KB body from being re-stripped on the UI thread
  /// every time a two-line card of it is built.
  static const int _previewScanLimit = 4096;

  /// [source] as it should read where a note is *shown* rather than rendered —
  /// a timeline card, a search hit, a notification.
  ///
  /// Gated on the same predicate the renderer uses, and deliberately so: the
  /// card is a picture of the note, and a card that strips markers the sheet
  /// would have kept (or keeps ones the sheet would have eaten) is a picture
  /// of a different note. It also keeps the stripper away from text that was
  /// never formatted — `2 * 3 * 4` is arithmetic, and unwrapping it would
  /// quietly delete two operators.
  ///
  /// A source past [_previewScanLimit] is stripped from its first pages only.
  /// The gate still reads the whole of it — so a note that keeps its Markdown
  /// ten kilobytes in still has the pairs in its first lines unwrapped, and
  /// card and sheet still agree about what the note is — but the stripping
  /// itself stops where every surface that asks here stops too. The answer is
  /// memoized for every source, not only long ones: a card's build asks for
  /// the same preview several times over (overflow, label, preview, footnote),
  /// and a scroll back asks again — all lookups rather than four more passes
  /// of the marker regexes.
  static String preview(String source) => _PreviewCache.read(source);

  /// The pages of a long note that a preview can ever show, cut on a line
  /// break near the cap so a construct that spans the cut — a fenced block, a
  /// wrapped link — is either whole or absent rather than half-open.
  static String _previewPrefix(String source) {
    final cut = source.lastIndexOf('\n', _previewScanLimit);
    // A quarter of the window to find a line break in; a note with none there
    // (one unbroken line, say) is cut mid-line, which nothing downstream can
    // see — no card reaches line two of a four-kilobyte line, let alone the
    // end of this.
    final floor = _previewScanLimit - _previewScanLimit ~/ 4;
    final end = cut >= floor ? cut : _previewScanLimit;
    return source.substring(0, nexSnapGrapheme(source, end, upstream: true));
  }

  static String _unwrap(String source, String marker) {
    return source.replaceAllMapped(
      _unwraps[marker]!,
      (match) => match[1] ?? '',
    );
  }
}

/// [NexMarkdownText.preview], remembered.
///
/// A note's preview is asked for by every card of it that is built, and the
/// answer never changes until the note does: the same string in, the same
/// string out. The cache holds a bounded window of those answers — notes age
/// out oldest-first, both by count and by how much text they pin — so a
/// library of notes cannot turn it into a second library. Short previews are
/// cached too: they are the common case, and a card build asks for one of
/// them more than once.
final class _PreviewCache {
  /// Enough entries for every card a screen can hold, and every one the
  /// cache-below-it builds on the way to it. Short notes cost a few hundred
  /// bytes each here; long ones are bounded by [_maxChars] instead.
  static const int _maxEntries = 256;

  /// A ceiling on the source text the cache pins: the point where holding
  /// notes becomes its own memory cost rather than a saving of work.
  static const int _maxChars = 256 * 1024;

  static final Map<String, String> _entries = {};

  static int _heldChars = 0;

  /// The last note asked for, by identity: a card's build asks for the same
  /// string four times over (overflow, label, preview, footnote), and this
  /// makes three of them a reference compare.
  static String? _lastKey;
  static String? _lastValue;

  static String read(String source) {
    if (identical(_lastKey, source)) return _lastValue!;
    final cached = _entries[source];
    if (cached != null) {
      _touch(source, cached);
      return cached;
    }
    final value = _compute(source);
    _entries[source] = value;
    _heldChars += source.length + value.length;
    _touch(source, value);
    _evict();
    return value;
  }

  static String _compute(String source) {
    // A note that is one fenced code block is a snippet, and its code is the
    // thing worth showing — not the fence, its language, and whatever the
    // marker pass would make of the code's own backticks. The same rule the
    // snippet's own surfaces use decides it, with the same preview cap.
    final snippet = NexCodeSnippet.previewOf(
      source,
      maxChars: NexMarkdownText._previewScanLimit,
    );
    if (snippet != null) return snippet.code;
    // Short sources are the common case, and their preview is the whole
    // source stripped rather than a capped prefix of it.
    if (source.length <= NexMarkdownText._previewScanLimit) {
      return nexLooksLikeMarkdown(source)
          ? NexMarkdownText.plain(source)
          : source;
    }
    final prefix = NexMarkdownText._previewPrefix(source);
    // The gate reads all of the source on purpose — see [NexMarkdownText.preview].
    return nexLooksLikeMarkdown(source)
        ? NexMarkdownText.plain(prefix)
        : prefix;
  }

  static void _touch(String key, String value) {
    // Move to the back of the eviction order, and remember for the identity
    // fast path.
    _entries.remove(key);
    _entries[key] = value;
    _lastKey = key;
    _lastValue = value;
  }

  static void _evict() {
    // The just-inserted entry is never the one evicted: a note past the char
    // ceiling on its own is better cached than recomputed on every build.
    while (_entries.length > 1 &&
        (_entries.length > _maxEntries || _heldChars > _maxChars)) {
      final eldestKey = _entries.keys.first;
      final eldestValue = _entries.remove(eldestKey)!;
      _heldChars -= eldestKey.length + eldestValue.length;
      if (identical(_lastKey, eldestKey)) {
        _lastKey = null;
        _lastValue = null;
      }
    }
  }
}

/// A selection, in bounds and the right way round, with the whitespace at its
/// edges left out of it.
class _Range {
  const _Range(this.start, this.end);

  static _Range of(String text, int start, int end, {bool allowEmpty = false}) {
    var low = start < end ? start : end;
    var high = start < end ? end : start;
    low = low.clamp(0, text.length);
    high = high.clamp(0, text.length);
    // A caret inside a cluster is still a caret, never an implicit selection.
    if (low == high) {
      final caret = nexSnapGrapheme(text, low, upstream: false);
      return _Range(caret, caret);
    }
    // A selection can arrive from a controller offset that sits inside a
    // grapheme cluster — a Persian letter and its harakah, an emoji ZWJ
    // sequence, a flag. Formatting must not cut the cluster: include the
    // whole cluster at each edge, so bolding "كِ" bolds both code units.
    low = nexSnapGrapheme(text, low, upstream: true);
    high = nexSnapGrapheme(text, high, upstream: false);
    if (low > high) low = high;
    if (allowEmpty) return _Range(low, high);
    while (low < high && _isSpace(text.codeUnitAt(low))) {
      low++;
    }
    while (high > low && _isSpace(text.codeUnitAt(high - 1))) {
      high--;
    }
    return _Range(low, high);
  }

  final int start;
  final int end;

  bool get isEmpty => start >= end;

  static bool _isSpace(int unit) =>
      unit == 0x20 || unit == 0x09 || unit == 0x0A || unit == 0x0D;
}

/// [source] with its link destinations taken off, labels kept.
///
/// For direction: a paragraph's first strong character is how Nex lays a
/// paragraph out, and a link's destination is not part of what the paragraph
/// says — the reader sees only the label. A URL is Latin letters in every
/// language, so letting one answer the question turns a neutral paragraph —
/// Persian digits under a Persian paragraph — left to right the moment its
/// digits are linked. Reading the note as its own reading surfaces do — the
/// label stands for the link — keeps the paragraph on the side its own words
/// are written on.
///
/// Only a bracketed Markdown destination is dropped: `[label](url)` becomes
/// `label`. A bare address someone typed is that person's own words and stays
/// exactly as written. No other marker is touched: the direction scan asks
/// one question and this answers it with the smallest change that can.
String nexProseWithoutLinkDestinations(String source) => !source.contains('](')
    ? source
    : source.replaceAllMapped(NexMarkdownText._link, (match) => match[1] ?? '');

/// Whether [text] is worth rendering as Markdown rather than showing plain.
///
/// Three callers, one question. The assistant's replies are Markdown only when
/// the model chose to write Markdown; a note is Markdown only where its author
/// reached for the formatting menu; and a card must strip the markers exactly
/// where the sheet renders them, or the two disagree about what a note says.
///
/// Rendering an ordinary sentence through a Markdown parser is not wrong so
/// much as pointless, and it has one real cost: a lone `*` or `_` in prose —
/// or in Persian, a line that opens with `-` as a dash — would be eaten as
/// markup. So the renderer is used only where there is structure to gain.
///
/// Deliberately conservative. It looks for constructs that are unambiguous at
/// the start of a line (a heading, a fence, a list marker, a quote, a rule, a
/// table row) or paired inline markers, and ignores everything else.
bool _hasNonWhitespace(String text) {
  for (var i = 0; i < text.length; i++) {
    final unit = text.codeUnitAt(i);
    if (unit > 0x20 && unit < 0x85) return true;
    if (unit > 0xA0 && unit < 0x1680) return true;
    if (unit > 0x3000 && unit != 0xFEFF) return true;
    if (!_isWhitespaceUnit(unit)) return true;
  }
  return false;
}

bool _isWhitespaceUnit(int unit) =>
    (unit >= 0x09 && unit <= 0x0D) ||
    unit == 0x20 ||
    unit == 0x85 ||
    unit == 0xA0 ||
    unit == 0x1680 ||
    (unit >= 0x2000 && unit <= 0x200A) ||
    unit == 0x2028 ||
    unit == 0x2029 ||
    unit == 0x202F ||
    unit == 0x205F ||
    unit == 0x3000 ||
    unit == 0xFEFF;

final class _MarkdownGateCache {
  static const int _maxEntries = 256;
  static const int _maxChars = 256 * 1024;
  static final Map<String, bool> _entries = {};
  static int _heldChars = 0;
  static String? _lastKey;
  static bool _lastValue = false;

  static bool read(String text) {
    if (identical(_lastKey, text)) return _lastValue;
    final cached = _entries[text];
    if (cached != null) {
      _touch(text, cached);
      return cached;
    }
    final value = _compute(text);
    _entries[text] = value;
    _heldChars += text.length;
    _touch(text, value);
    _evict();
    return value;
  }

  static bool _compute(String text) {
    if (!_hasNonWhitespace(text)) return false;
    if (text.contains('```')) return true;
    if (_gate.hasMatch(text)) return true;
    // These are written by the formatting menu too. Keeping them out of the
    // gate left an italic-only or struck-out note showing its source markers.
    for (final marker in const ['_', '*', '~~']) {
      if (text.contains(marker) &&
          NexMarkdownText._unwraps[marker]!.hasMatch(text)) {
        return true;
      }
    }
    return false;
  }

  static void _touch(String key, bool value) {
    _entries.remove(key);
    _entries[key] = value;
    _lastKey = key;
    _lastValue = value;
  }

  static void _evict() {
    while (_entries.length > 1 &&
        (_entries.length > _maxEntries || _heldChars > _maxChars)) {
      final eldestKey = _entries.keys.first;
      _entries.remove(eldestKey);
      _heldChars -= eldestKey.length;
      if (identical(_lastKey, eldestKey)) {
        _lastKey = null;
      }
    }
  }
}

bool nexLooksLikeMarkdown(String text) => _MarkdownGateCache.read(text);

/// The gate's constructs, tried together in one alternation: one compile for
/// the library's life and one scan of the text, where the eight literal
/// patterns before it compiled on every call. Branch order cannot change the
/// answer — every branch is line-anchored or pair-anchored on its own, so no
/// branch can make another unreachable, and a construct is found whether it
/// sits before or after any other.
final RegExp _gate = RegExp(
  r'(^|\n)\s{0,3}#{1,6}\s+\S'
  r'|(^|\n)\s{0,3}([-*+]|\d{1,9}[.)])\s+\S'
  r'|(^|\n)\s{0,3}>\s+\S'
  r'|(^|\n)\s{0,3}(([-*_])\s*){3,}\s*(\n|$)'
  r'|(^|\n)\s*\|.+\|\s*(\n|$)'
  r'|(^|\n) {0,3}~{3,}'
  r'|(^|\n) {0,3}\[\^[^\] \r\n\x00\t]+\]:'
  r'|\*\*[^*\n]+\*\*'
  r'|`[^`\n]+`'
  r'|\[[^\]\n]+\]\([^)\s]+\)',
);
