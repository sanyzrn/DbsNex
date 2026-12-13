import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:nex_client/platform/article_document.dart';
import 'package:nex_client/platform/article_extractor.dart';
import 'package:nex_client/platform/article_html_dom.dart';
import 'package:nex_client/platform/link_reader.dart';

void main() {
  testWidgets('the reader shares one deadline across redirects and body', (
    tester,
  ) async {
    final requested = <String>[];
    final reader = LinkReader(
      client: MockClient((request) async {
        requested.add(request.url.path);
        await Future<void>.delayed(const Duration(milliseconds: 40));
        return request.url.path == '/start'
            ? http.Response('', 302, headers: {'location': '/article'})
            : http.Response('article', 200);
      }),
    );
    LinkPageResponse? result;
    final done = reader
        .readPage(
          'https://example.com/start',
          timeout: const Duration(milliseconds: 60),
        )
        .then((value) {
          result = value;
        });
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 40));
    expect(requested, ['/start', '/article']);
    await tester.pump(const Duration(milliseconds: 20));
    expect(result?.status, LinkPageFetchStatus.network);
    await tester.pump(const Duration(milliseconds: 20));
    await done;
    expect(result?.status, LinkPageFetchStatus.network);
  });

  group('NexArticleExtractor.extractFromHtml', () {
    test('extracts Persian RTL article hierarchy and strips clutter & scripts', () {
      const html = '''
<!doctype html>
<html lang="fa" dir="rtl">
<head>
  <meta charset="utf-8">
  <title>آیندهٔ خواندن آرام در موبایل | ویرگول</title>
  <meta property="og:site_name" content="ویرگول">
  <meta name="author" content="سارا رضایی">
  <meta property="article:published_time" content="2026-05-10T09:00:00Z">
  <style>.hero { color: red; }</style>
  <script>window.alert("should never appear"); var x = 1 < 2;</script>
</head>
<body>
  <nav class="navbar"><a href="/">خانه</a> <a href="/login">ورود</a></nav>
  <aside class="sidebar">
    <p>مطالب پیشنهادی و تبلیغات جانبی که نباید در متن اصلی بیاید.</p>
  </aside>
  <main>
    <article class="post-content">
      <h1>آیندهٔ خواندن آرام در موبایل</h1>
      <p>خواندن متن‌های بلند روی صفحه‌نمایش باریک گوشی، زمانی لذت‌بخش است که حواس‌پرتی‌های صفحه کنار بروند و فاصلهٔ خطوط برای چشم فارسی‌خوان تنظیم شده باشد.</p>
      <img src="https://example.com/banner.jpg" alt="تصویر تزئینی" onerror="alert(1)">
      <video src="https://example.com/clip.mp4"></video>
      <h2>چرا تایپوگرافی فارسی متفاوت است؟</h2>
      <p>حروف فارسی به&zwnj;هم پیوسته‌اند و نقطه‌ها در بالا و پایین خط کرسی قرار می‌گیرند، بنابراین فاصلهٔ سطر بیشتر و حذف کشیدگی غیرضروری خوانایی را چند برابر می‌کند.</p>
      <blockquote>&laquo;طراحی خوب زمانی موفق است که خواننده فقط متن را ببیند و نه حاشیه‌ها را.&raquo;</blockquote>
      <h3>سه اصل کلیدی</h3>
      <ol>
        <li>حذف منوها، نوارهای اشتراک‌گذاری و کادرهای تبلیغاتی از بدنهٔ متن.</li>
        <li>حفظ سلسله‌مراتب واضح تیترها، بندها و نقل‌قول‌ها برای مرور سریع.</li>
        <li>امکان ذخیرهٔ نسخهٔ متنی برای مطالعهٔ بدون اینترنت در سفر.</li>
      </ol>
      <div class="related-posts">
        <a href="/other">مطلب مرتبط یک</a>
        <a href="/other2">مطلب مرتبط دو</a>
      </div>
    </article>
  </main>
  <footer>تمامی حقوق محفوظ است</footer>
</body>
</html>
''';

      final result = NexArticleExtractor.extractFromHtml(
        html,
        url: 'https://virgool.io/post/calm-reading',
      );
      expect(result, isA<NexArticleLoaded>());
      final article = (result as NexArticleLoaded).article;

      expect(article.title, 'آیندهٔ خواندن آرام در موبایل');
      expect(article.siteName, 'ویرگول');
      expect(article.byline, 'سارا رضایی');
      expect(article.declaredRtl, isTrue);
      expect(article.language, 'fa');

      // Duplicate h1 equal to masthead title is omitted; h2, h3, p, quote, ol kept.
      expect(
        article.blocks.map((b) => b.kind).toList(),
        equals([
          NexArticleBlockKind.paragraph,
          NexArticleBlockKind.heading2,
          NexArticleBlockKind.paragraph,
          NexArticleBlockKind.blockquote,
          NexArticleBlockKind.heading3,
          NexArticleBlockKind.listItem,
          NexArticleBlockKind.listItem,
          NexArticleBlockKind.listItem,
        ]),
      );

      // ZWNJ and guillemets decoded cleanly.
      expect(article.blocks[2].text, contains('به‌هم'));
      expect(article.blocks[3].text, contains('«طراحی خوب'));
      expect(article.blocks[5].ordered, isTrue);
      expect(article.blocks[5].index, 1);

      // No scripts, styles, nav, sidebar, footer, or image/video markup leaked.
      final plain = article.plainText;
      expect(plain, isNot(contains('window.alert')));
      expect(plain, isNot(contains('color: red')));
      expect(plain, isNot(contains('تبلیغات جانبی')));
      expect(plain, isNot(contains('مطلب مرتبط')));
      expect(plain, isNot(contains('تمامی حقوق')));
      expect(plain, isNot(contains('banner.jpg')));
    });

    test(
      'uses the article heading and distinguishes source wraps from breaks',
      () {
        final loaded = NexArticleExtractor.extractFromHtml("""
        <header><h1>The news masthead</h1></header>
        <article><h1>Spacing on the web</h1>
          <p>Source-wrapped prose
            continues on the same line in a browser.<br>Here comes an actual
            line break, and the literal text &amp;lt;tag&amp;gt; stays as written.</p>
          <p>This second paragraph makes it clear where the article itself ends.</p>
        </article>
        """, url: 'https://example.com/reader') as NexArticleLoaded;
        expect(loaded.article.title, 'Spacing on the web');
        expect(
          loaded.article.blocks.first.text,
          'Source-wrapped prose continues on the same line in a browser.\n'
          'Here comes an actual line break, and the literal text &lt;tag&gt; stays as written.',
        );
      },
    );

    test('extracts English article with JSON-LD metadata and code blocks', () {
      const html = '''
<html lang="en">
<head>
  <title>Writing Fast Parsers — Dev Journal</title>
  <meta property="og:site_name" content="Dev Journal">
  <script type="application/ld+json">
  {
    "@context": "https://schema.org",
    "@type": "BlogPosting",
    "headline": "Writing Fast Parsers",
    "author": {"@type": "Person", "name": "Ada Lovelace"},
    "datePublished": "2026-04-01T12:00:00Z"
  }
  </script>
</head>
<body>
  <article>
    <h1>Writing Fast Parsers</h1>
    <p>Parsers work best when they do one clean pass over the input stream and avoid unnecessary backtracking on untrusted documents.</p>
    <h2>Example loop</h2>
    <pre><code>for (var i = 0; i &lt; input.length; i++) {
  scan(input[i]);
}</code></pre>
    <ul>
      <li>Keep memory bounded with hard caps on stream size.</li>
      <li>Decode entities once during tokenization.</li>
    </ul>
  </article>
</body>
</html>
''';
      final result = NexArticleExtractor.extractFromHtml(
        html,
        url: 'https://example.org/parsers',
      );
      expect(result, isA<NexArticleLoaded>());
      final article = (result as NexArticleLoaded).article;
      expect(article.title, 'Writing Fast Parsers');
      expect(article.byline, 'Ada Lovelace');
      expect(article.siteName, 'Dev Journal');
      expect(
        article.blocks.any((b) => b.kind == NexArticleBlockKind.codeBlock),
        isTrue,
      );
      final code = article.blocks.firstWhere(
        (b) => b.kind == NexArticleBlockKind.codeBlock,
      );
      expect(code.text, contains('i < input.length'));
    });

    test(
      'classifies paywall / login stub as accessRestricted without bypass',
      () {
        const html = '''
<html><head><title>Subscribers Only</title></head>
<body>
  <main>
    <h1>Sign in to continue reading</h1>
    <p>This article is for subscribers only. Please sign in to continue or subscribe to continue reading the full story.</p>
  </main>
</body></html>
''';
        final result = NexArticleExtractor.extractFromHtml(
          html,
          url: 'https://news.example.com/locked',
        );
        expect(result, isA<NexArticleFailed>());
        expect(
          (result as NexArticleFailed).reason,
          NexArticleFailure.accessRestricted,
        );
      },
    );

    test('classifies empty or JS-shell page as unreadable', () {
      const html = '''
<html><head><title>App</title></head>
<body><div id="root"></div><script>bootApp();</script></body></html>
''';
      final result = NexArticleExtractor.extractFromHtml(
        html,
        url: 'https://app.example.com/dashboard',
      );
      expect(result, isA<NexArticleFailed>());
      expect((result as NexArticleFailed).reason, NexArticleFailure.unreadable);
    });

    test('decodes legacy Windows-1256 Persian HTML bytes', () {
      // "سلام دنيا" in Windows-1256 bytes (0xED is Arabic yeh U+064A in CP1256).
      final cp1256Bytes = Uint8List.fromList([
        ...ascii.encode(
          '<html><head><meta charset="windows-1256"></head><body><p>',
        ),
        0xD3,
        0xE1,
        0xC7,
        0xE3,
        0x20,
        0xCF,
        0xE4,
        0xED,
        0xC7,
        ...ascii.encode('</p></body></html>'),
      ]);
      final decoded = decodeArticleHtmlBytes(cp1256Bytes);
      expect(decoded, contains('سلام دنيا'));
    });
  });

  group('NexArticleExtractor.fetch network & security guards', () {
    test('refuses private/local URLs and redirects to loopback', () async {
      final client = _FakeHttpClient((request) async {
        return http.StreamedResponse(
          const Stream.empty(),
          302,
          headers: {'location': 'http://127.0.0.1:8080/internal'},
        );
      });
      final reader = LinkReader(client: client);
      final local = await NexArticleExtractor.fetch(
        'http://192.168.1.1/admin',
        reader: reader,
      );
      expect(local, isA<NexArticleFailed>());
      expect((local as NexArticleFailed).reason, NexArticleFailure.unreadable);
      expect(client.requests, isEmpty);

      final redirected = await NexArticleExtractor.fetch(
        'https://public.example.com/start',
        reader: reader,
      );
      expect(redirected, isA<NexArticleFailed>());
      expect(
        (redirected as NexArticleFailed).reason,
        NexArticleFailure.unreadable,
      );
      expect(client.requests, ['https://public.example.com/start']);
    });

    test('reports HTTP 401/403 as accessRestricted', () async {
      final client = _FakeHttpClient((request) async {
        return http.StreamedResponse(
          const Stream.empty(),
          403,
          headers: {'content-type': 'text/html'},
        );
      });
      final result = await NexArticleExtractor.fetch(
        'https://members.example.com/post',
        reader: LinkReader(client: client),
      );
      expect(result, isA<NexArticleFailed>());
      expect(
        (result as NexArticleFailed).reason,
        NexArticleFailure.accessRestricted,
      );
    });

    test('reports non-HTML responses as unreadable', () async {
      final client = _FakeHttpClient((request) async {
        return http.StreamedResponse(
          Stream.value([1, 2, 3, 4]),
          200,
          headers: {'content-type': 'application/pdf'},
        );
      });
      final result = await NexArticleExtractor.fetch(
        'https://docs.example.com/guide.pdf',
        reader: LinkReader(client: client),
      );
      expect(result, isA<NexArticleFailed>());
      expect((result as NexArticleFailed).reason, NexArticleFailure.unreadable);
    });

    test('reports network/socket failures as network', () async {
      final client = _FakeHttpClient((request) async {
        throw const SocketException('No internet');
      });
      final result = await NexArticleExtractor.fetch(
        'https://example.com/offline-post',
        reader: LinkReader(client: client),
      );
      expect(result, isA<NexArticleFailed>());
      expect((result as NexArticleFailed).reason, NexArticleFailure.network);
    });

    test('preserves breaks in multi-paragraph blockquotes and skips wrapped page headers', () {
      const html = '''
<!doctype html>
<html>
<head>
  <meta property="og:title" content="Real Article Title">
</head>
<body>
  <div id="app">
    <header><h1>Site Navbar Brand</h1></header>
    <p>This is a full-length opening paragraph with plenty of readable content to ensure extraction succeeds cleanly on body fallback.</p>
    <blockquote><p>First quoted paragraph.</p><p>Second quoted paragraph.</p></blockquote>
    <ul><li>Parent item<ul><li>Nested child one</li><li>Nested child two</li></ul></li></ul>
    <p>Another full-length closing paragraph with additional context so the article meets the minimum content threshold easily.</p>
  </div>
</body>
</html>
''';
      final result = NexArticleExtractor.extractFromHtml(
        html,
        url: 'https://example.org/wrapped',
      );
      expect(result, isA<NexArticleLoaded>());
      final article = (result as NexArticleLoaded).article;
      expect(article.title, 'Real Article Title');
      final quote = article.blocks.singleWhere(
        (b) => b.kind == NexArticleBlockKind.blockquote,
      );
      expect(quote.text, 'First quoted paragraph.\nSecond quoted paragraph.');
      final item = article.blocks.singleWhere(
        (b) => b.kind == NexArticleBlockKind.listItem,
      );
      expect(
        item.text,
        contains('Parent item\nNested child one\nNested child two'),
      );
    });

    test('decodes windows-1252 punctuation and tolerates malformed UTF-8 feed bytes', () {
      final cp1252 = Uint8List.fromList([
        ...'Hello '.codeUnits,
        0x93, // “
        ...'world'.codeUnits,
        0x94, // ”
        0x97, // —
      ]);
      expect(
        decodeArticleHtmlBytes(
          cp1252,
          contentType: 'text/html; charset=windows-1252',
        ),
        'Hello “world”—',
      );
      final malformedUtf8 = Uint8List.fromList([
        ...'<rss><channel><title>Ok '.codeUnits,
        0xFF,
        ...'</title></channel></rss>'.codeUnits,
      ]);
      expect(decodeFeedXmlBytes(malformedUtf8), contains('<title>Ok '));
    });
  });
}

class _FakeHttpClient extends http.BaseClient {
  _FakeHttpClient(this._handler);

  final Future<http.StreamedResponse> Function(http.BaseRequest request)
  _handler;
  final List<String> requests = [];

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) {
    requests.add(request.url.toString());
    return _handler(request);
  }
}
