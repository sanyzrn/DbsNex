import 'dart:convert';
import 'dart:isolate';
import 'dart:math' as math;

import 'package:nex_core/nex_core.dart';

import 'article_document.dart';
import 'article_html_dom.dart';
import 'link_reader.dart';

/// Fetches a web page on demand and extracts its main readable text and
/// heading hierarchy without running page scripts or bypassing access gates.
abstract final class NexArticleExtractor {
  static const int _maxBlocks = 2000;
  static const int _maxCharacters = 400 * 1024;
  static const int _minReadableChars = 120;

  /// Fetches [url] directly (using [LinkReader]'s SSRF, DNS and redirect
  /// guards) and extracts the article off the UI isolate.
  static Future<NexArticleFetchResult> fetch(
    String url, {
    LinkReader? reader,
  }) async {
    final client = reader ?? LinkReader();
    try {
      final page = await client.readPage(url);
      switch (page.status) {
        case LinkPageFetchStatus.network:
          return const NexArticleFailed(NexArticleFailure.network);
        case LinkPageFetchStatus.accessRestricted:
          return const NexArticleFailed(NexArticleFailure.accessRestricted);
        case LinkPageFetchStatus.unreadable:
          return const NexArticleFailed(NexArticleFailure.unreadable);
        case LinkPageFetchStatus.ok:
          final bytes = page.bytes;
          final finalUrl =
              (page.finalUri ?? Uri.tryParse(url))?.toString() ?? url;
          if (bytes == null || bytes.isEmpty) {
            return const NexArticleFailed(NexArticleFailure.unreadable);
          }
          final contentType = page.contentType;
          return await Isolate.run(
            () => extractFromHtml(
              decodeArticleHtmlBytes(bytes, contentType: contentType),
              url: finalUrl,
            ),
          );
      }
    } finally {
      if (reader == null) client.close();
    }
  }

  /// Synchronously parses [html] and extracts its readable text and headings.
  ///
  /// Pure Dart and deterministic so it can run inside an isolate or directly
  /// in unit tests without touching the network.
  static NexArticleFetchResult extractFromHtml(
    String html, {
    required String url,
  }) {
    if (html.trim().isEmpty) {
      return const NexArticleFailed(NexArticleFailure.unreadable);
    }
    final root = parseArticleHtml(html);
    final body = _firstTag(root, 'body') ?? root;
    final container = _selectMainContainer(body);
    final meta = _extractMetadata(root, url, container: container);
    if (container == null) {
      return _classifyEmptyFailure(body, meta);
    }

    final rawBlocks = <NexArticleBlock>[];
    final state = _WalkState(
      titleNormalized: _normalizeForCompare(meta.title),
      blocks: rawBlocks,
    );
    _walkBlocks(container, state);

    final blocks = _cleanBlocks(rawBlocks);
    final proseChars = blocks
        .where((b) => b.kind != NexArticleBlockKind.divider)
        .fold<int>(0, (sum, b) => sum + b.text.length);
    final substantialBlocks = blocks
        .where(
          (b) =>
              b.kind != NexArticleBlockKind.divider &&
              b.text.trim().length >= 30,
        )
        .length;

    if (blocks.isEmpty ||
        (proseChars < _minReadableChars && substantialBlocks < 2)) {
      return _classifyEmptyFailure(body, meta);
    }

    // If the whole extracted text is a short login/paywall notice, do not
    // present it as a readable article.
    if (proseChars < 420 && _looksAccessRestricted(blocks)) {
      return const NexArticleFailed(NexArticleFailure.accessRestricted);
    }

    final title = meta.title.isNotEmpty
        ? meta.title
        : (NexLinkFace.of(url).title ?? NexLinkFace.of(url).name);

    return NexArticleLoaded(
      NexArticleDocument(
        url: url,
        title: title,
        blocks: List.unmodifiable(blocks),
        byline: meta.byline,
        siteName: meta.siteName ?? NexLinkFace.of(url).name,
        publishedAt: meta.publishedAt,
        language: meta.language,
        declaredRtl: meta.declaredRtl,
      ),
    );
  }

  static NexArticleFailed _classifyEmptyFailure(
    ArticleHtmlElement body,
    _ArticleMeta meta,
  ) {
    final sample = _collapseSpaces(body.textContent);
    if (_accessWallPattern.hasMatch(sample) ||
        _accessWallPattern.hasMatch(meta.title)) {
      return const NexArticleFailed(NexArticleFailure.accessRestricted);
    }
    return const NexArticleFailed(NexArticleFailure.unreadable);
  }

  static bool _looksAccessRestricted(List<NexArticleBlock> blocks) {
    final joined = blocks.map((b) => b.text).join(' ');
    return _accessWallPattern.hasMatch(joined);
  }

  static _ArticleMeta _extractMetadata(
    ArticleHtmlElement root,
    String url, {
    required ArticleHtmlElement? container,
  }) {
    String? ogTitle;
    String? twitterTitle;
    String? ogSiteName;
    String? metaAuthor;
    String? published;
    String? htmlTitle;
    String? language;
    bool? declaredRtl;
    String? ldHeadline;
    String? ldAuthor;
    String? ldDate;

    for (final el in root.descendants()) {
      switch (el.tag) {
        case 'html':
          language ??= _cleanShort(el.attr('lang'));
          final dir = el.attr('dir')?.trim().toLowerCase();
          if (dir == 'rtl') declaredRtl = true;
          if (dir == 'ltr') declaredRtl = false;
        case 'article' || 'main':
          if (declaredRtl == null) {
            final dir = el.attr('dir')?.trim().toLowerCase();
            if (dir == 'rtl') declaredRtl = true;
            if (dir == 'ltr') declaredRtl = false;
          }
          language ??= _cleanShort(el.attr('lang'));
        case 'meta':
          final key = (el.attr('property') ?? el.attr('name') ?? '')
              .trim()
              .toLowerCase();
          final content = _cleanShort(el.attr('content'));
          if (content == null) continue;
          switch (key) {
            case 'og:title':
              ogTitle ??= content;
            case 'twitter:title':
              twitterTitle ??= content;
            case 'og:site_name':
              ogSiteName ??= content;
            case 'author' ||
                'article:author' ||
                'dc.creator' ||
                'parsely-author':
              if (!content.startsWith('http')) metaAuthor ??= content;
            case 'article:published_time' ||
                'og:published_time' ||
                'pubdate' ||
                'publishdate' ||
                'dc.date.issued':
              published ??= content;
          }
        case 'title':
          htmlTitle ??= _cleanShort(el.textContent);
        case 'a' || 'span' || 'p' || 'div':
          if (metaAuthor == null) {
            final rel = (el.attr('rel') ?? '').toLowerCase();
            final itemprop = (el.attr('itemprop') ?? '').toLowerCase();
            if (rel.split(' ').contains('author') || itemprop == 'author') {
              final text = _cleanShort(el.textContent);
              if (text != null && text.length >= 2 && text.length <= 80) {
                metaAuthor = text;
              }
            }
          }
        case 'time':
          if (published == null) {
            final dt = _cleanShort(el.attr('datetime'));
            if (dt != null && dt.length >= 8) {
              published = dt;
            }
          }
        case 'script':
          if ((el.attr('type') ?? '').toLowerCase().contains('ld+json')) {
            final parsed = _parseJsonLd(el.textContent);
            ldHeadline ??= parsed.headline;
            ldAuthor ??= parsed.author;
            ldDate ??= parsed.datePublished;
          }
      }
    }

    final siteName = ogSiteName ?? NexLinkFace.of(url).name;
    var title =
        (container == null ? null : _articleHeading(container)) ??
        ogTitle ??
        ldHeadline ??
        twitterTitle ??
        htmlTitle ??
        '';
    if (title == htmlTitle && siteName.isNotEmpty) {
      title = _stripSiteSuffix(title, siteName);
    }

    return _ArticleMeta(
      title: _clamp(title, 260),
      byline: _clampNullable(metaAuthor ?? ldAuthor, 120),
      siteName: _clampNullable(ogSiteName, 80),
      publishedAt: _formatPublishedHint(published ?? ldDate),
      language: language,
      declaredRtl: declaredRtl,
    );
  }

  static ({String? headline, String? author, String? datePublished})
  _parseJsonLd(String raw) {
    try {
      final decoded = jsonDecode(raw.trim());
      final nodes = <Map<String, Object?>>[];
      void collect(Object? node) {
        if (node is Map) {
          final map = node.cast<String, Object?>();
          nodes.add(map);
          if (map['@graph'] is List) {
            for (final item in map['@graph']! as List) {
              collect(item);
            }
          }
        } else if (node is List) {
          for (final item in node) {
            collect(item);
          }
        }
      }

      collect(decoded);
      for (final map in nodes) {
        final type = '${map['@type'] ?? ''}'.toLowerCase();
        if (!type.contains('article') &&
            !type.contains('posting') &&
            !type.contains('news') &&
            !type.contains('webpage')) {
          continue;
        }
        final headline = map['headline'] is String
            ? _cleanShort(map['headline']! as String)
            : null;
        final date = map['datePublished'] is String
            ? _cleanShort(map['datePublished']! as String)
            : null;
        String? author;
        final rawAuthor = map['author'];
        if (rawAuthor is String) {
          author = _cleanShort(rawAuthor);
        } else if (rawAuthor is Map && rawAuthor['name'] is String) {
          author = _cleanShort(rawAuthor['name'] as String);
        } else if (rawAuthor is List) {
          for (final entry in rawAuthor) {
            if (entry is String) {
              author = _cleanShort(entry);
              break;
            }
            if (entry is Map && entry['name'] is String) {
              author = _cleanShort(entry['name'] as String);
              break;
            }
          }
        }
        if (headline != null || author != null || date != null) {
          return (headline: headline, author: author, datePublished: date);
        }
      }
    } catch (_) {
      // Malformed JSON-LD is harmless; HTML content still works.
    }
    return (headline: null, author: null, datePublished: null);
  }

  static ArticleHtmlElement? _selectMainContainer(ArticleHtmlElement body) {
    final scores = <ArticleHtmlElement, double>{};

    void addScore(ArticleHtmlElement? target, double delta) {
      if (target == null || target.tag == '#document') return;
      scores[target] = (scores[target] ?? _baseScore(target)) + delta;
    }

    void visit(ArticleHtmlElement el, {required bool ignored}) {
      if (ignored || _isIgnoredElement(el)) return;
      if (_isTextScoringTag(el.tag)) {
        final text = _collapseSpaces(el.textContent);
        if (text.length >= 25) {
          final linkDensity = _linkDensity(el, text.length);
          if (linkDensity < 0.65) {
            final commas = _punctuationCount(text);
            final lengthBonus = math.min(text.length / 80.0, 6.0);
            final score =
                (1.5 + commas * 1.1 + lengthBonus) * (1.0 - linkDensity * 0.7);
            final parent = el.parent;
            final grandParent = parent?.parent;
            addScore(parent, score);
            addScore(grandParent, score * 0.5);
          }
        }
      }
      for (final child in el.children) {
        if (child is ArticleHtmlElement) {
          visit(child, ignored: false);
        }
      }
    }

    visit(body, ignored: false);

    ArticleHtmlElement? best;
    var bestScore = double.negativeInfinity;
    for (final entry in scores.entries) {
      final el = entry.key;
      if (el.tag == 'html' || el.tag == 'head') continue;
      final text = _collapseSpaces(el.textContent);
      if (text.length < 60) continue;
      final density = _linkDensity(el, text.length);
      final adjusted = entry.value * (1.0 - density * 0.85);
      if (adjusted > bestScore) {
        bestScore = adjusted;
        best = el;
      }
    }

    if (best != null && bestScore > 2.0) return best;

    // Semantic fallback if scoring had no strong winner.
    for (final tag in const ['article', 'main']) {
      final candidate = _firstTag(body, tag);
      if (candidate != null &&
          !_isIgnoredElement(candidate) &&
          _collapseSpaces(candidate.textContent).length >= _minReadableChars) {
        return candidate;
      }
    }
    return body;
  }

  static String? _articleHeading(
    ArticleHtmlElement element, {
    bool insideContent = false,
  }) {
    if (_isIgnoredElement(element)) return null;
    // A header inside an <article> or <main> can contain its own headline.
    // Outside those containers (even inside a body wrapper div), <header> is
    // site chrome.
    if (element.tag == 'h1') {
      final text = _cleanShort(element.textContent);
      if (text != null && text.length <= 240) return text;
    }
    final nextInside =
        insideContent || element.tag == 'article' || element.tag == 'main';
    for (final child in element.children.whereType<ArticleHtmlElement>()) {
      if (!nextInside && child.tag == 'header') continue;
      if (_articleHeading(child, insideContent: nextInside) case final title?) {
        return title;
      }
    }
    return null;
  }

  static double _baseScore(ArticleHtmlElement el) {
    var score = switch (el.tag) {
      'article' => 30.0,
      'main' => 25.0,
      'section' => 6.0,
      'div' => 4.0,
      'blockquote' => 4.0,
      'body' => -6.0,
      _ => 0.0,
    };
    final role = (el.attr('role') ?? '').toLowerCase();
    if (role == 'main' || role == 'article') score += 20;
    final hint = '${el.className} ${el.id}';
    if (_positiveHint.hasMatch(hint)) score += 24;
    if (_negativeHint.hasMatch(hint)) score -= 28;
    return score;
  }

  static void _walkBlocks(ArticleHtmlElement el, _WalkState state) {
    if (state.reachedCap) return;
    if (_isIgnoredElement(el)) return;

    switch (el.tag) {
      case 'h1' || 'h2' || 'h3' || 'h4' || 'h5' || 'h6':
        final text = _collapseSpaces(el.textContent);
        if (text.isEmpty) return;
        // Avoid repeating the article title that the reader header already shows
        // (even after a short category/kicker paragraph at the top).
        if (el.tag == 'h1' &&
            state.blocks.length <= 1 &&
            _normalizeForCompare(text) == state.titleNormalized) {
          return;
        }
        final kind = switch (el.tag) {
          'h1' => NexArticleBlockKind.heading1,
          'h2' => NexArticleBlockKind.heading2,
          'h3' => NexArticleBlockKind.heading3,
          _ => NexArticleBlockKind.heading4,
        };
        state.add(NexArticleBlock(kind: kind, text: text));
        return;

      case 'p':
        final text = _extractInlineText(el);
        if (text.isNotEmpty && !_isLinkOnlyClutter(el, text)) {
          state.add(
            NexArticleBlock(kind: NexArticleBlockKind.paragraph, text: text),
          );
        }
        return;

      case 'blockquote':
        final text = _extractInlineText(el);
        if (text.isNotEmpty) {
          state.add(
            NexArticleBlock(kind: NexArticleBlockKind.blockquote, text: text),
          );
        }
        return;

      case 'pre':
        final code = el.textContent.replaceAll('\r\n', '\n').trim();
        if (code.isNotEmpty) {
          state.add(
            NexArticleBlock(kind: NexArticleBlockKind.codeBlock, text: code),
          );
        }
        return;

      case 'ul' || 'ol':
        final ordered = el.tag == 'ol';
        var itemIndex = 1;
        for (final child in el.children) {
          if (state.reachedCap) break;
          if (child is ArticleHtmlElement &&
              child.tag == 'li' &&
              !_isIgnoredElement(child)) {
            final text = _extractInlineText(child);
            if (text.isNotEmpty && !_isLinkOnlyClutter(child, text)) {
              state.add(
                NexArticleBlock(
                  kind: NexArticleBlockKind.listItem,
                  text: text,
                  ordered: ordered,
                  index: ordered ? itemIndex : null,
                ),
              );
              itemIndex++;
            }
          }
        }
        return;

      case 'hr':
        state.add(const NexArticleBlock(kind: NexArticleBlockKind.divider));
        return;

      case 'figcaption':
        // Skip figure captions since images/videos are not shown.
        return;
    }

    // For containers (`div`, `section`, `article`, etc.), walk children in order
    // while collecting loose inline text runs between block children.
    final inlineBuffer = StringBuffer();
    void flushInline() {
      final text = _normalizeInlineBuffer(inlineBuffer.toString());
      inlineBuffer.clear();
      if (text.length >= 20) {
        state.add(
          NexArticleBlock(kind: NexArticleBlockKind.paragraph, text: text),
        );
      }
    }

    for (final child in el.children) {
      if (state.reachedCap) break;
      if (child is ArticleHtmlText) {
        inlineBuffer.write(child.text.replaceAll(_sourceWhitespace, ' '));
      } else if (child is ArticleHtmlElement) {
        if (_isIgnoredElement(child)) continue;
        if (child.tag == 'br') {
          inlineBuffer.write('\n');
        } else if (_isBlockTag(child.tag)) {
          flushInline();
          _walkBlocks(child, state);
        } else {
          _collectInline(child, inlineBuffer);
        }
      }
    }
    flushInline();
  }

  static List<NexArticleBlock> _cleanBlocks(List<NexArticleBlock> raw) {
    final result = <NexArticleBlock>[];
    for (final block in raw) {
      if (block.kind == NexArticleBlockKind.divider) {
        if (result.isEmpty || result.last.kind == NexArticleBlockKind.divider) {
          continue;
        }
        result.add(block);
        continue;
      }
      if (result.isNotEmpty &&
          result.last.kind == block.kind &&
          result.last.text == block.text) {
        continue;
      }
      result.add(block);
    }
    while (result.isNotEmpty &&
        result.last.kind == NexArticleBlockKind.divider) {
      result.removeLast();
    }
    return result;
  }

  static String _extractInlineText(ArticleHtmlElement element) {
    final buffer = StringBuffer();
    _collectInline(element, buffer);
    return _normalizeInlineBuffer(buffer.toString());
  }

  static void _collectInline(ArticleHtmlElement element, StringBuffer buffer) {
    if (_isIgnoredElement(element)) return;
    for (final child in element.children) {
      if (child is ArticleHtmlText) {
        buffer.write(child.text.replaceAll(_sourceWhitespace, ' '));
      } else if (child is ArticleHtmlElement) {
        if (_isIgnoredElement(child)) continue;
        if (child.tag == 'br') {
          buffer.write('\n');
        } else if (_isBlockTag(child.tag)) {
          if (buffer.isNotEmpty) buffer.write('\n');
          _collectInline(child, buffer);
          if (buffer.isNotEmpty) buffer.write('\n');
        } else {
          _collectInline(child, buffer);
        }
      }
    }
  }

  static bool _isLinkOnlyClutter(ArticleHtmlElement el, String text) {
    if (text.length > 90) return false;
    final density = _linkDensity(el, text.length);
    return density > 0.85 && _shortClutterLink.hasMatch(text);
  }

  static double _linkDensity(ArticleHtmlElement el, int totalLength) {
    if (totalLength <= 0) return 0;
    var linkChars = 0;
    for (final child in el.descendants()) {
      if (child.tag == 'a') {
        linkChars += _collapseSpaces(child.textContent).length;
      }
    }
    return (linkChars / totalLength).clamp(0.0, 1.0);
  }

  static bool _isIgnoredElement(ArticleHtmlElement el) {
    if (_ignoredTags.contains(el.tag)) return true;
    if (el.attributes.containsKey('hidden')) return true;
    if ((el.attr('aria-hidden') ?? '').toLowerCase() == 'true') return true;
    final style = (el.attr('style') ?? '').toLowerCase().replaceAll(' ', '');
    if (style.contains('display:none') || style.contains('visibility:hidden')) {
      return true;
    }
    final role = (el.attr('role') ?? '').toLowerCase();
    if (_ignoredRoles.contains(role)) return true;
    // Never ignore `body` or `html` based on class names.
    if (el.tag == 'body' || el.tag == 'html') return false;
    final hint = '${el.className} ${el.id}';
    if (hint.trim().isEmpty) return false;
    if (_unlikelyCandidate.hasMatch(hint) && !_positiveHint.hasMatch(hint)) {
      return true;
    }
    return false;
  }
}

class _WalkState {
  _WalkState({required this.titleNormalized, required this.blocks});

  final String titleNormalized;
  final List<NexArticleBlock> blocks;
  int _chars = 0;

  bool get reachedCap =>
      blocks.length >= NexArticleExtractor._maxBlocks ||
      _chars >= NexArticleExtractor._maxCharacters;

  void add(NexArticleBlock block) {
    if (reachedCap) return;
    blocks.add(block);
    _chars += block.text.length;
  }
}

class _ArticleMeta {
  const _ArticleMeta({
    required this.title,
    this.byline,
    this.siteName,
    this.publishedAt,
    this.language,
    this.declaredRtl,
  });

  final String title;
  final String? byline;
  final String? siteName;
  final String? publishedAt;
  final String? language;
  final bool? declaredRtl;
}

ArticleHtmlElement? _firstTag(ArticleHtmlElement root, String tag) {
  for (final el in root.descendants()) {
    if (el.tag == tag) return el;
  }
  return null;
}

const _ignoredTags = {
  'script', 'style', 'noscript', 'template', 'svg', 'math', 'iframe', //
  'object', 'embed', 'canvas', 'video', 'audio', 'picture', 'source', 'img',
  'nav', 'aside', 'footer', 'form', 'button', 'input', 'select', 'option',
  'textarea', 'dialog', 'menu', 'head',
};

const _ignoredRoles = {
  'navigation',
  'banner',
  'contentinfo',
  'complementary',
  'search',
  'dialog',
  'menu',
  'menubar',
};

bool _isTextScoringTag(String tag) =>
    tag == 'p' ||
    tag == 'blockquote' ||
    tag == 'li' ||
    tag == 'h2' ||
    tag == 'h3';

bool _isBlockTag(String tag) => const {
  'address', 'article', 'aside', 'blockquote', 'details', 'div', 'dl', //
  'dt', 'dd', 'fieldset', 'figure', 'footer', 'h1', 'h2', 'h3', 'h4', 'h5',
  'h6', 'header', 'hr', 'li', 'main', 'nav', 'ol', 'p', 'pre', 'section',
  'table', 'ul',
}.contains(tag);

final RegExp _positiveHint = RegExp(
  r'\b(article|body|content|entry|main|markdown|matn|page|post|prose|read|story|text)\b',
  caseSensitive: false,
);

final RegExp _negativeHint = RegExp(
  r'(ad-|ads|advert|author-bio|banner|breadcrumb|combx|comment|cookie|extra|'
  r'foot|header|menu|modal|nav|newsletter|outbrain|pager|pagination|popup|'
  r'promo|recommend|related|share|shoutbox|sidebar|social|sponsor|subscribe|'
  r'tag-list|tags|toc|toolbar|widget)',
  caseSensitive: false,
);

final RegExp _unlikelyCandidate = RegExp(
  r'(^|[\s_-])(advert|banner|breadcrumb|comment|comments|cookie|footer|menu|'
  r'modal|nav|navbar|newsletter|pagination|popup|promo|related|share|sidebar|'
  r'social|subscribe|toolbar|widget)($|[\s_-])',
  caseSensitive: false,
);

final RegExp _shortClutterLink = RegExp(
  r'^(read more|share|tweet|like|subscribe|sign in|log in|next|previous|'
  r'ادامه مطلب|اشتراک‌گذاری|ورود|ثبت‌نام)$',
  caseSensitive: false,
);

final RegExp _accessWallPattern = RegExp(
  r'(sign in to|log in to|subscribe to continue|subscribers only|'
  r'create a free account|membership required|paywall|enable javascript|'
  r'access denied|please verify you are a human|'
  r'برای ادامه وارد شوید|ویژه مشترکین|اشتراک تهیه کنید|جاوااسکریپت را فعال کنید)',
  caseSensitive: false,
);

final RegExp _multiSpace = RegExp(r'[ \t\f\r]+');
final RegExp _sourceWhitespace = RegExp(r'[\t\r\n\f]+');

String _collapseSpaces(String text) =>
    text.replaceAll(RegExp(r'\s+'), ' ').trim();

String _normalizeInlineBuffer(String raw) {
  final lines = raw
      .replaceAll('\r\n', '\n')
      .replaceAll('\r', '\n')
      .split('\n')
      .map((line) => line.replaceAll(_multiSpace, ' ').trim())
      .where((line) => line.isNotEmpty)
      .toList();
  return lines.join('\n');
}

int _punctuationCount(String text) {
  var count = 0;
  for (final rune in text.runes) {
    if (rune == 0x2C /* , */ ||
        rune == 0x060C /* ، */ ||
        rune == 0x2E /* . */ ||
        rune == 0x061B /* ؛ */ ||
        rune == 0x3B /* ; */ ) {
      count++;
    }
  }
  return count;
}

String? _cleanShort(String? value) {
  if (value == null) return null;
  final clean = _collapseSpaces(value);
  return clean.isEmpty ? null : clean;
}

String _normalizeForCompare(String value) =>
    _collapseSpaces(value).toLowerCase();

String _stripSiteSuffix(String title, String siteName) {
  final escaped = RegExp.escape(siteName);
  return title
      .replaceFirst(
        RegExp('\\s*[|\\-–—·•:]\\s*$escaped\\s*\$', caseSensitive: false),
        '',
      )
      .trim();
}

String? _formatPublishedHint(String? raw) {
  if (raw == null || raw.isEmpty) return null;
  final parsed = DateTime.tryParse(raw);
  if (parsed != null) return parsed.toIso8601String();
  return _clampNullable(raw, 40);
}

String _clamp(String value, int max) =>
    value.length <= max ? value : '${value.substring(0, max - 1)}…';

String? _clampNullable(String? value, int max) {
  if (value == null || value.isEmpty) return null;
  return _clamp(value, max);
}
