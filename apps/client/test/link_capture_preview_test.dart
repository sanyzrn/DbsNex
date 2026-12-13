import 'dart:async';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:image/image.dart' as img;
import 'package:nex_client/platform/link_art.dart';
import 'package:nex_client/platform/link_capture_preview.dart';
import 'package:nex_client/platform/link_reader.dart';
import 'package:nex_client/platform/nex_preferences.dart';
import 'package:nex_client/platform/nex_services.dart';

import 'support/nex_harness.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const url = 'https://example.com/article';
  const html =
      '<title>Fetched title</title>'
      '<meta property="og:image" content="/cover.png">';

  test(
    'previews default on and fetch after save, and explicit off stops fetching',
    () async {
      final h = await NexTestHarness.create();
      addTearDown(h.dispose);
      final cache = Directory('${h.root.path}/link_art_test')..createSync();
      final art = NexLinkArt.instance..debugUse(cache);
      final asked = <String>[];
      final htmlReply = Completer<http.Response>();
      final reader = LinkReader(
        client: MockClient((request) async {
          asked.add(request.url.path);
          if (request.url.path == '/article') return htmlReply.future;
          return http.Response.bytes(
            img.encodePng(img.Image(width: 240, height: 140)),
            200,
            headers: {'content-type': 'image/png'},
          );
        }),
      );
      expect(h.preferences.onlineLinkPreviews, isTrue);
      final note = (await h.services.captureLink(url))!;
      final fetching = nexReadCapturedLink(h.services, note, reader: reader);
      expect((await h.services.getById(note.id))?.title, isNull);
      htmlReply.complete(
        http.Response(
          html,
          200,
          headers: {'content-type': 'text/html; charset=utf-8'},
        ),
      );
      await fetching;
      final after = (await h.services.getById(note.id))!;
      expect(after.title, 'Fetched title');
      expect(after.updatedAt, note.updatedAt);
      expect(asked, contains('/cover.png'));
      expect(art.of(note.id)?.cover?.existsSync(), isTrue);

      await h.preferences.setOnlineLinkPreviews(false);
      final reloaded = await NexPreferences.load();
      addTearDown(reloaded.dispose);
      expect(reloaded.onlineLinkPreviews, isFalse);
      asked.clear();
      await nexReadCapturedLink(h.services, note, reader: reader);
      expect(asked, isEmpty);
      expect((await h.services.getById(note.id))?.linkUrl, url);
      await h.preferences.setOnlineLinkPreviews(true);
      final optedIn = await NexPreferences.load();
      addTearDown(optedIn.dispose);
      expect(optedIn.onlineLinkPreviews, isTrue);
    },
  );

  test(
    'an existing install with no preview setting gets the same default',
    () async {
      final h = await NexTestHarness.create(
        preferences: {'appearance.locale': 'fa'},
      );
      addTearDown(h.dispose);
      expect(h.preferences.onlineLinkPreviews, isTrue);
      expect(h.preferences.aiEnabled, isFalse);
    },
  );

  test(
    'a late title cannot replace a manual title or a title cleared by hand',
    () async {
      final h = await NexTestHarness.create();
      addTearDown(h.dispose);
      await h.preferences.setOnlineLinkPreviews(true);
      for (final manual in ['My title', '']) {
        final note = (await h.services.captureLink(url))!;
        final response = Completer<http.Response>();
        final reader = LinkReader(client: MockClient((_) => response.future));
        final fetching = nexReadCapturedLink(h.services, note, reader: reader);
        await h.services.setTitle(note.id, manual);
        response.complete(
          http.Response(
            '<title>Late title</title>',
            200,
            headers: {'content-type': 'text/html; charset=utf-8'},
          ),
        );
        await fetching;
        expect(
          (await h.services.getById(note.id))?.title,
          manual.isEmpty ? null : manual,
        );
      }
    },
  );

  test('an unreachable site leaves the saved link usable', () async {
    final h = await NexTestHarness.create();
    addTearDown(h.dispose);
    await h.preferences.setOnlineLinkPreviews(true);
    final note = (await h.services.captureLink(url))!;
    final reader = LinkReader(
      client: MockClient((_) async => throw const SocketException('offline')),
    );
    await nexReadCapturedLink(h.services, note, reader: reader);
    final after = (await h.services.getById(note.id))!;
    expect(after.linkUrl, url);
    expect(after.title, isNull);
    expect(after.rev, note.rev);
  });

  test(
    'turning previews off mid-fetch lets a later opt-in fetch the picture',
    () async {
      final h = await NexTestHarness.create();
      addTearDown(h.dispose);
      final cache = Directory('${h.root.path}/link_art_abort')..createSync();
      final art = NexLinkArt.instance..debugUse(cache);
      await h.preferences.setOnlineLinkPreviews(true);
      final note = (await h.services.captureLink(url))!;

      final firstReply = Completer<http.Response>();
      var htmlCalls = 0;
      final reader = LinkReader(
        client: MockClient((request) async {
          if (request.url.path == '/article') {
            htmlCalls++;
            if (htmlCalls == 1) return firstReply.future;
            return http.Response(
              html,
              200,
              headers: {'content-type': 'text/html; charset=utf-8'},
            );
          }
          return http.Response.bytes(
            img.encodePng(img.Image(width: 240, height: 140)),
            200,
            headers: {'content-type': 'image/png'},
          );
        }),
      );

      final aborted = art.fetch(
        note.id,
        url,
        allowed: () => h.services.onlineLinkPreviews,
        reader: reader,
      );
      await h.preferences.setOnlineLinkPreviews(false);
      firstReply.complete(
        http.Response(
          html,
          200,
          headers: {'content-type': 'text/html; charset=utf-8'},
        ),
      );
      await aborted;
      expect(art.of(note.id), isNull);

      await h.preferences.setOnlineLinkPreviews(true);
      await art.fetch(
        note.id,
        url,
        allowed: () => h.services.onlineLinkPreviews,
        reader: reader,
      );
      expect(art.of(note.id)?.cover?.existsSync(), isTrue);
    },
  );
}
