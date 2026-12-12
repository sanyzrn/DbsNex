import 'dart:async';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:image/image.dart' as img;
import 'package:nex_client/platform/link_art.dart';
import 'package:nex_client/platform/link_capture_preview.dart';
import 'package:nex_client/platform/link_reader.dart';
import 'package:nex_client/platform/nex_services.dart';

import 'support/nex_harness.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const url = 'https://example.com/article';
  const html =
      '<title>Fetched title</title>'
      '<meta property="og:image" content="/cover.png">';

  test(
    'a saved link needs consent before fetching its title and picture',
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
      final note = (await h.services.captureLink(url))!;
      await nexReadCapturedLink(h.services, note, reader: reader);
      expect(asked, isEmpty);
      expect((await h.services.getById(note.id))?.linkUrl, url);

      await h.preferences.setOnlineLinkPreviews(true);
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
}
