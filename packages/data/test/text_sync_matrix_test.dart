import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:nex_data/nex_data.dart';
import 'package:test/test.dart';

void main() {
  final url = Platform.environment['SYNC_BASE_URL'] ?? 'http://127.0.0.1:4000';
  final operatorToken = Platform.environment['SYNC_TOKEN_DEVICE_A'];

  Future<http.Response> post(
    String path,
    Map<String, Object?> body, {
    String? token,
  }) => http.post(
    Uri.parse('$url$path'),
    headers: {
      'content-type': 'application/json',
      if (token != null) 'authorization': 'Bearer $token',
    },
    body: jsonEncode(body),
  );

  Future<_Phone> pair(String token) async {
    final invite = await post('/auth/pairing-code', {}, token: token);
    expect(invite.statusCode, 201);
    final code = (jsonDecode(invite.body) as Map)['code'] as String;
    final result = await post('/auth/pair', {'code': code, 'scope': 'text-v1'});
    expect(result.statusCode, 201);
    expect(
      (await post('/auth/pair', {'code': code, 'scope': 'text-v1'})).statusCode,
      401,
    );
    final credentials = jsonDecode(result.body) as Map<String, dynamic>;
    final phone = _Phone(
      url,
      credentials['device_id'] as String,
      credentials['token'] as String,
    );
    addTearDown(() async {
      phone.close();
      await post('/auth/revoke', {}, token: phone.token);
    });
    return phone;
  }

  group(
    'paired text sync beta against PostgreSQL backend',
    () {
      setUp(() async {
        expect(operatorToken, isNotNull);
        final reset = await post('/sync/test/reset', {}, token: operatorToken);
        expect(reset.statusCode, 200);
      });

      test('two phones reconnect, preserve a refused unsent edit, merge, and delete', () async {
        final a = await pair(operatorToken!);
        final b = await pair(a.token);
        final note = a.capture('Original');
        final work = a.repo.upsertTag(name: 'beta work');
        a.repo.attachTag(noteId: note.id, tagId: work.id);
        await a.sync();
        await b.sync();
        expect(b.repo.getById(note.id)?.tags.single.name, 'beta work');

        // Record A's local edit before its flaky connection comes back. While A
        // is offline, B changes the same note and adds a tag.
        final time = DateTime.utc(2035);
        a.repo.updateContentAt(
          note.id,
          'Unsent on A',
          time.add(const Duration(seconds: 2)),
        );
        b.repo.updateContentAt(note.id, 'Sent by B', time);
        final home = b.repo.upsertTag(name: 'beta home');
        b.repo.attachTag(noteId: note.id, tagId: home.id);
        b.repo.updateContentAt(
          note.id,
          'Sent by B',
          time.add(const Duration(seconds: 1)),
        );
        await b.sync();

        final live = http.Client();
        try {
          var pulled = false;
          final flaky = MockClient((request) async {
            if (request.url.path == '/sync/push') return http.Response('', 503);
            pulled = true;
            return live.get(request.url, headers: request.headers);
          });
          await expectLater(
            a.sync(httpClient: flaky),
            throwsA(isA<TextSyncHttpException>()),
          );
          expect(pulled, isTrue);
        } finally {
          live.close();
        }
        expect(a.repo.getById(note.id)?.content, 'Unsent on A');
        expect(
          a.repo.listPending(textOnly: true).map((n) => n.id),
          contains(note.id),
        );
        expect(
          a.repo.listTimeline().where((n) => n.id == note.id),
          hasLength(1),
        );

        await a.sync();
        await b.sync();
        for (final phone in [a, b]) {
          final found = phone.repo.getById(note.id);
          expect(found?.content, 'Unsent on A');
          expect(
            found?.tags.map((t) => t.name),
            unorderedEquals(['beta work', 'beta home']),
          );
          expect(phone.repo.listPending(textOnly: true), isEmpty);
        }

        b.repo.updateContentAt(
          note.id,
          'New version on B',
          time.add(const Duration(seconds: 3)),
        );
        await b.sync();
        final racingPull = http.Client();
        addTearDown(racingPull.close);
        await a.sync(
          httpClient: MockClient((request) {
            expect(request.method, 'GET');
            a.repo.updateContentAt(
              note.id,
              'Edited during pull',
              time.add(const Duration(seconds: 4)),
            );
            return racingPull.get(request.url, headers: request.headers);
          }),
        );
        expect(
          a.repo.listPending(textOnly: true).single.content,
          'Edited during pull',
        );
        await a.sync();
        await b.sync();
        expect(b.repo.getById(note.id)?.content, 'Edited during pull');

        a.repo.softDelete(note.id);
        final trash = LibraryMaintenance(a.repo);
        expect(trash.purgeNote(note.id, textOnly: true), isFalse);
        await a.sync();
        await b.sync();
        expect(trash.purgeNote(note.id, textOnly: true), isTrue);
        expect(a.repo.getById(note.id), isNull);
        expect(b.repo.getById(note.id), isNull);
        expect(
          b.repo.getById(note.id, includeDeleted: true)?.content,
          'Edited during pull',
        );
        b.repo.undelete(note.id);
        await b.sync();
        await a.sync();
        expect(b.repo.getById(note.id)?.content, 'Edited during pull');
        expect(a.repo.getById(note.id), isNull);

        expect(
          (await post('/auth/revoke', {}, token: b.token)).statusCode,
          200,
        );
        await expectLater(
          b.sync(),
          throwsA(
            isA<TextSyncHttpException>().having(
              (error) => error.statusCode,
              'status',
              401,
            ),
          ),
        );
        expect(b.repo.getById(note.id)?.content, 'Edited during pull');
      });

      test('offline edits both survive a lost conflict acknowledgement', () async {
        final a = await pair(operatorToken!);
        final b = await pair(a.token);
        final original = a.capture('Original');
        await a.sync();
        await b.sync();
        a.repo.updateContentAt(
          original.id,
          'First offline edit',
          DateTime.utc(2035),
        );
        b.repo.updateContentAt(
          original.id,
          'ویرایش آفلاین دوم',
          DateTime.utc(2035, 1, 2),
        );
        await a.sync();
        final live = http.Client();
        addTearDown(live.close);
        final flaky = MockClient((request) async {
          if (request.method != 'POST') {
            return live.get(request.url, headers: request.headers);
          }
          final response = await live.post(
            request.url,
            headers: request.headers,
            body: request.body,
          );
          expect(response.statusCode, 200);
          expect(
            (jsonDecode(response.body) as Map)['conflict_copies'],
            hasLength(1),
          );
          return http.Response('', 503);
        });
        await expectLater(
          b.sync(httpClient: flaky),
          throwsA(isA<TextSyncHttpException>()),
        );
        for (var pass = 0; pass < 3; pass++) {
          await b.sync();
          await a.sync();
        }
        for (final phone in [a, b]) {
          final rows = phone.repo.listTimeline();
          expect(
            rows.map((note) => note.content),
            unorderedEquals(['First offline edit', 'ویرایش آفلاین دوم']),
          );
          expect(phone.repo.listPending(textOnly: true), isEmpty);
        }
        expect(
          a.repo.listTimeline().map((note) => note.id),
          unorderedEquals(b.repo.listTimeline().map((note) => note.id)),
        );

        // Delete the original while the other device still edits it offline.
        // The earlier conflict copy stays, and the deleted original stays gone.
        b.repo.updateContentAt(
          original.id,
          'Late edit on deleted note',
          DateTime.utc(2036),
        );
        a.repo.softDelete(original.id);
        await a.sync();
        await b.sync();
        await a.sync();
        await b.sync();
        for (final phone in [a, b]) {
          expect(phone.repo.getById(original.id), isNull);
          expect(
            phone.repo.listTimeline().single.content,
            'First offline edit',
          );
          expect(phone.repo.listPending(textOnly: true), isEmpty);
        }
      });

      for (final tagsFirst in [true, false]) {
        test(
          'a later tag-only change preserves the text (tags push first: $tagsFirst)',
          () async {
            final a = await pair(operatorToken!);
            final b = await pair(a.token);
            final note = a.capture('Shared base');
            await a.sync();
            await b.sync();
            a.repo.updateContentAt(
              note.id,
              'Edited offline',
              DateTime.utc(2035),
            );
            final tag = b.repo.upsertTag(name: 'Added offline');
            b.repo.attachTag(noteId: note.id, tagId: tag.id);
            b.repo.updateContentAt(
              note.id,
              'Shared base',
              DateTime.utc(2035, 2),
            );
            final first = tagsFirst ? b : a;
            final second = tagsFirst ? a : b;
            await first.sync();
            await second.sync();
            await first.sync();
            for (final phone in [a, b]) {
              final only = phone.repo.listTimeline().single;
              expect(only.content, 'Edited offline');
              expect(only.tags.single.name, 'Added offline');
            }
          },
        );
      }

      test('stale note writes do not undo a tag rename', () async {
        final a = await pair(operatorToken!);
        final b = await pair(a.token);
        final note = a.capture('Shared note');
        final tag = a.repo.upsertTag(name: 'Old tag name');
        a.repo.attachTag(noteId: note.id, tagId: tag.id);
        await a.sync();
        await b.sync();

        LibraryMaintenance(a.repo).renameTag(tag.id, 'New tag name');
        await a.sync();
        // B is editing a note with its earlier snapshot of the tag metadata.
        b.repo.updateContentAt(
          note.id,
          'Edit while offline',
          DateTime.utc(2035),
        );
        await b.sync();
        await a.sync();
        for (final phone in [a, b]) {
          expect(phone.repo.getById(note.id)?.tags.single.name, 'New tag name');
        }
      });

      test('a sequential tag removal reaches the other device', () async {
        final a = await pair(operatorToken!);
        final b = await pair(a.token);
        final note = a.capture('Shared note');
        final tag = a.repo.upsertTag(name: 'Shared tag');
        a.repo.attachTag(noteId: note.id, tagId: tag.id);
        await a.sync();
        await b.sync();
        expect(b.repo.getById(note.id)?.tags.single.name, 'Shared tag');
        b.repo.detachTag(noteId: note.id, tagId: tag.id);
        await b.sync();
        await a.sync();
        for (final phone in [a, b]) {
          expect(phone.repo.getById(note.id)?.tags, isEmpty);
          expect(phone.repo.getById(note.id)?.content, 'Shared note');
        }
      });

      test(
        'a note with an attachment or reminder stays local in both directions',
        () async {
          final a = await pair(operatorToken!);
          final b = await pair(a.token);
          final oldMedia = a.capture(
            'Legacy media metadata',
            type: NoteType.photo,
          );
          await a.sync(textOnly: false);
          final attached = a.capture('With local file');
          final reminder = a.capture('With local alarm');
          a.attach(attached.id);
          a.repo.setDueAt(reminder.id, DateTime.utc(2035));
          await a.sync();
          await b.sync();
          expect(b.repo.getById(oldMedia.id), isNull);
          expect(b.repo.getById(attached.id), isNull);
          expect(b.repo.getById(reminder.id), isNull);
          expect(a.repo.hasPendingSyncWork(textOnly: true), isFalse);

          final changed = a.capture('Shared at first');
          await a.sync();
          await b.sync();
          b.attach(changed.id);
          a.repo.softDelete(changed.id);
          await a.sync();
          await b.sync();
          expect(b.repo.getById(changed.id)?.content, 'Shared at first');
          final files = SqliteAttachmentRepository(
            b.repo,
            localDeviceId: b.deviceId,
          );
          final file = files.forNote(changed.id).single;
          expect(File(file.mediaUri).readAsStringSync(), 'local only');
        },
      );
      test(
        'a lost acknowledgement after commit retries without a duplicate',
        () async {
          final a = await pair(operatorToken!);
          final b = await pair(a.token);
          final note = a.capture(
            'Write committed before the connection failed',
          );
          final live = http.Client();
          addTearDown(live.close);
          final lostAck = MockClient((request) async {
            if (request.url.path != '/sync/push') {
              return live.get(request.url, headers: request.headers);
            }
            final response = await live.post(
              request.url,
              headers: request.headers,
              body: request.body,
            );
            expect(response.statusCode, 200);
            return http.Response('', 503);
          });
          await expectLater(
            a.sync(httpClient: lostAck),
            throwsA(isA<TextSyncHttpException>()),
          );
          expect(a.repo.listPending(textOnly: true).single.id, note.id);
          await b.sync();
          expect(b.repo.getById(note.id)?.content, note.content);
          await a.sync();
          await b.sync();
          expect(a.repo.listPending(textOnly: true), isEmpty);
          expect(b.repo.listTimeline(), hasLength(1));
        },
      );
    },
    skip: Platform.environment['RUN_TEXT_SYNC_MATRIX'] != '1'
        ? 'Requires the local backend with text sync beta enabled'
        : false,
  );
}

class _Phone {
  _Phone(this.url, this.deviceId, this.token) {
    repo = SqliteNoteRepository(db, localDeviceId: 'local-$deviceId');
  }

  final String url;
  final String deviceId;
  final String token;
  final root = Directory.systemTemp.createTempSync('nex-text-sync-matrix-');
  late final NexDatabase db = NexDatabase.open('${root.path}/nex.sqlite');
  late final SqliteNoteRepository repo;

  Note capture(String text, {NoteType type = NoteType.text}) {
    final now = DateTime.now().toUtc();
    return repo.insert(
      Note(
        id: newUuidV7(),
        type: type,
        content: text,
        createdAt: now,
        updatedAt: now,
        deviceId: 'local-$deviceId',
        rev: 1,
        syncState: SyncState.pending,
      ),
    );
  }

  void attach(String noteId) {
    final file = File('${root.path}/${newUuidV7()}.txt')
      ..writeAsStringSync('local only');
    final files = SqliteAttachmentRepository(repo, localDeviceId: deviceId);
    expect(
      files.add(
        noteId,
        kind: AttachmentKind.file,
        mediaUri: file.path,
        mediaHash: sha256OfBytes(file.readAsBytesSync()),
      ),
      isNotNull,
    );
  }

  Future<SyncResult> sync({
    http.Client? httpClient,
    bool textOnly = true,
  }) async {
    final client = SyncClient(
      baseUrl: url,
      deviceId: deviceId,
      repo: repo,
      bearerToken: token,
      textOnly: textOnly,
      httpClient: httpClient,
    );
    try {
      return await client.sync();
    } finally {
      client.close();
    }
  }

  void close() {
    db.close();
    root.deleteSync(recursive: true);
  }
}
