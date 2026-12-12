import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:nex_data/nex_data.dart';
import 'package:path/path.dart' as p;
import 'package:test/test.dart';

class _InMemorySyncServer {
  var _seq = 0;
  final Map<String, _ServerNote> notes = {};
  final Set<String> rejectedIds = {};
  bool failNextPushWith503AfterCommit = false;

  http.Client client() => MockClient((request) async {
    if (request.url.path == '/sync/push') {
      final body = jsonDecode(request.body) as Map<String, dynamic>;
      expect(body['scope'], 'text-v1');
      final deviceId = body['device_id'] as String;
      final incomingNotes = (body['notes'] as List)
          .cast<Map<String, dynamic>>();
      final merged = <Map<String, Object?>>[];
      final rejected = <Map<String, String>>[];
      final conflictCopies = <Map<String, String>>[];

      for (final item in incomingNotes) {
        final id = item['id'] as String;
        if (rejectedIds.contains(id)) {
          rejected.add({'id': id, 'reason': 'foreign_id'});
          continue;
        }
        final incoming = _ServerNote.fromWire(item, deviceId);
        final existing = notes[id];
        if (existing == null) {
          _seq++;
          notes[id] = incoming.copyWith(rev: incoming.rev, seq: _seq);
          merged.add({'id': id, 'rev': incoming.rev});
          continue;
        }
        final resolved = _merge(existing, incoming);
        final baseHash = (item['base_content_hash'] as String?)?.toLowerCase();
        if (baseHash != null &&
            existing.deletedAt == null &&
            incoming.deletedAt == null &&
            existing.deviceId != incoming.deviceId &&
            existing.content != null &&
            incoming.content != null &&
            existing.content != incoming.content &&
            _hash(existing.content!) != baseHash &&
            _hash(incoming.content!) != baseHash) {
          final loser = resolved.content == existing.content
              ? incoming
              : existing;
          final conflictId = 'conflict-$id-$baseHash-${_hash(loser.content!)}';
          if (!notes.containsKey(conflictId)) {
            _seq++;
            notes[conflictId] = loser.copyWith(
              id: conflictId,
              rev: 1,
              seq: _seq,
            );
            conflictCopies.add({'note_id': id, 'copy_id': conflictId});
          }
        }
        if (resolved.content != existing.content ||
            resolved.deletedAt != existing.deletedAt ||
            resolved.updatedAt != existing.updatedAt) {
          _seq++;
          final nextRev = existing.rev + 1;
          notes[id] = resolved.copyWith(rev: nextRev, seq: _seq);
          merged.add({'id': id, 'rev': nextRev});
        } else {
          merged.add({'id': id, 'rev': existing.rev});
        }
      }

      if (failNextPushWith503AfterCommit) {
        failNextPushWith503AfterCommit = false;
        return http.Response('upstream timeout', 503);
      }

      return http.Response(
        jsonEncode({
          'merged': merged,
          'media_deduped': const <String>[],
          'tag_remap': const <Object>[],
          'rejected': rejected,
          'conflict_copies': conflictCopies,
        }),
        200,
      );
    }

    if (request.url.path == '/sync/pull') {
      final since = int.parse(request.url.queryParameters['since'] ?? '0');
      final delta = notes.values.where((n) => n.seq > since).toList()
        ..sort((a, b) => a.seq.compareTo(b.seq));
      return http.Response(
        jsonEncode({
          'notes': [for (final n in delta) n.toWire()],
          'tags': const <Object>[],
          'cursor': '$_seq',
          'has_more': false,
        }),
        200,
      );
    }

    return http.Response('not found', 404);
  });

  static _ServerNote _merge(_ServerNote a, _ServerNote b) {
    if (a.deletedAt != null || b.deletedAt != null) {
      final winner = a.deletedAt != null && b.deletedAt != null
          ? (a.updatedAt.isAfter(b.updatedAt) ? a : b)
          : (a.deletedAt != null ? a : b);
      return winner.copyWith(content: null);
    }
    final delta = a.updatedAt.compareTo(b.updatedAt);
    if (delta != 0) return delta > 0 ? a : b;
    if (a.rev != b.rev) return a.rev > b.rev ? a : b;
    return a.deviceId.compareTo(b.deviceId) >= 0 ? a : b;
  }

  static String _hash(String text) =>
      sha256OfBytes(Uint8List.fromList(utf8.encode(text)));
}

class _ServerNote {
  const _ServerNote({
    required this.id,
    required this.content,
    required this.createdAt,
    required this.updatedAt,
    required this.deletedAt,
    required this.deviceId,
    required this.rev,
    required this.seq,
  });

  factory _ServerNote.fromWire(Map<String, dynamic> json, String deviceId) =>
      _ServerNote(
        id: json['id'] as String,
        content: json['content'] as String?,
        createdAt: DateTime.parse(json['created_at'] as String).toUtc(),
        updatedAt: DateTime.parse(json['updated_at'] as String).toUtc(),
        deletedAt: json['deleted_at'] != null
            ? DateTime.parse(json['deleted_at'] as String).toUtc()
            : null,
        deviceId: deviceId,
        rev: (json['rev'] as num).toInt(),
        seq: 0,
      );

  final String id;
  final String? content;
  final DateTime createdAt;
  final DateTime updatedAt;
  final DateTime? deletedAt;
  final String deviceId;
  final int rev;
  final int seq;

  _ServerNote copyWith({
    String? id,
    Object? content = _keep,
    int? rev,
    int? seq,
  }) => _ServerNote(
    id: id ?? this.id,
    content: identical(content, _keep) ? this.content : content as String?,
    createdAt: createdAt,
    updatedAt: updatedAt,
    deletedAt: deletedAt,
    deviceId: deviceId,
    rev: rev ?? this.rev,
    seq: seq ?? this.seq,
  );

  Map<String, Object?> toWire() => {
    'id': id,
    'type': 'text',
    'content': content,
    'media_uri': null,
    'media_hash': null,
    'duration_ms': null,
    'created_at': createdAt.toIso8601String(),
    'updated_at': updatedAt.toIso8601String(),
    'deleted_at': deletedAt?.toIso8601String(),
    'device_id': deviceId,
    'rev': rev,
    'tag_ids': const <String>[],
  };

  static const _keep = Object();
}

void main() {
  late Directory tmp;
  late NexDatabase dbA;
  late NexDatabase dbB;
  late SqliteNoteRepository repoA;
  late SqliteNoteRepository repoB;

  setUp(() {
    tmp = Directory.systemTemp.createTempSync('nex_text_sync_client_');
    dbA = NexDatabase.open(p.join(tmp.path, 'a.sqlite'));
    dbB = NexDatabase.open(p.join(tmp.path, 'b.sqlite'));
    repoA = SqliteNoteRepository(dbA, localDeviceId: 'local-a');
    repoB = SqliteNoteRepository(dbB, localDeviceId: 'local-b');
    for (final repo in [repoA, repoB]) {
      repo.markTagsSynced(repo.listPendingTags().map((t) => t.id));
    }
  });

  tearDown(() {
    dbA.close();
    dbB.close();
    tmp.deleteSync(recursive: true);
  });

  SyncClient clientFor(
    _InMemorySyncServer server,
    SqliteNoteRepository repo,
    String deviceId,
  ) => SyncClient(
    baseUrl: 'https://sync.example',
    deviceId: deviceId,
    repo: repo,
    bearerToken: 't' * 43,
    textOnly: true,
    httpClient: server.client(),
  );

  Note insertText(SqliteNoteRepository repo, String content, DateTime at) =>
      repo.insert(
        Note(
          id: newUuidV7(),
          type: NoteType.text,
          content: content,
          createdAt: at,
          updatedAt: at,
          deviceId: repo.localDeviceId ?? 'local',
          rev: 1,
          syncState: SyncState.pending,
        ),
      );

  test('offline concurrent edits on two phones preserve both versions and retry without duplicates', () async {
    final server = _InMemorySyncServer();
    final a = clientFor(server, repoA, 'dev-a');
    final b = clientFor(server, repoB, 'dev-b');
    addTearDown(() {
      a.close();
      b.close();
    });

    final t0 = DateTime.utc(2030, 1, 1, 10);
    final note = insertText(repoA, 'Shared base text', t0);
    await a.sync();
    await b.sync();
    expect(repoB.getById(note.id)?.content, 'Shared base text');
    expect(repoA.plainSyncBaseHash(note.id), isNotNull);
    expect(repoB.plainSyncBaseHash(note.id), repoA.plainSyncBaseHash(note.id));

    // Both phones go offline and edit the same note concurrently.
    repoB.updateContentAt(
      note.id,
      'B offline edit (later)',
      t0.add(const Duration(minutes: 5)),
    );
    repoA.updateContentAt(
      note.id,
      'A offline edit (earlier)',
      t0.add(const Duration(minutes: 2)),
    );

    // Phone B reconnects first.
    final resB1 = await b.sync();
    expect(resB1.conflictCopies, 0);

    // Phone A reconnects, server commits conflict copy, but HTTP response is lost (503).
    server.failNextPushWith503AfterCommit = true;
    await expectLater(a.sync(), throwsA(isA<TextSyncHttpException>()));
    expect(repoA.listPending(textOnly: true), hasLength(1));

    // Phone A retries: no duplicate conflict copy, both phones converge to both versions.
    final resA2 = await a.sync();
    expect(resA2.conflictCopies, 0);
    await b.sync();

    for (final repo in [repoA, repoB]) {
      final timeline = repo.listTimeline();
      expect(timeline, hasLength(2));
      expect(
        timeline.map((n) => n.content),
        unorderedEquals(['B offline edit (later)', 'A offline edit (earlier)']),
      );
      expect(repo.listPending(textOnly: true), isEmpty);
    }
  });

  test(
    'sequential conflict detection creates conflict copy on incoming-wins too',
    () async {
      final server = _InMemorySyncServer();
      final a = clientFor(server, repoA, 'dev-a');
      final b = clientFor(server, repoB, 'dev-b');
      addTearDown(() {
        a.close();
        b.close();
      });

      final t0 = DateTime.utc(2030, 1, 1, 10);
      final note = insertText(repoA, 'Initial', t0);
      await a.sync();
      await b.sync();

      repoB.updateContentAt(
        note.id,
        'B earlier edit',
        t0.add(const Duration(minutes: 1)),
      );
      repoA.updateContentAt(
        note.id,
        'A later edit',
        t0.add(const Duration(minutes: 5)),
      );
      await b.sync();

      final resA = await a.sync();
      expect(resA.conflictCopies, 1);
      await b.sync();

      expect(
        repoA.listTimeline().map((n) => n.content),
        unorderedEquals(['A later edit', 'B earlier edit']),
      );
      expect(
        repoB.listTimeline().map((n) => n.content),
        unorderedEquals(['A later edit', 'B earlier edit']),
      );
    },
  );

  test('attachments, reminders, and permanently rejected notes never block or leak', () async {
    final server = _InMemorySyncServer();
    final a = clientFor(server, repoA, 'dev-a');
    final b = clientFor(server, repoB, 'dev-b');
    addTearDown(() {
      a.close();
      b.close();
    });

    final t0 = DateTime.utc(2030, 1, 1, 10);
    final withReminder = insertText(repoA, 'Reminder note', t0);
    repoA.setDueAt(withReminder.id, t0.add(const Duration(days: 1)));

    final withAttachment = insertText(repoA, 'Attachment note', t0);
    final file = File(p.join(tmp.path, 'doc.txt'))..writeAsStringSync('local');
    SqliteAttachmentRepository(repoA, localDeviceId: 'local-a').add(
      withAttachment.id,
      kind: AttachmentKind.file,
      mediaUri: file.path,
      mediaHash: sha256OfBytes(file.readAsBytesSync()),
    );

    final rejectedNote = insertText(repoA, 'Rejected note', t0);
    server.rejectedIds.add(rejectedNote.id);

    final resA = await a.sync();
    expect(resA.rejected, [rejectedNote.id]);
    expect(server.notes.containsKey(withReminder.id), isFalse);
    expect(server.notes.containsKey(withAttachment.id), isFalse);

    // Even if a remote note shares the rejected id, cursor still advances past it.
    final okOnB = insertText(repoB, 'Healthy note from B', t0);
    await b.sync();
    await a.sync();
    expect(repoA.getById(okOnB.id)?.content, 'Healthy note from B');
    expect(repoA.syncCursorFor('dev-a'), isNot('0'));
  });

  group('TextSyncPairing typed exceptions', () {
    final server = Uri.parse('https://sync.example');

    test(
      'maps 401, 400 disabled, 502 HTML, and invalid JSON cleanly',
      () async {
        await expectLater(
          TextSyncPairing.redeem(
            server,
            'code',
            httpClient: MockClient(
              (_) async => http.Response('unauthorized', 401),
            ),
          ),
          throwsA(
            isA<TextSyncPairingException>().having(
              (e) => e.kind,
              'kind',
              TextSyncPairingErrorKind.invalidOrExpiredCode,
            ),
          ),
        );

        await expectLater(
          TextSyncPairing.redeem(
            server,
            'code',
            httpClient: MockClient(
              (_) async =>
                  http.Response('{"error":"text sync beta is disabled"}', 400),
            ),
          ),
          throwsA(
            isA<TextSyncPairingException>().having(
              (e) => e.kind,
              'kind',
              TextSyncPairingErrorKind.betaDisabled,
            ),
          ),
        );

        await expectLater(
          TextSyncPairing.redeem(
            server,
            'code',
            httpClient: MockClient(
              (_) async => http.Response('<html>502 Bad Gateway</html>', 502),
            ),
          ),
          throwsA(
            isA<TextSyncPairingException>()
                .having(
                  (e) => e.kind,
                  'kind',
                  TextSyncPairingErrorKind.serverError,
                )
                .having((e) => e.statusCode, 'statusCode', 502),
          ),
        );

        await expectLater(
          TextSyncPairing.redeem(
            server,
            'code',
            httpClient: MockClient((_) async => http.Response('not json', 201)),
          ),
          throwsA(
            isA<TextSyncPairingException>().having(
              (e) => e.kind,
              'kind',
              TextSyncPairingErrorKind.invalidResponse,
            ),
          ),
        );
      },
    );
  });
}
