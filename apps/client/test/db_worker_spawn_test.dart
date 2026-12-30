import 'dart:io';
import 'dart:async';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:nex_core/nex_core.dart'
    show AttachmentKind, NoteRepeat, SearchFilters;

import 'package:nex_client/platform/db_worker.dart';
import 'package:nex_client/platform/db_worker_error.dart';
import 'package:nex_data/nex_data.dart' show NexDatabase;

/// The real database isolate, actually spawned.
///
/// Every other test in this suite talks to `InProcessDb`, which is the right
/// trade for testing behaviour — but it means the isolate path had no cover at
/// all, and that is where the app broke: `NexDbWorker.spawn` watches the error
/// and exit ports so a database that never opens cannot hang the launch, and
/// then the constructor listened to both a second time. A `ReceivePort` is a
/// single-subscription stream, so every launch threw `Bad state: Stream has
/// already been listened to` before the first frame. A full test suite and a
/// green pipeline said nothing, because nothing here had ever spawned one.
///
/// This is deliberately not a behaviour test. It asks the one question the
/// fake cannot: does the worker come up, answer, and go away again.
void main() {
  late Directory tmp;

  setUp(() {
    tmp = Directory.systemTemp.createTempSync('nex_db_worker_');
  });

  tearDown(() {
    if (tmp.existsSync()) tmp.deleteSync(recursive: true);
  });

  test(
    'Home can read during a rebuild and search sees the complete index',
    () async {
      final path = p.join(tmp.path, 'upgrade.sqlite');
      final db = NexDatabase.open(path);
      try {
        db.db.execute('''
        WITH RECURSIVE seq(i) AS (SELECT 1 UNION ALL SELECT i+1 FROM seq WHERE i<600)
        INSERT INTO notes(id, type, content, created_at, updated_at, device_id, rev, sync_state)
        SELECT printf('n%04d',i), 'text', 'originaltoken' || i,
          '2026-01-01T00:00:00.000Z', '2026-01-01T00:00:00.000Z', 'test', 1, 'synced'
        FROM seq
      ''');
      } finally {
        db.close();
      }
      final worker = await NexDbWorker.spawn(
        dbPath: path,
        deviceId: 'test',
        mediaDir: tmp.path,
      );
      try {
        expect(await worker.timeline(limit: 10), hasLength(10));
        final order = <String>[];
        final lookup = worker
            .search(const SearchFilters(query: 'originaltoken600'))
            .whenComplete(() => order.add('typed'));
        final filtered = worker
            .search(const SearchFilters(pageSize: 5))
            .whenComplete(() => order.add('filters'));
        final added = await worker.captureText('newcapture');
        order.add('capture');
        expect(await filtered, hasLength(5));
        final last = await lookup;
        expect(order, ['filters', 'capture', 'typed']);
        expect(last.single.id, 'n0600');
        expect(
          (await worker.search(const SearchFilters(query: 'newcapture')))
              .single
              .id,
          added!.id,
        );
      } finally {
        await worker.close();
      }
      final reopened = NexDatabase.openReadOnly(path);
      try {
        expect(
          reopened.db
              .select('SELECT count(*) FROM notes_fts')
              .single
              .values
              .first,
          601,
        );
      } finally {
        reopened.close();
      }
    },
  );

  test(
    'Following captures and looks up links and local matches across the worker',
    () async {
      final worker = await NexDbWorker.spawn(
        dbPath: p.join(tmp.path, 'following.sqlite'),
        deviceId: 'test',
        mediaDir: tmp.path,
      );
      try {
        const url = 'https://example.org/article';
        final ordinary = await worker.captureText(
          'Typography accessible forms',
        );
        final captured = await worker.captureLinkRequest(
          'feed-story',
          url,
          includeSetAside: true,
          initialTitle: 'Accessible forms',
          initialExcerpt: 'Typography for form labels',
        );
        expect(captured.note?.title, 'Accessible forms');
        expect(await worker.savedLinkIds([url]), {url: captured.note!.id});
        final notes = await worker.relatedArchiveNotes(
          title: 'Accessible forms',
          excerpt: 'Typography',
          url: url,
          excludeId: captured.note!.id,
        );
        expect(notes.map((note) => note.id), [ordinary!.id]);
      } finally {
        await worker.close();
      }
    },
  );

  test(
    'Plan sends local date bounds and receives notes across the worker',
    () async {
      final worker = await NexDbWorker.spawn(
        dbPath: p.join(tmp.path, 'plan.sqlite'),
        deviceId: 'test',
        mediaDir: tmp.path,
      );
      try {
        final start = DateTime(2026, 6);
        final end = DateTime(2026, 7);
        final recent = (await worker.captureText('Within the window'))!;
        final repeat = (await worker.captureText('Older series'))!;
        final expired = (await worker.captureText('Older one-time reminder'))!;
        await worker.setDueAt(recent.id, start.add(const Duration(hours: 5)));
        await worker.setDueAt(
          repeat.id,
          DateTime(2026, 5),
          repeat: NoteRepeat.daily,
        );
        await worker.setDueAt(expired.id, DateTime(2026, 5));

        expect(
          (await worker.planNotes(start, end)).map((note) => note.id),
          unorderedEquals([recent.id, repeat.id]),
        );
      } finally {
        await worker.close();
      }
    },
  );

  test('offline article ownership includes notes still in Trash', () async {
    final worker = await NexDbWorker.spawn(
      dbPath: p.join(tmp.path, 'article-owners.sqlite'),
      deviceId: 'local',
      mediaDir: tmp.path,
    );
    try {
      final note = (await worker.captureLink('https://example.com/article'))!;
      await worker.deleteNote(note.id);
      expect(await worker.existingNoteIds([note.id]), isEmpty);
      expect(await worker.existingNoteIds([note.id], includeDeleted: true), [
        note.id,
      ]);
      await worker.purgeAllDeleted();
      expect(
        await worker.existingNoteIds([note.id], includeDeleted: true),
        isEmpty,
      );
    } finally {
      await worker.close();
    }
  });

  test(
    'capture remains available while sync waits for its HTTP response',
    () async {
      final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      final entered = Completer<void>();
      final release = Completer<void>();
      final worker = await NexDbWorker.spawn(
        dbPath: p.join(tmp.path, 'sync.sqlite'),
        deviceId: 'local',
        mediaDir: tmp.path,
      );
      final serving = server.listen((request) async {
        await request.drain<void>();
        if (request.uri.path.endsWith('/push')) {
          if (!entered.isCompleted) entered.complete();
          await release.future;
          request.response.write(
            jsonEncode({
              'merged': <Object?>[],
              'tag_remap': <Object?>[],
              'media_deduped': <String>[],
            }),
          );
        } else {
          request.response.write(
            jsonEncode({
              'cursor': '0',
              'notes': <Object?>[],
              'tags': <Object?>[],
              'has_more': false,
            }),
          );
        }
        await request.response.close();
      });
      try {
        final sync = worker.sync(baseUrl: 'http://127.0.0.1:${server.port}');
        await entered.future.timeout(const Duration(seconds: 5));
        final note = await worker
            .captureText('saved during sync')
            .timeout(const Duration(seconds: 2));
        expect(note!.content, 'saved during sync');
        release.complete();
        await sync;
        expect((await worker.timeline()).single.id, note.id);
      } finally {
        if (!release.isCompleted) release.complete();
        await worker.close();
        await server.close(force: true);
        await serving.cancel();
      }
    },
  );
  test(
    'newer-library error retains its category across the real isolate',
    () async {
      final dbPath = p.join(tmp.path, 'newer.sqlite');
      final db = NexDatabase.open(dbPath);
      db.db.execute('PRAGMA user_version = 999');
      db.close();
      await expectLater(
        NexDbWorker.spawn(dbPath: dbPath, deviceId: 'test', mediaDir: tmp.path),
        throwsA(
          isA<DbWorkerException>().having(
            (e) => e.kind,
            'kind',
            DbFailureKind.newerLibrary,
          ),
        ),
      );
    },
  );

  test('two engines receiving the same request create one note', () async {
    final mediaDir = p.join(tmp.path, 'media');
    Directory(mediaDir).createSync();
    final dbPath = p.join(tmp.path, 'nex.sqlite');
    final first = await NexDbWorker.spawn(
      dbPath: dbPath,
      deviceId: 'test',
      mediaDir: mediaDir,
    );
    final second = await NexDbWorker.spawn(
      dbPath: dbPath,
      deviceId: 'test',
      mediaDir: mediaDir,
    );
    try {
      // Race the two connections against each other for every request, which
      // is the invariant this test owns. A writer held up past the other's
      // busy timeout used to fail this on loaded CI hosts; that is handled
      // where it belongs now, in `beginImmediate` (see
      // packages/data/test/write_contention_test.dart), so nothing here
      // retries.
      for (var i = 0; i < 40; i++) {
        final payload = {
          'requestId': 'r-$i',
          'type': 'shared_text',
          'text': 'note $i',
        };
        await Future.wait([
          first.captureShared(payload),
          second.captureShared(payload),
        ]);
      }
      expect(await first.timeline(limit: 100), hasLength(40));
      await first.backup(p.join(tmp.path, 'backups'), mediaDir: mediaDir);
      expect(
        Directory(p.join(tmp.path, 'backups'))
            .listSync()
            .where((f) => f.path.endsWith('.nexbak')),
        hasLength(1),
      );
      expect(
        (await first.captureText('after backup'))?.content,
        'after backup',
      );
    } finally {
      await first.close();
      await second.close();
    }
  });

  test('spawns, answers, and closes', () async {
    final mediaDir = p.join(tmp.path, 'media');
    Directory(mediaDir).createSync(recursive: true);

    // Before the fix this threw inside the constructor, after the isolate had
    // already reported itself ready — so the failure looked like a database
    // that would not open when the database was perfectly fine.
    final worker = await NexDbWorker.spawn(
      dbPath: p.join(tmp.path, 'nex.sqlite'),
      deviceId: 'test',
      mediaDir: mediaDir,
    );

    try {
      final note = await worker.captureText('a note from the real worker');
      expect(note, isNotNull);
      expect(note!.content, 'a note from the real worker');

      // Round-trips through the isolate, so the response port is wired too.
      expect((await worker.getById(note.id))?.content, note.content);
      final original = p.join(mediaDir, 'original.png');
      final edited = p.join(mediaDir, 'edited.png');
      File(original).writeAsBytesSync([1, 2]);
      File(edited).writeAsBytesSync([3, 4]);
      final attached = (await worker.attachmentAdd(
        note.id,
        kind: AttachmentKind.photo,
        mediaUri: original,
        mediaHash: 'original',
        caption: 'keep caption',
      ))!;
      expect(
        await worker.attachmentUpdateImage(
          attached.id,
          edited,
          'edited',
          'original',
        ),
        isTrue,
      );
      final fresh = (await worker.attachmentsFor(note.id)).single;
      expect(fresh.id, attached.id);
      expect(fresh.mediaUri, edited);
      expect(fresh.caption, 'keep caption');
      expect(
        await worker.attachmentUpdateImage(
          attached.id,
          original,
          'stale',
          'original',
        ),
        isFalse,
      );
    } finally {
      await worker.close();
    }
  });

  test('a second worker on the same path also comes up', () async {
    // The ports are per-instance. Opening one after another is what the app
    // does on a restore, and a leaked listener would show here.
    final mediaDir = p.join(tmp.path, 'media');
    Directory(mediaDir).createSync(recursive: true);
    final dbPath = p.join(tmp.path, 'nex.sqlite');

    final first = await NexDbWorker.spawn(
      dbPath: dbPath,
      deviceId: 'test',
      mediaDir: mediaDir,
    );
    await first.captureText('written by the first');
    await first.close();

    final second = await NexDbWorker.spawn(
      dbPath: dbPath,
      deviceId: 'test',
      mediaDir: mediaDir,
    );
    try {
      final notes = await second.timeline(limit: 10);
      expect(
        notes.map((note) => note.content),
        contains('written by the first'),
      );
    } finally {
      await second.close();
    }
  });
}
