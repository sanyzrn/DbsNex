@Tags(['budget'])
library;

import 'dart:io';
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:nex_client/platform/db_worker.dart';
import 'package:nex_core/nex_core.dart';
import 'package:nex_data/nex_data.dart';
import 'package:path/path.dart' as p;

// Use the production isolate and queue. A newly seeded library has no
// search_text_version. Reopening the same file measures ordinary startup.
// Compare these separately. The values time requests, not rendered frames.
void main() {
  for (final size in [5000, 20000]) {
    test('Home worker requests at $size notes', () async {
      final root = Directory.systemTemp.createTempSync('nex_worker_profile_');
      addTearDown(() => root.deleteSync(recursive: true));
      final path = p.join(root.path, 'library.sqlite');
      _seed(path, size);
      // Include a genuinely stale tail row and a missing row. A search
      // answered from the old FTS contents would miss both matches.
      final seed = NexDatabase.open(path);
      final db = seed.db;
      db.execute(
        "UPDATE notes SET title='tailneedle' WHERE rowid IN (SELECT rowid FROM notes ORDER BY rowid DESC LIMIT 2)",
      );
      db.execute(
        'DELETE FROM notes_fts WHERE rowid = (SELECT max(rowid) FROM notes)',
      );
      seed.close();
      for (final phase in [
        'upgrade',
        ...List.filled(3, 'healthy'),
        'empty-index',
      ]) {
        if (phase == 'empty-index') {
          final damaged = NexDatabase.open(path);
          damaged.db.execute('DELETE FROM notes_fts');
          damaged.close();
        }
        final watch = Stopwatch()..start();
        final worker = await NexDbWorker.spawn(
          dbPath: path,
          deviceId: 'profile',
          mediaDir: root.path,
        );
        try {
          final ready = watch.elapsedMicroseconds;
          final (page, _) = await (
            worker.timeline(limit: 200),
            worker.folderIndex(),
          ).wait;
          final first = watch.elapsedMicroseconds;
          await (
            worker.tagUsage(timelineOnly: true),
            worker.timelineShelfCounts(),
          ).wait;
          await worker.hasUntaggedTimelineNotes();
          await worker.listCommitments();
          final home = watch.elapsedMicroseconds;
          final lookup = worker.search(
            const SearchFilters(query: 'tailneedle'),
          );
          final capture = worker.captureText('concurrent capture');
          final found = lookup.then((hits) {
            expect(hits, hasLength(2));
            return watch.elapsedMicroseconds;
          });
          expect(await capture, isNotNull);
          final saved = watch.elapsedMicroseconds;
          final search = await found;
          expect(page, hasLength(200));
          String ms(int us) => (us / 1000).toStringAsFixed(2);
          // ignore: avoid_print
          print(
            'Home $size $phase (ms) ready=${ms(ready)} '
            'page+folders=${ms(first - ready)} '
            'allHome=${ms(home - ready)} search=${ms(search - home)} capture=${ms(saved - home)}',
          );
        } finally {
          await worker.close();
        }
      }
    }, timeout: const Timeout(Duration(minutes: 3)));
  }
}

void _seed(String path, int size) {
  final db = NexDatabase.open(path);
  try {
    final repo = SqliteNoteRepository(db);
    final capture = CaptureService(repo, deviceId: 'seed');
    final tags = TagService(repo);
    final random = Random(7);
    db.db.execute('BEGIN IMMEDIATE');
    for (var i = 0; i < size; i++) {
      final note = capture.submitTextCapture(_content(random, i));
      if (note != null && random.nextBool() && random.nextBool()) {
        tags.addTag(noteId: note.id, name: 'tag-${random.nextInt(12)}');
      }
    }
    db.db.execute('COMMIT');
  } finally {
    db.close();
  }
}

String _content(Random r, int i) {
  final roll = r.nextInt(10);
  if (roll < 7) {
    return List.filled(1 + i % 4, 'short thought about the day').join(' ');
  }
  if (roll < 9) {
    return List.generate(
      40 + r.nextInt(60),
      (w) => 'paragraph $w ${List.filled(8 + w % 7, 'word').join(' ')}',
    ).join('\n\n');
  }
  return List.generate(400, (w) {
    return 'long line $w ${List.filled(12, 'detail').join(' ')}';
  }).join('\n');
}
