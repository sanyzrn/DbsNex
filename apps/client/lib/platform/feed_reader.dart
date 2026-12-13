import 'dart:isolate';

import 'package:nex_core/nex_core.dart';
import 'package:xml/xml.dart';
import 'package:xml/xml_events.dart';

import 'article_html_dom.dart';
import 'link_reader.dart';

const nexFeedItemLimit = 20;
const _maxFeedAddress = 2048;
const _maxTitle = 180;
const _maxExcerpt = 600;

String? nexFeedAddress(String value) {
  if (value.length > _maxFeedAddress) return null;
  final address = capturableLinkUrl(value);
  final uri = address == null ? null : Uri.tryParse(address);
  return uri != null && uri.userInfo.isEmpty && isPublicWebUrl(uri)
      ? address
      : null;
}

/// A subscription needs HTTPS on the Android release build. Article links
/// are still saved as printed by their publisher.
String? nexFeedSourceAddress(String value) {
  final address = nexFeedAddress(value);
  return address != null && Uri.parse(address).scheme == 'https'
      ? address
      : null;
}

class NexFeedItem {
  const NexFeedItem({
    required this.url,
    required this.title,
    this.excerpt = '',
    this.publishedAt,
  });

  final String url;
  final String title;
  final String excerpt;
  final DateTime? publishedAt;

  Map<String, Object?> toJson() => {
    'url': url,
    'title': title,
    'excerpt': excerpt,
    'publishedAt': publishedAt?.toUtc().toIso8601String(),
  };

  static NexFeedItem? fromJson(Object? value) {
    if (value is! Map) return null;
    final address = value['url'];
    final title = value['title'];
    final excerpt = value['excerpt'];
    final date = value['publishedAt'];
    if (address is! String || title is! String || title.isEmpty) return null;
    final url = nexFeedAddress(address);
    if (url == null) return null;
    return NexFeedItem(
      url: url,
      title: _clip(title, _maxTitle),
      excerpt: excerpt is String ? _clip(excerpt, _maxExcerpt) : '',
      publishedAt: date is String ? DateTime.tryParse(date) : null,
    );
  }
}

typedef NexFeedSnapshot = ({String title, List<NexFeedItem> items});
typedef NexFeedFetcher = Future<NexFeedSnapshot?> Function(String url);
typedef NexResolvedFeed = ({String url, NexFeedSnapshot snapshot});

const _atomNamespace = 'http://www.w3.org/2005/Atom';
const _atomAlternateUri = 'http://www.iana.org/assignments/relation/alternate';
const _contentNamespace = 'http://purl.org/rss/1.0/modules/content/';
const _dcNamespace = 'http://purl.org/dc/elements/1.1/';

Future<NexFeedSnapshot?> nexFetchFeed(String url, {LinkReader? reader}) async =>
    (await nexResolveFeed(url, reader: reader))?.snapshot;

/// Fetches an RSS/Atom feed directly, or follows a single HTML `<link
/// rel="alternate">` autodiscovery hop when the user pastes a site's homepage.
Future<NexResolvedFeed?> nexResolveFeed(
  String url, {
  LinkReader? reader,
}) async {
  final client = reader ?? LinkReader();
  try {
    final address = nexFeedSourceAddress(url);
    if (address == null) return null;
    final response = await client.readFeed(Uri.parse(address));
    if (response == null) return null;
    final (bytes, location, contentType) = response;
    final parsed = await Isolate.run(() {
      try {
        final xml = decodeFeedXmlBytes(bytes, contentType: contentType);
        return (snapshot: nexParseFeed(xml, location), discovered: null);
      } on FormatException {
        final html = decodeArticleHtmlBytes(bytes, contentType: contentType);
        return (
          snapshot: null,
          discovered: nexDiscoverFeedUrl(html, location),
        );
      }
    });
    if (parsed.snapshot case final snapshot?) {
      return (url: address, snapshot: snapshot);
    }
    final discovered = parsed.discovered;
    if (discovered == null || discovered == address) return null;
    final feedResponse = await client.readFeed(Uri.parse(discovered));
    if (feedResponse == null) return null;
    final (feedBytes, feedLocation, feedType) = feedResponse;
    final snapshot = await Isolate.run(() {
      final xml = decodeFeedXmlBytes(feedBytes, contentType: feedType);
      return nexParseFeed(xml, feedLocation);
    });
    return (url: discovered, snapshot: snapshot);
  } catch (_) {
    return null;
  } finally {
    if (reader == null) client.close();
  }
}

/// Finds the first public HTTPS RSS or Atom alternate link declared in an HTML
/// document (standard feed autodiscovery).
String? nexDiscoverFeedUrl(String html, Uri location) {
  final doc = parseArticleHtml(html);
  for (final element in doc.descendants()) {
    if (element.tag != 'link') continue;
    final rel = (element.attr('rel') ?? '').toLowerCase().split(RegExp(r'\s+'));
    if (!rel.contains('alternate')) continue;
    final type = (element.attr('type') ?? '').split(';').first.trim().toLowerCase();
    if (type != 'application/rss+xml' && type != 'application/atom+xml') {
      continue;
    }
    final rawHref = element.attr('href')?.trim();
    if (rawHref == null || rawHref.isEmpty) continue;
    final href = Uri.tryParse(rawHref);
    if (href == null) continue;
    final resolved = href.hasScheme
        ? rawHref
        : location.resolveUri(href).toString();
    final valid = nexFeedSourceAddress(resolved);
    if (valid != null) return valid;
  }
  return null;
}

/// RSS 2.0 and Atom 1.0. Check the XML budget before building a tree and
/// reject document types. No stylesheet, attachment or embedded resource is
/// loaded. A broken document is distinct from a valid feed with no articles.
NexFeedSnapshot nexParseFeed(String source, Uri location) {
  if (source.length > LinkReader.maxFeedBytes) {
    throw const FormatException('Feed too large');
  }
  var depth = 0;
  var events = 0;
  for (final event in parseEvents(source, validateNesting: true)) {
    if (++events > 20000 || event is XmlDoctypeEvent) {
      throw const FormatException('Unsupported feed XML');
    }
    if (event is XmlStartElementEvent && !event.isSelfClosing && ++depth > 40) {
      throw const FormatException('Feed XML too deep');
    }
    if (event is XmlEndElementEvent) depth--;
  }
  final root = XmlDocument.parse(source).rootElement;
  final atom =
      root.name.local == 'feed' && root.namespaceUri == _atomNamespace;
  final feedNs = atom ? _atomNamespace : null;
  final channel = atom
      ? root
      : root.name.local == 'rss'
      ? _element(root, 'channel', namespaceUri: null)
      : null;
  if (channel == null) throw const FormatException('Unknown feed format');

  final rows = <({NexFeedItem item, int index})>[];
  for (final node in channel.childElements) {
    if (node.name.local != (atom ? 'entry' : 'item')) continue;
    if (atom && node.namespaceUri != _atomNamespace) continue;
    final link = atom ? _atomLink(node) : _rssLink(node);
    if (link == null) continue;
    final (raw, owner) = link;
    final url = _resolve(raw, owner, location);
    if (url == null) continue;
    final headline = _feedText(
      _element(node, 'title', namespaceUri: feedNs),
      _maxTitle,
      atom: atom,
    );
    var excerpt = _feedText(
      _element(node, atom ? 'summary' : 'description', namespaceUri: feedNs),
      _maxExcerpt,
      atom: atom,
      rssHtml: true,
    );
    if (excerpt.isEmpty) {
      excerpt = _feedText(
        atom
            ? _element(node, 'content', namespaceUri: _atomNamespace)
            : _element(node, 'encoded', namespaceUri: _contentNamespace),
        _maxExcerpt,
        atom: atom,
        rssHtml: true,
      );
    }
    rows.add((
      index: rows.length,
      item: NexFeedItem(
        url: url,
        title: headline.isEmpty ? (urlHost(url) ?? url) : headline,
        excerpt: excerpt,
        publishedAt: _date(
          atom
              ? _element(node, 'published', namespaceUri: _atomNamespace) ??
                    _element(node, 'updated', namespaceUri: _atomNamespace)
              : _element(node, 'pubDate', namespaceUri: null) ??
                    _element(node, 'date', namespaceUri: _dcNamespace),
        ),
      ),
    ));
  }
  rows.sort((a, b) {
    final aDate = a.item.publishedAt;
    final bDate = b.item.publishedAt;
    if (aDate == null && bDate != null) return 1;
    if (bDate == null && aDate != null) return -1;
    final order = aDate == null || bDate == null ? 0 : bDate.compareTo(aDate);
    return order == 0 ? a.index.compareTo(b.index) : order;
  });
  final addresses = <String>{};
  return (
    title: _feedText(
      _element(channel, 'title', namespaceUri: feedNs),
      _maxTitle,
      atom: atom,
    ),
    items: List.unmodifiable(
      rows
          .map((r) => r.item)
          .where((item) => addresses.add(item.url))
          .take(nexFeedItemLimit),
    ),
  );
}

XmlElement? _element(
  XmlElement parent,
  String name, {
  String? namespaceUri,
}) {
  XmlElement? fallback;
  for (final node in parent.childElements) {
    if (node.name.local != name) continue;
    final ns = node.namespaceUri;
    final matchesNs = namespaceUri == null
        ? (ns == null || ns.isEmpty)
        : ns == namespaceUri;
    if (matchesNs) return node;
    fallback ??= node;
  }
  return namespaceUri == _contentNamespace || namespaceUri == _dcNamespace
      ? null
      : fallback;
}

(String, XmlElement)? _atomLink(XmlElement entry) {
  for (final link in entry.childElements.where(
    (e) => e.name.local == 'link' && e.namespaceUri == _atomNamespace,
  )) {
    final rel = link.getAttribute('rel')?.trim().toLowerCase();
    final type = link
        .getAttribute('type')
        ?.split(';')
        .first
        .trim()
        .toLowerCase();
    final href = link.getAttribute('href');
    if ((rel == null ||
            rel.isEmpty ||
            rel == 'alternate' ||
            rel == _atomAlternateUri) &&
        (type == null ||
            type.isEmpty ||
            type == 'text/html' ||
            type == 'application/xhtml+xml') &&
        href != null &&
        href.trim().isNotEmpty) {
      return (href, link);
    }
  }
  return null;
}

(String, XmlElement)? _rssLink(XmlElement entry) {
  final link = _element(entry, 'link', namespaceUri: null);
  if (link != null && link.innerText.trim().isNotEmpty) {
    return (link.innerText, link);
  }
  final guid = _element(entry, 'guid', namespaceUri: null);
  if (guid == null || guid.getAttribute('isPermaLink') == 'false') return null;
  final target = Uri.tryParse(guid.innerText.trim());
  return target?.hasAuthority == true ? (guid.innerText, guid) : null;
}

String? _resolve(String raw, XmlElement owner, Uri location) {
  if (raw.trim().isEmpty || raw.length > _maxFeedAddress) return null;
  final value = Uri.tryParse(raw.trim());
  if (value == null) return null;
  // Preserve exactly the spelling already stored by Nex for absolute links.
  if (value.hasScheme) return nexFeedAddress(raw);
  var base = location;
  final ancestors = <XmlElement>[];
  for (XmlNode? node = owner; node is XmlElement; node = node.parent) {
    ancestors.add(node);
  }
  for (final node in ancestors.reversed) {
    final rawBase = node.getAttribute('xml:base')?.trim();
    if (rawBase == null || rawBase.isEmpty) continue;
    final next = Uri.tryParse(rawBase);
    if (next == null) return null;
    base = base.resolveUri(next);
  }
  return nexFeedAddress(base.resolveUri(value).toString());
}

DateTime? _date(XmlElement? node) {
  final text = node?.innerText.trim();
  if (text == null || text.length > 80) return null;
  final iso = DateTime.tryParse(text);
  if (iso != null) return iso.toUtc();
  final match = _rssDate.firstMatch(text);
  if (match == null) return null;
  final month = _months.indexOf(match[2]!.toLowerCase()) + 1;
  if (month == 0) return null;
  var year = int.parse(match[3]!);
  if (year < 100) year += year < 50 ? 2000 : 1900;
  final day = int.parse(match[1]!);
  final hour = int.parse(match[4]!);
  final minute = int.parse(match[5]!);
  final second = int.parse(match[6] ?? '0');
  final utc = DateTime.utc(year, month, day, hour, minute, second);
  if (utc.month != month ||
      utc.day != day ||
      hour > 23 ||
      minute > 59 ||
      second > 59) {
    return null;
  }
  final rawZone = match[7]?.toUpperCase();
  if (rawZone == null || rawZone.isEmpty) return utc;
  final numeric = rawZone.startsWith('+') || rawZone.startsWith('-');
  if (!numeric) {
    final offset = _zoneMinutes[rawZone];
    return offset == null ? null : utc.subtract(Duration(minutes: offset));
  }
  final digits = rawZone.substring(1).replaceAll(':', '');
  final zoneHour = int.parse(digits.substring(0, 2));
  final zoneMinute = int.parse(digits.substring(2));
  if (zoneHour > 23 || zoneMinute > 59) return null;
  final offset = zoneHour * 60 + zoneMinute;
  return utc.subtract(
    Duration(minutes: rawZone.startsWith('+') ? offset : -offset),
  );
}

final _rssDate = RegExp(
  r'^(?:[a-z]{3,9},\s*)?(\d{1,2})\s+([a-z]{3})\s+(\d{2}|\d{4})\s+'
  r'(\d{1,2}):(\d{2})(?::(\d{2}))?(?:\s+([+-]\d{2}:?\d{2}|[a-z]{1,5}))?$',
  caseSensitive: false,
);
const _months = [
  'jan',
  'feb',
  'mar',
  'apr',
  'may',
  'jun',
  'jul',
  'aug',
  'sep',
  'oct',
  'nov',
  'dec',
];
const _zoneMinutes = {
  'GMT': 0,
  'UTC': 0,
  'UT': 0,
  'Z': 0,
  'BST': 60,
  'CET': 60,
  'CEST': 120,
  'IRST': 210,
  'IRDT': 270,
  'IST': 330,
  'EST': -300,
  'EDT': -240,
  'CST': -360,
  'CDT': -300,
  'MST': -420,
  'MDT': -360,
  'PST': -480,
  'PDT': -420,
};

String _feedText(
  XmlElement? element,
  int limit, {
  required bool atom,
  bool rssHtml = false,
}) {
  if (element == null) return '';
  final atomType = atom
      ? element.getAttribute('type')?.trim().toLowerCase()
      : null;
  final isXhtml = atomType == 'xhtml';
  final isHtml = atom ? (atomType == 'html' || isXhtml) : rssHtml;
  final raw = isXhtml
      ? element.children.map((child) => child.toXmlString()).join()
      : element.innerText;
  final snippet = _clip(raw, 8192);
  final words = isHtml ? parseArticleHtml(snippet).textContent : snippet;
  return _clip(words.replaceAll(RegExp(r'\s+'), ' ').trim(), limit);
}

String _clip(String value, int limit) => value.length <= limit
    ? value
    : String.fromCharCodes(value.runes.take(limit));
