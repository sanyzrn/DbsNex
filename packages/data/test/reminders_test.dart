import 'dart:io';

import 'package:nex_core/nex_core.dart' show NoteRepeat;
import 'package:nex_data/nex_data.dart';
import 'package:path/path.dart' as p;
import 'package:test/test.dart';

void main() {
  late Directory tmp;
  late NexDatabase db;
  late SqliteNoteRepository repo;

  setUp(() {
    tmp = Directory.systemTemp.createTempSync('nex_due_');
    db = NexDatabase.open(p.join(tmp.path, 'nex.sqlite'));
    repo = SqliteNoteRepository(db);
  });

  tearDown(() {
    db.close();
    if (tmp.existsSync()) tmp.deleteSync(recursive: true);
  });

  Note textNote(String id) {
    final now = DateTime.now().toUtc();
    return Note(
      id: id,
      type: NoteType.text,
      content: 'regas the cooler',
      createdAt: now,
      updatedAt: now,
      deviceId: 'test',
      rev: 1,
      syncState: SyncState.pending,
    );
  }

  test('a due date round-trips, and clears', () {
    repo.insert(textNote('n1'));
    final when = DateTime.now().toUtc().add(const Duration(hours: 3));
    repo.setDueAt('n1', when);
    expect(
      repo.getById('n1')!.dueAt!.millisecondsSinceEpoch,
      closeTo(when.millisecondsSinceEpoch, 1000),
    );
    repo.setDueAt('n1', null);
    expect(repo.getById('n1')!.dueAt, isNull);
  });

  test('setting a reminder does not touch the note itself', () {
    // A reminder is something the user asked the app to do, not an edit to
    // what the note says — re-sorting the timeline because someone set an
    // alarm would move a note they were not writing to.
    repo.insert(textNote('n1'));
    final before = repo.getById('n1')!;
    repo.setDueAt('n1', DateTime.now().toUtc().add(const Duration(days: 1)));
    final after = repo.getById('n1')!;
    expect(after.rev, before.rev);
    expect(after.updatedAt, before.updatedAt);
  });

  test('only reminders still ahead are listed, soonest first', () {
    final now = DateTime.now().toUtc();
    for (final (id, offset) in [
      ('past', const Duration(hours: -2)),
      ('soon', Duration(minutes: 30)),
      ('later', const Duration(days: 2)),
      ('none', Duration.zero),
    ]) {
      repo.insert(textNote(id));
      if (id != 'none') repo.setDueAt(id, now.add(offset));
    }
    expect(repo.listUpcomingReminders().map((n) => n.id), [
      'soon',
      'later',
    ], reason: 'a lapsed reminder must not be rescheduled at launch');
    final from = DateTime.utc(now.year, now.month, now.day - 1);
    final until = DateTime.utc(now.year, now.month, now.day + 3);
    expect(
      repo.listPlanNotes(from, until).map((n) => n.id),
      unorderedEquals(['past', 'soon', 'later']),
      reason: 'the Plan calendar still shows overdue one-time reminders',
    );
  });

  test('a deleted note keeps no reminder to reschedule', () {
    repo.insert(textNote('n1'));
    repo.setDueAt('n1', DateTime.now().toUtc().add(const Duration(days: 1)));
    repo.softDelete('n1');
    expect(repo.listUpcomingReminders(), isEmpty);
    final now = DateTime.now().toUtc();
    expect(
      repo.listPlanNotes(
        DateTime.utc(now.year, now.month, now.day),
        DateTime.utc(now.year, now.month, now.day + 2),
      ),
      isEmpty,
    );
  });

  test('Plan reads the full window and keeps repeats started before it', () {
    final now = DateTime.now().toUtc();
    final from = DateTime.utc(now.year, now.month + 1);
    final until = DateTime.utc(now.year, now.month + 2);
    final old = DateTime.utc(now.year, now.month - 1);
    final fixtures = <(String, DateTime, NoteRepeat)>[
      for (var i = 0; i < 501; i++) ('old-$i', old, NoteRepeat.once),
      for (var i = 0; i < 501; i++) ('in-window-$i', from, NoteRepeat.once),
      ('daily', old, NoteRepeat.daily),
      ('weekly', old, NoteRepeat.weekly),
      (
        'first-microsecond',
        from.add(const Duration(microseconds: 1)),
        NoteRepeat.once,
      ),
      (
        'last-microsecond',
        until.subtract(const Duration(microseconds: 1)),
        NoteRepeat.once,
      ),
      ('later-series', until, NoteRepeat.daily),
      ('scheduled', from, NoteRepeat.daily),
      ('deleted', from, NoteRepeat.once),
    ];
    for (final (id, at, repeat) in fixtures) {
      repo.insert(textNote(id));
      repo.setDueAt(id, at, repeat: repeat);
    }
    repo.softDelete('deleted');
    db.db.execute('UPDATE notes SET scheduled_until = ? WHERE id = ?', [
      until.toIso8601String(),
      'scheduled',
    ]);
    repo.insert(textNote('archive-return'));
    expect(repo.setAside('archive-return', until: from), isTrue);
    // The same note can be relevant to both sections but is read only once.
    expect(repo.setAside('daily', until: from), isTrue);

    expect(
      repo.listPlanNotes(from, until).map((n) => n.id),
      unorderedEquals([
        for (var i = 0; i < 501; i++) 'in-window-$i',
        'daily',
        'weekly',
        'first-microsecond',
        'last-microsecond',
        'archive-return',
      ]),
    );
    expect(
      repo
          .listPlanNotes(until, DateTime.utc(now.year, now.month + 3))
          .map((n) => n.id),
      unorderedEquals(['daily', 'weekly', 'later-series']),
    );
  });

  test('a due date survives a backup and restore', () {
    repo.insert(textNote('n1'));
    final when = DateTime.now().toUtc().add(const Duration(days: 1));
    repo.setDueAt('n1', when);
    final mediaDir = p.join(tmp.path, 'media');
    Directory(mediaDir).createSync(recursive: true);
    final backup = repo.backup(p.join(tmp.path, 'backups'), mediaDir: mediaDir);
    db.close();
    File(p.join(tmp.path, 'nex.sqlite')).deleteSync();

    NexBackupArchive.restore(
      liveDbPath: p.join(tmp.path, 'nex.sqlite'),
      mediaDir: mediaDir,
      backupFile: backup.path,
    );
    db = NexDatabase.open(p.join(tmp.path, 'nex.sqlite'));
    repo = SqliteNoteRepository(db);
    expect(repo.listUpcomingReminders().single.id, 'n1');
  });
}
