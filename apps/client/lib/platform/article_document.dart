import 'dart:convert';
import 'dart:math' as math;

/// Semantic block kind inside a simplified article.
///
/// Only readable text and structural hierarchy are represented: no images,
/// embedded video, iframes, or executable scripts.
enum NexArticleBlockKind {
  heading1,
  heading2,
  heading3,
  heading4,
  paragraph,
  blockquote,
  listItem,
  codeBlock,
  divider;

  String get wireName => switch (this) {
    NexArticleBlockKind.heading1 => 'h1',
    NexArticleBlockKind.heading2 => 'h2',
    NexArticleBlockKind.heading3 => 'h3',
    NexArticleBlockKind.heading4 => 'h4',
    NexArticleBlockKind.paragraph => 'p',
    NexArticleBlockKind.blockquote => 'quote',
    NexArticleBlockKind.listItem => 'li',
    NexArticleBlockKind.codeBlock => 'code',
    NexArticleBlockKind.divider => 'hr',
  };

  static NexArticleBlockKind? fromWire(String? value) => switch (value) {
    'h1' => NexArticleBlockKind.heading1,
    'h2' => NexArticleBlockKind.heading2,
    'h3' => NexArticleBlockKind.heading3,
    'h4' => NexArticleBlockKind.heading4,
    'p' => NexArticleBlockKind.paragraph,
    'quote' => NexArticleBlockKind.blockquote,
    'li' => NexArticleBlockKind.listItem,
    'code' => NexArticleBlockKind.codeBlock,
    'hr' => NexArticleBlockKind.divider,
    _ => null,
  };

  bool get isHeading =>
      this == heading1 ||
      this == heading2 ||
      this == heading3 ||
      this == heading4;
}

/// One structural text block in a readable article.
class NexArticleBlock {
  const NexArticleBlock({
    required this.kind,
    this.text = '',
    this.ordered = false,
    this.index,
  });

  final NexArticleBlockKind kind;
  final String text;
  final bool ordered;
  final int? index;

  Map<String, Object?> toJson() => {
    'k': kind.wireName,
    if (text.isNotEmpty) 't': text,
    if (ordered) 'o': true,
    if (index != null) 'i': index,
  };

  static NexArticleBlock? tryFromJson(Object? raw) {
    if (raw is! Map) return null;
    final kind = NexArticleBlockKind.fromWire(raw['k'] as String?);
    if (kind == null) return null;
    final text = (raw['t'] as String?) ?? '';
    if (kind != NexArticleBlockKind.divider && text.trim().isEmpty) {
      return null;
    }
    return NexArticleBlock(
      kind: kind,
      text: text,
      ordered: raw['o'] == true,
      index: raw['i'] is int ? raw['i'] as int : null,
    );
  }
}

/// A cleaned, text-only article ready for distraction-free reading and
/// optional offline storage.
class NexArticleDocument {
  const NexArticleDocument({
    required this.url,
    required this.title,
    required this.blocks,
    this.byline,
    this.siteName,
    this.publishedAt,
    this.language,
    this.declaredRtl,
    this.savedAt,
  });

  static const schemaVersion = 1;

  final String url;
  final String title;
  final List<NexArticleBlock> blocks;
  final String? byline;
  final String? siteName;
  final String? publishedAt;
  final String? language;
  final bool? declaredRtl;

  /// Non-null when this copy was explicitly stored offline.
  final DateTime? savedAt;

  bool get isSavedOffline => savedAt != null;

  int get wordCount {
    var count = _countWords(title);
    for (final block in blocks) {
      if (block.kind == NexArticleBlockKind.divider) continue;
      count += _countWords(block.text);
    }
    return count;
  }

  /// Estimated reading time in minutes (~200 words/minute).
  int get readingMinutes => math.max(1, (wordCount / 200).round());

  /// All readable text joined cleanly for clipboard copy or language detection.
  String get plainText {
    final buffer = StringBuffer();
    if (title.trim().isNotEmpty) {
      buffer.writeln(title.trim());
    }
    for (final block in blocks) {
      if (block.kind == NexArticleBlockKind.divider) continue;
      if (buffer.isNotEmpty) buffer.writeln();
      if (block.kind == NexArticleBlockKind.listItem) {
        final marker = block.ordered && block.index != null
            ? '${block.index}. '
            : '• ';
        buffer.writeln('$marker${block.text}');
      } else {
        buffer.writeln(block.text);
      }
    }
    return buffer.toString().trim();
  }

  NexArticleDocument copyWith({DateTime? savedAt, bool clearSavedAt = false}) =>
      NexArticleDocument(
        url: url,
        title: title,
        blocks: blocks,
        byline: byline,
        siteName: siteName,
        publishedAt: publishedAt,
        language: language,
        declaredRtl: declaredRtl,
        savedAt: clearSavedAt ? null : (savedAt ?? this.savedAt),
      );

  Map<String, Object?> toJson() => {
    'v': schemaVersion,
    'url': url,
    'title': title,
    if (byline != null && byline!.isNotEmpty) 'byline': byline,
    if (siteName != null && siteName!.isNotEmpty) 'siteName': siteName,
    if (publishedAt != null && publishedAt!.isNotEmpty)
      'publishedAt': publishedAt,
    if (language != null && language!.isNotEmpty) 'language': language,
    if (declaredRtl != null) 'rtl': declaredRtl,
    if (savedAt != null) 'savedAt': savedAt!.toUtc().toIso8601String(),
    'blocks': [for (final block in blocks) block.toJson()],
  };

  String encodeJson() => jsonEncode(toJson());

  static NexArticleDocument? tryDecodeJson(String source) {
    try {
      final decoded = jsonDecode(source);
      if (decoded is! Map) return null;
      final version = decoded['v'];
      if (version is! int || version > schemaVersion) return null;
      final url = decoded['url'];
      final title = decoded['title'];
      final rawBlocks = decoded['blocks'];
      if (url is! String || title is! String || rawBlocks is! List) {
        return null;
      }
      final blocks = <NexArticleBlock>[];
      for (final item in rawBlocks) {
        final parsed = NexArticleBlock.tryFromJson(item);
        if (parsed != null) blocks.add(parsed);
      }
      if (blocks.isEmpty) return null;
      final savedRaw = decoded['savedAt'];
      final savedAt = savedRaw is String ? DateTime.tryParse(savedRaw) : null;
      return NexArticleDocument(
        url: url,
        title: title,
        blocks: List.unmodifiable(blocks),
        byline: decoded['byline'] is String
            ? decoded['byline'] as String
            : null,
        siteName: decoded['siteName'] is String
            ? decoded['siteName'] as String
            : null,
        publishedAt: decoded['publishedAt'] is String
            ? decoded['publishedAt'] as String
            : null,
        language: decoded['language'] is String
            ? decoded['language'] as String
            : null,
        declaredRtl: decoded['rtl'] is bool ? decoded['rtl'] as bool : null,
        savedAt: savedAt,
      );
    } catch (_) {
      return null;
    }
  }
}

/// Why an article could not be loaded into the in-app reader.
enum NexArticleFailure {
  /// Offline, DNS failure, timeout, or connection problem.
  network,

  /// Login wall, subscription paywall, or HTTP 401/402/403 restriction.
  /// Nex never attempts to bypass logins or paywalls.
  accessRestricted,

  /// Not an HTML article, private/unsupported URL, or no extractable main prose.
  unreadable,
}

/// Outcome of fetching and extracting an article.
sealed class NexArticleFetchResult {
  const NexArticleFetchResult();
}

final class NexArticleLoaded extends NexArticleFetchResult {
  const NexArticleLoaded(this.article);
  final NexArticleDocument article;
}

final class NexArticleFailed extends NexArticleFetchResult {
  const NexArticleFailed(this.reason);
  final NexArticleFailure reason;
}

final RegExp _wordSplit = RegExp(r'\s+');

int _countWords(String text) {
  final trimmed = text.trim();
  if (trimmed.isEmpty) return 0;
  return trimmed.split(_wordSplit).where((w) => w.isNotEmpty).length;
}
