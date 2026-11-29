import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:nex_data/nex_data.dart';
import 'package:test/test.dart';

void main() {
  test(
    'failed push does not mark unpushed pending tags as synced',
    () async {
      final db = NexDatabase.openInMemory();
      addTearDown(db.close);
      final repo = SqliteNoteRepository(db);
      final now = DateTime.utc(2026, 1, 1).toIso8601String();
      repo.db.execute(
        'INSERT INTO tags (id, name, color, created_at, sync_state) '
        "VALUES (?, ?, NULL, ?, 'pending')",
        ['tag-unpushed-1', 'OfflineTag', now],
      );

      final client = MockClient((request) async {
        if (request.url.path.endsWith('/sync/push')) {
          return http.Response('server error', 500);
        }
        if (request.url.path.endsWith('/sync/pull')) {
          return http.Response(
            jsonEncode({
              'cursor': '1',
              'has_more': false,
              'tags': const <Object>[],
              'notes': const <Object>[],
            }),
            200,
          );
        }
        return http.Response('not found', 404);
      });
      addTearDown(client.close);

      final sync = SyncClient(
        baseUrl: 'https://sync.example',
        deviceId: 'device-1',
        repo: repo,
        httpClient: client,
      );

      await expectLater(sync.sync(), throwsA(isA<StateError>()));

      final pendingIds = repo.listPendingTags().map((t) => t.id).toSet();
      expect(pendingIds, contains('tag-unpushed-1'));
    },
  );

  test(
    'mid-batch push failure leaves tags from unaccepted batches pending',
    () async {
      final db = NexDatabase.openInMemory();
      addTearDown(db.close);
      final repo = SqliteNoteRepository(db);
      final now = DateTime.utc(2026, 1, 1).toIso8601String();
      // 501 pending tags split across two 500-tag push batches.
      for (var i = 0; i < 501; i++) {
        repo.db.execute(
          'INSERT INTO tags (id, name, color, created_at, sync_state) '
          "VALUES (?, ?, NULL, ?, 'pending')",
          ['tag-batch-$i', 'Tag$i', now],
        );
      }

      var pushCalls = 0;
      final client = MockClient((request) async {
        if (request.url.path.endsWith('/sync/push')) {
          pushCalls++;
          if (pushCalls == 1) {
            return http.Response(
              jsonEncode({
                'merged': const <Object>[],
                'tag_remap': const <Object>[],
                'media_deduped': const <Object>[],
                'rejected': const <Object>[],
                'media_wanted': const <Object>[],
              }),
              200,
            );
          }
          return http.Response('batch 2 failed', 500);
        }
        if (request.url.path.endsWith('/sync/pull')) {
          return http.Response(
            jsonEncode({
              'cursor': '1',
              'has_more': false,
              'tags': const <Object>[],
              'notes': const <Object>[],
            }),
            200,
          );
        }
        return http.Response('not found', 404);
      });
      addTearDown(client.close);

      final sync = SyncClient(
        baseUrl: 'https://sync.example',
        deviceId: 'device-1',
        repo: repo,
        httpClient: client,
      );

      await expectLater(sync.sync(), throwsA(isA<StateError>()));

      final stillPending = repo.listPendingTags();
      expect(stillPending, hasLength(1));
    },
  );
}
