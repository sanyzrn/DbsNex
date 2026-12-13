import 'dart:async';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:nex_client/platform/feed_reader.dart';
import 'package:nex_client/platform/following_store.dart';
import 'package:nex_client/platform/link_reader.dart';

void main() {
  final location = Uri.parse('https://journal.example/feeds/rss.xml');

  test(
    'RSS dates, exact links, safe excerpts, deduplication and relative links',
    () {
      final feed = nexParseFeed('''
<rss version="2.0"><channel><title>Design &amp; Type</title>
<item><title>Older duplicate</title><link>../articles/new?q=A%2fb#part</link>
  <pubDate>Tue, 01 Dec 2026 08:00:00 GMT</pubDate></item>
<item><title>طراحی تایپوگرافی</title><link>../articles/new?q=A%2fb#part</link>
  <pubDate>Wed, 02 Dec 2026 12:00:00 +0330</pubDate>
  <description><![CDATA[<p>Readable &amp; useful</p><script>unsafe()</script><img src="/tracker">]]></description></item>
<item><title>Elsewhere</title><guid>https://Elsewhere.example/Foo?b=2&amp;a=1</guid></item>
<item><title>Non-article</title><guid isPermaLink="false">https://x.example/ID</guid></item>
<item><title>Not public</title><link>http://127.0.0.1/article</link></item>
</channel></rss>
''', location);
      expect(feed.title, 'Design & Type');
      expect(feed.items.map((item) => item.title), [
        'طراحی تایپوگرافی',
        'Elsewhere',
      ]);
      expect(feed.items.first.excerpt, 'Readable & useful');
      expect(feed.items.first.publishedAt, DateTime.utc(2026, 12, 2, 8, 30));
      expect(
        feed.items.first.url,
        'https://journal.example/articles/new?q=A%2Fb#part',
      );
      expect(feed.items.last.url, 'https://Elsewhere.example/Foo?b=2&a=1');
    },
  );

  test('XML text titles retain angle brackets and literal entities', () {
    final feed = nexParseFeed("""
      <feed xmlns="http://www.w3.org/2005/Atom">
        <title>Learn &lt;code&gt;</title>
        <entry><title>Write &amp;lt;br&amp;gt; or &lt;br&gt;</title>
          <link href="/article" />
          <summary type="text">The literal &lt;tag&gt; belongs here.</summary>
        </entry>
        <entry><title type="html">&lt;em&gt;Formatted&lt;/em&gt;</title>
          <link href="/second" />
        </entry>
      </feed>
      """, location);
    expect(feed.title, 'Learn <code>');
    expect(feed.items.first.title, 'Write &lt;br&gt; or <br>');
    expect(feed.items.first.excerpt, 'The literal <tag> belongs here.');
    expect(feed.items.last.title, 'Formatted');
  });

  test('decodes XML encoding and ignores malformed RSS dates', () async {
    final reader = LinkReader(
      client: MockClient((request) async {
        return http.Response.bytes([
          ..."<?xml version='1.0' encoding='ISO-8859-1'?><rss><channel><title>Caf"
              .codeUnits,
          0xE9,
          ..."""
        </title>
        <item><title>Impossible date</title><link>/one</link>
        <pubDate>Fri, 31 Apr 2026 13:00:00 GMT</pubDate></item>
        <item><title>Named offset</title><link>/two</link>
        <pubDate>Fri, 30 Apr 2026 13:00:00 EDT</pubDate></item>
        </channel></rss>
        """
              .codeUnits,
        ], 200);
      }),
    );
    final feed = await nexFetchFeed(location.toString(), reader: reader);
    expect(feed?.title, 'Café');
    expect(feed?.items.first.publishedAt, DateTime.utc(2026, 4, 30, 17));
    expect(feed?.items.last.publishedAt, isNull);
  });

  test('concurrent spelling variants fetch one subscription', () async {
    final dir = Directory.systemTemp.createTempSync('same_feed_');
    addTearDown(() => dir.deleteSync(recursive: true));
    final fetch = Completer<NexFeedSnapshot?>();
    var requests = 0;
    final store = NexFollowingStore(
      dir.path,
      fetch: (_) {
        requests++;
        return fetch.future;
      },
    );
    await store.open();
    final one = store.add('https://Journal.example:443/feed?a=1&b=2#one');
    final two = store.add('https://journal.example/feed?a=1&b=2#two');
    expect(await store.add('http://journal.example/feed'), isNull);
    fetch.complete((title: 'Journal', items: <NexFeedItem>[]));
    expect((await one)?.id, (await two)?.id);
    expect(requests, 1);
    expect(store.sources, hasLength(1));
  });

  test('Atom alternate article links and inherited XML base', () {
    final feed = nexParseFeed('''
<atom:feed xmlns:atom="http://www.w3.org/2005/Atom" xml:base="../">
  <atom:title>Web journal</atom:title>
  <atom:entry xml:base="articles/">
    <atom:title>Accessible forms</atom:title>
    <atom:link href="wrong" rel="self" />
    <atom:link href="pdf" rel="alternate" type="application/pdf" />
    <atom:link href="forms" rel="alternate" type="text/html" />
    <atom:updated>2026-12-13T21:42:00Z</atom:updated>
    <atom:summary type="html">&lt;p&gt;Good contrast&lt;/p&gt;</atom:summary>
  </atom:entry>
</atom:feed>
''', location);
    final item = feed.items.single;
    expect(item.url, 'https://journal.example/articles/forms');
    expect(item.publishedAt, DateTime.utc(2026, 12, 13, 21, 42));
    expect(item.excerpt, 'Good contrast');
  });

  test('rejects document types and oversized or malformed feeds', () {
    for (final bad in [
      '<html><head/></html>',
      '<rss><channel></rss>',
      '<!DOCTYPE rss [<!ENTITY test "example">]><rss><channel/></rss>',
      '<rss><channel><title>${'a' * LinkReader.maxFeedBytes}</title></channel></rss>',
      '<rss><channel>${'<x>' * 50}${'</x>' * 50}</channel></rss>',
    ]) {
      expect(() => nexParseFeed(bad, location), throwsA(anything));
    }
    expect(nexParseFeed('<rss><channel/></rss>', location).items, isEmpty);
    final items = List.generate(
      40,
      (i) => '<item><title>$i</title><link>/$i</link></item>',
    );
    final feed = nexParseFeed(
      '<rss><channel>${items.join()}</channel></rss>',
      location,
    );
    expect(feed.items, hasLength(nexFeedItemLimit));
  });

  test('feed transport revalidates redirects and bounds the body', () async {
    final requested = <Uri>[];
    final reader = LinkReader(
      client: MockClient((request) async {
        requested.add(request.url);
        return switch (request.url.path) {
          '/private' => http.Response(
            '',
            302,
            headers: {'location': 'http://127.0.0.1/'},
          ),
          '/large' => http.Response('a' * (LinkReader.maxFeedBytes + 1), 200),
          '/feed' => http.Response(
            '',
            302,
            headers: {'location': '/other/latest.xml'},
          ),
          _ => http.Response(
            '<rss><channel><item><title>Story</title><link>story</link></item></channel></rss>',
            200,
          ),
        };
      }),
    );
    final feed = await nexFetchFeed(
      'https://journal.example/feed',
      reader: reader,
    );
    expect(feed?.items.single.url, 'https://journal.example/other/story');
    expect(
      await nexFetchFeed('https://journal.example/private', reader: reader),
      isNull,
    );
    expect(
      await nexFetchFeed('https://journal.example/large', reader: reader),
      isNull,
    );
    expect(requested.map((uri) => uri.path), [
      '/feed',
      '/other/latest.xml',
      '/private',
      '/large',
    ]);
  });

  test(
    'independent refreshes keep the last good snapshot and removal wins',
    () async {
      final root = Directory.systemTemp.createTempSync('nex_following_store_');
      addTearDown(() => root.deleteSync(recursive: true));
      final pending = Completer<NexFeedSnapshot?>();
      const one = 'https://one.example/feed';
      const two = 'https://two.example/feed';
      var blocked = false;
      var failSecond = false;
      var secondTitle = 'Second';
      final store = NexFollowingStore(
        root.path,
        fetch: (url) async {
          if (url == one && blocked) return pending.future;
          if (url == two && failSecond) return null;
          return (
            title: url == one ? 'First' : secondTitle,
            items: const <NexFeedItem>[],
          );
        },
      );
      final first = (await store.add(one))!;
      final second = (await store.add(two))!;
      expect((await store.add(two))?.id, second.id);
      blocked = true;
      final slow = store.refresh(first.id);
      secondTitle = 'Second refreshed';
      expect(await store.refresh(second.id), isTrue);
      failSecond = true;
      expect(await store.refresh(second.id), isFalse);
      expect(
        store.sources.singleWhere((s) => s.id == second.id).title,
        secondTitle,
      );
      await store.remove(first.id);
      pending.complete((
        title: 'First refreshed',
        items: const <NexFeedItem>[],
      ));
      expect(await slow, isFalse);
      final reopened = NexFollowingStore(
        root.path,
        fetch: (_) async => throw StateError('No automatic fetch'),
      );
      await reopened.open();
      expect(reopened.sources.single.title, secondTitle);
    },
  );

  test(
    'RSS namespace collisions, HTML block spacing, colon offsets, content fallbacks and HTML autodiscovery',
    () async {
      final rss = nexParseFeed('''
<rss version="2.0"
     xmlns:atom="http://www.w3.org/2005/Atom"
     xmlns:content="http://purl.org/rss/1.0/modules/content/"
     xmlns:dc="http://purl.org/dc/elements/1.1/">
  <channel>
    <atom:link rel="self" href="https://journal.example/rss.xml"/>
    <title>Tehran Tech</title>
    <item>
      <atom:link rel="self" href="https://journal.example/self"/>
      <title>Persian feed item</title>
      <link>https://journal.example/posts/iran-offset</link>
      <pubDate>Wednesday, 2 Dec 2026 8:05:00 +03:30</pubDate>
      <description><![CDATA[<p>First sentence.</p><p>Second sentence.</p>]]></description>
    </item>
    <item>
      <title>Content encoded fallback</title>
      <link>https://journal.example/posts/encoded</link>
      <dc:date>2026-12-01T10:00:00Z</dc:date>
      <content:encoded><![CDATA[<ul><li>Alpha</li><li>Beta</li></ul>]]></content:encoded>
    </item>
  </channel>
</rss>
''', location);
      expect(rss.items, hasLength(2));
      expect(rss.items.first.url, 'https://journal.example/posts/iran-offset');
      expect(rss.items.first.excerpt, 'First sentence. Second sentence.');
      expect(rss.items.first.publishedAt, DateTime.utc(2026, 12, 2, 4, 35));
      expect(rss.items.last.excerpt, 'Alpha Beta');
      expect(rss.items.last.publishedAt, DateTime.utc(2026, 12, 1, 10));

      final atom = nexParseFeed('''
<feed xmlns="http://www.w3.org/2005/Atom">
  <title>Atom Journal</title>
  <entry>
    <title>XHTML entry</title>
    <link rel="ALTERNATE" type="text/html; charset=utf-8" href="/atom-story"/>
    <content type="xhtml">
      <div xmlns="http://www.w3.org/1999/xhtml"><p>One.</p><p>Two.</p></div>
    </content>
  </entry>
</feed>
''', location);
      expect(atom.items.single.url, 'https://journal.example/atom-story');
      expect(atom.items.single.excerpt, 'One. Two.');

      // HTML autodiscovery follows one public HTTPS alternate link.
      final reader = LinkReader(
        client: MockClient((request) async {
          if (request.url.path == '/') {
            return http.Response(
              '<html><head>'
              '<link rel="alternate" type="application/rss+xml" href="/blog/feed.xml">'
              '</head><body>Hello</body></html>',
              200,
              headers: {'content-type': 'text/html; charset=utf-8'},
            );
          }
          if (request.url.path == '/blog/feed.xml') {
            return http.Response(
              '<rss><channel><title>Discovered</title>'
              '<item><title>Found</title><link>/post</link></item>'
              '</channel></rss>',
              200,
              headers: {'content-type': 'application/rss+xml'},
            );
          }
          return http.Response('', 404);
        }),
      );
      final resolved = await nexResolveFeed(
        'https://journal.example/',
        reader: reader,
      );
      expect(resolved?.url, 'https://journal.example/blog/feed.xml');
      expect(resolved?.snapshot.title, 'Discovered');
      expect(resolved?.snapshot.items.single.url, 'https://journal.example/post');

      // Trailing-dot local hostnames stay blocked.
      expect(isPublicWebUrl(Uri.parse('https://localhost./feed')), isFalse);
      expect(isPublicWebUrl(Uri.parse('https://router.local./feed')), isFalse);
    },
  );

  test('Following store normalizes trailing slash and round-trips backup/clear', () async {
    final root = Directory.systemTemp.createTempSync('nex_following_backup_');
    addTearDown(() => root.deleteSync(recursive: true));
    final store = NexFollowingStore(
      root.path,
      fetch: (_) async => (
        title: 'Design',
        items: const [
          NexFeedItem(url: 'https://design.example/p1', title: 'Post 1'),
        ],
      ),
    );
    final first = (await store.add('https://design.example/feed/'))!;
    final dup = (await store.add('https://design.example/feed'))!;
    expect(dup.id, first.id);

    final exported = await store.exportForBackup();
    expect(exported, hasLength(1));

    await store.clear();
    expect(store.sources, isEmpty);

    await store.restoreFromBackup(exported);
    expect(store.sources, hasLength(1));
    expect(store.sources.single.title, 'Design');
    expect(store.sources.single.items.single.url, 'https://design.example/p1');
  });
}
