import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nex_client/modules/module_api.dart';
import 'package:nex_client/modules/module_registry.dart';
import 'package:nex_client/modules/notebooks/module.dart';
import 'package:nex_client/modules/notebooks/notebook_book.dart';
import 'package:nex_client/modules/notebooks/notebooks_home.dart';
import 'package:nex_client/modules/notebooks/notebooks_today_desk.dart';

import '../../support/nex_harness.dart';

Widget _host(Widget child, {Locale locale = const Locale('fa')}) => MaterialApp(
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
  group('Notebooks Phase 3 — Today’s desk', () {
    late NexTestHarness harness;
    late NexModuleStore rootStore;
    final today = DateTime(2027, 5, 10, 10, 30);
    final tomorrow = DateTime(2027, 5, 11, 10, 30);
    final todayIso = _isoDay(today);
    final tomorrowIso = _isoDay(tomorrow);

    setUp(() async {
      harness = await NexTestHarness.create(name: 'nb_phase3_');
      await harness.preferences.setModuleOn('notebooks', true);
      rootStore = NexModuleStore(harness.services, 'notebooks');
    });

    tearDown(() => harness.dispose());

    test('reads actual due dates only, excludes completed/archived/reminders, and splits fitting & delivery', () async {
      final tailor = await createNotebookBook(
        rootStore,
        catalog: nexNotebookCatalog,
        name: 'کارگاه ۱',
        familyId: 'orders_projects',
        templateKey: 'tailoring',
      );
      final store = NotebookBookStore(
        rootStore,
        bookId: tailor.id,
        familyId: tailor.familyId,
      );

      // 1. Measured today, due tomorrow -> must NOT appear in Today's desk.
      await store.put('page', 'measured-today', {
        'template': 'tailoring',
        'person': 'ثبت امروز',
        'measured': todayIso,
        'fitting': tomorrowIso,
        'delivery': tomorrowIso,
      });
      // Even with a manual reminder set for today, actual due is tomorrow.
      await store.setReminder(
        'page:measured-today:manual',
        sourceKind: 'page',
        sourceId: 'measured-today',
        at: DateTime(today.year, today.month, today.day, 15, 0),
        title: 'یادآور',
        body: 'تست',
      );

      // 2. Archived page due today -> excluded.
      await store.put('page', 'archived-today', {
        'template': 'tailoring',
        'person': 'بایگانی‌شده',
        'fitting': todayIso,
        'archived': true,
      });

      // 3. Delivered (completed) page due today -> excluded.
      await store.put('page', 'delivered-today', {
        'template': 'tailoring',
        'person': 'تحویل‌شده',
        'fitting': todayIso,
        'delivery': todayIso,
        'stages': ['cut', 'sew', 'fit', 'deliver'],
      });

      // 4. Fitting already done, delivery still due today -> only delivery.
      await store.put('page', 'fit-done', {
        'template': 'tailoring',
        'person': 'الهام',
        'fitting': todayIso,
        'delivery': todayIso,
        'stages': ['cut', 'sew', 'fit'],
      });

      // 5. Both fitting and delivery due today -> TWO separate items!
      await store.put('page', 'both-today', {
        'template': 'tailoring',
        'person': 'سارا رضایی',
        'measured': '2027-05-01',
        'fitting': todayIso,
        'delivery': todayIso,
      });

      final items = await loadNotebookTodayItems(
        rootStore,
        [tailor],
        nexNotebookCatalog,
        now: today,
      );

      const module = NotebooksModule(catalog: nexNotebookCatalog);
      final moduleDues = await module.dues(rootStore, today, today);
      expect(
        moduleDues.map((due) => (due.recordId, due.kind)),
        unorderedEquals(
          items.map((item) => (item.due.recordId, item.due.kind)),
        ),
      );
      expect(moduleDues.every((due) => due.private), isTrue);

      final pages = {
        for (final page in await store.list('page')) page.id: page,
      };
      final summary = module.summarize(pages['both-today']!);
      expect(summary?.title, 'سارا رضایی');
      expect(summary?.private, isTrue);
      expect(module.summarize(pages['archived-today']!), isNull);
      expect(
        module
            .summarize((await rootStore.list(notebookBookKind)).single)
            ?.title,
        'کارگاه ۱',
      );

      expect(items, hasLength(3));
      expect(
        items.map((i) => (i.due.recordId, i.due.kind, i.due.labelFa)).toSet(),
        {
          ('both-today', 'tailoring.fitting', 'موعد پرو'),
          ('both-today', 'tailoring.delivery', 'موعد تحویل'),
          ('fit-done', 'tailoring.delivery', 'موعد تحویل'),
        },
      );
      expect(items.map((i) => (i.due.recordId, i.due.labelEn)).toSet(), {
        ('both-today', 'Fitting date'),
        ('both-today', 'Delivery due'),
        ('fit-done', 'Delivery due'),
      });
    });

    testWidgets(
      'empty state renders cleanly in Persian and English while shelf stays primary',
      (tester) async {
        await createNotebookBook(
          rootStore,
          catalog: nexNotebookCatalog,
          name: 'کارگاه ۱',
          familyId: 'orders_projects',
          templateKey: 'tailoring',
        );
        const module = NotebooksModule(catalog: nexNotebookCatalog);

        // Persian empty state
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
            locale: const Locale('fa'),
          ),
        );
        await tester.pumpAndSettle();

        expect(
          find.byKey(const ValueKey('notebooks-today-desk')),
          findsOneWidget,
        );
        expect(
          find.byKey(const ValueKey('notebooks-today-empty')),
          findsOneWidget,
        );
        expect(find.text('میز کار امروز'), findsOneWidget);
        expect(
          find.text('برای امروز موعدی ثبت نشده است.'),
          findsOneWidget,
        );
        expect(find.text('قفسهٔ دفترها'), findsOneWidget);
        expect(find.text('کارگاه ۱'), findsOneWidget);

        // English empty state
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
            locale: const Locale('en'),
          ),
        );
        await tester.pumpAndSettle();

        expect(
          find.byKey(const ValueKey('notebooks-today-empty')),
          findsOneWidget,
        );
        expect(find.text('Today’s desk'), findsOneWidget);
        expect(
          find.text('Nothing is due today.'),
          findsOneWidget,
        );
        expect(find.text('Your notebooks'), findsOneWidget);
      },
    );

    for (final foreground in [true, false]) {
      testWidgets(
        foreground
            ? 'an open Today desk rolls over at local midnight without writes'
            : 'Today desk refreshes on app resume when the day changed',
        (tester) async {
          final book = await createNotebookBook(
            rootStore,
            catalog: nexNotebookCatalog,
            name: 'Tailoring',
            familyId: 'orders_projects',
            templateKey: 'tailoring',
          );
          final store = NotebookBookStore(
            rootStore,
            bookId: book.id,
            familyId: book.familyId,
          );
          for (final (id, dueDate) in [
            ('first', todayIso),
            ('next', tomorrowIso),
          ]) {
            await store.put('page', id, {
              'template': 'tailoring',
              'person': id,
              'delivery': dueDate,
            });
          }
          tester.binding.handleAppLifecycleStateChanged(
            AppLifecycleState.resumed,
          );
          var now = foreground
              ? DateTime(today.year, today.month, today.day, 23, 59, 59)
              : today;
          const module = NotebooksModule(catalog: nexNotebookCatalog);
          await tester.pumpWidget(
            _host(
              NotebooksHome(
                store: rootStore,
                catalog: nexNotebookCatalog,
                strings: module.strings,
                icon: module.icon,
                hue: module.hue,
                now: () => now,
              ),
              locale: const Locale('en'),
            ),
          );
          await tester.pumpAndSettle();
          final first = find.byKey(
            ValueKey('today-desk-item-${book.id}-first.delivery'),
          );
          final next = find.byKey(
            ValueKey('today-desk-item-${book.id}-next.delivery'),
          );
          expect(first, findsOneWidget);
          expect(next, findsNothing);

          if (foreground) {
            now = DateTime(tomorrow.year, tomorrow.month, tomorrow.day);
            await tester.pump(const Duration(seconds: 1));
          } else {
            tester.binding.handleAppLifecycleStateChanged(
              AppLifecycleState.inactive,
            );
            tester.binding.handleAppLifecycleStateChanged(
              AppLifecycleState.hidden,
            );
            tester.binding.handleAppLifecycleStateChanged(
              AppLifecycleState.paused,
            );
            now = tomorrow;
            // No fake time passes, so only resume (not the timer) can refresh.
            tester.binding.handleAppLifecycleStateChanged(
              AppLifecycleState.hidden,
            );
            tester.binding.handleAppLifecycleStateChanged(
              AppLifecycleState.inactive,
            );
            tester.binding.handleAppLifecycleStateChanged(
              AppLifecycleState.resumed,
            );
          }
          await tester.pumpAndSettle();
          expect(first, findsNothing);
          expect(next, findsOneWidget);
          await tester.pumpWidget(const SizedBox.shrink());
        },
      );
    }

    testWidgets(
      'two Tailoring notebooks open their own isolated records on one tap and update live on edit/delete',
      (tester) async {
        final tailor1 = await createNotebookBook(
          rootStore,
          catalog: nexNotebookCatalog,
          name: 'کارگاه ۱',
          familyId: 'orders_projects',
          templateKey: 'tailoring',
        );
        final tailor2 = await createNotebookBook(
          rootStore,
          catalog: nexNotebookCatalog,
          name: 'کارگاه ۲',
          familyId: 'orders_projects',
          templateKey: 'tailoring',
        );
        final store1 = NotebookBookStore(
          rootStore,
          bookId: tailor1.id,
          familyId: tailor1.familyId,
        );
        final store2 = NotebookBookStore(
          rootStore,
          bookId: tailor2.id,
          familyId: tailor2.familyId,
        );

        // Deliberately reuse the SAME record ID 'order-1' in both books.
        await store1.put('page', 'order-1', {
          'template': 'tailoring',
          'person': 'سارا رضایی',
          'style': 'کت و شلوار',
          'fitting': todayIso,
          'delivery': todayIso,
        });
        await store2.put('page', 'order-1', {
          'template': 'tailoring',
          'person': 'مینا کریمی',
          'style': 'پیراهن مجلسی',
          'delivery': todayIso,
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
            locale: const Locale('fa'),
          ),
        );
        await tester.pumpAndSettle();

        final book1FittingKey = ValueKey(
          'today-desk-item-${tailor1.id}-order-1.fitting',
        );
        final book1DeliveryKey = ValueKey(
          'today-desk-item-${tailor1.id}-order-1.delivery',
        );
        final book2DeliveryKey = ValueKey(
          'today-desk-item-${tailor2.id}-order-1.delivery',
        );

        expect(find.byKey(book1FittingKey), findsOneWidget);
        expect(find.byKey(book1DeliveryKey), findsOneWidget);
        expect(find.byKey(book2DeliveryKey), findsOneWidget);
        expect(find.text('موعد پرو'), findsOneWidget);
        expect(
          find.descendant(
            of: find.byKey(book1FittingKey),
            matching: find.text(tailor1.name),
          ),
          findsOneWidget,
        );
        expect(
          find.descendant(
            of: find.byKey(book2DeliveryKey),
            matching: find.text(tailor2.name),
          ),
          findsOneWidget,
        );
        expect(find.text('موعد تحویل'), findsNWidgets(2));

        // 1. One tap on Tailoring 1's fitting item opens Sara's page in کارگاه ۱.
        await tester.tap(find.byKey(book1FittingKey));
        await tester.pumpAndSettle();
        expect(find.text('سارا رضایی'), findsWidgets);
        expect(
          find.descendant(
            of: find.byKey(const ValueKey('notebook-record-head')),
            matching: find.text(tailor1.name),
          ),
          findsOneWidget,
        );
        expect(find.text('مینا کریمی'), findsNothing);
        // Pop editor and book pages back to NotebooksHome.
        Navigator.of(tester.element(find.byType(Scaffold).last)).pop();
        await tester.pumpAndSettle();
        Navigator.of(tester.element(find.byType(Scaffold).last)).pop();
        await tester.pumpAndSettle();

        // 2. One tap on Tailoring 2's delivery item opens Mina's page in کارگاه ۲.
        await tester.tap(find.byKey(book2DeliveryKey));
        await tester.pumpAndSettle();
        expect(find.text('مینا کریمی'), findsWidgets);
        expect(
          find.descendant(
            of: find.byKey(const ValueKey('notebook-record-head')),
            matching: find.text(tailor2.name),
          ),
          findsOneWidget,
        );
        expect(find.text('سارا رضایی'), findsNothing);
        Navigator.of(tester.element(find.byType(Scaffold).last)).pop();
        await tester.pumpAndSettle();
        Navigator.of(tester.element(find.byType(Scaffold).last)).pop();
        await tester.pumpAndSettle();

        // 3. Edit Tailoring 1: reschedule fitting to tomorrow -> fitting disappears,
        // delivery stays, Tailoring 2 untouched.
        await store1.put('page', 'order-1', {
          'template': 'tailoring',
          'person': 'سارا رضایی',
          'style': 'کت و شلوار',
          'fitting': tomorrowIso,
          'delivery': todayIso,
        });
        await tester.pumpAndSettle();

        expect(find.byKey(book1FittingKey), findsNothing);
        expect(find.byKey(book1DeliveryKey), findsOneWidget);
        expect(find.byKey(book2DeliveryKey), findsOneWidget);

        // 4. Delete Tailoring 2's page -> Tailoring 2 disappears, Tailoring 1 stays.
        await store2.delete('page', 'order-1');
        await tester.pumpAndSettle();

        expect(find.byKey(book2DeliveryKey), findsNothing);
        expect(find.byKey(book1DeliveryKey), findsOneWidget);

        // 5. Delete Tailoring 1's page -> Today's desk shows calm empty state.
        await store1.delete('page', 'order-1');
        await tester.pumpAndSettle();

        expect(find.byKey(book1DeliveryKey), findsNothing);
        expect(
          find.byKey(const ValueKey('notebooks-today-empty')),
          findsOneWidget,
        );
      },
    );

    test('all 36 templates across 6 families stay browsable and enabled', () {
      final all = nexNotebookCatalog.templates.toList();
      expect(all, hasLength(36));
      final enabled = all.where((e) => e.canCreateBook).toList();
      expect(enabled, hasLength(36));
    });
  });
}
