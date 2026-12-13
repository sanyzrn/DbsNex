final _linkEdgeMarks = RegExp(
  r'^[\s\u061C\u200B\u200E\u200F\u202A-\u202E\u2060\u2066-\u2069\uFEFF]+|'
  r'[\s\u061C\u200B\u200E\u200F\u202A-\u202E\u2060\u2066-\u2069\uFEFF]+$',
);
final _linkInteriorMarks = RegExp(
  r'[\s\u061C\u200B\u200E\u200F\u202A-\u202E\u2060\u2066-\u2069\uFEFF]',
);
final _domainLabel = RegExp(
  r'^[\p{L}\p{N}](?:[\p{L}\p{N}-]*[\p{L}\p{N}])?$',
  unicode: true,
);
final _domainTld = RegExp(
  r'^(?:xn--[a-z0-9-]+|\p{L}{2,})$',
  unicode: true,
  caseSensitive: false,
);
final _numericHost = RegExp(r'^[0-9.]+$');
const _commonFileExtensions = {
  'apk',
  'cpp',
  'css',
  'csv',
  'dart',
  'dmg',
  'doc',
  'docx',
  'exe',
  'gif',
  'gz',
  'hpp',
  'htm',
  'html',
  'iso',
  'java',
  'jpeg',
  'jpg',
  'js',
  'json',
  'jsx',
  'kt',
  'm4a',
  'md',
  'mp3',
  'mp4',
  'nexbak',
  'nexfull',
  'pdf',
  'php',
  'png',
  'ppt',
  'pptx',
  'py',
  'rar',
  'rb',
  'scss',
  'sql',
  'sqlite',
  'svg',
  'swift',
  'tar',
  'toml',
  'ts',
  'tsx',
  'txt',
  'vue',
  'wav',
  'webp',
  'xls',
  'xlsx',
  'xml',
  'yaml',
  'yml',
  'zip',
};

String _decodeHost(String host) {
  if (!host.contains('%')) return host;
  try {
    return Uri.decodeComponent(host);
  } on ArgumentError {
    return host;
  }
}

String _unwrappedLink(String raw) {
  final text = raw.replaceAll(_linkEdgeMarks, '');
  if (text.length < 2) return text;
  const wrappers = {'<': '>', '"': '"', '“': '”', '«': '»'};
  if (wrappers[text[0]] == text[text.length - 1]) {
    return text.substring(1, text.length - 1).replaceAll(_linkEdgeMarks, '');
  }
  return text;
}

/// Turns what someone actually pasted into something openable, or null.
///
/// The permissive half is deliberate: a share sheet, a chat app and a browser
/// address bar all hand over slightly different text for the same page, and
/// `example.com/x` is what a person types. Prefixing `https://` when there is
/// no scheme is the one guess worth making, because a link note that cannot be
/// opened is not a link note.
///
/// The strict half matters more. Only http and https survive: `javascript:`,
/// `data:` and `file:` are all things a URL launcher would happily act on, and
/// none of them are a bookmark. Anything with no host — `https://`, a bare
/// word, a sentence someone pasted by mistake — is not a URL either.
String? normaliseUrl(String raw) {
  final text = _unwrappedLink(raw);
  if (text.isEmpty) return null;
  if (text.contains(_linkInteriorMarks)) return null;

  final withScheme = text.contains('://') ? text : 'https://$text';
  final uri = Uri.tryParse(withScheme);
  if (uri == null) return null;
  if (uri.scheme != 'http' && uri.scheme != 'https') return null;
  final host = uri.host;
  if (host.isEmpty || uri.port > 65535) return null;
  // A host has to look like one: a dotted name, an IPv6 address, or localhost.
  if (!host.contains('.') && !host.contains(':') && host != 'localhost') {
    return null;
  }
  return uri.toString();
}

/// Validates a captured URL while keeping the address as written. A bare
/// host still gets the default scheme that makes it an openable link.
String? capturableLinkUrl(String raw) {
  if (normaliseUrl(raw) == null) return null;
  final text = _unwrappedLink(raw);
  return text.contains('://') ? text : 'https://$text';
}

/// The original address in a whole-field paste, excluding surrounding
/// clipboard marks. An email address or other bare user-info is ordinary text.
String? pastedLinkAddress(String raw) {
  final unwrapped = _unwrappedLink(raw);
  final url = capturableLinkUrl(unwrapped);
  if (url == null) return null;
  final uri = Uri.parse(url);
  if (uri.userInfo.isNotEmpty) return null;
  final hasScheme = unwrapped.contains('://');
  final rawHost = uri.host;
  final host = _decodeHost(rawHost);
  if (!host.contains(':')) {
    final trimmedHost = host.endsWith('.')
        ? host.substring(0, host.length - 1)
        : host;
    final labels = trimmedHost.split('.');
    if (!labels.every(_domainLabel.hasMatch)) return null;
    final isNumeric = _numericHost.hasMatch(trimmedHost);
    // A decimal or dotted date is only an address if it is an IPv4 literal.
    if (isNumeric &&
        (labels.length != 4 ||
            labels.any((part) => (int.tryParse(part) ?? 256) > 255))) {
      return null;
    }
    if (!hasScheme) {
      if (trimmedHost.toLowerCase() == 'localhost' && !uri.hasPort) {
        return null;
      }
      if (!isNumeric && labels.length >= 2) {
        final tld = labels.last.toLowerCase();
        if (!_domainTld.hasMatch(tld)) return null;
        final bareToken =
            !trimmedHost.toLowerCase().startsWith('www.') &&
            !uri.hasPort &&
            uri.path.isEmpty &&
            !uri.hasQuery &&
            !uri.hasFragment;
        if (bareToken && _commonFileExtensions.contains(tld)) return null;
      }
    }
  }
  return unwrapped;
}

/// A web address inside ordinary writing. Offsets refer to the original
/// text: recognising a link never rewrites the note or consumes punctuation.
typedef NexTextLink = ({int start, int end, String url});

final _textLinkPattern = RegExp(
  r'''(?<![\w@])(?:https?://|www\.)[^\s<>"\u200B-\u200F\u202A-\u202E\u2066-\u2069]+''',
  caseSensitive: false,
);

/// Persian and Arabic letters, which no host a person types contains.
final _arabicScript = RegExp(
  r'[\u0600-\u06FF\u0750-\u077F\uFB50-\uFDFF\uFE70-\uFEFF]',
);

Iterable<NexTextLink> nexTextLinks(String text) sync* {
  for (final match in _textLinkPattern.allMatches(text)) {
    var address = match.group(0)!;
    // Persian written straight after an address, with no space between —
    // "https://example.comسلام" — is the next word, not part of the domain.
    // Only the host is cut there: a path in Persian, the way fa.wikipedia
    // writes its articles, is still the address.
    final hostStart = address.contains('://') ? address.indexOf('://') + 3 : 0;
    var hostEnd = address.indexOf(RegExp(r'[/?#]'), hostStart);
    if (hostEnd < 0) hostEnd = address.length;
    final foreign = _arabicScript.firstMatch(
      address.substring(hostStart, hostEnd),
    );
    if (foreign != null) {
      address = address.substring(0, hostStart + foreign.start);
    }
    while (address.isNotEmpty) {
      final last = address[address.length - 1];
      final opening = {')': '(', ']': '[', '}': '{'}[last];
      final unbalanced =
          opening != null &&
          last.allMatches(address).length > opening.allMatches(address).length;
      if (unbalanced || '.,!?;:،؛؟۔\u0027'.contains(last)) {
        address = address.substring(0, address.length - 1);
      } else {
        break;
      }
    }
    final url = normaliseUrl(address);
    if (url != null) {
      yield (start: match.start, end: match.start + address.length, url: url);
    }
  }
}

/// The part of a URL worth showing next to a title — `example.com`, not
/// `https://www.example.com/a/very/long/path?utm_source=...`.
///
/// `www.` goes because it is noise on every site that still uses it and tells
/// the reader nothing about which site they are looking at.
String? urlHost(String? url) {
  if (url == null) return null;
  final uri = Uri.tryParse(url.trim());
  final host = uri?.host;
  if (host == null || host.isEmpty) return null;
  return host.startsWith('www.') ? host.substring(4) : host;
}

/// The link a share carries, and any words around it, when the share is a
/// link — or null when it is ordinary text.
///
/// Chrome and most browsers share a page as plain text: the bare address, or
/// the page title and the address on two lines. Capturing that as a text note
/// lost the link's preview and its place among links. This recognises a
/// share with exactly one `http`/`https` address and at most a short line or
/// two of words around it; anything longer, or with several addresses, is
/// text that happens to contain a link and stays a text note.
///
/// The words are returned, not dropped: they become the link note's caption,
/// so nothing that was shared is lost.
({String url, String? words})? sharedLink(String text) {
  final trimmed = text.trim();
  if (trimmed.isEmpty || trimmed.length > 4096) return null;
  final matches = RegExp(
    r'https?://\S+',
    caseSensitive: false,
  ).allMatches(trimmed).toList();
  if (matches.length != 1) return null;
  final match = matches.single;
  final url = capturableLinkUrl(match.group(0)!);
  if (url == null) return null;
  final words = trimmed.replaceRange(match.start, match.end, '').trim();
  if (words.length > 280 || '\n'.allMatches(words).length > 1) return null;
  return (url: url, words: words.isEmpty ? null : words);
}

/// What someone wrote in a link box, as a link: an address on its own —
/// with or without its scheme, the way people type one — or one address
/// with a short line around it, which becomes the link's caption (see
/// [sharedLink]). Null when it is neither.
({String url, String? words})? writtenLink(String text) {
  final bare = capturableLinkUrl(text);
  if (bare != null) return (url: bare, words: null);
  return sharedLink(text);
}

/// The canonical watch address of a YouTube video, or null when [url] is not
/// one.
///
/// Recognises what people actually save: `youtube.com/watch?v=`, the
/// `youtu.be/` short link a share sheet produces, Shorts, live streams and
/// embeds, on the `www.`, `m.` and `music.` hosts. A channel, a playlist or a
/// search is not a video and answers null.
///
/// Canonical because the address is handed to a model that fetches it
/// itself (2.1.7): one form it is known to accept, with tracking parameters
/// such as `si=` and `t=` left behind.
String? nexYouTubeWatchUrl(String? url) {
  final normalised = url == null ? null : normaliseUrl(url);
  final uri = normalised == null ? null : Uri.tryParse(normalised);
  if (uri == null) return null;
  final host = uri.host.toLowerCase();
  final segments = uri.pathSegments.where((s) => s.isNotEmpty).toList();
  String? id;
  if (host == 'youtu.be') {
    id = segments.firstOrNull;
  } else if (const {
    'youtube.com',
    'www.youtube.com',
    'm.youtube.com',
    'music.youtube.com',
  }.contains(host)) {
    if (segments.firstOrNull == 'watch') {
      id = uri.queryParameters['v'];
    } else if (segments.length >= 2 &&
        const {'shorts', 'live', 'embed'}.contains(segments.first)) {
      id = segments[1];
    }
  }
  if (id == null || !RegExp(r'^[A-Za-z0-9_-]{11}$').hasMatch(id)) return null;
  return 'https://www.youtube.com/watch?v=$id';
}
