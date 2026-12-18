import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nex_client/modules/module_api.dart';
import 'package:nex_client/modules/habits/habit_math.dart';
import 'package:nex_client/modules/habits/habit_model.dart';
import 'package:nex_client/modules/habits/habits_screen.dart';

import '../../support/nex_harness.dart';
import 'habits_test_tools.dart';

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
      Set<int> days = const {},
      String plan = 'daily',
    }) => Habit.fromBody(id, {
      'name': id,
      'schedule': plan,
      'target': target,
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
