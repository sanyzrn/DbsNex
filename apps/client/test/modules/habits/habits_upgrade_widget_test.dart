import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nex_client/modules/module_api.dart';
import 'package:nex_client/modules/habits/habit_detail_screen.dart';
import 'package:nex_client/modules/habits/habit_model.dart';
import 'package:nex_client/modules/habits/habit_notes.dart';

import '../../support/nex_harness.dart';
import '../../support/text_input.dart';
import 'habits_test_tools.dart';

void main() {
  late NexTestHarness harness;
  setUp(
    () async =>
        harness = await NexTestHarness.create(name: 'nex_habits_upgrade_'),
  );
  tearDown(() => harness.dispose());

  testWidgets('a match outside today appears without changing the saved fold', (
    tester,
  ) async {
    final store = await pumpHabits(tester, harness);
    final now = DateTime.now();
    await store.put('habit', 'daily', {
      'name': 'Morning tea',
      'schedule': 'daily',
      'createdAt': now.toIso8601String(),
    });
    await store.put('habit', 'later', {
      'name': 'Weekly hike',
      'schedule': 'days',
      'days': [now.weekday % 7 + 1],
      'createdAt': now.toIso8601String(),
    });
    await settle(tester);
    final search = find.byKey(const ValueKey('habits-search'));
    expect(find.byKey(const ValueKey('habits-resting-toggle')), findsOneWidget);
    expect(find.text('Weekly hike'), findsNothing);
    await tester.enterText(search, 'hike');
    await tester.pumpAndSettle();
    expect(find.text('Weekly hike'), findsOneWidget);
    await tester.enterText(search, '');
    await tester.pumpAndSettle();
    expect(find.text('Weekly hike'), findsNothing);
  });

  testWidgets('tabs, search, tag filters, sort and Manage pin work', (
    tester,
  ) async {
    final store = await pumpHabits(tester, harness);
    final now = DateTime.now().toIso8601String();
    await store.put('habit', 'h1', {
      'name': 'Drink water',
      'schedule': 'daily',
      'target': 1,
      'archived': false,
      'createdAt': '2026-10-01T00:00:00.000',
      'tags': ['health'],
    });
    await store.put('habit', 'h2', {
      'name': 'Morning walk',
      'schedule': 'daily',
      'target': 1,
      'archived': false,
      'createdAt': '2026-10-02T00:00:00.000',
      'tags': ['fitness'],
      'pinned': true,
    });
    await store.put('habit', 'h3', {
      'name': 'Read a book',
      'schedule': 'daily',
      'target': 1,
      'archived': false,
      'createdAt': now,
      'tags': ['health', 'evening'],
    });
    await tester.pumpAndSettle();

    expect(find.byKey(const ValueKey('habits-tab-today')), findsOneWidget);
    expect(find.byKey(const ValueKey('habits-tab-insights')), findsOneWidget);
    expect(find.byKey(const ValueKey('habits-tab-manage')), findsOneWidget);
    expect(find.text('Insights'), findsOneWidget);
    expect(find.text('Manage'), findsOneWidget);

    await tester.enterText(find.byKey(const ValueKey('habits-search')), 'walk');
    await tester.pumpAndSettle();
    expect(find.text('Morning walk'), findsOneWidget);
    expect(find.text('Drink water'), findsNothing);
    expect(find.text('Read a book'), findsNothing);
    await tester.enterText(find.byKey(const ValueKey('habits-search')), '');
    await tester.pumpAndSettle();

    await tapHabitControl(
      tester,
      find.byKey(const ValueKey('habits-filter-tag-health')),
    );
    await tester.pumpAndSettle();
    expect(find.text('Drink water'), findsOneWidget);
    expect(find.text('Read a book'), findsOneWidget);
    expect(find.text('Morning walk'), findsNothing);
    await tapHabitControl(
      tester,
      find.byKey(const ValueKey('habits-clear-filters')),
    );
    await tester.pumpAndSettle();
    expect(find.text('Morning walk'), findsOneWidget);

    await tapHabitControl(tester, find.byKey(const ValueKey('habits-sort')));
    await tester.pumpAndSettle();
    await tapHabitControl(
      tester,
      find.byKey(const ValueKey('habit-sort-name')),
    );
    await settle(tester);
    expect((await store.get('settings', 'ui'))?['sort'], 'name');

    await tapHabitControl(
      tester,
      find.byKey(const ValueKey('habits-tab-manage')),
    );
    await tester.pumpAndSettle();
    expect(find.text('All habits'), findsOneWidget);
    await tapHabitControl(tester, find.byKey(const ValueKey('habit-pin-h1')));
    await settle(tester);
    expect((await store.get('habit', 'h1'))?['pinned'], true);

    await tapHabitControl(
      tester,
      find.byKey(const ValueKey('habits-tab-insights')),
    );
    await tester.pumpAndSettle();
    expect(find.text('Your rhythm'), findsOneWidget);
  });

  testWidgets('the editor saves tags and pin; arrange saves a manual order', (
    tester,
  ) async {
    final store = await pumpHabits(tester, harness);
    final id = await createHabit(tester, store, name: 'Stretch');
    await store.put('habit', 'h2', {
      'name': 'Read',
      'schedule': 'daily',
      'target': 1,
      'archived': false,
      'createdAt': '2020-01-01T00:00:00.000',
    });
    await tester.pumpAndSettle();

    await tester.tap(find.text('Stretch'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('habit-edit')));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const ValueKey('habit-field-tag')),
      'health',
    );
    await tapHabitControl(tester, find.byKey(const ValueKey('habit-tag-add')));
    await tester.pumpAndSettle();
    expect(find.text('health'), findsOneWidget);
    await tapHabitControl(
      tester,
      find.byKey(const ValueKey('habit-field-pinned')),
    );
    await tapHabitControl(tester, find.byKey(const ValueKey('habit-save')));
    await settle(tester);
    final body = await store.get('habit', id);
    expect(body?['tags'], ['health']);
    expect(body?['pinned'], true);

    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(
      find.descendant(
        of: find.byKey(ValueKey('habit-tile-$id')),
        matching: find.text('health'),
      ),
      findsOneWidget,
    );

    await tapHabitControl(
      tester,
      find.byKey(const ValueKey('habits-tab-manage')),
    );
    await tester.pumpAndSettle();
    await tapHabitControl(tester, find.byKey(const ValueKey('habits-arrange')));
    await tester.pumpAndSettle();
    await tapHabitControl(
      tester,
      find.byKey(const ValueKey('habit-move-up-h2')),
    );
    await tester.pumpAndSettle();
    await tapHabitControl(
      tester,
      find.byKey(const ValueKey('habit-arrange-save')),
    );
    await settle(tester);
    final prefs = await store.get('settings', 'ui');
    expect(prefs?['sort'], 'manual');
    expect(prefs?['order'], ['h2', id]);
  });

  testWidgets('a day note saves, shows on the page and deletes with Undo', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(800, 3200);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final store = await pumpHabits(tester, harness);
    final id = await createHabit(tester, store);
    await tester.tap(find.text('Morning stretch'));
    await tester.pumpAndSettle();
    expect(find.text('Today’s note'), findsOneWidget);

    await tapHabitControl(
      tester,
      find.byKey(const ValueKey('habit-note-today')),
    );
    await tester.pumpAndSettle();
    await enterNexText(
      tester,
      find.byKey(const ValueKey('habit-note-field')),
      'Felt calm',
    );
    await tapHabitControl(
      tester,
      find.byKey(const ValueKey('habit-note-save')),
    );
    await settle(tester);
    final today = dateKeyOf(DateTime.now());
    final noteId = HabitDayNote.idFor(id, today);
    expect((await store.get('dayNote', noteId))?['note'], 'Felt calm');
    expect(find.byKey(const ValueKey('habit-note-today')), findsOneWidget);
    expect(find.text('Felt calm'), findsWidgets);

    await tapHabitControl(
      tester,
      find.byKey(const ValueKey('habit-note-today')),
    );
    await tester.pumpAndSettle();
    expect(find.text('Delete note'), findsOneWidget);
    await tapHabitControl(
      tester,
      find.byKey(const ValueKey('habit-note-delete')),
    );
    await settle(tester);
    expect(await store.get('dayNote', noteId), isNull);
    expect(find.text('Note deleted'), findsOneWidget);
    await tester.tap(find.text('Undo'));
    await settle(tester);
    expect((await store.get('dayNote', noteId))?['note'], 'Felt calm');
    await tester.pumpWidget(const SizedBox());
    await tester.pumpAndSettle();
  });

  testWidgets(
    'first check-in unlocks badges and finishing the day celebrates',
    (tester) async {
      final store = await pumpHabits(tester, harness);
      final id = await createHabit(tester, store);
      await tester.tap(find.byKey(ValueKey('habit-today-$id')));
      await settle(tester);

      expect(find.text('A full day — well done!'), findsOneWidget);
      expect(find.text('New badge'), findsOneWidget);
      expect(find.text('You earned 2 new badges'), findsOneWidget);
      final badges = await store.list('badge');
      expect(badges.map((b) => b.id).toSet(), {'all:allToday', '$id:first'});

      await tapHabitControl(
        tester,
        find.byKey(const ValueKey('habits-celebrate-close')),
      );
      await tester.pumpAndSettle();
      expect(find.text('A full day — well done!'), findsNothing);
      expect(find.text('New badge'), findsOneWidget);
      await tapHabitControl(
        tester,
        find.byKey(const ValueKey('habit-new-badge-close')),
      );
      await tester.pumpAndSettle();
      expect(find.text('New badge'), findsNothing);
    },
  );

  testWidgets('a reminder with two times and a message clears every key', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(800, 3200);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final store = NexModuleStore(harness.services, 'habits');
    final now = DateTime.now().toIso8601String();
    await store.put('habit', 'h1', {
      'name': 'Stretch',
      'schedule': 'daily',
      'target': 1,
      'archived': false,
      'createdAt': now,
    });
    await store.put('remind', 'h1', {
      'v': 2,
      'on': true,
      'minutes': 480,
      'times': [480, 1200],
      'message': 'Stretch your back',
    });
    for (final key in ['habit:h1', 'habit:h1:1']) {
      await harness.db.modulePut('habits', '__reminder', key, {
        'sourceKind': 'habit',
        'sourceId': 'h1',
        'at': now,
        'title': 'Habit',
        'body': 'Stretch your back',
      });
    }
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('en'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: HabitDetailScreen(store: store, habitId: 'h1'),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Reminder'), findsOneWidget);
    expect(find.text('At 08:00, 20:00'), findsOneWidget);
    expect(find.text('08:00'), findsOneWidget);
    expect(find.text('20:00'), findsOneWidget);

    final field = find.descendant(
      of: find.byKey(const ValueKey('habit-reminder-message')),
      matching: find.byType(EditableText),
    );
    await tester.enterText(field, 'New words');
    await tapHabitControl(
      tester,
      find.byKey(const ValueKey('habit-reminder-message-save')),
    );
    await settle(tester);
    expect((await store.get('remind', 'h1'))?['message'], 'New words');

    await tapHabitControl(
      tester,
      find.byKey(const ValueKey('habit-reminder-switch')),
    );
    await settle(tester);
    expect(find.text('Off'), findsOneWidget);
    expect(await store.get('__reminder', 'habit:h1'), isNull);
    expect(await store.get('__reminder', 'habit:h1:1'), isNull);
  });

  testWidgets('insights copies the summary; export previews every format', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(800, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final clipboard = <String>[];
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async {
        if (call.method == 'Clipboard.setData') {
          final args = call.arguments as Map;
          clipboard.add('${args['text']}');
        }
        return null;
      },
    );
    addTearDown(
      () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        null,
      ),
    );
    final store = await pumpHabits(tester, harness);
    final now = DateTime.now();
    final day = dateKeyOf(now);
    await store.put('habit', 'h1', {
      'name': 'Drink water',
      'schedule': 'daily',
      'target': 1,
      'archived': false,
      'createdAt': now.toIso8601String(),
    });
    await store.put('check', HabitCheck.idFor('h1', day), {
      'habit': 'h1',
      'date': day,
      'at': now.toIso8601String(),
    });
    await store.put('dayNote', 'h1:$day', {
      'habit': 'h1',
      'date': day,
      'note': 'Clear and calm',
      'at': now.toIso8601String(),
    });
    await tester.pumpAndSettle();

    await tapHabitControl(
      tester,
      find.byKey(const ValueKey('habits-tab-insights')),
    );
    await tester.pumpAndSettle();
    expect(find.text('Your rhythm'), findsOneWidget);
    expect(find.text('Last 14 days'), findsOneWidget);
    expect(find.text('Badges'), findsOneWidget);
    expect(find.text('Most consistent'), findsOneWidget);

    await tapHabitControl(
      tester,
      find.byKey(const ValueKey('habit-copy-summary')),
    );
    await settle(tester);
    expect(clipboard, isNotEmpty);
    expect(clipboard.last, contains('My habits in Nex'));
    expect(clipboard.last, contains('Drink water'));
    expect(find.text('Summary copied'), findsOneWidget);
    await tester.pump(const Duration(seconds: 10));
    await tester.pumpAndSettle();

    await tapHabitControl(
      tester,
      find.byKey(const ValueKey('habits-tab-manage')),
    );
    await tester.pumpAndSettle();
    await tapHabitControl(tester, find.byKey(const ValueKey('habits-export')));
    await tester.pumpAndSettle();
    SelectableText preview() => tester.widget<SelectableText>(
      find.byKey(const ValueKey('habit-export-preview')),
    );
    expect(preview().data, contains('My habits in Nex'));
    await tapHabitControl(
      tester,
      find.byKey(const ValueKey('habit-export-csv')),
    );
    await tester.pumpAndSettle();
    expect(preview().data, contains('habit,habit_id,date'));
    expect(preview().data, contains('Drink water'));
    await tapHabitControl(
      tester,
      find.byKey(const ValueKey('habit-export-json')),
    );
    await tester.pumpAndSettle();
    expect(preview().data, contains('"module": "habits"'));
    expect(preview().data, contains('Clear and calm'));
    await tapHabitControl(
      tester,
      find.byKey(const ValueKey('habit-export-copy')),
    );
    await settle(tester);
    expect(clipboard.last, contains('"module": "habits"'));
    expect(find.text('Copied'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
    await tester.pumpAndSettle();
  });
}
