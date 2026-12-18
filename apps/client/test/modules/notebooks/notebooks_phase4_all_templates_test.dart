import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nex_client/modules/module_api.dart';
import 'package:nex_client/modules/module_registry.dart';
import 'package:nex_client/modules/my_library/my_library_home.dart';
import 'package:nex_client/modules/notebooks/module.dart';
import 'package:nex_client/modules/notebooks/notebook_book.dart';
import 'package:nex_client/modules/notebooks/notebooks_home.dart';
import 'package:nex_client/modules/notebooks/notebooks_today_desk.dart';
import 'package:nex_client/modules/personal_journals/journals_home.dart';
import 'package:nex_client/modules/sessions_learning/schedule.dart';
import 'package:nex_client/modules/sessions_learning/templates.dart';
import 'package:nex_client/platform/reminders.dart';
import 'package:nex_data/nex_data.dart' show NexBackupArchive, NexDatabase;
import 'package:path/path.dart' as p;

import '../../support/nex_harness.dart';

Widget _host(Widget child, {Locale locale = const Locale('fa')}) => MaterialApp(
  locale: locale,
  localizationsDelegates: AppLocalizations.localizationsDelegates,
  supportedLocales: AppLocalizations.supportedLocales,
  home: child,
);

String _seedOwnedPhoto(String mediaDir, String relativePath, List<int> bytes) {
  final file = File(p.join(mediaDir, relativePath));
  file.parent.createSync(recursive: true);
  file.writeAsBytesSync(bytes, flush: true);
  return relativePath;
}

void main() {
  group('Notebooks Phase 4 — All 36 templates across 6 families', () {
    late NexTestHarness harness;

    setUp(() async {
      harness = await NexTestHarness.create();
      NexReminders.debugSupported = true;
    });

    tearDown(() async {
      NexReminders.debugSupported = null;
      await harness.dispose();
    });

    test('every one of the 36 templates can create, rename, and delete independent books', () async {
      final store = NexModuleStore(harness.services, 'notebooks');
      final all = nexNotebookCatalog.templates.toList();
      expect(all, hasLength(36));

      for (final entry in all) {
        expect(entry.canCreateBook, isTrue, reason: entry.templateKey);
        final bookA = await createNotebookBook(
          store,
          catalog: nexNotebookCatalog,
          name: '${entry.templateKey} A',
          familyId: entry.familyId,
          templateKey: entry.templateKey,
        );
        final bookB = await createNotebookBook(
          store,
          catalog: nexNotebookCatalog,
          name: '${entry.templateKey} B',
          familyId: entry.familyId,
          templateKey: entry.templateKey,
        );
        expect(bookA.id, isNot(bookB.id));

        final renamed = await renameNotebookBook(
          store,
          bookA,
          '${entry.templateKey} A-renamed',
        );
        expect(renamed.name, '${entry.templateKey} A-renamed');

        // Domain-appropriate screen builds without error for each template.
        final screen = notebookBookScreen(store, renamed, nexNotebookCatalog);
        if (entry.familyId == 'personal_journals') {
          expect(screen, isA<JournalsHome>());
        } else if (entry.familyId == 'my_library') {
          expect(screen, isA<MyLibraryHome>());
        } else {
          expect(screen, isA<NotebookScreen>());
        }

        await deleteNotebookBook(store, renamed);
        final remaining = await listNotebookBooks(store);
        expect(remaining.any((b) => b.id == bookA.id), isFalse);
        expect(remaining.any((b) => b.id == bookB.id), isTrue);
        await deleteNotebookBook(store, bookB);
      }

      expect(await listNotebookBooks(store), isEmpty);
    });

    testWidgets(
      'empty state shows curated quick-start chips rather than all 36 templates',
      (tester) async {
        final store = NexModuleStore(harness.services, 'notebooks');
        await tester.pumpWidget(
          _host(
            NotebooksHome(
              store: store,
              catalog: nexNotebookCatalog,
              strings: const NotebooksModule(catalog: nexNotebookCatalog)
                  .strings,
              icon: Icons.collections_bookmark_outlined,
              hue: NexHue.violet,
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.byType(ActionChip), findsNWidgets(6));
        expect(
          find.byKey(
            const ValueKey('quick-template-orders_projects-tailoring'),
          ),
          findsOneWidget,
        );
        expect(
          find.byKey(
            const ValueKey('quick-template-personal_journals-five_minutes'),
          ),
          findsOneWidget,
        );
        expect(
          find.byKey(const ValueKey('quick-template-beauty_services-keratin')),
          findsOneWidget,
        );
        expect(
          find.byKey(
            const ValueKey('quick-template-sessions_learning-appointments'),
          ),
          findsOneWidget,
        );
        expect(
          find.byKey(const ValueKey('quick-template-home_care-appliance_care')),
          findsOneWidget,
        );
        expect(
          find.byKey(const ValueKey('quick-template-my_library-books')),
          findsOneWidget,
        );
      },
    );

    testWidgets(
      'beauty services standalone books expose isolated Clients directory and isolate visits',
      (tester) async {
        final store = NexModuleStore(harness.services, 'notebooks');
        final salonA = await tester.runAsync(
          () => createNotebookBook(
            store,
            catalog: nexNotebookCatalog,
            name: 'سالن شمال',
            familyId: 'beauty_services',
            templateKey: 'keratin',
          ),
        );
        final salonB = await tester.runAsync(
          () => createNotebookBook(
            store,
            catalog: nexNotebookCatalog,
            name: 'سالن غرب',
            familyId: 'beauty_services',
            templateKey: 'keratin',
          ),
        );
        final storeA = NotebookBookStore(
          store,
          bookId: salonA!.id,
          familyId: salonA.familyId,
        );
        final storeB = NotebookBookStore(
          store,
          bookId: salonB!.id,
          familyId: salonB.familyId,
        );
        await tester.runAsync(() async {
          await ensureNotebookClient(storeA, 'سارا مرادی', id: 'c_sara');
          await storeA.put('page', 'v_a', {
            'template': 'keratin',
            'person': {'id': 'c_sara', 'name': 'سارا مرادی'},
            'visitDate': '2026-06-01',
            'nextVisit': '2026-06-29',
          });
          await ensureNotebookClient(storeB, 'نگار رضایی', id: 'c_negar');
          await storeB.put('page', 'v_b', {
            'template': 'keratin',
            'person': {'id': 'c_negar', 'name': 'نگار رضایی'},
            'visitDate': '2026-06-02',
            'nextVisit': '2026-06-30',
          });
        });

        await tester.pumpWidget(
          _host(notebookBookScreen(store, salonA, nexNotebookCatalog)),
        );
        await tester.pumpAndSettle();

        expect(find.text('سالن شمال'), findsWidgets);
        expect(find.text('سارا مرادی'), findsOneWidget);
        expect(find.text('نگار رضایی'), findsNothing);

        final clientsBtn = find.byKey(
          const ValueKey('notebook-client-history'),
        );
        expect(clientsBtn, findsOneWidget);
        await tester.tap(clientsBtn);
        await tester.pumpAndSettle();

        expect(find.text('سارا مرادی'), findsOneWidget);
        expect(find.text('نگار رضایی'), findsNothing);
      },
    );

    testWidgets(
      'non-pilot journals (gratitude) and library (books) keep specialist homes and strict isolation',
      (tester) async {
        final store = NexModuleStore(harness.services, 'notebooks');
        final gratA = await tester.runAsync(
          () => createNotebookBook(
            store,
            catalog: nexNotebookCatalog,
            name: 'شکرگزاری صبح',
            familyId: 'personal_journals',
            templateKey: 'gratitude',
          ),
        );
        final gratB = await tester.runAsync(
          () => createNotebookBook(
            store,
            catalog: nexNotebookCatalog,
            name: 'شکرگزاری شب',
            familyId: 'personal_journals',
            templateKey: 'gratitude',
          ),
        );
        final libA = await tester.runAsync(
          () => createNotebookBook(
            store,
            catalog: nexNotebookCatalog,
            name: 'کتابخانهٔ رمان',
            familyId: 'my_library',
            templateKey: 'books',
          ),
        );
        final libB = await tester.runAsync(
          () => createNotebookBook(
            store,
            catalog: nexNotebookCatalog,
            name: 'کتابخانهٔ تخصصی',
            familyId: 'my_library',
            templateKey: 'books',
          ),
        );

        await tester.runAsync(() async {
          await NotebookBookStore(
            store,
            bookId: gratA!.id,
            familyId: gratA.familyId,
          ).put('page', 'g1', {
            'template': 'gratitude',
            'date': '2026-06-15',
            'mood': 'good',
            'first': 'آفتاب صبح',
          });
          await NotebookBookStore(
            store,
            bookId: gratB!.id,
            familyId: gratB.familyId,
          ).put('page', 'g2', {
            'template': 'gratitude',
            'date': '2026-06-15',
            'mood': 'great',
            'first': 'آرامش شب',
          });
          await NotebookBookStore(
            store,
            bookId: libA!.id,
            familyId: libA.familyId,
          ).put('page', 'b1', {
            'template': 'books',
            'title': 'بوف کور',
            'author': 'صادق هدایت',
            'state': 'reading',
            'pages': 160,
            'currentPage': 80,
          });
          await NotebookBookStore(
            store,
            bookId: libB!.id,
            familyId: libB.familyId,
          ).put('page', 'b2', {
            'template': 'books',
            'title': 'طراحی تمیز',
            'author': 'رابرت مارتین',
            'state': 'reading',
            'pages': 400,
            'currentPage': 100,
          });
        });

        await tester.pumpWidget(
          _host(notebookBookScreen(store, gratA!, nexNotebookCatalog)),
        );
        await tester.pumpAndSettle();
        expect(find.byKey(const ValueKey('journals-home')), findsOneWidget);
        expect(find.text('شکرگزاری صبح'), findsWidgets);

        await tester.pumpWidget(
          _host(notebookBookScreen(store, libA!, nexNotebookCatalog)),
        );
        await tester.pumpAndSettle();
        expect(find.byKey(const ValueKey('library-home')), findsOneWidget);
        expect(find.text('کتابخانهٔ رمان'), findsWidgets);
        expect(find.text('بوف کور'), findsOneWidget);
        expect(find.text('طراحی تمیز'), findsNothing);
      },
    );

    test('Today desk covers all families with real due dates and respects completion/checklist rules', () async {
      final store = NexModuleStore(harness.services, 'notebooks');
      final today = DateTime(2026, 6, 15, 9, 0);
      const todayStr = '2026-06-15';

      // 1. Beauty: keratin (nextVisit due) + updo (trialDate done when 'trial' checked)
      final keratin = await createNotebookBook(
        store,
        catalog: nexNotebookCatalog,
        name: 'کراتین',
        familyId: 'beauty_services',
        templateKey: 'keratin',
      );
      await NotebookBookStore(
        store,
        bookId: keratin.id,
        familyId: keratin.familyId,
      ).put('page', 'k1', {
        'template': 'keratin',
        'person': {'id': 'c1', 'name': 'الهام'},
        'visitDate': '2026-05-18',
        'nextVisit': todayStr,
      });

      final updo = await createNotebookBook(
        store,
        catalog: nexNotebookCatalog,
        name: 'شینیون',
        familyId: 'beauty_services',
        templateKey: 'updo',
      );
      final updoStore = NotebookBookStore(
        store,
        bookId: updo.id,
        familyId: updo.familyId,
      );
      await updoStore.put('page', 'u1', {
        'template': 'updo',
        'person': {'id': 'c2', 'name': 'مینا'},
        'visitDate': '2026-06-20',
        'trialDate': todayStr,
        'readyAt': '08:00',
        'steps': <String>[],
      });
      await updoStore.put('page', 'u2', {
        'template': 'updo',
        'person': {'id': 'c3', 'name': 'تست‌شده'},
        'visitDate': '2026-06-20',
        'trialDate': todayStr,
        'steps': ['trial'],
      });

      // 2. Orders: confectionery (delivery done when 'delivered' checked)
      final cake = await createNotebookBook(
        store,
        catalog: nexNotebookCatalog,
        name: 'قنادی',
        familyId: 'orders_projects',
        templateKey: 'confectionery',
      );
      final cakeStore = NotebookBookStore(
        store,
        bookId: cake.id,
        familyId: cake.familyId,
      );
      await cakeStore.put('page', 'c1', {
        'template': 'confectionery',
        'product': 'کیک تولد',
        'delivery': todayStr,
        'deliveryTime': '16:00',
        'steps': ['prepare'],
      });
      await cakeStore.put('page', 'c2', {
        'template': 'confectionery',
        'product': 'کیک تحویل‌شده',
        'delivery': todayStr,
        'steps': ['delivered'],
      });

      // 3. Sessions: appointments (booked shows, completed/cancelled hidden)
      //    + study (deadline + exam both appear independently)
      final appts = await createNotebookBook(
        store,
        catalog: nexNotebookCatalog,
        name: 'نوبت‌دهی مطب',
        familyId: 'sessions_learning',
        templateKey: 'appointments',
      );
      final apptStore = NotebookBookStore(
        store,
        bookId: appts.id,
        familyId: appts.familyId,
      );
      await apptStore.put('page', 'a1', {
        'template': 'appointments',
        'person': {'id': 'p1', 'name': 'آقای کریمی'},
        'date': todayStr,
        'start': '10:30',
        'status': 'booked',
      });
      await apptStore.put('page', 'a2', {
        'template': 'appointments',
        'person': {'id': 'p2', 'name': 'نوبت انجام‌شده'},
        'date': todayStr,
        'start': '11:00',
        'status': 'completed',
      });
      await apptStore.put('page', 'a3', {
        'template': 'appointments',
        'person': {'id': 'p3', 'name': 'نوبت لغوشده'},
        'date': todayStr,
        'start': '12:00',
        'status': 'cancelled',
      });

      final study = await createNotebookBook(
        store,
        catalog: nexNotebookCatalog,
        name: 'دفتر کنکور',
        familyId: 'sessions_learning',
        templateKey: 'study',
      );
      await NotebookBookStore(
        store,
        bookId: study.id,
        familyId: study.familyId,
      ).put('page', 's1', {
        'template': 'study',
        'subject': 'ریاضی',
        'date': '2026-06-10',
        'deadline': todayStr,
        'exam': todayStr,
        'status': 'todo',
      });

      // 4. Home care: appliance_care (nextDue + warrantyUntil) + plants (nextDate)
      final care = await createNotebookBook(
        store,
        catalog: nexNotebookCatalog,
        name: 'تأسیسات خانه',
        familyId: 'home_care',
        templateKey: 'appliance_care',
      );
      await NotebookBookStore(
        store,
        bookId: care.id,
        familyId: care.familyId,
      ).put('page', 'h1', {
        'template': 'appliance_care',
        'appliance': 'پکیج شوفاژ',
        'nextDue': todayStr,
        'warrantyUntil': todayStr,
      });

      final plants = await createNotebookBook(
        store,
        catalog: nexNotebookCatalog,
        name: 'گلدان‌ها',
        familyId: 'home_care',
        templateKey: 'plants',
      );
      await NotebookBookStore(
        store,
        bookId: plants.id,
        familyId: plants.familyId,
      ).put('page', 'p1', {
        'template': 'plants',
        'plant': 'فیکوس',
        'nextDate': todayStr,
      });

      final books = await listNotebookBooks(store);
      final items = await loadNotebookTodayItems(
        store,
        books,
        nexNotebookCatalog,
        now: today,
      );

      final kinds = items.map((i) => '${i.due.kind}:${i.due.title}').toSet();
      expect(
        kinds,
        equals({
          'keratin.nextVisit:الهام',
          'updo.trialDate:مینا',
          'confectionery.delivery:کیک تولد',
          'appointments.date:آقای کریمی',
          'study.deadline:ریاضی',
          'study.exam:ریاضی',
          'appliance_care.nextDue:پکیج شوفاژ',
          'appliance_care.warrantyUntil:پکیج شوفاژ',
          'plants.nextDate:فیکوس',
        }),
      );

      // Verify appointment timeText is captured and past completed appointment
      // stays in 'held' (not 'overdue') in sessionsScheduleGroup.
      final apptItem = items.firstWhere(
        (i) => i.due.kind == 'appointments.date',
      );
      expect(apptItem.timeText, '10:30');
      final trial = items.singleWhere((item) => item.due.id == 'u1.trialDate');
      expect(trial.timeText, isNull);
      final apptTpl = sessionsLearningTemplates.firstWhere(
        (t) => t.key == 'appointments',
      );
      final pastGroup = sessionsScheduleGroup(apptTpl, {
        'date': '2026-06-10',
        'status': 'completed',
      }, now: today);
      expect(pastGroup?.key, 'held');
    });

    testWidgets(
      'tapping Today desk item from sessions/appointments opens exact record in exact book',
      (tester) async {
        final store = NexModuleStore(harness.services, 'notebooks');
        final today = DateTime(2026, 6, 15, 9, 0);
        const todayStr = '2026-06-15';

        final clinic1 = await tester.runAsync(
          () => createNotebookBook(
            store,
            catalog: nexNotebookCatalog,
            name: 'مطب ۱',
            familyId: 'sessions_learning',
            templateKey: 'appointments',
          ),
        );
        final clinic2 = await tester.runAsync(
          () => createNotebookBook(
            store,
            catalog: nexNotebookCatalog,
            name: 'مطب ۲',
            familyId: 'sessions_learning',
            templateKey: 'appointments',
          ),
        );
        await tester.runAsync(() async {
          await NotebookBookStore(
            store,
            bookId: clinic1!.id,
            familyId: clinic1.familyId,
          ).put('page', 'r1', {
            'template': 'appointments',
            'person': {'id': 'p1', 'name': 'بیمار مطب یک'},
            'date': todayStr,
            'start': '09:30',
            'status': 'booked',
          });
          await NotebookBookStore(
            store,
            bookId: clinic2!.id,
            familyId: clinic2.familyId,
          ).put('page', 'r2', {
            'template': 'appointments',
            'person': {'id': 'p2', 'name': 'بیمار مطب دو'},
            'date': todayStr,
            'start': '14:00',
            'status': 'booked',
          });
        });

        await tester.pumpWidget(
          _host(
            NotebooksHome(
              store: store,
              catalog: nexNotebookCatalog,
              strings: const NotebooksModule(catalog: nexNotebookCatalog)
                  .strings,
              icon: Icons.collections_bookmark_outlined,
              hue: NexHue.violet,
              now: () => today,
            ),
          ),
        );
        await tester.pumpAndSettle();

        final row2 = find.byKey(
          ValueKey('today-desk-item-${clinic2!.id}-r2.date'),
        );
        expect(row2, findsOneWidget);
        await tester.tap(row2);
        await tester.pumpAndSettle();

        expect(find.text('بیمار مطب دو'), findsWidgets);
        expect(find.text('بیمار مطب یک'), findsNothing);
      },
    );

    test('backup and restore preserves multi-family books, clients, and actual photo bytes', () async {
      final store = NexModuleStore(harness.services, 'notebooks');

      final beauty = await createNotebookBook(
        store,
        catalog: nexNotebookCatalog,
        name: 'کراتین شمال',
        familyId: 'beauty_services',
        templateKey: 'keratin',
      );
      final repairs = await createNotebookBook(
        store,
        catalog: nexNotebookCatalog,
        name: 'تعمیرات موبایل',
        familyId: 'orders_projects',
        templateKey: 'repairs',
      );
      final library = await createNotebookBook(
        store,
        catalog: nexNotebookCatalog,
        name: 'کتابخانهٔ من',
        familyId: 'my_library',
        templateKey: 'books',
      );
      final care = await createNotebookBook(
        store,
        catalog: nexNotebookCatalog,
        name: 'نگهداری خانه',
        familyId: 'home_care',
        templateKey: 'appliance_care',
      );

      final keratinBytes = [0x89, 0x50, 0x4E, 0x47, 1, 2, 3, 4];
      final beforeBytes = [0x89, 0x50, 0x4E, 0x47, 5, 6, 7, 8];
      final afterBytes = [0x89, 0x50, 0x4E, 0x47, 9, 10, 11, 12];
      final coverBytes = [0x89, 0x50, 0x4E, 0x47, 13, 14, 15, 16];
      final manualBytes = [0x89, 0x50, 0x4E, 0x47, 17, 18, 19, 20];

      final keratinPhoto = _seedOwnedPhoto(
        harness.mediaDir,
        'modules/notebooks/keratin_result.png',
        keratinBytes,
      );
      final beforePhoto = _seedOwnedPhoto(
        harness.mediaDir,
        'modules/notebooks/repair_before.png',
        beforeBytes,
      );
      final afterPhoto = _seedOwnedPhoto(
        harness.mediaDir,
        'modules/notebooks/repair_after.png',
        afterBytes,
      );
      final coverPhoto = _seedOwnedPhoto(
        harness.mediaDir,
        'modules/notebooks/book_cover.png',
        coverBytes,
      );
      final manualPhoto = _seedOwnedPhoto(
        harness.mediaDir,
        'modules/notebooks/appliance_manual.png',
        manualBytes,
      );

      final beautyStore = NotebookBookStore(
        store,
        bookId: beauty.id,
        familyId: beauty.familyId,
      );
      await ensureNotebookClient(beautyStore, 'پریسا', id: 'c_parisa');
      await beautyStore.put('page', 'k1', {
        'template': 'keratin',
        'person': {'id': 'c_parisa', 'name': 'پریسا'},
        'visitDate': '2026-05-18',
        'nextVisit': '2026-06-15',
        'photo': keratinPhoto,
      });

      await NotebookBookStore(
        store,
        bookId: repairs.id,
        familyId: repairs.familyId,
      ).put('page', 'r1', {
        'template': 'repairs',
        'device': 'گوشی A54',
        'date': '2026-06-14',
        'before': beforePhoto,
        'after': afterPhoto,
        'status': 'working',
      });

      await NotebookBookStore(
        store,
        bookId: library.id,
        familyId: library.familyId,
      ).put('page', 'l1', {
        'template': 'books',
        'title': 'شازده کوچولو',
        'cover': coverPhoto,
        'state': 'reading',
      });

      await NotebookBookStore(
        store,
        bookId: care.id,
        familyId: care.familyId,
      ).put('page', 'h1', {
        'template': 'appliance_care',
        'appliance': 'فیلتر تصفیه آب',
        'nextDue': '2026-06-15',
        'photo': manualPhoto,
      });

      final backupDir = Directory.systemTemp.createTempSync('nb_p4_bak_');
      final restoreDir = Directory.systemTemp.createTempSync('nb_p4_res_');
      addTearDown(() {
        backupDir.deleteSync(recursive: true);
        restoreDir.deleteSync(recursive: true);
      });

      final liveDb = NexDatabase.open(harness.dbPath);
      addTearDown(liveDb.close);
      final backupFile = NexBackupArchive.create(
        database: liveDb,
        mediaDir: harness.mediaDir,
        backupDir: backupDir.path,
      );

      final freshMedia = Directory(p.join(restoreDir.path, 'media'))
        ..createSync(recursive: true);
      final freshDbPath = p.join(restoreDir.path, 'nex.sqlite');
      NexBackupArchive.restore(
        liveDbPath: freshDbPath,
        mediaDir: freshMedia.path,
        backupFile: backupFile.path,
      );

      final freshDb = NexDatabase.open(freshDbPath);
      addTearDown(freshDb.close);
      final restoredBooks = freshDb.db.select(
        "SELECT id FROM module_records WHERE module = 'notebooks' AND kind = 'book'",
      );
      expect(restoredBooks, hasLength(4));

      final restoredClients = freshDb.db.select(
        "SELECT id FROM module_records WHERE module = 'notebooks' AND kind = 'b:${beauty.id}:client'",
      );
      expect(restoredClients, hasLength(1));

      for (final (rel, expectedBytes) in [
        (keratinPhoto, keratinBytes),
        (beforePhoto, beforeBytes),
        (afterPhoto, afterBytes),
        (coverPhoto, coverBytes),
        (manualPhoto, manualBytes),
      ]) {
        final restoredFile = File(p.join(freshMedia.path, rel));
        expect(restoredFile.existsSync(), isTrue, reason: rel);
        expect(restoredFile.readAsBytesSync(), expectedBytes, reason: rel);
      }
    });
  });
}
