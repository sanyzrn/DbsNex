import 'dart:io';

import 'package:nex_data/nex_data.dart';
import 'package:path/path.dart' as p;
import 'package:test/test.dart';

void main() {
  late Directory tmp;
  late NexDatabase db;
  late SqliteNoteRepository repo;
  late DateTime clock;

  setUp(() {
    clock = DateTime.utc(2026, 11, 3, 9);
    tmp = Directory.systemTemp.createTempSync('nex_nudge_upgrade_');
    db = NexDatabase.open(p.join(tmp.path, 'nex.sqlite'));
    repo = SqliteNoteRepository(db, now: () => clock);
  });

  tearDown(() {
    db.close();
    tmp.deleteSync(recursive: true);
  });

  Note insert(
    String id,
    String body, {
    DateTime? createdAt,
    DateTime? updatedAt,
    DateTime? dueAt,
    DateTime? pinnedAt,
  }) {
    final created = repo.insert(
      Note(
        id: id,
        type: NoteType.text,
        content: body,
        createdAt: createdAt ?? clock,
        updatedAt: updatedAt ?? clock,
        deviceId: 'test',
        rev: 1,
        syncState: SyncState.pending,
      ),
    );
    if (dueAt != null) {
      repo.setDueAt(created.id, dueAt);
    }
    if (pinnedAt != null) {
      db.db.execute('UPDATE notes SET pinned_at = ? WHERE id = ?', [
        pinnedAt.toUtc().toIso8601String(),
        created.id,
      ]);
    }
    return repo.getById(created.id)!;
  }

  test('nudgeSnapshot keeps set-aside notes returning within 33 days and excludes indefinite or far ones', () {
    final soon = insert(
      'soon',
      'returns tomorrow',
      dueAt: clock.add(const Duration(days: 2)),
    );
    final far = insert(
      'far',
      'returns in 60 days',
      dueAt: clock.add(const Duration(days: 2)),
    );
    final forever = insert(
      'forever',
      'archived indefinitely',
      dueAt: clock.add(const Duration(days: 2)),
    );

    expect(repo.setAside(soon.id, until: clock), isFalse);
    expect(
      repo.setAside(soon.id, until: clock.add(const Duration(days: 1))),
      isTrue,
    );
    expect(
      repo.setAside(far.id, until: clock.add(const Duration(days: 60))),
      isTrue,
    );
    expect(repo.setAside(forever.id), isTrue);

    final ids = repo.nudgeSnapshot(const []).notes.map((n) => n.id).toSet();
    expect(ids, contains(soon.id));
    expect(ids, isNot(contains(far.id)));
    expect(ids, isNot(contains(forever.id)));
  });

  test('nudgeSnapshot includes bounded recent undated and pinned notes while excluding stale unpinned', () {
    for (var i = 0; i < 15; i++) {
      insert(
        'recent$i',
        'thought number $i',
        updatedAt: clock.subtract(Duration(hours: i)),
      );
    }
    insert(
      'pinnedOld',
      'pinned evergreen idea',
      updatedAt: clock.subtract(const Duration(days: 60)),
      pinnedAt: clock.subtract(const Duration(days: 30)),
    );
    insert(
      'staleOld',
      'forgotten old note',
      updatedAt: clock.subtract(const Duration(days: 30)),
    );

    final ids = repo.nudgeSnapshot(const []).notes.map((n) => n.id).toSet();
    expect(ids.where((id) => id.startsWith('recent')), hasLength(12));
    expect(ids, contains('recent0'));
    expect(ids, isNot(contains('recent14')));
    expect(ids, contains('pinnedOld'));
    expect(ids, isNot(contains('staleOld')));
  });

  test(
    'nudgeMemories includes notes whose set-aside return time has passed',
    () {
      final memory = insert(
        'mem',
        'a trip to Shiraz last year',
        createdAt: DateTime(clock.year - 1, clock.month, clock.day, 10),
        updatedAt: DateTime(clock.year - 1, clock.month, clock.day, 10),
      );
      db.db.execute(
        'UPDATE notes SET set_aside_at = ?, set_aside_until = ? WHERE id = ?',
        [
          clock.subtract(const Duration(days: 10)).toIso8601String(),
          clock.subtract(const Duration(days: 1)).toIso8601String(),
          memory.id,
        ],
      );
      expect(repo.nudgeSnapshot(const []).memories.map((n) => n.id), [
        memory.id,
      ]);
    },
  );

  test('listBriefCandidates includes pinned notes older than newest 200 and uses injected clock', () {
    insert(
      'oldPinned',
      'evergreen pinned note',
      updatedAt: clock.subtract(const Duration(days: 400)),
      pinnedAt: clock.subtract(const Duration(days: 350)),
    );
    for (var i = 0; i < 210; i++) {
      insert(
        'n$i',
        'body $i',
        updatedAt: clock.subtract(Duration(days: 10 + i)),
      );
    }
    final ids = repo.listBriefCandidates().map((n) => n.id).toSet();
    expect(ids, contains('oldPinned'));
  });
}
