import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:nex_client/l10n/app_localizations_en.dart';
import 'package:nex_client/modules/module_api.dart';
import 'package:nex_client/modules/habits/habit_badges.dart';
import 'package:nex_client/modules/habits/habit_insights.dart';
import 'package:nex_client/modules/habits/habit_model.dart';
import 'package:nex_client/modules/habits/habit_notes.dart';
import 'package:nex_client/modules/habits/habit_prefs.dart';
import 'package:nex_client/modules/habits/habit_reminder.dart';
import 'package:nex_client/modules/habits/record_bundle.dart';

class MemoryHabits implements NexModuleStore {
  final records = <String, Map<String, Map<String, Object?>>>{};
  @override
  Future<Map<String, Object?>?> get(String kind, String id) async =>
      records[kind]?[id];
  @override
  Future<void> put(String kind, String id, Map<String, Object?> body) async {
    records.putIfAbsent(kind, () => {})[id] = Map.of(body);
  }

  @override
  Future<void> delete(String kind, String id) async {
    records[kind]?.remove(id);
  }

  @override
  Future<void> deleteRecords(List<({String kind, String id})> doomed) async {
    for (final record in doomed) {
      records[record.kind]?.remove(record.id);
    }
  }

  @override
  Future<List<ModuleRecord>> list(String kind) async => [
    for (final e in (records[kind] ?? {}).entries)
      ModuleRecord(
        module: 'habits',
        kind: kind,
        id: e.key,
        body: e.value,
        updatedAt: DateTime(2026, 10, 29),
      ),
  ];
  @override
  Future<bool> setReminder(
    String key, {
    required String sourceKind,
    required String sourceId,
    required DateTime at,
    required String title,
    required String body,
  }) async {
    await put('__reminder', key, {
      'sourceKind': sourceKind,
      'sourceId': sourceId,
      'at': at.toIso8601String(),
      'title': title,
      'body': body,
    });
    return true;
  }

  @override
  Future<void> clearReminder(String key) => delete('__reminder', key);
  @override
  Future<void> withdrawReminder(String key) => delete('__reminder', key);
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  final l10n = AppLocalizationsEn();
  final now = DateTime(2026, 10, 30, 10);

  Habit habit({
    String id = 'h',
    String name = 'Stretch',
    bool weekly = false,
    int target = 1,
    List<String> tags = const [],
    bool pinned = false,
    String createdAt = '2026-10-01T08:00:00',
  }) => Habit.fromBody(id, {
    'name': name,
    'schedule': weekly ? 'weekly' : 'daily',
    'target': target,
    'createdAt': createdAt,
    'tags': tags,
    'pinned': pinned,
  });

  HabitCheck check(String habitId, String day) => HabitCheck(
    id: HabitCheck.idFor(habitId, day),
    habitId: habitId,
    dateKey: day,
    at: DateTime.parse('${day}T10:00:00'),
  );

  group('tags and pinning', () {
    test('read defensively, round-trip, and keep unknown fields', () {
      final h = Habit.fromBody('h', {
        'name': 'Water',
        'tags': [' health ', 'Health', '', 42, 'x' * 31, 'morning'],
        'pinned': true,
        'future': 'kept',
      });
      expect(h.tags, ['health', 'morning']);
      expect(h.pinned, isTrue);
      expect(h.extra['future'], 'kept');
      final json = h.toJson();
      expect(json['tags'], ['health', 'morning']);
      expect(json['pinned'], isTrue);
      final edited = h.withFields(pinned: false, tags: ['focus']);
      expect(edited.pinned, isFalse);
      expect(edited.tags, ['focus']);
      expect(edited.extra['future'], 'kept');
      expect(readHabitTags(List.generate(12, (i) => 't$i')), hasLength(8));
      final old = Habit.fromBody('old', {'name': 'Old'});
      expect(old.tags, isEmpty);
      expect(old.pinned, isFalse);
    });
  });

  group('day notes', () {
    test(
      'save keeps extra fields, an empty note removes, unsafe photos drop',
      () async {
        final store = MemoryHabits();
        await store.put('dayNote', 'h:2026-10-30', {
          'habit': 'h',
          'date': '2026-10-30',
          'note': 'old',
          'at': '2026-10-30T08:00:00.000',
          'future': 7,
        });
        await saveHabitDayNote(
          store,
          'h',
          '2026-10-30',
          note: '  Felt good  ',
          photo: 'p1.jpg',
        );
        var body = await store.get('dayNote', 'h:2026-10-30');
        expect(body!['note'], 'Felt good');
        expect(body['photo'], 'p1.jpg');
        expect(body['future'], 7);
        expect(body['at'], '2026-10-30T08:00:00.000');
        await saveHabitDayNote(
          store,
          'h',
          '2026-10-30',
          note: '   ',
          photo: '',
        );
        expect(await store.get('dayNote', 'h:2026-10-30'), isNull);
        await saveHabitDayNote(
          store,
          'h',
          '2026-10-31',
          note: 'x',
          photo: '../evil.jpg',
        );
        body = await store.get('dayNote', 'h:2026-10-31');
        expect(body!['photo'], '');
        final deleted = await deleteHabitDayNote(store, 'h', '2026-10-31');
        expect(await store.get('dayNote', 'h:2026-10-31'), isNull);
        await restoreHabitDayNote(store, 'h', '2026-10-31', deleted);
        expect((await store.get('dayNote', 'h:2026-10-31'))!['note'], 'x');
      },
    );

    test('helpers read valid notes and ignore broken or empty ones', () {
      final notes = [
        HabitDayNote(
          habitId: 'h',
          dateKey: '2026-10-30',
          note: 'Good',
          photo: 'p.jpg',
          at: now,
        ),
        HabitDayNote(
          habitId: 'h',
          dateKey: 'not-a-date',
          note: 'Broken',
          at: now,
        ),
        HabitDayNote(
          habitId: 'other',
          dateKey: '2026-10-30',
          note: 'Theirs',
          at: now,
        ),
        HabitDayNote(habitId: 'h', dateKey: '2026-10-29', note: '  ', at: now),
      ];
      final map = habitDayNotesOf('h', notes);
      expect(map.keys, ['2026-10-30']);
      expect(map['2026-10-30']!.note, 'Good');
      expect(hasHabitDayNote(notes, 'h', '2026-10-30'), isTrue);
      expect(hasHabitDayNote(notes, 'h', '2026-10-29'), isFalse);
    });
  });

  group('bundle', () {
    test('delete and Undo include day notes, badges and reminders', () async {
      final store = MemoryHabits();
      await store.put('habit', 'h', habit().toJson());
      await store.put('check', 'h:2026-10-29', {
        'habit': 'h',
        'date': '2026-10-29',
      });
      await store.put('dayNote', 'h:2026-10-29', {
        'habit': 'h',
        'date': '2026-10-29',
        'note': 'A note',
        'photo': 'p.jpg',
        'at': '2026-10-29T20:00:00.000',
      });
      await store.put('badge', 'h:first', {
        'habit': 'h',
        'key': 'first',
        'at': '2026-10-29T20:00:00.000',
      });
      await store.put('badge', 'all:checks10', {
        'key': 'checks10',
        'at': '2026-10-29T20:00:00.000',
      });
      await store.put('remind', 'h', {'on': true, 'minutes': 480});
      final bundle = await captureHabitBundle(store, 'h');
      await bundle.delete();
      expect(await store.get('habit', 'h'), isNull);
      expect(await store.get('check', 'h:2026-10-29'), isNull);
      expect(await store.get('dayNote', 'h:2026-10-29'), isNull);
      expect(await store.get('badge', 'h:first'), isNull);
      expect(await store.get('remind', 'h'), isNull);
      expect(await store.get('badge', 'all:checks10'), isNotNull);
      await bundle.restore();
      expect((await store.get('dayNote', 'h:2026-10-29'))!['note'], 'A note');
      expect((await store.get('badge', 'h:first'))!['key'], 'first');
      expect((await store.get('remind', 'h'))!['minutes'], 480);
    });
  });

  group('preferences', () {
    test('sort, filter and tag catalog follow the person’s choices', () async {
      final h1 = habit(
        id: 'h1',
        name: 'Drink water',
        tags: ['health'],
        createdAt: '2026-10-01T00:00:00',
      );
      // Unit is not a field of the tick habit; search reads name/note/tags.
      final h2 = habit(
        id: 'h2',
        name: 'Morning walk',
        tags: ['fitness'],
        pinned: true,
        createdAt: '2026-10-02T00:00:00',
      );
      final h3 = habit(
        id: 'h3',
        name: 'Read',
        tags: ['health', 'evening'],
        createdAt: '2026-10-03T00:00:00',
      );
      final all = [h1, h2, h3];
      final newest = sortHabits(all, const HabitUiPrefs());
      expect(newest.first.id, 'h2', reason: 'pinned habits come first');
      final byName = sortHabits(all, const HabitUiPrefs(sort: HabitSort.name));
      expect(byName.map((h) => h.id).toList(), ['h2', 'h1', 'h3']);
      final manual = sortHabits(
        all,
        const HabitUiPrefs(sort: HabitSort.manual, order: ['h3', 'h1']),
      );
      expect(manual.map((h) => h.id).toList(), ['h2', 'h3', 'h1']);
      expect(filterHabits(all, query: 'water').map((h) => h.id).toList(), [
        'h1',
      ]);
      expect(
        filterHabits(all, query: 'walk fitness').map((h) => h.id).toList(),
        ['h2'],
      );
      expect(filterHabits(all, tags: {'health'}).map((h) => h.id).toList(), [
        'h1',
        'h3',
      ]);
      expect(filterHabits(all, pinnedOnly: true).map((h) => h.id).toList(), [
        'h2',
      ]);
      expect(habitTagCatalog(all), ['health', 'fitness', 'evening']);
      final store = MemoryHabits();
      await store.put('settings', 'ui', {'future': 1, 'sort': 'name'});
      await saveHabitUiPrefs(
        store,
        const HabitUiPrefs(sort: HabitSort.manual, order: ['h3', 'h1']),
      );
      final body = await store.get('settings', 'ui');
      expect(body!['future'], 1);
      expect(body['sort'], 'manual');
      expect(body['order'], ['h3', 'h1']);
      final loaded = await loadHabitUiPrefs(store);
      expect(loaded.sort, HabitSort.manual);
      expect(loaded.order, ['h3', 'h1']);
    });
  });

  group('badges', () {
    test('evaluates, records once and returns only fresh badges', () async {
      final store = MemoryHabits();
      final h = habit();
      final checks = [
        check('h', '2026-10-28'),
        check('h', '2026-10-29'),
        check('h', '2026-10-30'),
      ];
      final statuses = evaluateHabitBadges(
        habits: [h],
        checks: checks,
        now: now,
        firstDay: DateTime.saturday,
      );
      HabitBadgeStatus byId(String id) =>
          statuses.firstWhere((status) => status.id == id);
      expect(byId('all:allToday').unlocked, isTrue);
      expect(byId('h:first').unlocked, isTrue);
      expect(byId('h:first').current, 3);
      expect(byId('h:streak3').unlocked, isTrue);
      expect(byId('h:streak7').unlocked, isFalse);
      expect(byId('h:streak7').shownCurrent, 3);
      expect(byId('all:checks10').unlocked, isFalse);

      final fresh = await discoverNewHabitBadges(
        store,
        habits: [h],
        checks: checks,
        now: now,
        firstDay: DateTime.saturday,
      );
      expect(fresh.map((s) => s.id).toSet(), {
        'all:allToday',
        'h:first',
        'h:streak3',
      });
      expect(await store.get('badge', 'h:first'), isNotNull);
      expect(await store.get('badge', 'all:allToday'), isNotNull);
      final again = await discoverNewHabitBadges(
        store,
        habits: [h],
        checks: checks,
        now: now,
        firstDay: DateTime.saturday,
      );
      expect(again, isEmpty);
      final weekly = habit(weekly: true, target: 2);
      expect(
        habitPerHabitBadges
            .firstWhere((def) => def.key == 'streak3')
            .targetFor(weekly),
        2,
      );
      final rest = evaluateHabitBadges(
        habits: [weekly],
        checks: const [],
        now: now,
        firstDay: DateTime.saturday,
        unlockedAt: {'h:first': now},
      );
      final first = rest.firstWhere((s) => s.id == 'h:first');
      expect(first.unlocked, isTrue, reason: 'an earned badge stays earned');
      expect(first.unlockedAt, now);
    });
  });

  group('insights and export', () {
    test('builds the rhythm from local records', () {
      final h1 = habit(id: 'h1', name: 'Stretch');
      final h2 = habit(id: 'h2', name: 'Read');
      final checks = [check('h1', '2026-10-29'), check('h1', '2026-10-30')];
      final insights = buildHabitInsights(
        habits: [h1, h2],
        checks: checks,
        now: now,
        firstDay: DateTime.saturday,
      );
      expect(insights.activeCount, 2);
      expect(insights.totalDone, 2);
      expect(insights.doneToday, 1);
      expect(insights.dueToday, 2);
      expect(insights.last14Counts, hasLength(14));
      expect(insights.last14Counts.last, 1);
      expect(insights.rates.keys.toSet(), {'h1', 'h2'});
      expect(insights.mostConsistentId, 'h1');
      expect(insights.bestWeekday, isNotNull);
    });

    test('CSV exports formula-like habit names as plain text', () {
      final h = habit(id: 'h', name: '  =1+1');
      final csv = habitExportCsv(
        habits: [h],
        checks: [check('h', '2026-10-30')],
        notes: [],
      );
      expect(csv, contains("'  =1+1,h,"));
    });

    test('CSV escapes cells and JSON carries every record type', () {
      final h = habit(id: 'h', name: 'Say "hi", kindly');
      final checks = [check('h', '2026-10-30')];
      final notes = [
        HabitDayNote(
          habitId: 'h',
          dateKey: '2026-10-30',
          note: 'Said "hello", smiled',
          photo: 'p.jpg',
          at: now,
        ),
      ];
      final csv = habitExportCsv(habits: [h], checks: checks, notes: notes);
      expect(csv.startsWith('\uFEFF'), isTrue);
      expect(csv, contains('"Say ""hi"", kindly"'));
      expect(csv, contains('Said ""hello"", smiled'));
      expect(csv, contains(',p.jpg,'));
      expect(csv, contains('\n'));
      final json = habitExportJson(
        habits: [h],
        checks: checks,
        notes: notes,
        badges: [
          ModuleRecord(
            module: 'habits',
            kind: 'badge',
            id: 'h:first',
            body: {'habit': 'h', 'key': 'first', 'at': now.toIso8601String()},
            updatedAt: now,
          ),
        ],
        now: now,
      );
      final decoded = jsonDecode(json) as Map<String, dynamic>;
      expect(decoded['module'], 'habits');
      expect(decoded['habits'], hasLength(1));
      expect(decoded['checks'], hasLength(1));
      expect((decoded['dayNotes'] as List).first['note'], notes.first.note);
      expect((decoded['badges'] as List).first['key'], 'first');
    });
  });

  group('advanced reminders', () {
    test('invalid fallback and long emoji messages are safe', () async {
      final store = MemoryHabits();
      const family = '👩‍👩‍👦';
      final prefix = 'a' * 139;
      final text = '$prefix${family}z';
      await habitWriteReminder(
        store,
        'h',
        HabitReminder(on: true, minutes: -1, message: text),
      );
      final reminder = await habitReadReminder(store, 'h');
      expect(reminder.activeTimes, [1200]);
      expect(reminder.message, 'a' * 139 + family);
    });

    test('reads and writes up to three sorted times with a message', () async {
      final store = MemoryHabits();
      await store.put('remind', 'h', {'future': 1});
      await habitWriteReminder(
        store,
        'h',
        const HabitReminder(
          on: true,
          minutes: 480,
          times: [480, 1200],
          message: '  Stretch now  ',
        ),
      );
      var body = await store.get('remind', 'h');
      expect(body!['future'], 1);
      expect(body['v'], 2);
      expect(body['minutes'], 480);
      expect(body['times'], [480, 1200]);
      expect(body['message'], 'Stretch now');
      var read = await habitReadReminder(store, 'h');
      expect(read.on, isTrue);
      expect(read.minutes, 480);
      expect(read.times, [480, 1200]);
      expect(read.message, 'Stretch now');

      await habitWriteReminder(
        store,
        'h',
        const HabitReminder(
          on: true,
          minutes: 0,
          times: [1300, 400, 800, 900, 800],
        ),
      );
      read = await habitReadReminder(store, 'h');
      expect(read.activeTimes, [400, 800, 900]);
      expect(read.minutes, 400);
      expect(read.message, isEmpty);

      await store.put('remind', 'legacy', {
        'v': 1,
        'on': true,
        'minutes': 1200,
      });
      final legacy = await habitReadReminder(store, 'legacy');
      expect(legacy.activeTimes, [1200]);
      expect(legacy.on, isTrue);
    });

    test('arms each time under its own key and clears all of them', () async {
      final store = MemoryHabits();
      final h = habit();
      await store.put('remind', 'h', {
        'v': 2,
        'on': true,
        'minutes': 480,
        'times': [480, 1200],
        'message': 'Water time',
      });
      final ok = await habitArmReminder(store, l10n, h, now: now);
      expect(ok, isTrue);
      final morning = await store.get('__reminder', 'habit:h');
      final evening = await store.get('__reminder', 'habit:h:1');
      expect(
        DateTime.parse('${morning!['at']}'),
        DateTime(2026, 10, 31, 8),
        reason: '08:00 has passed at 10:00, so it rings tomorrow',
      );
      expect(DateTime.parse('${evening!['at']}'), DateTime(2026, 10, 30, 20));
      expect(morning['body'], 'Water time');
      expect(evening['body'], 'Water time');
      expect(await store.get('__reminder', 'habit:h:2'), isNull);

      await store.put('remind', 'h', {
        ...(await store.get('remind', 'h'))!,
        'on': false,
      });
      await habitArmReminder(store, l10n, h, now: now);
      expect(await store.get('__reminder', 'habit:h'), isNull);
      expect(await store.get('__reminder', 'habit:h:1'), isNull);
      expect(await store.get('__reminder', 'habit:h:2'), isNull);
    });
  });
}
