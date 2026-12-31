/// Turning what a model sent back into the briefing the app shows.
///
/// The recap used to be a paragraph, and a paragraph is the wrong shape for
/// what it is for. Somebody opening a notes app in the morning is not reading
/// an essay about their week — they are checking whether anything is waiting
/// on them, and prose makes them read the whole thing to find out. Three
/// lines, one thing each, is the shape an assistant uses when it tells you
/// what your day has in it.
///
/// A model asked for lines will mostly send lines, and will sometimes send a
/// numbered list, or a heading, or one line with a bullet in front of it, or
/// eight lines when it was asked for three. Fixing that in the prompt alone
/// is asking every model this app talks to — including the small local ones —
/// to be well behaved every single time. Fixing it here is arithmetic.
///
/// Pure, so it is tested without a network: the things that go wrong with a
/// generated list are all things that can be written down as input.
library;

/// The bullet and numbering shapes a model reaches for when it is asked for a
/// list and told not to decorate it.
final _leader = RegExp(r'^\s*(?:[-*•·–—]+|\d+[.)]|[»>]+)\s*');

/// A line that is only punctuation, only digits, or only a picture. A model
/// padding to the line count it was given produces these.
final _empty = RegExp(r'^[\s\p{P}\p{S}\p{N}]*$', unicode: true);

/// Markdown emphasis wrapped around a whole line.
///
/// Stripped at the ends only, and stripped at all because this text is shown
/// as plain text in three places — the card, the home-screen widget and the
/// morning notification — none of which render markdown. `**Due soon**`
/// arrives here as `Due soon**`, because the leading pair has already been
/// eaten by [_leader] as though it were a bullet.
final _emphasis = RegExp(r'^[*_~`]+|[*_~`]+$');

/// A line wrapped in emphasis from end to end — `**Today**`, `__Reminders__`.
///
/// Recorded before the markers are taken off, because by then it is
/// indistinguishable from a line that never had any.
final _wrapped = RegExp(r'^([*_~]{1,3})[^*_~].*\1$');

/// Reshapes [reply] into at most [maxLines] lines of at most [maxWords] each.
///
/// Null when there is nothing usable left, which the caller treats the same
/// as no answer at all: the card keeps whatever it had rather than replacing
/// a good recap with a bad one.
String? nexTidyBrief(String? reply, {int maxLines = 4, int maxWords = 16}) {
  final source = reply?.trim();
  if (source == null || source.isEmpty) return null;

  final lines = <String>[];
  for (final raw in source.split('\n')) {
    if (lines.length >= maxLines) break;
    // Collapsed *within* the line only. The newlines are the structure here,
    // which is exactly what the old word-clamp destroyed by flattening every
    // run of whitespace in the whole reply.
    final line = raw.replaceAll(RegExp(r'[ \t]+'), ' ').trim();
    if (line.isEmpty) continue;
    final wrapped = _wrapped.hasMatch(line);
    final stripped = line
        .replaceFirst(_leader, '')
        .replaceAll(_emphasis, '')
        .trim();
    if (stripped.isEmpty || _empty.hasMatch(stripped)) continue;
    // A heading the prompt asked for none of — "Today:", "**Reminders**" —
    // is a line with no content of its own.
    if (_isHeading(stripped, wrapped: wrapped)) continue;
    lines.add(_clampWords(stripped, maxWords));
  }
  if (lines.isEmpty) return null;
  return lines.join('\n');
}

/// Whether a line is a label for the lines under it rather than one of them.
///
/// Kept narrow on purpose. "Due soon:" is a heading; "Call the plumber: he
/// left a message" is not, and the difference is whether anything follows the
/// colon.
///
/// [wrapped] says the line was bold or italic from end to end, which is the
/// other way a model labels a group — but only a *short* one. Some models
/// emphasise every line they write, and treating "**Call the plumber before
/// Friday**" as a label would throw away the briefing to keep its heading.
/// Two words is the width of "Due soon" and narrower than any real line.
bool _isHeading(String line, {required bool wrapped}) {
  if (line.startsWith('#')) return true;
  if (line.endsWith(':') || line.endsWith('：')) return true;
  return wrapped && line.split(' ').length <= 2;
}

/// Cuts one line to [maxWords], preferring to stop where a sentence does.
String _clampWords(String line, int maxWords) {
  final words = line.split(RegExp(r'[\s\u00A0]+'));
  if (words.length <= maxWords) return line;
  final cut = words.take(maxWords).join(' ');
  final stop = cut.lastIndexOf(RegExp(r'[.!?…؟۔]'));
  if (stop > cut.length ~/ 2) return cut.substring(0, stop + 1);
  return '$cut…';
}

final _saysNothingEn = RegExp(
  r'^(?:today |right now |at the moment )?(?:there is |theres |i have |i )?'
  r'(?:(?:nothing|no) (?:to (?:add|report|say|mention|note|flag|share)|'
  r'worth (?:mentioning|noting|adding|saying|reporting|flagging|a line|sharing)|'
  r'(?:very )?(?:special|new|notable|significant|further|overdue|due|urgent|'
  r'pending|waiting|scheduled)|stands? out|here|else)|'
  r'no (?:observations?|notes|insights?|comments?)(?: to (?:add|report|share))?|'
  r'all (?:is )?(?:quiet|clear|good|caught up)|quiet day|'
  r"(?:you(?:'re| re| are) )?all caught up|"
  r"(?:everything(?:'s| s| is) )(?:done|finished)|"
  r'(?:its |it is )?a quiet (?:day|one))'
  r'(?: (?:for )?(?:today|now|right now|at the moment|here|yet))*$',
  caseSensitive: false,
);
final _saysNothingFa = RegExp(
  r'^(?:(?:امروز |الان |در حال حاضر )?(?:هیچ )?'
  r'(?:چیزی|چیز (?:خاصی|قابل توجهی|جدیدی|نوی|جالبی|مهمی|ارزشمندی)|'
  r'نکته (?:ای|خاصی|قابل توجهی|جدیدی|جالبی|مهمی|نوی)|'
  r'موردی|مورد (?:خاصی|قابل توجهی|جدیدی|جالبی)|کار (?:خاصی|جدیدی|قابل توجهی)|'
  r'یادداشت (?:خاصی|قابل توجهی)) ?'
  r'(?:برای (?:افزودن|گفتن|ذکر|گزارش|نوشتن|یادآوری|مشاهده|اشاره) )?'
  r'(?:وجود ندارد|نیست)|'
  r'چیزی نیست|'
  r'(?:امروز )?(?:همه چیز|هر چیز|اوضاع) (?:عادی|آرام|مرتب|روبه راه) (?:است|هست|هستند)|'
  r'(?:امروز )?(?:کاری|کار فوری|یادآوری|یادآور|موعدی|کار عقب افتاده ای) (?:نداری|ندارید)|'
  r'(?:امروز )?(?:روز )?(?:آرام|ساکت|بی خاصیت|عادی) (?:است|هست|بود))'
  r'(?: (?:برای )?(?:امروز|الان|فعلا|در حال حاضر|اینجا))*$',
);
final _foldedAway = RegExp(r'[\u200e\u200f\u2066-\u2069]');
final _notWord = RegExp(r'[^\p{L}\p{N}\s]', unicode: true);
final _leadingEmoji = RegExp(
  r'^\p{Extended_Pictographic}[\p{Emoji_Modifier}\uFE0F\u200D]*\s*',
  unicode: true,
);
final _briefLineKey = RegExp(r'[^\p{L}\p{N}]+', unicode: true);

String _briefKey(String line) => line
    .toLowerCase()
    .replaceAll('ي', 'ی')
    .replaceAll('ك', 'ک')
    .replaceAll(_foldedAway, '')
    .replaceAll('\u200c', ' ')
    .replaceAll(_briefLineKey, ' ')
    .trim();

Set<String> _briefTokens(String key) => {
  for (final word in key.split(' '))
    if (word.length >= 3) word,
};

/// Whether [reply] is a model saying, in words, that it has nothing to add.
///
/// One short line only. Always call after checking `nexAttentionViolations`,
/// never before it — "nothing is overdue" when something is overdue is a
/// contradiction first and silence only when the ledger agrees.
bool nexBriefSaysNothing(String reply) {
  final lines = [
    for (final line in reply.split('\n'))
      if (line.trim().isNotEmpty) line.trim(),
  ];
  if (lines.length != 1) return false;
  var line = lines.single.replaceFirst(_leadingEmoji, '');
  line = line
      .toLowerCase()
      .replaceAll('ي', 'ی')
      .replaceAll('ك', 'ک')
      .replaceAll(_foldedAway, '')
      .replaceAll('\u200c', ' ')
      .replaceAll(_notWord, ' ')
      .replaceAll(RegExp(r'\s+'), ' ')
      .trim();
  if (line.isEmpty || line.split(' ').length > 9) return false;
  return _saysNothingEn.hasMatch(line) || _saysNothingFa.hasMatch(line);
}

/// Joins the facts the app wrote with the model's extra lines, dropping any
/// model line that repeats a written fact or an earlier model line.
///
/// Written facts stay in order and untouched. Model lines matching an existing
/// normalized key, or whose meaningful tokens are a near-subset (`>= 85%`
/// overlap with at most one new token) of a single written or kept line, are
/// dropped. When [maxLines] is supplied, the combined output is capped there.
String nexJoinBrief(String written, String answer, {int? maxLines}) {
  final facts = [
    for (final raw in written.split('\n'))
      if (raw.trim().isNotEmpty) raw.trim(),
  ];
  final cappedFacts = maxLines == null ? facts : facts.take(maxLines).toList();
  final seenKeys = <String>{};
  final seenTokenSets = <Set<String>>[];
  for (final line in cappedFacts) {
    final key = _briefKey(line);
    if (key.isNotEmpty) {
      seenKeys.add(key);
      seenTokenSets.add(_briefTokens(key));
    }
  }
  final kept = [...cappedFacts];

  bool isDuplicate(String key, Set<String> tokens) {
    if (seenKeys.contains(key)) return true;
    if (tokens.length < 3) return false;
    for (final existing in seenTokenSets) {
      if (existing.isEmpty) continue;
      final shared = tokens.where(existing.contains).length;
      final fresh = tokens.length - shared;
      if (fresh <= 1 && shared / tokens.length >= 0.85) return true;
    }
    return false;
  }

  for (final raw in answer.split('\n')) {
    if (maxLines != null && kept.length >= maxLines) break;
    final line = raw.trim();
    if (line.isEmpty) continue;
    final key = _briefKey(line);
    if (key.isEmpty) continue;
    final tokens = _briefTokens(key);
    if (isDuplicate(key, tokens)) continue;
    seenKeys.add(key);
    seenTokenSets.add(tokens);
    kept.add(line);
  }
  return kept.join('\n');
}

/// How many lines a briefing may have, given how much there is to brief on.
///
/// A ceiling, not a target: the prompt says "at most", and on a quiet day one
/// line is the honest answer. A card that fills the same four lines every
/// morning is a card people stop reading — which is the same reasoning the
/// word budget it replaces was built on, applied to the shape that replaced
/// it.
///
/// [ceiling] is the reader's own choice of length, and it is the only cap.
/// This used to stop at four whatever was chosen and was then held to the
/// choice as well, so "long" (six) could never be longer than "medium"
/// (four): the setting appeared to do nothing. The count of things now only
/// ever *lowers* the number — a quiet day under "long" is still short.
int nexBriefLines(int noteCount, {int ceiling = 4}) {
  final top = ceiling < 2 ? 2 : ceiling;
  return noteCount < 2 ? 2 : (noteCount > top ? top : noteCount);
}
