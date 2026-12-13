import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:nex_ai/cloud.dart';
import 'package:nex_client/platform/link_art.dart';
import 'package:nex_client/platform/link_capture_preview.dart';
import 'package:nex_client/platform/link_reader.dart';
import 'package:nex_client/platform/nex_services.dart';
import 'package:nex_client/platform/os_capture_bridge.dart';
import 'package:nex_client/screens/note_detail_sheet.dart';
import 'package:nex_client/widgets/capture_sheet.dart';

import 'support/nex_harness.dart';
import 'support/text_input.dart';

const _url = 'https://bookmarks.example/tool';
const _excerpt = 'A design tool.';
const _summary = 'این ابزار به طراحان کمک می‌کند طرح‌هایشان را آماده کنند.';
const _caption = 'My personal caption';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late NexTestHarness h;
  late List<String> providerBodies;
  late Completer<http.Response> picture;
  late Completer<http.Response> completion;
  late Completer<void> providerStarted;
  late MockClient provider;

  setUp(() async {
    h = await NexTestHarness.create();
    providerBodies = [];
    picture = Completer();
    completion = Completer();
    providerStarted = Completer();
    NexLinkArt.instance.debugUse(Directory('${h.root.path}/art')..createSync());
    nexCapturedLinkReaderForTest = () => LinkReader(
      client: MockClient((request) async {
        if (request.url.path == '/image.png') return picture.future;
        if (request.url.path != '/tool') return http.Response('', 404);
        return http.Response(
          '<title>Bookmark</title>'
          '<meta name="description" content="$_excerpt">'
          '<meta property="og:image" content="/image.png">',
          200,
          headers: {'content-type': 'text/html'},
        );
      }),
    );
    provider = MockClient((request) {
      providerBodies.add(request.body);
      if (!providerStarted.isCompleted) providerStarted.complete();
      return completion.future;
    });
    NexServices.debugCapturedLinkAiClient = provider;
    await h.preferences.setAiProvider(
      const AiProviderConfig(
        provider: AiProvider.custom,
        apiKey: 'fixture-key',
        baseUrl: 'https://provider.example/v1',
        model: 'test-model',
      ),
    );
    await h.preferences.setAiOutputLanguage(AiOutputLanguage.persian);
  });

  http.Response reply() => http.Response(
    jsonEncode({
      'choices': [
        {
          'message': {'content': _summary},
          'finish_reason': 'stop',
        },
      ],
    }),
    200,
    headers: {'content-type': 'application/json; charset=utf-8'},
  );

  tearDown(() async {
    if (!completion.isCompleted) completion.complete(reply());
    if (!picture.isCompleted) picture.complete(http.Response('', 404));
    nexCapturedLinkReaderForTest = null;
    NexServices.debugCapturedLinkAiClient = null;
    provider.close();
    await h.dispose();
  });

  testWidgets(
    'capture shows a Persian AI summary separately from preview text',
    (tester) async {
      // This response is driven by the widget's fake clock.
      completion = Completer();
      picture = Completer();
      await h.preferences.setAiEnabled(true);
      await tester.pumpWidget(h.app());
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Capture'));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Link'));
      await tester.pumpAndSettle();
      final composer = find.byType(CaptureSheet);
      await enterNexText(
        tester,
        find.descendant(of: composer, matching: nexInputs()),
        '$_caption $_url',
      );
      await tester.tap(find.byKey(const ValueKey('capture-send')));
      await tester.pumpAndSettle();

      final note = (await h.services.timeline(limit: 10)).single;
      expect(note.linkExcerpt, _excerpt);
      expect(note.summaryText, isNull);
      expect(
        providerBodies,
        hasLength(1),
        reason: 'the cover can still be pending',
      );
      expect(providerBodies.single, contains(_excerpt));
      expect(providerBodies.single, contains('Persian'));
      expect(providerBodies.single, isNot(contains(_caption)));
      expect(providerBodies.single, isNot(contains(_url)));

      // Open the detail while the model is still answering.
      await tester.tap(find.text('Bookmark', findRichText: true).first);
      await tester.pumpAndSettle();
      expect(find.byType(NoteDetailSheet), findsOneWidget);
      expect(find.text(_excerpt, findRichText: true), findsWidgets);
      completion.complete(reply());
      await tester.pumpAndSettle();
      expect((await h.services.getById(note.id))?.summaryText, _summary);
      expect(find.text(_summary, findRichText: true), findsWidgets);
      expect(find.text(_excerpt, findRichText: true), findsWidgets);
      picture.complete(http.Response('', 404));
      await tester.pumpWidget(const SizedBox.shrink());
      // Let the ordinary deferred artwork sweep observe the unmounted screen.
      await tester.pump(const Duration(seconds: 3));
    },
  );

  test(
    'previews cannot authorise AI, and a late reply preserves a manual result',
    () async {
      picture.complete(http.Response('', 404));
      final plain = (await h.services.captureLink(_url))!;
      await nexEnrichCapturedLink(h.services, plain);
      expect((await h.services.getById(plain.id))?.linkExcerpt, _excerpt);
      expect(providerBodies, isEmpty);

      await h.preferences.setAiCapabilities(
        h.preferences.aiCapabilities.copyWith(summarization: false),
      );
      await h.preferences.setAiEnabled(true);
      await nexEnrichCapturedLink(
        h.services,
        (await h.services.captureLink(_url))!,
      );
      expect(providerBodies, isEmpty);

      await h.preferences.setAiCapabilities(
        h.preferences.aiCapabilities.copyWith(summarization: true),
      );
      final link = (await h.services.captureLink(_url))!;
      final work = nexEnrichCapturedLink(h.services, link);
      await providerStarted.future.timeout(const Duration(seconds: 3));
      await h.services.setCaption(link.id, 'My own description');
      await h.services.worker.setSummaryText(
        link.id,
        'A summary I already kept',
      );
      completion.complete(reply());
      await work;
      final latest = await h.services.getById(link.id);
      expect(latest?.caption, 'My own description');
      expect(latest?.summaryText, 'A summary I already kept');
      expect(providerBodies, hasLength(1));
    },
  );

  test(
    'a deferred Share retries missing website text before any AI call',
    () async {
      await h.preferences.setAiEnabled(true);
      final note = (await h.services.captureLink(_url))!;
      final online = nexCapturedLinkReaderForTest;
      nexCapturedLinkReaderForTest = () =>
          LinkReader(client: MockClient((_) async => http.Response('', 503)));
      expect(nexDeferCapturedLink(h.services, note), isTrue);
      await nexResumeCapturedLinks(h.services);
      expect(providerBodies, isEmpty);
      nexCapturedLinkReaderForTest = online;
      picture.complete(http.Response('', 404));
      completion.complete(reply());
      await nexResumeCapturedLinks(h.services);
      await nexResumeCapturedLinks(h.services);
      expect(providerBodies, hasLength(1));
      expect((await h.services.getById(note.id))?.summaryText, _summary);
    },
  );

  test(
    'a deferred Share stops retrying after bounded attempts for unreachable links',
    () async {
      await h.preferences.setAiEnabled(true);
      final note = (await h.services.captureLink(_url))!;
      var fetches = 0;
      nexCapturedLinkReaderForTest = () => LinkReader(
        client: MockClient((_) async {
          fetches++;
          return http.Response('', 404);
        }),
      );
      expect(nexDeferCapturedLink(h.services, note), isTrue);
      for (var i = 0; i < 6; i++) {
        await nexResumeCapturedLinks(h.services);
      }
      expect(fetches, 3);
      expect(providerBodies, isEmpty);
    },
  );

  for (final silent in [false, true]) {
    test(
      'Android Share starts one authorised summary (silent=$silent)',
      () async {
        await h.preferences.setAiEnabled(true);
        picture.complete(http.Response('', 404));
        completion.complete(reply());
        const channel = MethodChannel('nex/os_capture');
        final messenger =
            TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
        final capture = OsCaptureBridge(h.services, silentShareWindow: silent);
        addTearDown(capture.dispose);
        addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
        const payload = {
          'requestId': 'shared-link',
          'type': 'shared_text',
          'text': '$_caption\n$_url',
        };
        Map<String, String>? pending = payload;
        messenger.setMockMethodCallHandler(channel, (call) async {
          if (call.method == 'ackPending') pending = null;
          return call.method == 'peekPending' ? pending : null;
        });
        final completed = h.services.libraryRefreshes.firstWhere(
          (notes) => notes.any((note) => note.summaryText == _summary),
        );
        await capture.start();
        expect(pending, isNull);
        if (silent) {
          expect(providerBodies, isEmpty);
          await nexResumeCapturedLinks(h.services);
        }
        final note = (await completed.timeout(const Duration(seconds: 3)))
            .single;
        expect(note.linkExcerpt, _excerpt);
        expect(note.caption, _caption);
        // Deliver the same Android receipt a second time.
        pending = payload;
        await capture.drain();
        await nexResumeCapturedLinks(h.services);
        expect(providerBodies, hasLength(1));
        expect(await h.services.timeline(limit: 10), hasLength(1));
      },
    );
  }
}
