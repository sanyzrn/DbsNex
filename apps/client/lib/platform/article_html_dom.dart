import 'dart:convert';
import 'dart:typed_data';

import '../documents/text_import.dart';

/// A minimal, forgiving HTML node tree built strictly for static text
/// extraction. No scripts, stylesheets, or external resources are ever run or
/// fetched.
sealed class ArticleHtmlNode {
  ArticleHtmlElement? parent;
}

final class ArticleHtmlText extends ArticleHtmlNode {
  ArticleHtmlText(this.text);
  final String text;
}

final class ArticleHtmlElement extends ArticleHtmlNode {
  ArticleHtmlElement(this.tag, this.attributes);

  final String tag;
  final Map<String, String> attributes;
  final List<ArticleHtmlNode> children = [];

  String? attr(String name) => attributes[name];

  String get id => attributes['id'] ?? '';
  String get className => attributes['class'] ?? '';

  /// Concatenated plain text of this element and its descendants.
  String get textContent {
    final buffer = StringBuffer();
    _collectText(this, buffer);
    return buffer.toString();
  }

  static const _textBlockTags = {
    'address',
    'article',
    'aside',
    'blockquote',
    'dd',
    'div',
    'dl',
    'dt',
    'figcaption',
    'figure',
    'footer',
    'h1',
    'h2',
    'h3',
    'h4',
    'h5',
    'h6',
    'header',
    'hr',
    'li',
    'main',
    'nav',
    'ol',
    'p',
    'pre',
    'section',
    'table',
    'td',
    'th',
    'tr',
    'ul',
  };

  static void _collectText(ArticleHtmlElement element, StringBuffer buffer) {
    for (final child in element.children) {
      if (child is ArticleHtmlText) {
        buffer.write(child.text);
      } else if (child is ArticleHtmlElement) {
        if (child.tag == 'br' || child.tag == 'hr') {
          buffer.write('\n');
        } else if (_textBlockTags.contains(child.tag)) {
          if (buffer.isNotEmpty) buffer.write('\n');
          _collectText(child, buffer);
          if (buffer.isNotEmpty) buffer.write('\n');
        } else {
          _collectText(child, buffer);
        }
      }
    }
  }

  Iterable<ArticleHtmlElement> descendants() sync* {
    for (final child in children) {
      if (child is ArticleHtmlElement) {
        yield child;
        yield* child.descendants();
      }
    }
  }
}

/// Decodes raw HTML bytes using the HTTP `content-type` charset, an HTML
/// `<meta charset>` hint, or UTF-8 with Windows-1256 fallback (for older
/// Persian pages).
String decodeArticleHtmlBytes(Uint8List bytes, {String? contentType}) {
  if (_hasUnicodeBom(bytes)) return NexTextImport.decodeText(bytes);
  final headerCharset = _extractCharset(contentType ?? '');
  if (headerCharset != null) {
    return _decodeWithCharset(bytes, headerCharset);
  }
  // Peek at the first 4 KB as ASCII/Latin-1 to check `<meta charset="...">`.
  final headLength = bytes.length < 4096 ? bytes.length : 4096;
  final peek = latin1.decode(Uint8List.sublistView(bytes, 0, headLength));
  final metaCharset = _extractMetaCharset(peek);
  if (metaCharset != null) {
    return _decodeWithCharset(bytes, metaCharset);
  }
  return NexTextImport.decodeText(bytes);
}

String _decodeWithCharset(Uint8List bytes, String charset) {
  final normalized = charset.trim().toLowerCase().replaceAll('_', '-');
  if (normalized == 'utf-8' || normalized == 'utf8') {
    final start =
        bytes.length >= 3 &&
            bytes[0] == 0xEF &&
            bytes[1] == 0xBB &&
            bytes[2] == 0xBF
        ? 3
        : 0;
    return utf8.decode(
      start == 0 ? bytes : Uint8List.sublistView(bytes, start),
      allowMalformed: true,
    );
  }
  if (normalized == 'windows-1256' ||
      normalized == 'cp1256' ||
      normalized == 'iso-8859-6') {
    return NexTextImport.decodeText(bytes);
  }
  if (normalized == 'windows-1252' || normalized == 'cp1252') {
    return _decodeWindows1252(bytes);
  }
  if (normalized == 'iso-8859-1' ||
      normalized == 'latin1' ||
      normalized == 'latin-1') {
    return latin1.decode(bytes);
  }
  return NexTextImport.decodeText(bytes);
}

// Windows-1252 maps 0x80..0x9F to punctuation/symbols rather than C1 controls.
const _windows1252Extras = [
  0x20AC, 0x0081, 0x201A, 0x0192, 0x201E, 0x2026, 0x2020, 0x2021, //
  0x02C6, 0x2030, 0x0160, 0x2039, 0x0152, 0x008D, 0x017D, 0x008F,
  0x0090, 0x2018, 0x2019, 0x201C, 0x201D, 0x2022, 0x2013, 0x2014,
  0x02DC, 0x2122, 0x0161, 0x203A, 0x0153, 0x009D, 0x017E, 0x0178,
];

String _decodeWindows1252(Uint8List bytes) {
  final units = Uint16List(bytes.length);
  for (var i = 0; i < bytes.length; i++) {
    final b = bytes[i];
    units[i] = (b >= 0x80 && b <= 0x9F) ? _windows1252Extras[b - 0x80] : b;
  }
  return String.fromCharCodes(units);
}

bool _hasUnicodeBom(Uint8List bytes) =>
    (bytes.length >= 2 &&
        ((bytes[0] == 0xFF && bytes[1] == 0xFE) ||
            (bytes[0] == 0xFE && bytes[1] == 0xFF))) ||
    (bytes.length >= 3 &&
        bytes[0] == 0xEF &&
        bytes[1] == 0xBB &&
        bytes[2] == 0xBF);

/// XML defaults to UTF-8 and may declare its encoding in the prolog.
String decodeFeedXmlBytes(Uint8List bytes, {String? contentType}) {
  if (_hasUnicodeBom(bytes)) return NexTextImport.decodeText(bytes);
  final header = _extractCharset(contentType ?? '');
  final peek = latin1.decode(bytes.take(256).toList());
  final declared = _xmlEncoding.firstMatch(peek)?.group(1);
  final charset = header ?? declared;
  return charset == null
      ? utf8.decode(bytes, allowMalformed: true)
      : _decodeWithCharset(bytes, charset);
}

final _xmlEncoding = RegExp(
  r'''^<\?xml\s+[^>]*?\bencoding\s*=\s*["']([a-zA-Z0-9._-]+)["']''',
  caseSensitive: false,
);

final RegExp _charsetPattern = RegExp(
  r'charset\s*=\s*["\x27]?([a-zA-Z0-9._-]+)',
  caseSensitive: false,
);

String? _extractCharset(String header) =>
    _charsetPattern.firstMatch(header)?.group(1);

final RegExp _metaCharsetPattern = RegExp(
  r'<meta\b[^>]*charset\s*=\s*["\x27]?([a-zA-Z0-9._-]+)',
  caseSensitive: false,
);

String? _extractMetaCharset(String head) =>
    _metaCharsetPattern.firstMatch(head)?.group(1);

const _voidTags = {
  'area', 'base', 'br', 'col', 'embed', 'hr', 'img', 'input', //
  'link', 'meta', 'param', 'source', 'track', 'wbr',
};

const _rawTextTags = {
  'script',
  'style',
  'noscript',
  'template',
  'textarea',
  'title',
  'iframe',
  'svg',
  'math',
};

const _pClosers = {
  'address', 'article', 'aside', 'blockquote', 'details', 'dialog', 'div', //
  'dl', 'fieldset', 'figcaption', 'figure', 'footer', 'form', 'h1', 'h2',
  'h3', 'h4', 'h5', 'h6', 'header', 'hr', 'li', 'main', 'menu', 'nav', 'ol',
  'p', 'pre', 'section', 'table', 'ul',
};

const _maxNodes = 60000;
const _maxDepth = 128;

/// Parses [html] into a forgiving DOM tree without executing anything.
ArticleHtmlElement parseArticleHtml(String html) {
  final root = ArticleHtmlElement('#document', const {});
  final stack = <ArticleHtmlElement>[root];
  final length = html.length;
  var i = 0;
  var nodeCount = 0;

  void addText(String raw) {
    if (raw.isEmpty || nodeCount >= _maxNodes) return;
    final node = ArticleHtmlText(raw)..parent = stack.last;
    stack.last.children.add(node);
    nodeCount++;
  }

  while (i < length && nodeCount < _maxNodes) {
    final lt = html.indexOf('<', i);
    if (lt < 0) {
      addText(decodeArticleHtmlEntities(html.substring(i)));
      break;
    }
    if (lt > i) {
      addText(decodeArticleHtmlEntities(html.substring(i, lt)));
    }
    if (lt + 1 >= length) break;
    final next = html.codeUnitAt(lt + 1);

    // Comment or doctype or CDATA: `<!...`
    if (next == 0x21 /* ! */ ) {
      if (html.startsWith('<!--', lt)) {
        final end = html.indexOf('-->', lt + 4);
        i = end < 0 ? length : end + 3;
      } else if (html.startsWith('<![CDATA[', lt)) {
        final end = html.indexOf(']]>', lt + 9);
        i = end < 0 ? length : end + 3;
      } else {
        final end = html.indexOf('>', lt + 2);
        i = end < 0 ? length : end + 1;
      }
      continue;
    }

    // Processing instruction `<?...>`
    if (next == 0x3F /* ? */ ) {
      final end = html.indexOf('>', lt + 2);
      i = end < 0 ? length : end + 1;
      continue;
    }

    // Closing tag `</tag>`
    if (next == 0x2F /* / */ ) {
      final end = html.indexOf('>', lt + 2);
      if (end < 0) break;
      final tagName = html.substring(lt + 2, end).trim().toLowerCase();
      i = end + 1;
      // Walk back up to a matching open tag (limited window so stray closing
      // tags do not collapse the whole tree).
      for (var k = stack.length - 1; k >= 1 && k >= stack.length - 12; k--) {
        if (stack[k].tag == tagName) {
          stack.removeRange(k, stack.length);
          break;
        }
      }
      continue;
    }

    // Not a tag start (e.g. "a < b")
    if (!_isAsciiLetter(next)) {
      addText('<');
      i = lt + 1;
      continue;
    }

    // Parse opening tag name
    var cursor = lt + 1;
    while (cursor < length && _isTagNameChar(html.codeUnitAt(cursor))) {
      cursor++;
    }
    final tag = html.substring(lt + 1, cursor).toLowerCase();

    // Parse attributes until `>`
    final attrs = <String, String>{};
    var selfClosing = false;
    while (cursor < length) {
      while (cursor < length && _isSpace(html.codeUnitAt(cursor))) {
        cursor++;
      }
      if (cursor >= length) break;
      final ch = html.codeUnitAt(cursor);
      if (ch == 0x3E /* > */ ) {
        cursor++;
        break;
      }
      if (ch == 0x2F /* / */ ) {
        selfClosing = true;
        cursor++;
        if (cursor < length && html.codeUnitAt(cursor) == 0x3E) {
          cursor++;
          break;
        }
        continue;
      }
      final attrStart = cursor;
      while (cursor < length &&
          !_isSpace(html.codeUnitAt(cursor)) &&
          html.codeUnitAt(cursor) != 0x3D /* = */ &&
          html.codeUnitAt(cursor) != 0x3E /* > */ &&
          html.codeUnitAt(cursor) != 0x2F /* / */ ) {
        cursor++;
      }
      final attrName = html.substring(attrStart, cursor).toLowerCase();
      while (cursor < length && _isSpace(html.codeUnitAt(cursor))) {
        cursor++;
      }
      var attrValue = '';
      if (cursor < length && html.codeUnitAt(cursor) == 0x3D /* = */ ) {
        cursor++;
        while (cursor < length && _isSpace(html.codeUnitAt(cursor))) {
          cursor++;
        }
        if (cursor < length) {
          final quote = html.codeUnitAt(cursor);
          if (quote == 0x22 /* " */ || quote == 0x27 /* ' */ ) {
            cursor++;
            final valueStart = cursor;
            final closeQuote = html.indexOf(String.fromCharCode(quote), cursor);
            if (closeQuote < 0) {
              attrValue = html.substring(valueStart);
              cursor = length;
            } else {
              attrValue = html.substring(valueStart, closeQuote);
              cursor = closeQuote + 1;
            }
          } else {
            final valueStart = cursor;
            while (cursor < length &&
                !_isSpace(html.codeUnitAt(cursor)) &&
                html.codeUnitAt(cursor) != 0x3E /* > */ ) {
              cursor++;
            }
            attrValue = html.substring(valueStart, cursor);
          }
        }
      }
      if (attrName.isNotEmpty) {
        attrs[attrName] = decodeArticleHtmlEntities(attrValue);
      }
    }
    i = cursor;

    // Implicit closes for common HTML5 unclosed elements.
    if (_pClosers.contains(tag) && stack.length > 1 && stack.last.tag == 'p') {
      stack.removeLast();
    } else if (tag == 'li' && stack.length > 1 && stack.last.tag == 'li') {
      stack.removeLast();
    } else if ((tag == 'dt' || tag == 'dd') &&
        stack.length > 1 &&
        (stack.last.tag == 'dt' || stack.last.tag == 'dd')) {
      stack.removeLast();
    }

    final element = ArticleHtmlElement(tag, attrs);

    // Raw text tags: consume until matching `</tag>` without interpreting tags.
    if (_rawTextTags.contains(tag)) {
      if (!selfClosing) {
        final closePattern = RegExp(
          '</${RegExp.escape(tag)}\\b[^>]*>',
          caseSensitive: false,
        );
        final match = closePattern.firstMatch(html.substring(i));
        final rawBody = match == null
            ? html.substring(i)
            : html.substring(i, i + match.start);
        i = match == null ? length : i + match.end;
        // Keep only title text and JSON-LD metadata (never executed).
        final keepRaw =
            tag == 'title' ||
            (tag == 'script' &&
                (attrs['type'] ?? '').toLowerCase().contains('ld+json'));
        if (keepRaw && rawBody.isNotEmpty) {
          element.children.add(
            ArticleHtmlText(
              tag == 'title' ? decodeArticleHtmlEntities(rawBody) : rawBody,
            )..parent = element,
          );
          element.parent = stack.last;
          stack.last.children.add(element);
          nodeCount += 2;
        }
      }
      continue;
    }

    element.parent = stack.last;
    stack.last.children.add(element);
    nodeCount++;

    if (!selfClosing && !_voidTags.contains(tag) && stack.length < _maxDepth) {
      stack.add(element);
    }
  }

  return root;
}

bool _isAsciiLetter(int c) =>
    (c >= 0x41 && c <= 0x5A) || (c >= 0x61 && c <= 0x7A);

bool _isTagNameChar(int c) =>
    _isAsciiLetter(c) ||
    (c >= 0x30 && c <= 0x39) ||
    c == 0x2D /* - */ ||
    c == 0x3A /* : */ ||
    c == 0x5F /* _ */;

bool _isSpace(int c) =>
    c == 0x20 || c == 0x09 || c == 0x0A || c == 0x0D || c == 0x0C;

final RegExp _entityPattern = RegExp(
  r'&(#(?:x|X)[0-9a-fA-F]+|#\d+|[a-zA-Z]+);',
);

/// Decodes common HTML entities, including Persian/Arabic directional marks
/// and zero-width joiners.
String decodeArticleHtmlEntities(String input) {
  if (!input.contains('&')) return input;
  return input.replaceAllMapped(_entityPattern, (match) {
    final token = match.group(1)!;
    if (token.startsWith('#x') || token.startsWith('#X')) {
      final code = int.tryParse(token.substring(2), radix: 16);
      if (code != null &&
          code > 0 &&
          code <= 0x10FFFF &&
          !(code >= 0xD800 && code <= 0xDFFF)) {
        return String.fromCharCode(code);
      }
      return match.group(0)!;
    }
    if (token.startsWith('#')) {
      final code = int.tryParse(token.substring(1));
      if (code != null &&
          code > 0 &&
          code <= 0x10FFFF &&
          !(code >= 0xD800 && code <= 0xDFFF)) {
        return String.fromCharCode(code);
      }
      return match.group(0)!;
    }
    return switch (token) {
      'amp' => '&',
      'lt' => '<',
      'gt' => '>',
      'quot' => '"',
      'apos' => "'",
      'nbsp' => ' ',
      'ensp' || 'emsp' || 'thinsp' => ' ',
      'zwnj' => '\u200C',
      'zwj' => '\u200D',
      'rlm' => '\u200F',
      'lrm' => '\u200E',
      'mdash' => '—',
      'ndash' => '–',
      'hellip' => '…',
      'laquo' => '«',
      'raquo' => '»',
      'lsquo' => '‘',
      'rsquo' => '’',
      'ldquo' => '“',
      'rdquo' => '”',
      'bull' => '•',
      'middot' => '·',
      'copy' => '©',
      'reg' => '®',
      'trade' => '™',
      'times' => '×',
      'shy' => '',
      _ => match.group(0)!,
    };
  });
}
