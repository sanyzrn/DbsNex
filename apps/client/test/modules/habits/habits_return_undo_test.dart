import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nex_client/l10n/app_localizations_en.dart';
import 'package:nex_client/modules/module_api.dart';
import 'package:nex_client/modules/habits/habit_math.dart';
import 'package:nex_client/modules/habits/habit_model.dart';
import 'package:nex_client/modules/habits/habit_reminder.dart';
import 'package:nex_client/modules/habits/habit_return.dart';
import 'package:nex_client/modules/habits/habits_screen.dart';

import '../../support/nex_harness.dart';
import 'habits_test_tools.dart';

/// A small in-memory store that also keeps platform reminders, so the rest
/// receipt's Undo can be checked for both records and reminder state.
class _ReminderStore implements NexModuleStore {
  final records = <String, Map<String, Map<String, Object?>>>{};
  final reminderCalls = <String>[];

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
    for (final entry in (records[kind] ?? {}).entries)
      ModuleRecord(
        module: 'habits',
        kind: kind,
        id: entry.key,
        body: entry.value,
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
    reminderCalls.add(key);
    records.putIfAbsent('__reminder', () => {})[key] = {
      'at': at.toIso8601String(),
      'body': body,
    };
    return true;
  }

  @override
  Future<void> clearReminder(String key) async {
    records['__reminder']?.remove(key);
  }

  @override
  Future<void> withdrawReminder(String key) async {
    records['__reminder']?.remove(key);
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

/// The daily loop after the AAA pass: every tick and every amount says what
/// happened and offers Undo, and coming back after days away is gentle —
/// make the missed days rest days, or start fresh from today.
void main() {
  late NexTestHarness harness;

  setUp(
    () async => harness = await NexTestHarness.create(name: 'nex_habits_loop_'),
  );
  tearDown(() => harness.dispose());

  String keyDaysAgo(int days) {
    final now = DateTime.now();
    return dateKeyOf(DateTime(now.year, now.month, now.day - days));
  }

  Future<void> seedWater(NexModuleStore store, {int goal = 3}) async {
    final now = DateTime.now();
    await store.put('habit', 'water', {
      'name': 'Drink water',
      'schedule': 'daily',
      'target': 1,
      'goal': goal,
      'unit': 'glasses',
      'archived': false,
      'createdAt': DateTime(
        now.year,
        now.month,
        now.day - 12,
      ).toIso8601String(),
    });
  }

  Future<void> seedAway(NexModuleStore store) async {
    final now = DateTime.now();
    await store.put('habit', 'h1', {
      'name': 'Morning stretch',
      'schedule': 'daily',
      'target': 1,
      'archived': false,
      'createdAt': DateTime(
        now.year,
        now.month,
        now.day - 12,
      ).toIso8601String(),
    });
    // Eight days kept, then five days away.
    for (var back = 12; back >= 5; back--) {
      final day = DateTime(now.year, now.month, now.day - back);
      final key = dateKeyOf(day);
      await store.put('check', HabitCheck.idFor('h1', key), {
        'habit': 'h1',
        'date': key,
        'at': day.toIso8601String(),
      });
    }
    await store.put('settings', 'visit', {'v': 1, 'lastSeen': keyDaysAgo(5)});
  }

  group('feedback and undo on the daily loop', () {
    testWidgets('a tick says it is kept and Undo takes it back', (
      tester,
    ) async {
      final store = await pumpHabits(tester, harness);
      final id = await createHabit(tester, store);

      await tester.tap(find.byKey(ValueKey('habit-today-$id')));
      await settle(tester);
      expect(await store.list('check'), hasLength(1));
      expect(find.text('Checked in'), findsOneWidget);
      expect(find.text('1/1'), findsOneWidget);

      await tester.tap(find.text('Undo'));
      await settle(tester);
      expect(await store.list('check'), isEmpty);
      expect(find.text('0 of 1 done'), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
      await tester.pumpAndSettle();
    });

    testWidgets('an amount tap says the progress and Undo restores it', (
      tester,
    ) async {
      final store = await pumpHabits(tester, harness);
      await seedWater(store);
      await tester.pumpAndSettle();
      final mark = find.byKey(const ValueKey('habit-today-water'));

      await tester.tap(mark);
      await settle(tester);
      final id = HabitCheck.idFor('water', dateKeyOf(DateTime.now()));
      expect((await store.get('check', id))?['amount'], 1);
      expect(find.text('Drink water: 1 of 3 glasses'), findsOneWidget);

      await tester.tap(find.text('Undo'));
      await settle(tester);
      expect(await store.get('check', id), isNull);
      expect(find.text('0 / 3 glasses'), findsOneWidget);

      // Reaching the goal says so at once — the newest tap replaces the old
      // receipt instead of queueing behind it, with the same way back.
      for (var i = 0; i < 3; i++) {
        await tester.tap(mark);
        await settle(tester);
      }
      expect((await store.get('check', id))?['amount'], 3);
      expect(
        find.text('Drink water: goal reached — 3 of 3 glasses'),
        findsOneWidget,
      );
      await tester.pumpWidget(const SizedBox());
      await tester.pumpAndSettle();
    });

    testWidgets('changing an amount on the detail page says the amount, '
        'not “removed”, and Undo restores the old value', (tester) async {
      final store = await pumpHabits(tester, harness);
      await seedWater(store);
      final today = dateKeyOf(DateTime.now());
      await store.put('check', HabitCheck.idFor('water', today), {
        'habit': 'water',
        'date': today,
        'at': DateTime.now().toIso8601String(),
        'amount': 1,
      });
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const ValueKey('habit-open-water')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('habit-add-one')));
      await settle(tester);
      expect(
        (await store.get('check', HabitCheck.idFor('water', today)))?['amount'],
        2,
      );
      expect(find.text('Drink water: 2 of 3 glasses'), findsOneWidget);
      expect(find.text('Check-in removed'), findsNothing);

      await tester.tap(find.text('Undo'));
      await settle(tester);
      expect(
        (await store.get('check', HabitCheck.idFor('water', today)))?['amount'],
        1,
      );
      await tester.pumpWidget(const SizedBox());
      await tester.pumpAndSettle();
    });
  });

  group('gentle return after days away', () {
    testWidgets('welcome back card turns the missed days into rest days, '
        'keeps the streak, and Undo restores the habit', (tester) async {
      final store = NexModuleStore(harness.services, 'habits');
      await seedAway(store);
      await pumpHabits(tester, harness);
      await tester.pumpAndSettle();

      expect(find.byKey(const ValueKey('habits-return-card')), findsOneWidget);
      expect(find.text('Welcome back'), findsOneWidget);
      expect(find.textContaining('You were away 5 days'), findsOneWidget);

      await tapHabitControl(
        tester,
        find.byKey(const ValueKey('habits-return-rest')),
      );
      await settle(tester);

      expect(find.byKey(const ValueKey('habits-return-card')), findsNothing);
      expect(
        find.textContaining('Those days are rest days now'),
        findsOneWidget,
      );
      final body = await store.get('habit', 'h1');
      expect(body?['pauses'], [
        {'from': keyDaysAgo(4), 'to': keyDaysAgo(1)},
      ]);
      final paused = Habit.fromBody('h1', body!);
      final checks = (await store.list('check')).map(HabitCheck.fromRecord);
      final standing = HabitMath.fromChecks(paused, checks, DateTime.now());
      expect(standing.streak, 8, reason: 'the rest days break nothing');
      expect(standing.todayDone, isFalse);

      await tester.tap(find.text('Undo'));
      await settle(tester);
      expect((await store.get('habit', 'h1'))?['pauses'] ?? const [], isEmpty);
      await tester.pumpWidget(const SizedBox());
      await tester.pumpAndSettle();
    });

    testWidgets('starting fresh hides the card and today still checks in', (
      tester,
    ) async {
      final store = NexModuleStore(harness.services, 'habits');
      await seedAway(store);
      await pumpHabits(tester, harness);
      await tester.pumpAndSettle();

      await tapHabitControl(
        tester,
        find.byKey(const ValueKey('habits-return-fresh')),
      );
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('habits-return-card')), findsNothing);
      expect((await store.get('habit', 'h1'))?['pauses'], isNull);

      await tester.tap(find.byKey(const ValueKey('habit-today-h1')));
      await settle(tester);
      expect(find.text('Checked in'), findsOneWidget);
      expect(
        await store.get(
          'check',
          HabitCheck.idFor('h1', dateKeyOf(DateTime.now())),
        ),
        isNotNull,
      );
      await tester.pumpWidget(const SizedBox());
      await tester.pumpAndSettle();
    });

    testWidgets('a weekly rest keeps the completed weeks untouched and '
        'rests only the missed week', (tester) async {
      final store = NexModuleStore(harness.services, 'habits');
      final now = DateTime.now();
      final week = HabitMath.weekStartOf(
        DateTime(now.year, now.month, now.day),
      );
      DateTime at(int days) => DateTime(week.year, week.month, week.day + days);
      String key(int days) => dateKeyOf(at(days));
      await store.put('habit', 'weekly', {
        'name': 'Swim',
        'schedule': 'weekly',
        'target': 2,
        'archived': false,
        'createdAt': at(-21).toIso8601String(),
      });
      final daysByKey = {
        for (final day in [
          at(-14),
          at(-12),
          at(0),
          DateTime(now.year, now.month, now.day),
        ])
          dateKeyOf(day): day,
      };
      final expectedDates = daysByKey.keys.toSet();
      Future<Set<String>> checkDates() async => {
        for (final check in await store.list('check'))
          check.body['date'] as String,
      };
      for (final entry in daysByKey.entries) {
        final dayKey = entry.key;
        await store.put('check', HabitCheck.idFor('weekly', dayKey), {
          'habit': 'weekly',
          'date': dayKey,
          'at': entry.value.toIso8601String(),
        });
      }
      // The old week is complete. The week between it and this week was
      // missed. On Saturday, this week has only one distinct recorded date.
      await store.put('settings', 'visit', {'v': 1, 'lastSeen': key(-14)});
      await pumpHabits(tester, harness);
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('habits-return-card')), findsOneWidget);

      await tapHabitControl(
        tester,
        find.byKey(const ValueKey('habits-return-rest')),
      );
      await settle(tester);
      expect((await store.get('habit', 'weekly'))?['pauses'], [
        {'from': key(-7), 'to': key(-1)},
      ]);
      expect(await checkDates(), expectedDates);

      await tester.tap(find.text('Undo'));
      await settle(tester);
      expect((await store.get('habit', 'weekly'))?['pauses'], isNull);
      expect(await checkDates(), expectedDates);
      await tester.pumpWidget(const SizedBox());
      await tester.pumpAndSettle();
    });

    testWidgets('a stale card re-checks the latest checks before resting', (
      tester,
    ) async {
      final store = NexModuleStore(harness.services, 'habits');
      await seedAway(store);
      await pumpHabits(tester, harness);
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('habits-return-card')), findsOneWidget);

      // Yesterday is kept after the card has already been put on screen.
      final yesterday = DateTime.now().subtract(const Duration(days: 1));
      final yesterdayKey = dateKeyOf(yesterday);
      await store.put('check', HabitCheck.idFor('h1', yesterdayKey), {
        'habit': 'h1',
        'date': yesterdayKey,
        'at': yesterday.toIso8601String(),
      });
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('habits-return-card')), findsOneWidget);

      await tapHabitControl(
        tester,
        find.byKey(const ValueKey('habits-return-rest')),
      );
      await settle(tester);
      expect((await store.get('habit', 'h1'))?['pauses'], [
        {'from': keyDaysAgo(4), 'to': keyDaysAgo(2)},
      ]);
      await tester.pumpWidget(const SizedBox());
      await tester.pumpAndSettle();
    });

    testWidgets('one habit with no misses does not trigger the card', (
      tester,
    ) async {
      final store = await pumpHabits(tester, harness);
      await createHabit(tester, store, name: 'Stretch');
      final id = (await store.list('habit')).single.id;
      final today = dateKeyOf(DateTime.now());
      await store.put('check', HabitCheck.idFor(id, today), {
        'habit': id,
        'date': today,
        'at': DateTime.now().toIso8601String(),
      });
      await store.put('settings', 'visit', {'v': 1, 'lastSeen': keyDaysAgo(1)});
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('habits-return-card')), findsNothing);
      await tester.pumpWidget(const SizedBox());
      await tester.pumpAndSettle();
    });
  });

  group('the return window, in pure logic', () {
    Habit habit({
      String id = 'h1',
      DateTime? created,
      int target = 1,
      int goal = 1,
      Set<int> days = const {},
      String plan = 'daily',
    }) => Habit.fromBody(id, {
      'name': id,
      'schedule': plan,
      'target': target,
      'goal': goal,
      'days': days.toList(),
      'archived': false,
      'createdAt': (created ?? DateTime(2026, 10, 1)).toIso8601String(),
    });
    final today = DateTime(2026, 10, 12);

    test('needs at least three days away', () {
      expect(
        habitReturnAfter(
          habits: [habit()],
          checks: const [],
          lastSeen: '2026-10-10',
          today: today,
        ),
        isNull,
      );
      final back = habitReturnAfter(
        habits: [habit()],
        checks: const [],
        lastSeen: '2026-10-09',
        today: today,
      );
      expect(back, isNotNull);
      expect(back!.awayDays, 3);
      expect(back.fromKey, '2026-10-10');
      expect(back.toKey, '2026-10-11');
      expect(back.habitIds, ['h1']);
    });

    test('kept, partial, resting and not-due days are not misses', () {
      HabitCheck check(String day, {int? amount}) => HabitCheck(
        id: 'h1:$day',
        habitId: 'h1',
        dateKey: day,
        at: today,
        amount: amount,
      );
      expect(
        habitReturnAfter(
          habits: [habit()],
          checks: [check('2026-10-10'), check('2026-10-11')],
          lastSeen: '2026-10-09',
          today: today,
        ),
        isNull,
      );
      expect(
        habitReturnAfter(
          habits: [
            habit().pauseUntil(DateTime(2026, 10, 10), DateTime(2026, 10, 11)),
          ],
          checks: const [],
          lastSeen: '2026-10-09',
          today: today,
        ),
        isNull,
      );
      // Only Monday is due; 10 and 11 October 2026 are Saturday and Sunday.
      expect(
        habitReturnAfter(
          habits: [
            habit(plan: 'days', days: {DateTime.monday}),
          ],
          checks: const [],
          lastSeen: '2026-10-09',
          today: today,
        ),
        isNull,
      );
      // A weekly target already met that week has nothing to make up.
      expect(
        habitReturnAfter(
          habits: [habit(plan: 'weekly', target: 1)],
          checks: [check('2026-10-10')],
          lastSeen: '2026-10-09',
          today: today,
        ),
        isNull,
      );
    });

    test('a window with a completed week and a missed week rests only '
        'the missed week', () {
      final h = habit(
        plan: 'weekly',
        target: 2,
        created: DateTime(2026, 10, 1),
      );
      HabitCheck check(String day) => HabitCheck(
        id: 'h1:$day',
        habitId: 'h1',
        dateKey: day,
        at: DateTime(2026, 10, 24),
        amount: 1,
      );
      final back = habitReturnAfter(
        habits: [h],
        checks: [check('2026-10-10'), check('2026-10-12')],
        lastSeen: '2026-10-10',
        today: DateTime(2026, 10, 24),
      );
      expect(back, isNotNull);
      expect(back!.awayDays, 14);
      expect(back.missedDays['h1'], [
        '2026-10-17',
        '2026-10-18',
        '2026-10-19',
        '2026-10-20',
        '2026-10-21',
        '2026-10-22',
        '2026-10-23',
      ]);
      final rested = habitPauseMissedDays(h, back.missedDays['h1']!);
      expect(rested.pauses.map((p) => p.toJson()).toList(), [
        {'from': '2026-10-17', 'to': '2026-10-23'},
      ]);
      expect(h.pauses, isEmpty);
    });

    test('a weekly target has no misses until the week is over', () {
      final h = habit(
        plan: 'weekly',
        target: 2,
        created: DateTime(2026, 10, 1),
      );
      // Wednesday 14 October: the window is Sunday-Tuesday of this week.
      expect(
        habitReturnAfter(
          habits: [h],
          checks: const [],
          lastSeen: '2026-10-10',
          today: DateTime(2026, 10, 14),
        ),
        isNull,
      );
      // Wednesday 21 October: the week before is over and missed; the
      // current week still has time.
      final back = habitReturnAfter(
        habits: [h],
        checks: const [],
        lastSeen: '2026-10-09',
        today: DateTime(2026, 10, 21),
      );
      expect(back!.missedDays['h1'], [
        '2026-10-10',
        '2026-10-11',
        '2026-10-12',
        '2026-10-13',
        '2026-10-14',
        '2026-10-15',
        '2026-10-16',
      ]);
    });

    test(
      'rest re-checks the window against the latest checks and plan',
      () async {
        final store = _ReminderStore();
        final l10n = AppLocalizationsEn();
        final planDays = <String, Object?>{
          'name': 'Stretch',
          'schedule': 'daily',
          'target': 1,
          'archived': false,
          'createdAt': '2026-10-01T08:00:00',
        };
        await store.put('habit', 'h1', planDays);
        final info = habitReturnAfter(
          habits: [Habit.fromBody('h1', planDays)],
          checks: const [],
          lastSeen: '2026-10-22',
          today: DateTime(2026, 10, 29),
        )!;
        // A kept day and a narrowed plan arrive after the card was built.
        await store.put('check', HabitCheck.idFor('h1', '2026-10-28'), {
          'habit': 'h1',
          'date': '2026-10-28',
          'at': '2026-10-28T09:00:00',
        });
        await store.put('habit', 'h1', {
          ...planDays,
          'schedule': 'days',
          'days': [DateTime.monday],
        });
        await habitRestMissedDays(
          store,
          l10n,
          info,
          now: DateTime(2026, 10, 29, 10),
        );
        expect((await store.get('habit', 'h1'))?['pauses'], [
          {'from': '2026-10-26', 'to': '2026-10-26'},
        ]);
      },
    );

    test('partial logs and earlier rest days stay untouched', () {
      final h = habit(goal: 3)
          .pauseUntil(DateTime(2026, 10, 10), DateTime(2026, 10, 10));
      HabitCheck check(String day, int amount) => HabitCheck(
        id: 'h1:$day',
        habitId: 'h1',
        dateKey: day,
        at: DateTime(2026, 10, 14),
        amount: amount,
      );
      final back = habitReturnAfter(
        habits: [h],
        checks: [check('2026-10-11', 1), check('2026-10-12', 3)],
        lastSeen: '2026-10-09',
        today: DateTime(2026, 10, 14),
      );
      expect(back!.missedDays['h1'], ['2026-10-13']);
      final rested = habitPauseMissedDays(h, back.missedDays['h1']!);
      expect(rested.pauses.map((p) => p.toJson()).toList(), [
        {'from': '2026-10-10', 'to': '2026-10-10'},
        {'from': '2026-10-13', 'to': '2026-10-13'},
      ]);
    });

    test(
      'Undo rest preserves later edits and neighboring rest periods',
      () async {
        final store = _ReminderStore();
        final now = DateTime(2026, 10, 29, 10);
        final l10n = AppLocalizationsEn();
        final body = <String, Object?>{
          'name': 'Stretch',
          'schedule': 'daily',
          'createdAt': '2026-10-01T08:00:00',
          'pauses': [
            {'from': '2026-10-22', 'to': '2026-10-22'},
          ],
        };
        await store.put('habit', 'h1', body);
        await store.put('habit', 'h2', body);
        final info = habitReturnAfter(
          habits: [Habit.fromBody('h1', body), Habit.fromBody('h2', body)],
          checks: const [],
          lastSeen: '2026-10-22',
          today: now,
        )!;
        final receipt = await habitRestMissedDays(store, l10n, info, now: now);
        final rested = (await store.get('habit', 'h1'))!;
        expect(rested['pauses'], [
          {'from': '2026-10-22', 'to': '2026-10-28'},
        ]);
        final edited = <String, Object?>{
          ...rested,
          'pinned': true,
          'name': 'Morning stretch',
          'futureField': {'label': 'keep me'},
          'pauses': [
            {'from': '2026-10-22', 'to': '2026-10-30'},
          ],
        };
        await store.put('habit', 'h1', edited);
        await store.delete('habit', 'h2');
        await habitUndoReturnRest(store, l10n, receipt, now: now);
        expect(await store.get('habit', 'h1'), {
          ...edited,
          'pauses': [
            {'from': '2026-10-22', 'to': '2026-10-22'},
            {'from': '2026-10-29', 'to': '2026-10-30'},
          ],
        });
        expect(await store.get('habit', 'h2'), isNull);
      },
    );

    test('rest and Undo restore both habit data and reminder state', () async {
      final store = _ReminderStore();
      final now = DateTime(2026, 10, 29, 10);
      final l10n = AppLocalizationsEn();
      final body = <String, Object?>{
        'name': 'Stretch',
        'schedule': 'daily',
        'target': 1,
        'archived': false,
        'createdAt': '2026-10-01T08:00:00',
      };
      await store.put('habit', 'h1', body);
      await store.put('remind', 'h1', {
        'v': 2,
        'on': true,
        'minutes': 20 * 60,
        'times': [20 * 60],
      });
      final original = Habit.fromBody('h1', body);
      await habitArmReminder(store, l10n, original, now: now);
      final reminderBefore = await store.get('__reminder', 'habit:h1');
      expect(reminderBefore, isNotNull);
      final info = habitReturnAfter(
        habits: [original],
        checks: const [],
        lastSeen: '2026-10-22',
        today: now,
      )!;

      final previous = await habitRestMissedDays(store, l10n, info, now: now);
      expect((await store.get('habit', 'h1'))?['pauses'], [
        {'from': '2026-10-23', 'to': '2026-10-28'},
      ]);
      expect(await store.get('__reminder', 'habit:h1'), reminderBefore);

      await habitUndoReturnRest(store, l10n, previous, now: now);
      expect(await store.get('habit', 'h1'), body);
      expect(await store.get('__reminder', 'habit:h1'), reminderBefore);
      expect(
        store.reminderCalls,
        hasLength(3),
        reason: 'rest and Undo each re-arm the reminder',
      );
    });
  });

  group('small screen and both languages', () {
    for (final locale in [const Locale('fa'), const Locale('en')]) {
      for (final dark in [false, true]) {
        testWidgets('welcome back card at 320x640, 2x text, '
            '${locale.languageCode} ${dark ? 'dark' : 'light'}', (
          tester,
        ) async {
          tester.view.physicalSize = const Size(320, 640);
          tester.view.devicePixelRatio = 1;
          addTearDown(tester.view.resetPhysicalSize);
          addTearDown(tester.view.resetDevicePixelRatio);
          final store = NexModuleStore(harness.services, 'habits');
          await seedAway(store);
          await tester.pumpWidget(
            MaterialApp(
              locale: locale,
              localizationsDelegates: AppLocalizations.localizationsDelegates,
              supportedLocales: AppLocalizations.supportedLocales,
              theme: ThemeData(
                brightness: dark ? Brightness.dark : Brightness.light,
              ),
              builder: (context, child) => MediaQuery(
                data: MediaQuery.of(context).copyWith(
                  textScaler: const TextScaler.linear(2),
                  disableAnimations: true,
                ),
                child: child!,
              ),
              home: HabitsScreen(store: store),
            ),
          );
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
          final rest = find.byKey(const ValueKey('habits-return-rest'));
          await tester.scrollUntilVisible(
            rest,
            150,
            scrollable: find.byType(Scrollable).first,
          );
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
          await tester.tap(rest);
          await settle(tester);
          expect(tester.takeException(), isNull);
          expect((await store.get('habit', 'h1'))?['pauses'], isNotEmpty);
          await tester.pumpWidget(const SizedBox());
          await tester.pumpAndSettle();
        });
      }
    }
  });
}
