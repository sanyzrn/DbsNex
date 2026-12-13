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

Future<NexFeedSnapshot?> nexFetchFeed(String url, {LinkReader? reader}) async {
  final client = reader ?? LinkReader();
  try {
    final address = nexFeedSourceAddress(url);
    if (address == null) return null;
    final response = await client.readFeed(Uri.parse(address));
    if (response == null) return null;
    final (bytes, location, contentType) = response;
    return await Isolate.run(() {
      final xml = decodeFeedXmlBytes(bytes, contentType: contentType);
      return nexParseFeed(xml, location);
    });
  } catch (_) {
    return null;
  } finally {
    if (reader == null) client.close();
  }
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
      root.name.local == 'feed' &&
      root.namespaceUri == 'http://www.w3.org/2005/Atom';
  final channel = atom
      ? root
      : root.name.local == 'rss'
      ? _element(root, 'channel')
      : null;
  if (channel == null) throw const FormatException('Unknown feed format');

  final rows = <({NexFeedItem item, int index})>[];
  for (final node in channel.childElements) {
    if (node.name.local != (atom ? 'entry' : 'item')) continue;
    final link = atom ? _atomLink(node) : _rssLink(node);
    if (link == null) continue;
    final (raw, owner) = link;
    final url = _resolve(raw, owner, location);
    if (url == null) continue;
    final headline = _feedText(_element(node, 'title'), _maxTitle, atom: atom);
    final excerpt = _feedText(
      _element(node, atom ? 'summary' : 'description'),
      _maxExcerpt,
      atom: atom,
      rssHtml: true,
    );
    rows.add((
      index: rows.length,
      item: NexFeedItem(
        url: url,
        title: headline.isEmpty ? (urlHost(url) ?? url) : headline,
        excerpt: excerpt,
        publishedAt: _date(
          atom
              ? _element(node, 'published') ?? _element(node, 'updated')
              : _element(node, 'pubDate'),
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
    title: _feedText(_element(channel, 'title'), _maxTitle, atom: atom),
    items: List.unmodifiable(
      rows
          .map((r) => r.item)
          .where((item) => addresses.add(item.url))
          .take(nexFeedItemLimit),
    ),
  );
}

XmlElement? _element(XmlElement parent, String name) =>
    parent.childElements.where((node) => node.name.local == name).firstOrNull;

(String, XmlElement)? _atomLink(XmlElement entry) {
  for (final link in entry.childElements.where((e) => e.name.local == 'link')) {
    final rel = link.getAttribute('rel');
    final type = link.getAttribute('type');
    final href = link.getAttribute('href');
    if ((rel == null || rel == 'alternate') &&
        (type == null ||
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
  final link = _element(entry, 'link');
  if (link != null && link.innerText.trim().isNotEmpty) {
    return (link.innerText, link);
  }
  final guid = _element(entry, 'guid');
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
    final rawBase = node.getAttribute('xml:base');
    if (rawBase == null) continue;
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
  final zone = match[7]!.toUpperCase();
  final numeric = zone.startsWith('+') || zone.startsWith('-');
  if (!numeric) {
    final offset = _zoneMinutes[zone];
    return offset == null ? null : utc.subtract(Duration(minutes: offset));
  }
  final zoneHour = int.parse(zone.substring(1, 3));
  final zoneMinute = int.parse(zone.substring(3));
  if (zoneHour > 23 || zoneMinute > 59) return null;
  final offset = zoneHour * 60 + zoneMinute;
  return utc.subtract(
    Duration(minutes: zone.startsWith('+') ? offset : -offset),
  );
}

final _rssDate = RegExp(
  r'^(?:[a-z]{3},\s*)?(\d{1,2})\s+([a-z]{3})\s+(\d{2}|\d{4})\s+'
  r'(\d{2}):(\d{2})(?::(\d{2}))?\s+([+-]\d{4}|[a-z]{1,5})$',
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
  final snippet = _clip(element.innerText, 8192);
  final html = atom ? element.getAttribute('type') == 'html' : rssHtml;
  final words = html ? parseArticleHtml(snippet).textContent : snippet;
  return _clip(words.replaceAll(RegExp(r'\s+'), ' ').trim(), limit);
}

String _clip(String value, int limit) => value.length <= limit
    ? value
    : String.fromCharCodes(value.runes.take(limit));
