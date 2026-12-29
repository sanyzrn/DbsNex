import 'package:flutter_test/flutter_test.dart';
import 'package:nex_client/platform/nex_services.dart';
import 'package:nex_data/nex_data.dart';

import 'support/nex_harness.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late NexTestHarness h;
  late NexServices s;
  late List<String> keys;
  late NexDatabase db;
  HomeFolder f([String id = 'a']) => s.homeFolders.find(id)!;
  Future<FolderChange> act(
    FolderAction action, {
    String id = 'a',
    List<String> ids = const [],
  }) async => (await s.changeFolder(
    FolderChange(
      action,
      action == FolderAction.create ? HomeFolder(id, 'same') : f(id),
      selection: s.homeFolders.selection(ids),
    ),
  ))!;
  int count(String table) =>
      db.db.select('SELECT COUNT(*) AS n FROM $table').single['n']! as int;
  setUp(() async {
    h = await NexTestHarness.create();
    s = h.services;
    db = NexDatabase.open(s.dbPath);
    keys = [for (var i = 0; i < 4; i++) (await s.captureText('note $i'))!.id];
    await act(FolderAction.create, ids: keys);
  });
  tearDown(() async {
    db.close();
    await h.dispose();
  });
  for (final action in [FolderAction.dissolve, FolderAction.trash]) {
    for (final undo in [true, false]) {
      test(
        '$action, undo=$undo, hidden members and same-name replacement',
        () async {
          final original = f();
          final date = DateTime.now().toUtc().add(const Duration(days: 2));
          await s.deleteNote(keys[0]);
          final prior = (await h.db.deletedNotes()).single;
          await s.setAside(keys[1]);
          await s.scheduleNote(keys[2], date);
          expect(f().visible, [keys[3]]);
          expect(f().members, hasLength(3));
          expect(f().scheduled, 1);
          expect(f().archived, 1);
          final receipt = await act(action);
          expect(count('home_members'), 0);
          expect(count('home_folders'), 0);
          final trash = action == FolderAction.trash;
          expect((await s.scheduledNotes()).length, trash ? 0 : 1);
          final deleted = await h.db.deletedNotes();
          expect(deleted, hasLength(trash ? 4 : 1));
          expect(deleted.firstWhere((n) => n.id == prior.id).rev, prior.rev);
          await act(FolderAction.create, id: 'b');
          if (undo) {
            expect((await s.changeFolder(receipt))!.skipped, 0);
            expect(f().createdAt, original.createdAt);
            expect(f().updatedAt, original.updatedAt);
            expect(f().visible, [keys[3]]);
            expect((await s.scheduledNotes()).single.releaseAt, date);
            expect((await h.db.deletedNotes()).single.id, keys[0]);
          }
          for (final n in await h.db.deletedNotes()) {
            await s.undelete(n.id);
          }
          await s.bringBack(keys[1]);
          if ((await s.scheduledNotes()).isNotEmpty) {
            await s.releaseScheduledNow(keys[2]);
          }
          expect(f('b').members, isEmpty);
          if (undo) {
            expect(f().visible, unorderedEquals(keys));
          } else {
            expect(s.homeFolders.find('a'), isNull);
            expect(s.homeFolders.owner, isEmpty);
          }
        },
      );
    }
  }
  for (final dissolve in [false, true]) {
    test(
      'later return to the same owner invalidates only that member, dissolve=$dissolve',
      () async {
        await act(FolderAction.create, id: 'b');
        final undo = dissolve
            ? await act(FolderAction.dissolve)
            : await act(FolderAction.assign, id: 'b', ids: keys);
        await act(FolderAction.create, id: 'c', ids: [keys.first]);
        if (dissolve) {
          await act(FolderAction.remove, id: 'c', ids: [keys.first]);
        } else {
          await act(FolderAction.assign, id: 'b', ids: [keys.first]);
        }
        expect((await s.changeFolder(undo))!.skipped, 1);
        expect(s.homeFolders.owner[keys.first], dissolve ? null : 'b');
        expect(f().visible, unorderedEquals(keys.skip(1)));
      },
    );
  }
  test('partial Undo preserves a moved member and undoes the rest', () async {
    final undo = await act(FolderAction.trash);
    await s.undelete(keys.first);
    await act(FolderAction.create, id: 'b', ids: [keys.first]);
    final result = await s.changeFolder(undo);
    expect(result!.skipped, 1);
    expect(f('b').visible, [keys.first]);
    expect(f().visible, unorderedEquals(keys.skip(1)));
    expect(await h.db.deletedNotes(), isEmpty);
  });
  test(
    'purge removes only eligible links and preserves the empty folder',
    () async {
      for (final key in keys) {
        await s.deleteNote(key);
      }
      expect(f().visible, isEmpty);
      expect(await h.db.purgeNote(keys.first, syncConfigured: true), isFalse);
      expect(count('home_members'), 4);
      await h.db.purgeNote(keys.first);
      expect(count('home_members'), 3);
      expect(count('home_member_edits'), 3);
      await h.db.purgeAllDeleted();
      expect(count('home_members'), 0);
      expect(count('home_folders'), 1);
    },
  );
  test(
    'membership clocks never edit notes, undo respects a later move',
    () async {
      final original = await h.db.getById(keys.first);
      final old = f();
      await act(FolderAction.create, id: 'b');
      final b = f('b');
      final receipt = await act(FolderAction.assign, id: 'b', ids: keys);
      expect(f().updatedAt!.isAfter(old.updatedAt!), isTrue);
      expect(f('b').updatedAt!.isAfter(b.updatedAt!), isTrue);
      expect(f().createdAt, old.createdAt);
      await act(FolderAction.create, id: 'c', ids: [keys.first]);
      final outcome = await s.changeFolder(receipt);
      expect(outcome!.skipped, 1);
      expect(f('c').visible, [keys.first]);
      expect(f().visible, unorderedEquals(keys.skip(1)));
      final after = await h.db.getById(keys.first);
      expect(after!.updatedAt, original!.updatedAt);
      expect(after.rev, original.rev);
    },
  );
  test(
    'an arrival due before the delivery sweep never leaks outside',
    () async {
      await s.scheduleNote(
        keys.first,
        DateTime.now().toUtc().add(const Duration(days: 3)),
      );
      db.db.execute(
        "UPDATE notes SET scheduled_until='2001-01-01T00:00:00Z' WHERE id=?",
        [keys.first],
      );
      await s.refreshTimeline();
      expect(f().visible, contains(keys.first));
      expect(s.homeFolders.outside, isEmpty);
      await s.releaseDueNotes();
      expect(f().visible, contains(keys.first));
      expect(s.homeFolders.outside, isEmpty);
    },
  );
  test(
    'stale member order does not block delete, changed membership does',
    () async {
      final before = f();
      db.db.execute(
        "UPDATE notes SET updated_at='2030-01-01T00:00:00Z' WHERE id=?",
        [keys.first],
      );
      final undo = await s.changeFolder(
        FolderChange(FolderAction.dissolve, before),
      );
      expect(undo, isNotNull);
      await s.changeFolder(undo!);
      final current = f();
      await s.deleteNote(keys.first);
      expect(
        await s.changeFolder(FolderChange(FolderAction.trash, current)),
        isNull,
      );
      expect((await h.db.deletedNotes()).single.id, keys.first);
    },
  );
}
