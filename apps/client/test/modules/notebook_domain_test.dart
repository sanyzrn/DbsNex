import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nex_client/l10n/app_localizations.dart';
import 'package:nex_client/modules/module_api.dart';
import 'package:nex_client/modules/home_care/module.dart';
import 'package:nex_client/modules/orders_projects/module.dart';
import 'package:nex_client/modules/personal_journals/module.dart';

import '../support/nex_harness.dart';
import '../support/notebook_test_flows.dart'
    show enterNotebook, scrollNotebook, settleNotebook;

/// A store that records what the reminder layer asked it to arm, over the
/// real database: the widget tree writes its pages, and the alarms it tried
/// to schedule are read from the calls instead of the notification plugin,
/// which only a phone answers.
class AlarmStore extends NexModuleStore {
  AlarmStore(NexTestHarness h, String module) : super(h.services, module);
  final armed = <String, DateTime?>{};

  @override
  Future<bool> setReminder(
    String key, {
    required String sourceKind,
    required String sourceId,
    required DateTime at,
    required String title,
    required String body,
  }) async {
    armed[key] = at;
    return true;
  }
}

/// The shapes a family reads its records through: a book through its pages,
/// a session through its course, a plant through its cycle, a journal through
/// its mood and its tags — and the one-tap actions that move them along.
void main() {
  group('pure readings', () {
    test('reading progress needs both numbers', () {
      expect(notebookReadingProgress({'currentPage': 120, 'pages': 340})!.rate,
          closeTo(120 / 340, 0.001));
      expect(notebookReadingProgress({'currentPage': 120}), isNull);
      expect(notebookReadingProgress({'pages': 340}), isNull);
      expect(notebookReadingProgress({'currentPage': 500, 'pages': 340})!.rate,
          1.0);
      expect(notebookReadingProgress({'currentPage': 'x', 'pages': 340}),
          isNull);
    });

    test('a session stands in its course only when the course has a length',
        () {
      expect(notebookCourseProgress({'courseSessions': 12}, 3)!.rate,
          closeTo(0.25, 0.001));
      expect(notebookCourseProgress({'courseSessions': 0}, 3), isNull);
      expect(notebookCourseProgress({}, 3), isNull);
      expect(notebookCourseProgress({'courseSessions': 12}, null), isNull);
    });

    test('a completed cycle lands on the day its interval says', () {
      expect(
        notebookAdvanceDate(DateTime(2026, 1, 10), 7, 'day'),
        DateTime(2026, 1, 17),
      );
      expect(
        notebookAdvanceDate(DateTime(2026, 1, 10), 2, 'week'),
        DateTime(2026, 1, 24),
      );
      // A month is a month, not thirty days.
      expect(
        notebookAdvanceDate(DateTime(2026, 1, 31), 1, 'month'),
        DateTime(2026, 3, 3),
      );
      expect(
        notebookAdvanceDate(DateTime(2026, 12, 10), 1, 'year'),
        DateTime(2027, 12, 10),
      );
    });

    test('the recurrence is read from the fields the template keeps', () {
      final plants = const HomeCareModule().templates.firstWhere(
            (template) => template.key == 'plants',
          );
      final cooking = const HomeCareModule().templates.firstWhere(
            (template) => template.key == 'cooking',
          );
      expect(notebookRecurrence(plants), isNotNull);
      expect(notebookRecurrence(cooking), isNull);
      expect(notebookRecurrence(plants)!.nextKey, 'nextDate');
    });

    test('a mood is one of the five, a tag line is its comma-separated words',
        () {
      expect(notebookMoodOf({'mood': 'good'}), 'good');
      expect(notebookMoodOf({'mood': 'excited'}), isNull);
      expect(notebookMoodOf({}), isNull);
      expect(notebookTagsOf({'tags': ' family, work ,خانواده '}),
          ['family', 'work', 'خانواده']);
      expect(notebookTagsOf({}), isEmpty);
    });
  });

  group('the recurring care cycle, completed from its own row', () {
    late NexTestHarness harness;
    setUp(() async {
      harness = await NexTestHarness.create(name: 'nb_cycle_flow_');
      await harness.preferences.setModuleOn('home_care', true);
    });
    tearDown(() => harness.dispose());

    testWidgets('one tick logs the day, schedules the next, re-arms the alarm',
        (tester) async {
      const module = HomeCareModule();
      final store = AlarmStore(harness, 'home_care');
      final today = DateTime.now();
      final next = notebookDateText(today.add(const Duration(days: 7)));
      await store.put('page', 'fern', {
        'template': 'plants',
        'plant': 'Fern',
        'location': 'Living room',
        'everyCount': 7,
        'everyUnit': 'day',
        'nextDate': notebookDateText(
          today.subtract(const Duration(days: 2)),
        ),
        'nextAction': 'Water deeply',
        'reminder': {'lead': 'at'},
      });
      await tester.pumpWidget(
        MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: module.screen(store),
        ),
      );
      await settleNotebook(tester);
      await tester.tap(find.byKey(const ValueKey('notebook-template-plants')));
      await settleNotebook(tester);

      final cycle = find.byKey(const ValueKey('notebook-cycle-fern'));
      await tester.ensureVisible(cycle);
      await tester.tap(cycle);
      await settleNotebook(tester);

      final saved = await store.get('page', 'fern');
      expect(saved!['nextDate'], next);
      final history = notebookRows(saved['history']);
      expect(history, hasLength(1));
      expect(history.single['date'], notebookDateText(today));
      expect(history.single['observation'], 'Water deeply');
      // The reminder it carried was armed again for the new day, at the hour
      // a day without a time of its own is given.
      expect(
        store.armed['nb:page:fern'],
        DateTime(today.year, today.month, today.day + 7, 9),
      );
    });

    testWidgets('a plant with no interval says so instead of guessing',
        (tester) async {
      const module = HomeCareModule();
      final store = NexModuleStore(harness.services, module.id);
      await store.put('page', 'cactus', {
        'template': 'plants',
        'plant': 'Cactus',
        'nextDate': '2026-12-01',
      });
      await tester.pumpWidget(
        MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: module.screen(store),
        ),
      );
      await settleNotebook(tester);
      await tester.tap(find.byKey(const ValueKey('notebook-template-plants')));
      await settleNotebook(tester);
      final cycle = find.byKey(const ValueKey('notebook-cycle-cactus'));
      await tester.ensureVisible(cycle);
      await tester.tap(cycle);
      await settleNotebook(tester);
      expect(find.text('Add a repeat interval to schedule the next one.'),
          findsOneWidget);
      expect((await store.get('page', 'cactus'))!['nextDate'], '2026-12-01');
    });
  });

  group('a journal, read back', () {
    late NexTestHarness harness;
    setUp(() async {
      harness = await NexTestHarness.create(name: 'nb_journal_flow_');
      await harness.preferences.setModuleOn('personal_journals', true);
    });
    tearDown(() => harness.dispose());

    testWidgets('tags filter the list and the calendar reads the mood',
        (tester) async {
      const module = PersonalJournalsModule();
      final store = NexModuleStore(harness.services, module.id);
      final today = DateTime.now();
      await store.put('page', 'one', {
        'template': 'gratitude',
        'date': notebookDateText(today),
        'first': 'A quiet morning',
        'mood': 'good',
        'tags': 'family, home',
      });
      await store.put('page', 'two', {
        'template': 'gratitude',
        'date': notebookDateText(today),
        'first': 'A long walk',
        'mood': 'good',
        'tags': 'work',
      });
      await tester.pumpWidget(
        MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: module.screen(store),
        ),
      );
      await settleNotebook(tester);
      await tester.tap(find.byKey(const ValueKey('notebook-template-gratitude')));
      await settleNotebook(tester);

      // The mood is a mark on the row itself.
      expect(find.byKey(const ValueKey('notebook-mood-one')), findsOneWidget);
      expect(find.byKey(const ValueKey('notebook-mood-two')), findsOneWidget);

      // A tag is one tap away.
      expect(find.byKey(const ValueKey('notebook-tag-filter')), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('notebook-tag-family')));
      await settleNotebook(tester);
      expect(find.text('A quiet morning'), findsOneWidget);
      expect(find.text('A long walk'), findsNothing);

      // The calendar reads the month back: entries, moods, tags.
      await tester.tap(find.byKey(const ValueKey('notebook-tag-all')));
      await settleNotebook(tester);
      await tester.tap(find.text('Calendar'));
      await settleNotebook(tester);
      expect(
        find.byKey(const ValueKey('notebook-journal-review')),
        findsOneWidget,
      );
      expect(find.textContaining('2 entries'), findsOneWidget);
      expect(find.text('Mostly Good'), findsAny);
      // Today's day carries both entries under the grid.
      expect(find.text('A quiet morning'), findsOneWidget);
      expect(find.text('A long walk'), findsOneWidget);
    });
  });

  group('an order, worked on', () {
    late NexTestHarness harness;
    setUp(() async {
      harness = await NexTestHarness.create(name: 'nb_orders_flow_');
      await harness.preferences.setModuleOn('orders_projects', true);
    });
    tearDown(() => harness.dispose());

    testWidgets('recording a payment writes today onto the new row',
        (tester) async {
      const module = OrdersProjectsModule();
      final store = NexModuleStore(harness.services, module.id);
      await store.put('page', 'order', {
        'template': 'order_intake',
        'number': '1042',
        'date': '2026-12-06',
        'totalRial': 10000000,
        'depositRial': 4000000,
        'status': 'working',
      });
      await tester.pumpWidget(
        MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: module.screen(store),
        ),
      );
      await settleNotebook(tester);
      await tester.tap(find.byKey(const ValueKey('notebook-template-order_intake')));
      await settleNotebook(tester);
      await tester.tap(find.byKey(const ValueKey('notebook-page-order')));
      await settleNotebook(tester);

      final add = find.byKey(const ValueKey('notebook-add-payment'));
      await tester.ensureVisible(add);
      await tester.tap(add);
      await settleNotebook(tester);

      // Today's date, already written; the amount is the one thing left.
      final payments = find.byKey(const ValueKey('notebook-field-payments'));
      expect(payments, findsOneWidget);
      await enterNotebook(
        tester,
        'payments.0.amountRial',
        '۲٬۰۰۰٬۰۰۰',
      );
      final save = find.byKey(const ValueKey('notebook-save'));
      await scrollNotebook(tester, save);
      await tester.tap(save);
      await settleNotebook(tester);

      final saved = await store.get('page', 'order');
      final rows = notebookRows(saved!['payments']);
      expect(rows, hasLength(1));
      expect(rows.single['amountRial'], 2000000);
      expect(
        '${rows.single['date']}'.substring(0, 10),
        DateTime.now().toIso8601String().substring(0, 10),
      );
    });

    testWidgets('the eye hides the amounts, on the list and the card',
        (tester) async {
      const module = OrdersProjectsModule();
      final store = NexModuleStore(harness.services, module.id);
      await store.put('page', 'order', {
        'template': 'order_intake',
        'number': '1042',
        'date': '2026-12-06',
        'totalRial': 10000000,
        'depositRial': 4000000,
        'status': 'working',
      });
      await tester.pumpWidget(
        MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: module.screen(store),
        ),
      );
      await settleNotebook(tester);
      await tester.tap(find.byKey(const ValueKey('notebook-template-order_intake')));
      await settleNotebook(tester);
      final en = lookupAppLocalizations(const Locale('en'));
      String toman(BigInt rial) => nexTomanText(rial, en);
      final balance = find.text('Balance ${toman(BigInt.from(6000000))}');
      expect(balance, findsOneWidget);

      await tester.tap(find.byKey(const ValueKey('notebook-privacy')));
      await settleNotebook(tester);
      expect(find.text('Balance ••••'), findsOneWidget);
      expect(find.text('Balance ${toman(BigInt.from(6000000))}'), findsNothing);

      // The record's own card follows the same choice, not a second one.
      await tester.tap(find.byKey(const ValueKey('notebook-page-order')));
      await settleNotebook(tester);
      expect(find.byKey(const ValueKey('notebook-order-settlement')), findsOneWidget);
      expect(find.textContaining('••••'), findsWidgets);
    });
  });
}
