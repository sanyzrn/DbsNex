import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nex_client/modules/module_api.dart';
import 'package:nex_client/modules/beauty_services/module.dart';
import 'package:nex_client/modules/orders_projects/module.dart';
import 'package:nex_client/modules/my_library/module.dart';
import 'package:nex_client/modules/personal_journals/module.dart';

import '../support/nex_harness.dart';
import '../support/notebook_test_flows.dart' show settleNotebook;

/// The counts a list states first, and the ways it can be read: the strip
/// above the records, the calendar a dated notebook opens on, and the board
/// its own states or places group.
ModuleRecord page(
  String module,
  String id,
  Map<String, Object?> body,
) => ModuleRecord(
  module: module,
  kind: 'page',
  id: id,
  body: body,
  updatedAt: DateTime(2026, 12, 10),
);

void main() {
  final today = DateTime.now();
  String day(int offset) => notebookDateText(
        today.add(Duration(days: offset)),
      );

  group('the summary a strip states', () {
    final appointments = const SessionsTemplateHolder().appointments;

    test('an appointment notebook counts ahead and past their day', () {
      final summary = notebookSummaryOf(
        [
          page('s', 'a', {
            'template': 'appointments',
            'person': {'name': 'Sara'},
            'date': day(1),
            'status': 'booked',
          }),
          page('s', 'b', {
            'template': 'appointments',
            'person': {'name': 'Amin'},
            'date': day(-3),
            'status': 'booked',
          }),
          page('s', 'c', {
            'template': 'appointments',
            'person': {'name': 'Mali'},
            'date': day(-9),
            'status': 'completed',
          }),
        ],
        appointments,
      );
      expect(summary.open, 2);
      expect(summary.finished, 1);
      expect(summary.upcoming, 1);
      // The booked visit three days ago is not "due" — its own day is its
      // state; only its follow-up field would be, and it has none filled.
      expect(summary.overdue, 0);
      expect(summary.thisMonth, greaterThanOrEqualTo(2));
    });

    test('a due day past is overdue and one inside the week is due soon', () {
      final study = const SessionsTemplateHolder().study;
      final summary = notebookSummaryOf(
        [
          page('s', 'late', {
            'template': 'study',
            'subject': 'Math',
            'date': day(-5),
            'deadline': day(-1),
            'status': 'todo',
          }),
          page('s', 'soon', {
            'template': 'study',
            'subject': 'History',
            'date': day(-4),
            'exam': day(3),
            'status': 'todo',
          }),
        ],
        study,
      );
      expect(summary.overdue, 1);
      expect(summary.dueSoon, 1);
    });

    test('an order owing anything says how much, whole rials', () {
      final orders = const OrdersProjectsModule().templates.firstWhere(
            (template) => template.key == 'order_intake',
          );
      final summary = notebookSummaryOf(
        [
          page('o', 'one', {
            'template': 'order_intake',
            'number': '1042',
            'date': day(0),
            'totalRial': 10000000,
            'depositRial': 4000000,
            'status': 'working',
          }),
          page('o', 'two', {
            'template': 'order_intake',
            'number': '1043',
            'date': day(0),
            'totalRial': 2000000,
            'depositRial': 2000000,
            'status': 'ready',
          }),
        ],
        orders,
      );
      expect(summary.open, 2);
      expect(summary.owing, BigInt.from(6000000));
    });

    test('a shelf counts its reading and its waiting', () {
      final books = const MyLibraryModule().templates.single;
      final summary = notebookSummaryOf(
        [
          page('l', 'reading', {
            'template': 'books',
            'title': 'One',
            'state': 'reading',
          }),
          page('l', 'queued', {
            'template': 'books',
            'title': 'Two',
            'state': 'queued',
          }),
          page('l', 'wishlist', {
            'template': 'books',
            'title': 'Three',
            'state': 'wishlist',
          }),
          page('l', 'done', {
            'template': 'books',
            'title': 'Four',
            'state': 'finished',
          }),
        ],
        books,
      );
      expect(summary.reading, 1);
      expect(summary.toRead, 2);
      expect(summary.finished, 1);
      expect(summary.completionRate, closeTo(0.25, 0.001));
    });

    test('a journal keeps a streak that today or yesterday extends', () {
      final gratitude = const PersonalJournalsModule().templates.firstWhere(
            (template) => template.key == 'gratitude',
          );
      final summary = notebookSummaryOf(
        [
          page('j', 'today', {'template': 'gratitude', 'date': day(0)}),
          page('j', 'yesterday', {'template': 'gratitude', 'date': day(-1)}),
          page('j', 'before', {'template': 'gratitude', 'date': day(-2)}),
        ],
        gratitude,
      );
      expect(summary.streak, 3);
      expect(summary.thisMonth, 3);
    });
  });

  group('the ways a list can be read', () {
    late NexTestHarness harness;
    setUp(() async {
      harness = await NexTestHarness.create(name: 'nb_views_');
      await harness.preferences.setModuleOn('orders_projects', true);
    });
    tearDown(() => harness.dispose());

    testWidgets('an order list switches between list, calendar and board',
        (tester) async {
      const module = OrdersProjectsModule();
      final store = NexModuleStore(harness.services, module.id);
      await store.put('page', 'a', {
        'template': 'order_intake',
        'number': '1042',
        'date': DateTime.now().toIso8601String().substring(0, 10),
        'status': 'received',
      });
      await store.put('page', 'b', {
        'template': 'order_intake',
        'number': '1043',
        'date': DateTime.now().toIso8601String().substring(0, 10),
        'status': 'delivered',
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

      // The strip states what the family acts on.
      expect(find.byKey(const ValueKey('notebook-metrics')), findsOneWidget);
      expect(find.byKey(const ValueKey('notebook-metric-open')), findsOneWidget);

      // The board: one section per stage, the delivered one out of the way.
      await tester.tap(find.text('Board'));
      await settleNotebook(tester);
      expect(
        find.byKey(const ValueKey('notebook-board-received')),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey('notebook-board-delivered')),
        findsOneWidget,
      );
      expect(find.text('1042'), findsOneWidget);

      // The calendar: this month's grid, today carrying both orders.
      await tester.tap(find.text('Calendar'));
      await settleNotebook(tester);
      final today = DateTime.now();
      expect(
        find.byKey(
          ValueKey('notebook-calendar-${notebookDateText(DateTime(today.year, today.month, today.day))}'),
        ),
        findsOneWidget,
      );
      // Tapping a day with records lays them out under the grid, with the
      // rows the list shows — the same shape wherever they are found.
      await tester.tap(
        find.byKey(
          ValueKey('notebook-calendar-${notebookDateText(DateTime(today.year, today.month, today.day))}'),
        ),
      );
      await settleNotebook(tester);
      expect(find.text('1042'), findsOneWidget);
      expect(find.text('1043'), findsOneWidget);

      // Back to the list.
      await tester.tap(find.text('List'));
      await settleNotebook(tester);
      expect(find.text('1042'), findsOneWidget);
      expect(find.byKey(const ValueKey('notebook-board-received')), findsNothing);
    });

    testWidgets('a beauty list offers a calendar but no board', (tester) async {
      const module = BeautyServicesModule();
      await harness.preferences.setModuleOn('beauty_services', true);
      final store = NexModuleStore(harness.services, module.id);
      await store.put('page', 'visit', {
        'template': 'keratin',
        'person': {'name': 'Sara'},
        'visitDate': DateTime.now().toIso8601String().substring(0, 10),
      });
      await tester.pumpWidget(
        MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: module.screen(store),
        ),
      );
      await settleNotebook(tester);
      await tester.tap(find.byKey(const ValueKey('notebook-template-keratin')));
      await settleNotebook(tester);
      expect(find.text('Calendar'), findsOneWidget);
      expect(find.text('Board'), findsNothing);
    });
  });
}

/// The sessions templates are in their own folder; the shapes the summary
/// reads (a dated appointment with a state, a study page with due days) are
/// rebuilt here, because only the field layout matters to the counts.
class SessionsTemplateHolder {
  const SessionsTemplateHolder();
  NotebookTemplate get appointments => NotebookTemplate(
    25,
    'appointments',
    'Appointment log',
    'دفتر نوبت‌دهی',
    titleKey: 'person',
    dateKey: 'date',
    statusKey: 'status',
    finished: const ['completed', 'cancelled', 'no_show'],
    fields: const [
      NotebookField('person', 'Client', 'مشتری', input: NotebookInput.person),
      NotebookField('date', 'Date', 'تاریخ', input: NotebookInput.date),
      NotebookField(
        'status',
        'Appointment state',
        'وضعیت نوبت',
        input: NotebookInput.choice,
        options: [
          NotebookOption('booked', 'Booked', 'ثبت‌شده'),
          NotebookOption('completed', 'Completed', 'انجام‌شده'),
          NotebookOption('cancelled', 'Cancelled', 'لغو'),
          NotebookOption('no_show', 'No-show', 'عدم مراجعه'),
        ],
      ),
    ],
  );

  NotebookTemplate get study => NotebookTemplate(
    34,
    'study',
    'Study planner',
    'دفتر تحصیلی',
    titleKey: 'subject',
    dateKey: 'date',
    statusKey: 'status',
    finished: const ['submitted'],
    fields: const [
      NotebookField('subject', 'Subject', 'درس'),
      NotebookField('date', 'Date', 'تاریخ', input: NotebookInput.date),
      NotebookField(
        'deadline',
        'Assignment due',
        'موعد تکلیف',
        input: NotebookInput.date,
        due: true,
      ),
      NotebookField(
        'exam',
        'Exam date',
        'تاریخ آزمون',
        input: NotebookInput.date,
        due: true,
      ),
      NotebookField(
        'status',
        'Assignment state',
        'وضعیت تکلیف',
        input: NotebookInput.choice,
        options: [
          NotebookOption('todo', 'To do', 'در انتظار'),
          NotebookOption('submitted', 'Submitted', 'تحویل شد'),
        ],
      ),
    ],
  );
}
