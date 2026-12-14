import 'package:flutter/material.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nex_client/modules/home_care/maintenance.dart';
import 'package:nex_client/modules/home_care/templates.dart';
import 'package:nex_client/modules/module_api.dart';
import 'package:nex_client/modules/module_registry.dart';
import 'package:nex_client/modules/notebooks/module.dart';
import 'package:nex_client/modules/notebooks/notebook_book.dart';
import 'package:nex_client/modules/notebooks/notebook_projections.dart';
import 'package:nex_client/modules/notebooks/notebooks_home.dart';
import 'package:nex_client/modules/orders_projects/pipeline.dart';
import 'package:nex_client/modules/orders_projects/templates.dart';
import 'package:nex_client/platform/module_notification_route.dart';
import 'package:nex_client/platform/reminders.dart';

import '../../support/nex_harness.dart';

class _FakeIosPlugin implements IOSFlutterLocalNotificationsPlugin {
  @override
  dynamic noSuchMethod(Invocation invocation) {
    if (invocation.memberName == #requestPermissions) {
      return Future<bool?>.value(true);
    }
    return null;
  }
}

class _FakeNotificationPlugin implements FlutterLocalNotificationsPlugin {
  final _ios = _FakeIosPlugin();
  final pending = <int>{};

  @override
  dynamic noSuchMethod(Invocation invocation) {
    final id = invocation.namedArguments[#id] as int?;
    switch (invocation.memberName) {
      case #initialize:
        return Future<bool?>.value(true);
      case #zonedSchedule:
        if (id != null) pending.add(id);
        return Future<void>.value();
      case #cancel:
        if (id != null) pending.remove(id);
        return Future<void>.value();
      case #pendingNotificationRequests:
        return Future<List<PendingNotificationRequest>>.value([
          for (final entry in pending)
            PendingNotificationRequest(entry, '', '', ''),
        ]);
      case #resolvePlatformSpecificImplementation:
        return _ios;
      default:
        return null;
    }
  }
}

Widget _host(Widget child, {Locale locale = const Locale('en')}) => MaterialApp(
  locale: locale,
  localizationsDelegates: AppLocalizations.localizationsDelegates,
  supportedLocales: AppLocalizations.supportedLocales,
  home: child,
);

String _isoDay(DateTime day) =>
    '${day.year.toString().padLeft(4, '0')}-'
    '${day.month.toString().padLeft(2, '0')}-'
    '${day.day.toString().padLeft(2, '0')}';

void main() {
  group('Notebooks Phase 5 — Stabilization & UX Polish', () {
    late NexTestHarness harness;
    late _FakeNotificationPlugin plugin;
    late NexModuleStore rootStore;
    late AppLocalizations en;
    late AppLocalizations fa;

    setUp(() async {
      NexReminders.debugSupported = true;
      plugin = _FakeNotificationPlugin();
      harness = await NexTestHarness.create(
        name: 'nb_phase5_',
        reminders: NexReminders(plugin: plugin),
      );
      await harness.preferences.setModuleOn('notebooks', true);
      rootStore = NexModuleStore(harness.services, 'notebooks');
      en = await AppLocalizations.delegate.load(const Locale('en'));
      fa = await AppLocalizations.delegate.load(const Locale('fa'));
    });

    tearDown(() async {
      NexReminders.debugSupported = null;
      await harness.dispose();
    });

    test('notebookDueFieldDone unifies stage completion across metrics, dues, and reminders', () async {
      final tailoring = ordersProjectsTemplates.firstWhere(
        (t) => t.key == 'tailoring',
      );
      final today = DateTime(2027, 6, 15);
      final pastFit = _isoDay(today.subtract(const Duration(days: 3)));
      final futureDelivery = _isoDay(today.add(const Duration(days: 4)));
      final measured = _isoDay(today.subtract(const Duration(days: 10)));

      final fitDone = <String, Object?>{
        'template': 'tailoring',
        'person': 'Mina',
        'measured': measured,
        'fitting': pastFit,
        'delivery': futureDelivery,
        'stages': ['cut', 'sew', 'fit'],
        'remind': true,
        'reminderLead': 'at',
      };
      expect(notebookDueFieldDone(tailoring, 'fitting', fitDone), isTrue);
      expect(notebookDueFieldDone(tailoring, 'delivery', fitDone), isFalse);
      expect(notebookFirstDueDay(tailoring, fitDone), DateTime(2027, 6, 19));

      final rec = ModuleRecord(
        module: 'notebooks',
        kind: 'page',
        id: 'o1',
        body: fitDone,
        updatedAt: today,
      );
      final metrics = notebookSummaryMetrics(tailoring, [rec], today);
      expect(metrics.any((m) => m.key == 'overdue'), isFalse);

      final schedule = notebookReminderSchedule(tailoring, fitDone, now: today);
      expect(schedule.map((s) => s.fieldKey), ['delivery']);

      final delivered = {
        ...fitDone,
        'stages': ['cut', 'sew', 'fit', 'deliver'],
      };
      expect(notebookRecordDone(tailoring, delivered), isTrue);
      expect(notebookFirstDueDay(tailoring, delivered), isNull);
      expect(
        notebookReminderSchedule(tailoring, delivered, now: today),
        isEmpty,
      );
      expect(
        duesBetween(
          [
            ModuleRecord(
              module: 'notebooks',
              kind: 'page',
              id: 'o2',
              body: delivered,
              updatedAt: today,
            ),
          ],
          [tailoring],
          today.subtract(const Duration(days: 30)),
          today.add(const Duration(days: 30)),
        ),
        isEmpty,
      );
    });

    test('NotebooksModule.glance surfaces private counts and facts', () async {
      const module = NotebooksModule(catalog: nexNotebookCatalog);
      final empty = await module.glance(rootStore, en, DateTime(2027, 6, 15));
      expect(empty.headline, '0 notebooks');

      final now = DateTime.now();
      final today = DateTime(now.year, now.month, now.day);
      final book = await createNotebookBook(
        rootStore,
        catalog: nexNotebookCatalog,
        name: 'Studio',
        familyId: 'orders_projects',
        templateKey: 'tailoring',
      );
      final bookStore = NotebookBookStore(
        rootStore,
        bookId: book.id,
        familyId: book.familyId,
        bookName: book.name,
      );
      await bookStore.put('page', 'p1', {
        'template': 'tailoring',
        'person': 'Secret Client',
        'fitting': _isoDay(today.subtract(const Duration(days: 2))),
        'delivery': _isoDay(today),
      });

      final glance = await module.glance(rootStore, en, today);
      expect(glance.headline, '1 notebooks');
      expect(glance.detail, contains('1 overdue'));
      expect(glance.detail, contains('1 due today'));
      expect(glance.detail, isNot(contains('Secret Client')));
      expect(glance.facts.length, 4);
      expect(glance.facts.any((f) => f.label == 'Overdue' && f.strong), isTrue);

      final glanceFa = await module.glance(rootStore, fa, today);
      expect(glanceFa.detail, contains('عقب‌افتاده'));
    });

    test('deleteNotebookBook removes layout and operation records and keeps reminders titled by book', () async {
      final book = await createNotebookBook(
        rootStore,
        catalog: nexNotebookCatalog,
        name: 'West Studio',
        familyId: 'orders_projects',
        templateKey: 'tailoring',
      );
      final bookStore = NotebookBookStore(
        rootStore,
        bookId: book.id,
        familyId: book.familyId,
        bookName: book.name,
      );
      final future = DateTime.now().add(const Duration(days: 5));
      final record = ModuleRecord(
        module: 'notebooks',
        kind: 'page',
        id: 'p1',
        body: {
          'template': 'tailoring',
          'person': 'Sara',
          'delivery': _isoDay(future),
          'remind': true,
          'reminderLead': 'at',
        },
        updatedAt: DateTime.now(),
      );
      await bookStore.put('page', 'p1', record.body);
      await bookStore.put('layout', 'landing', {
        'order': ['tailoring'],
      });
      await bookStore.put('operation', 'op1', {'v': 1});

      expect(
        await armNotebookReminders(
          bookStore,
          ordersProjectsTemplates.firstWhere((t) => t.key == 'tailoring'),
          record,
          en,
        ),
        isTrue,
      );
      final armed = await bookStore.list('__reminder');
      expect(armed.single.body['title'], 'West Studio');

      await deleteNotebookBook(rootStore, book);
      expect(await bookStore.list('page'), isEmpty);
      expect(await bookStore.list('layout'), isEmpty);
      expect(await bookStore.list('operation'), isEmpty);
      expect(await bookStore.list('__reminder'), isEmpty);
    });

    testWidgets(
      'NotebooksTodayDesk switches between Today, Overdue, and Next 7 days without breaking Today empty state',
      (tester) async {
        final today = DateTime(2027, 7, 10, 9, 0);
        final book = await createNotebookBook(
          rootStore,
          catalog: nexNotebookCatalog,
          name: 'Atelier',
          familyId: 'orders_projects',
          templateKey: 'tailoring',
        );
        final bookStore = NotebookBookStore(
          rootStore,
          bookId: book.id,
          familyId: book.familyId,
          bookName: book.name,
        );
        await bookStore.put('page', 'late', {
          'template': 'tailoring',
          'person': 'Overdue Client',
          'delivery': _isoDay(today.subtract(const Duration(days: 2))),
        });
        await bookStore.put('page', 'soon', {
          'template': 'tailoring',
          'person': 'Upcoming Client',
          'delivery': _isoDay(today.add(const Duration(days: 3))),
        });

        const module = NotebooksModule(catalog: nexNotebookCatalog);
        await tester.pumpWidget(
          _host(
            NotebooksHome(
              store: rootStore,
              catalog: nexNotebookCatalog,
              strings: module.strings,
              icon: module.icon,
              hue: module.hue,
              now: () => today,
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(
          find.byKey(const ValueKey('notebooks-today-empty')),
          findsOneWidget,
        );
        await tester.tap(
          find.byKey(const ValueKey('notebooks-desk-tab-overdue')),
        );
        await tester.pumpAndSettle();
        expect(
          find.byKey(ValueKey('overdue-desk-item-${book.id}-late.delivery')),
          findsOneWidget,
        );
        expect(find.text('Overdue Client'), findsOneWidget);

        await tester.tap(
          find.byKey(const ValueKey('notebooks-desk-tab-upcoming')),
        );
        await tester.pumpAndSettle();
        expect(
          find.byKey(ValueKey('upcoming-desk-item-${book.id}-soon.delivery')),
          findsOneWidget,
        );

        await tester.tap(
          find.byKey(ValueKey('upcoming-desk-item-${book.id}-soon.delivery')),
        );
        await tester.pumpAndSettle();
        expect(find.text('Upcoming Client'), findsWidgets);
      },
    );

    testWidgets(
      'NotebooksHome supports pinning, quick-add, cross-book entry search, and family explorer',
      (tester) async {
        const module = NotebooksModule(catalog: nexNotebookCatalog);
        await tester.pumpWidget(
          _host(
            NotebooksHome(
              store: rootStore,
              catalog: nexNotebookCatalog,
              strings: module.strings,
              icon: module.icon,
              hue: module.hue,
            ),
          ),
        );
        await tester.pumpAndSettle();

        // Empty state keeps 6 ActionChips plus the 6-family explorer cards.
        expect(find.byType(ActionChip), findsNWidgets(6));
        final libraryFamily = find.byKey(
          const ValueKey('explore-family-my_library'),
        );
        expect(libraryFamily, findsOneWidget);
        await tester.ensureVisible(libraryFamily);
        await tester.tap(libraryFamily);
        await tester.pumpAndSettle();
        expect(
          find.byKey(const ValueKey('pick-template-my_library-books')),
          findsOneWidget,
        );
        Navigator.of(
          tester.element(
            find.byKey(const ValueKey('pick-template-my_library-books')),
          ),
        ).pop();
        await tester.pumpAndSettle();

        final book1 = await tester.runAsync(
          () => createNotebookBook(
            rootStore,
            catalog: nexNotebookCatalog,
            name: 'First Book',
            familyId: 'orders_projects',
            templateKey: 'tailoring',
          ),
        );
        final book2 = await tester.runAsync(
          () => createNotebookBook(
            rootStore,
            catalog: nexNotebookCatalog,
            name: 'Second Book',
            familyId: 'home_care',
            templateKey: 'plants',
          ),
        );
        final store2 = NotebookBookStore(
          rootStore,
          bookId: book2!.id,
          familyId: book2.familyId,
          bookName: book2.name,
        );
        await tester.runAsync(
          () => store2.put('page', 'fern-1', {
            'template': 'plants',
            'plant': 'Boston Fern',
            'location': 'Sunroom',
          }),
        );
        await tester.runAsync(
          () => setNotebookBookPinned(rootStore, book1!, true),
        );
        await tester.pumpAndSettle();

        // Pinned book appears above unpinned book even though book2 updated later.
        final y1 = tester
            .getTopLeft(find.byKey(ValueKey('notebook-book-${book1!.id}')))
            .dy;
        final y2 = tester
            .getTopLeft(find.byKey(ValueKey('notebook-book-${book2.id}')))
            .dy;
        expect(y1, lessThan(y2));

        // Cross-notebook entry search finds Boston Fern and opens it directly.
        await tester.enterText(
          find.byKey(const ValueKey('notebooks-home-search')),
          'Boston',
        );
        await tester.pumpAndSettle();
        expect(
          find.byKey(const ValueKey('notebooks-entry-matches')),
          findsOneWidget,
        );
        final match = find.byKey(
          ValueKey('notebook-entry-match-${book2.id}-fern-1'),
        );
        expect(match, findsOneWidget);
        await tester.tap(match);
        await tester.pumpAndSettle();
        expect(find.text('Boston Fern'), findsWidgets);

        // Pop editor and book screen, clear search, and test quick-add button.
        Navigator.of(tester.element(find.byType(Scaffold).last)).pop();
        await tester.pumpAndSettle();
        Navigator.of(tester.element(find.byType(Scaffold).last)).pop();
        await tester.pumpAndSettle();
        await tester.enterText(
          find.byKey(const ValueKey('notebooks-home-search')),
          '',
        );
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(ValueKey('notebook-book-add-${book1.id}')));
        await tester.pumpAndSettle();
        expect(find.byKey(const ValueKey('notebook-save')), findsOneWidget);
      },
    );

    testWidgets(
      'notification tap opens the exact entry inside its unified notebook',
      (tester) async {
        final book = await tester.runAsync(
          () => createNotebookBook(
            rootStore,
            catalog: nexNotebookCatalog,
            name: 'Nails Studio',
            familyId: 'beauty_services',
            templateKey: 'nails',
          ),
        );
        final bookStore = NotebookBookStore(
          rootStore,
          bookId: book!.id,
          familyId: book.familyId,
          bookName: book.name,
        );
        await tester.runAsync(
          () => bookStore.put('page', 'v1', {
            'template': 'nails',
            'person': 'Hana',
            'visitDate': '2027-08-01',
          }),
        );

        await tester.pumpWidget(
          _host(
            Builder(
              builder: (context) => Scaffold(
                body: TextButton(
                  key: const ValueKey('open-notif'),
                  onPressed: () => nexOpenModuleNotification(
                    context,
                    target: NexModuleTarget(
                      'notebooks',
                      kind: 'b:${book.id}:page',
                      id: 'v1',
                    ),
                    services: harness.services,
                    preferences: harness.preferences,
                  ),
                  child: const Text('Open'),
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const ValueKey('open-notif')));
        await tester.pumpAndSettle();
        expect(find.text('Hana'), findsWidgets);
        expect(find.byKey(const ValueKey('notebook-save')), findsOneWidget);
      },
    );

    testWidgets(
      'standalone book customizer hides Save as personal notebook and summary pills filter list',
      (tester) async {
        final today = DateTime.now();
        final yesterday = _isoDay(today.subtract(const Duration(days: 2)));
        final tomorrow = _isoDay(today.add(const Duration(days: 2)));
        final book = await tester.runAsync(
          () => createNotebookBook(
            rootStore,
            catalog: nexNotebookCatalog,
            name: 'Main Tailor',
            familyId: 'orders_projects',
            templateKey: 'tailoring',
          ),
        );
        final bookStore = NotebookBookStore(
          rootStore,
          bookId: book!.id,
          familyId: book.familyId,
          bookName: book.name,
        );
        await tester.runAsync(() async {
          await bookStore.put('page', 'late-order', {
            'template': 'tailoring',
            'person': 'Late Ali',
            'delivery': yesterday,
            'amountRial': 100000,
          });
          await bookStore.put('page', 'fresh-order', {
            'template': 'tailoring',
            'person': 'OnTime Sara',
            'delivery': tomorrow,
            'amountRial': 100000,
            'depositRial': 100000,
          });
        });

        await tester.pumpWidget(
          _host(notebookBookScreen(rootStore, book, nexNotebookCatalog)),
        );
        await tester.pumpAndSettle();

        // Both orders initially visible.
        expect(
          find.byKey(const ValueKey('notebook-page-late-order')),
          findsOneWidget,
        );
        expect(
          find.byKey(const ValueKey('notebook-page-fresh-order')),
          findsOneWidget,
        );

        // Tap overdue summary pill -> filters to only late-order.
        await tester.tap(
          find.byKey(const ValueKey('notebook-summary-overdue')),
        );
        await tester.pumpAndSettle();
        expect(
          find.byKey(const ValueKey('notebook-page-late-order')),
          findsOneWidget,
        );
        expect(
          find.byKey(const ValueKey('notebook-page-fresh-order')),
          findsNothing,
        );

        // Tap again -> clears filter.
        await tester.tap(
          find.byKey(const ValueKey('notebook-summary-overdue')),
        );
        await tester.pumpAndSettle();
        expect(
          find.byKey(const ValueKey('notebook-page-fresh-order')),
          findsOneWidget,
        );

        // Open customizer -> "Save as my own notebook" must be hidden for scoped book.
        await tester.tap(find.byKey(const ValueKey('notebook-customize')));
        await tester.pumpAndSettle();
        expect(
          find.byKey(const ValueKey('notebook-save-personal')),
          findsNothing,
        );
        expect(
          find.byKey(const ValueKey('notebook-add-field')),
          findsOneWidget,
        );
      },
    );

    testWidgets(
      'Home Care shows weekly bands, Plants offers location view, and Repairs offers photo gallery',
      (tester) async {
        final plantsBook = await tester.runAsync(
          () => createNotebookBook(
            rootStore,
            catalog: nexNotebookCatalog,
            name: 'Balcony Plants',
            familyId: 'home_care',
            templateKey: 'plants',
          ),
        );
        final plantsStore = NotebookBookStore(
          rootStore,
          bookId: plantsBook!.id,
          familyId: plantsBook.familyId,
          bookName: plantsBook.name,
        );
        await tester.runAsync(
          () => plantsStore.put('page', 'p1', {
            'template': 'plants',
            'plant': 'Ficus',
            'location': 'Living room',
            'nextDate': _isoDay(DateTime.now()),
          }),
        );

        await tester.pumpWidget(
          _host(notebookBookScreen(rootStore, plantsBook, nexNotebookCatalog)),
        );
        await tester.pumpAndSettle();
        expect(
          find.byWidgetPredicate(
            (w) =>
                w.key is ValueKey<String> &&
                RegExp(r'^notebook-week-\d{4}-\d{2}-\d{2}$')
                    .hasMatch((w.key! as ValueKey<String>).value),
          ),
          findsOneWidget,
        );
        expect(find.text('By location'), findsOneWidget);
        await tester.tap(find.text('By location'));
        await tester.pumpAndSettle();
        expect(find.text('Living room'), findsWidgets);

        final repairsBook = await tester.runAsync(
          () => createNotebookBook(
            rootStore,
            catalog: nexNotebookCatalog,
            name: 'Tech Bench',
            familyId: 'orders_projects',
            templateKey: 'repairs',
          ),
        );
        await tester.pumpWidget(
          _host(
            notebookBookScreen(rootStore, repairsBook!, nexNotebookCatalog),
          ),
        );
        await tester.pumpAndSettle();
        expect(
          find.byKey(const ValueKey('notebook-photo-gallery-btn')),
          findsOneWidget,
        );
      },
    );

    test(
      'ordersChecklistView groups tailoring & confectionery by checked stage',
      () {
        final tailoring = ordersProjectsTemplates.firstWhere(
          (t) => t.key == 'tailoring',
        );
        final confectionery = ordersProjectsTemplates.firstWhere(
          (t) => t.key == 'confectionery',
        );
        expect(ordersChecklistGroup(tailoring, {})?.key, 'not_started');
        expect(
          ordersChecklistGroup(tailoring, {
            'stages': ['cut', 'fit'],
          })?.key,
          'fit',
        );
        expect(
          ordersChecklistGroup(confectionery, {
            'steps': ['approved', 'delivered'],
          })?.key,
          'delivered',
        );
        expect(
          homeCareLocationGroup(
            homeCareTemplates.firstWhere((t) => t.key == 'plants'),
            {'location': 'Patio'},
          )?.key,
          startsWith('location:'),
        );
      },
    );

    testWidgets(
      'standalone Journal has FAB + recent entries and MyLibrary shelf filters books',
      (tester) async {
        final journalBook = await tester.runAsync(
          () => createNotebookBook(
            rootStore,
            catalog: nexNotebookCatalog,
            name: 'Evening Reflection',
            familyId: 'personal_journals',
            templateKey: 'five_minutes',
          ),
        );
        final jStore = NotebookBookStore(
          rootStore,
          bookId: journalBook!.id,
          familyId: journalBook.familyId,
          bookName: journalBook.name,
        );
        await tester.runAsync(
          () => jStore.put('page', 'j1', {
            'template': 'five_minutes',
            'date': _isoDay(DateTime.now()),
            'phase': 'evening',
            'important': 'Walk in the park',
          }),
        );

        await tester.pumpWidget(
          _host(notebookBookScreen(rootStore, journalBook, nexNotebookCatalog)),
        );
        await tester.pumpAndSettle();
        expect(
          find.byKey(const ValueKey('journals-new-entry')),
          findsOneWidget,
        );
        await tester.scrollUntilVisible(
          find.byKey(const ValueKey('journals-recent-entry-j1')),
          300,
          scrollable: find.byType(Scrollable).first,
        );
        expect(
          find.byKey(const ValueKey('journals-recent-entry-j1')),
          findsOneWidget,
        );

        final libBook = await tester.runAsync(
          () => createNotebookBook(
            rootStore,
            catalog: nexNotebookCatalog,
            name: 'Reading 2027',
            familyId: 'my_library',
            templateKey: 'books',
          ),
        );
        final lStore = NotebookBookStore(
          rootStore,
          bookId: libBook!.id,
          familyId: libBook.familyId,
          bookName: libBook.name,
        );
        await tester.runAsync(() async {
          await lStore.put('page', 'b-reading', {
            'template': 'books',
            'title': 'Dune',
            'state': 'reading',
          });
          await lStore.put('page', 'b-read', {
            'template': 'books',
            'title': '1984',
            'state': 'finished',
          });
        });

        await tester.pumpWidget(
          _host(notebookBookScreen(rootStore, libBook, nexNotebookCatalog)),
        );
        await tester.pumpAndSettle();
        await tester.tap(
          find.byKey(const ValueKey('library-shelf-shelfReading')),
        );
        await tester.pumpAndSettle();
        expect(
          find.byKey(const ValueKey('notebook-page-b-reading')),
          findsOneWidget,
        );
        expect(
          find.byKey(const ValueKey('notebook-page-b-read')),
          findsNothing,
        );
      },
    );
  });
}
