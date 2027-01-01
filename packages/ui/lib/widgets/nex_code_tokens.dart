part of 'nex_code_text.dart';

final _typescriptKeywords = {
  ..._javascriptKeywords,
  ...'abstract any as asserts declare enum implements infer interface is keyof never namespace override private protected public readonly satisfies type unknown'
      .split(' '),
};

final _sqlKeywords = 'select from where insert into values update set delete create drop alter table index distinct join inner left right outer on group by order having limit offset union all as and or not null is case when then else end with returning primary key references unique default exists begin commit rollback'
    .split(' ')
    .toSet();
final _shellKeywords = 'if then else elif fi for while until do done case esac in function export local readonly return exit set source echo'
    .split(' ')
    .toSet();

final _compiledTypes = 'bool boolean byte char double float int long short string void usize i32 i64 u32 u64 Int Float Double String Boolean Unit Any Void'
    .split(' ')
    .toSet();
final _compiledKeywords = {
  NexCodeLanguage.c: 'auto break case const continue default do else enum extern for goto if register return sizeof static struct switch typedef union volatile while',
  NexCodeLanguage.cpp: 'alignas auto break case catch class concept const constexpr continue default delete do else enum explicit extern for friend goto if inline namespace new noexcept nullptr operator private protected public return sizeof static struct switch template this throw try typedef typename union using virtual volatile while',
  NexCodeLanguage.csharp: 'abstract as async await base break case catch class const continue default delegate do else enum event false finally for foreach if in interface internal is lock namespace new null out override params private protected public readonly record ref return sealed static struct switch this throw true try using var virtual while yield',
  NexCodeLanguage.java: 'abstract assert break case catch class continue default do else enum extends false final finally for if implements import instanceof interface native new null package private protected public return sealed static super switch synchronized this throw throws true try var volatile while',
  NexCodeLanguage.kotlin: 'abstract actual as break by catch class companion continue data do else enum expect false for fun if import in interface internal is lateinit null object open override package private protected public return sealed super suspend this throw true try typealias val var when while',
  NexCodeLanguage.swift: 'actor as async await break case catch class continue default defer do else enum extension false for func guard if import in init internal is let nil private protocol public return self static struct super switch throw throws true try var where while',
  NexCodeLanguage.go: 'break case chan const continue default defer else fallthrough false for func go goto if import interface map nil package range return select struct switch true type var',
  NexCodeLanguage.rust: 'as async await break const continue crate dyn else enum extern false fn for if impl in let loop match mod move mut pub ref return self Self static struct super trait true type unsafe use where while',
}.map((language, words) => MapEntry(language, words.split(' ').toSet()));

/// Where a string's prefix — Dart's `r`, Python's `f`/`b`/`rb` — ends and its
/// quote begins, or null when this is not a prefixed string.
int? _prefixQuote(String code, int start, _LanguageSpec spec) {
  if (!spec.prefixes ||
      (start > 0 && _isIdentifierUnit(code.codeUnitAt(start - 1)))) {
    return null;
  }
  var i = start;
  while (i < code.length && i - start < 2) {
    final unit = code.codeUnitAt(i);
    if (!_isPrefixLetter(unit)) break;
    i++;
  }
  if (i == start || i >= code.length) return null;
  final quote = code.codeUnitAt(i);
  return quote == 0x22 || quote == 0x27 ? i : null;
}

bool _isPrefixLetter(int unit) =>
    unit == 0x72 || // r
    unit == 0x52 || // R
    unit == 0x62 || // b
    unit == 0x42 || // B
    unit == 0x75 || // u
    unit == 0x55 || // U
    unit == 0x66 || // f
    unit == 0x46; // F

/// Whether the prefix letters in `code[start..quote)` ask for a raw string.
///
/// Only Dart sets [rawPrefixes], where `r` is the one prefix that carries
/// the meaning. Python's `rb`/`fr` do not: its tokenizer still treats a
/// backslash before the quote as preventing closure even in a raw string.
bool _isRawPrefix(String code, int start, int quote) {
  for (var i = start; i < quote; i++) {
    final unit = code.codeUnitAt(i);
    if (unit == 0x72 || unit == 0x52) return true;
  }
  return false;
}

/// The end of the string starting at [quote], including the closing quotes.
///
/// A string that is not closed before its line ends stops there rather than
/// colouring the rest of the file: one missing quote is a typo, not an
/// instruction to swallow every line after it. The rule has two exceptions:
/// triple-quoted strings and a backtick in a language with template literals
/// both cross lines, because that is what they are for.
///
/// A [raw] string takes no escapes, so a backslash does not hide its quote.
int _stringEnd(String code, int quote, _LanguageSpec spec, {bool raw = false}) {
  final marker = code[quote];
  final triple =
      spec.tripleQuotes &&
      quote + 2 < code.length &&
      code[quote + 1] == marker &&
      code[quote + 2] == marker;
  final close = triple ? '$marker$marker$marker' : marker;
  final template = spec.templateStrings && marker == '`';
  var i = quote + close.length;
  while (i < code.length) {
    final unit = code.codeUnitAt(i);
    if (unit == 0x5C && !raw) {
      i += 2;
      continue;
    }
    if (code.startsWith(close, i)) return i + close.length;
    if (!triple &&
        !spec.multilineStrings &&
        !template &&
        (unit == 0x0A || unit == 0x0D)) {
      return i;
    }
    i++;
  }
  return code.length;
}

int _lineEnd(String code, int start) {
  final end = code.indexOf('\n', start);
  return end < 0 ? code.length : end;
}

bool _couldStart(String code, int i, _LanguageSpec spec, {required bool php}) {
  final unit = code.codeUnitAt(i);
  if (_isSpace(unit)) return true;
  final c = code[i];
  if (php && (c == '<' || c == '?')) return true;
  if (c == "'" || c == '"' || (spec.templateStrings && c == '`')) return true;
  if (spec.slashComments &&
      c == '/' &&
      i + 1 < code.length &&
      code.codeUnitAt(i + 1) == 0x2F) {
    return true;
  }
  if (spec.blockComments &&
      c == '/' &&
      i + 1 < code.length &&
      code.codeUnitAt(i + 1) == 0x2A) {
    return true;
  }
  if (spec.dashComments && c == '-' && code.startsWith('--', i)) return true;
  if (spec.hashComments && c == '#') return true;
  if (_isDigit(unit) ||
      (c == '.' && i + 1 < code.length && _isDigit(code.codeUnitAt(i + 1)))) {
    return true;
  }
  if (spec.prefixes && _prefixQuote(code, i, spec) != null) return true;
  return _isIdentifierStart(unit) || (php && unit >= 0x80);
}

bool _isSpace(int unit) =>
    unit == 0x20 || unit == 0x09 || unit == 0x0A || unit == 0x0D;

bool _isDigit(int unit) => unit >= 0x30 && unit <= 0x39;

bool _isIdentifierStart(int unit) =>
    (unit >= 0x41 && unit <= 0x5A) ||
    (unit >= 0x61 && unit <= 0x7A) ||
    unit == 0x5F ||
    unit == 0x24;

bool _isIdentifierUnit(int unit) => _isIdentifierStart(unit) || _isDigit(unit);

final _identifier = RegExp(r'[A-Za-z_$][A-Za-z0-9_$]*');
final _number = RegExp(
  r'0[xX][0-9a-fA-F_]+|0[bB][01_]+|(?:\d[\d_]*)(?:\.\d[\d_]*)?(?:[eE][+-]?\d+)?|\.\d[\d_]*(?:[eE][+-]?\d+)?',
);
