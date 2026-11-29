import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:nex_data/nex_data.dart';
import 'package:test/test.dart';

void main() {
  for (final (acceptedBatches, timeout) in [
    (0, false),
    (1, false),
    (1, true),
  ]) {
    test(
      'tag outbox: $acceptedBatches accepted batches, timeout=$timeout',
      () async {
        final db = NexDatabase.openInMemory();
        addTearDown(db.close);
        final repo = SqliteNoteRepository(db);
        for (var i = 0; i < (acceptedBatches == 0 ? 1 : 501); i++) {
          repo.upsertTag(name: 'Custom tag $i');
        }
        Set<String> pendingIds() =>
            repo.listPendingTags().map((tag) => tag.id).toSet();
        final initial = pendingIds();
        final accepted = <String>{};
        final rejected = <String>{};
        var pushCalls = 0;
        var pullCalls = 0;
        var retried = false;
        final client = MockClient((request) async {
          if (request.url.path == '/sync/push') {
            final body = jsonDecode(request.body) as Map<String, dynamic>;
            final ids = (body['tags'] as List)
                .map((tag) => (tag as Map)['id'] as String)
                .toSet();
            if (++pushCalls <= acceptedBatches || retried) {
              accepted.addAll(ids);
              return http.Response('{"merged":[]}', 200);
            }
            rejected.addAll(ids);
            if (timeout) throw TimeoutException('push timed out');
            return http.Response('push refused', 500);
          }
          if (request.url.path == '/sync/pull') {
            pullCalls++;
            return http.Response(
              '{"cursor":"1","has_more":false,"tags":[],"notes":[]}',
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

        await expectLater(
          sync.sync(),
          timeout ? throwsA(isA<TimeoutException>()) : throwsStateError,
        );
        expect(pushCalls, acceptedBatches + 1);
        expect(pullCalls, timeout ? 0 : 1);
        expect(accepted, hasLength(acceptedBatches * 500));
        expect(rejected, initial.difference(accepted));
        expect(pendingIds(), rejected);

        retried = true;
        accepted.clear();
        await sync.sync();
        expect(accepted, rejected);
        expect(pendingIds(), isEmpty);
      },
    );
  }
}
