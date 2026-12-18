import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nex_client/modules/module_api.dart';
import 'package:nex_client/modules/module_registry.dart';
import 'package:nex_client/modules/notebooks/module.dart';
import 'package:nex_client/modules/notebooks/notebook_book.dart';
import 'package:nex_client/modules/personal_journals/journals_home.dart';
import 'package:nex_client/platform/reminders.dart';
import 'package:nex_client/screens/modules_screen.dart';
import 'package:nex_data/nex_data.dart' show NexBackupArchive, NexDatabase;
import 'package:path/path.dart' as p;

import '../../support/nex_harness.dart';

class _FailingNotebookDeleteStore extends NexModuleStore {
  _FailingNotebookDeleteStore(super.parent) : super.from();

  @override
  Future<void> deleteRecords(List<({String kind, String id})> records) async {
    throw StateError('Simulated notebook write failure');
  }
}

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

Widget _host(Widget child, {Locale locale = const Locale('fa')}) => MaterialApp(
  locale: locale,
  localizationsDelegates: AppLocalizations.localizationsDelegates,
  supportedLocales: AppLocalizations.supportedLocales,
  home: child,
);

void main() {
  group('Notebooks Phase 2', () {
    late NexTestHarness harness;
    late _FakeNotificationPlugin plugin;
    late AppLocalizations fa;

    setUp(() async {
      NexReminders.debugSupported = true;
      plugin = _FakeNotificationPlugin();
      harness = await NexTestHarness.create(
        name: 'nb_phase2_',
        reminders: NexReminders(plugin: plugin),
      );
      await harness.preferences.setModuleOn('notebooks', true);
      fa = await AppLocalizations.delegate.load(const Locale('fa'));
    });

    tearDown(() async {
      NexReminders.debugSupported = null;
      await harness.dispose();
    });

    test(
      'shared catalog exposes all 36 templates and feeds all 6 families',
      () {
        expect(nexNotebookCatalog.families, hasLength(6));
        expect(nexNotebookCatalog.templates, hasLength(36));
        expect(
          nexNotebookCatalog.templates.where((entry) => entry.canCreateBook),
          hasLength(36),
        );

        final legacyShelfModules = nexModules
            .whereType<NotebookShelfModule>()
            .toList();
        expect(legacyShelfModules, hasLength(6));
        for (final module in legacyShelfModules) {
          expect(module.listedInModules, isFalse);
          expect(
            module.templates.map((t) => t.key).toList(),
            nexNotebookCatalog
                .familyById(module.id)!
                .templates
                .map((t) => t.key)
                .toList(),
          );
        }
        expect(
          const NotebooksModule(catalog: nexNotebookCatalog).listedInModules,
          isTrue,
        );
      },
    );

    testWidgets(
      'Modules screen shows only one Notebooks entry and hides legacy tiles',
      (tester) async {
        final legacyIds = nexModules.whereType<NotebookShelfModule>().map(
          (module) => module.id,
        );
        for (final id in legacyIds) {
          await harness.preferences.setModuleOn(id, true);
        }

        await tester.pumpWidget(
          _host(
            ModulesScreen(
              services: harness.services,
              preferences: harness.preferences,
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(
          find.byKey(const ValueKey('module-notebooks-go')),
          findsOneWidget,
        );
        for (final id in legacyIds) {
          expect(find.byKey(ValueKey('module-$id-go')), findsNothing);
        }
      },
    );

    testWidgets(
      'non-pilot templates are searchable and selectable in create sheet',
      (tester) async {
        await tester.pumpWidget(
          _host(
            const NotebooksModule(catalog: nexNotebookCatalog).open(
              services: harness.services,
              preferences: harness.preferences,
            ),
          ),
        );
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const ValueKey('notebooks-create-fab')));
        await tester.pumpAndSettle();
        final search = find.byKey(const ValueKey('notebook-template-search'));
        final template = nexNotebookCatalog
            .entryFor('my_library', 'books')!
            .template;
        await tester.enterText(search, template.fa);
        await tester.pumpAndSettle();
        final tile = find.byKey(
          const ValueKey('pick-template-my_library-books'),
        );
        await tester.ensureVisible(tile);
        expect(tester.widget<ListTile>(tile).onTap, isNotNull);
        expect(find.text('به‌زودی'), findsNothing);
        await tester.tap(tile);
        await tester.pumpAndSettle();
        expect(
          find.byKey(const ValueKey('notebook-create-name')),
          findsOneWidget,
        );
      },
    );

    testWidgets(
      'UI flow creates two Tailoring notebooks and one Journal notebook with domain-appropriate screens',
      (tester) async {
        const module = NotebooksModule(catalog: nexNotebookCatalog);
        await tester.pumpWidget(
          _host(
            module.open(
              services: harness.services,
              preferences: harness.preferences,
            ),
          ),
        );
        await tester.pumpAndSettle();

        Future<void> createThroughUi({
          required String familyId,
          required String templateKey,
          required String name,
        }) async {
          await tester.tap(find.byKey(const ValueKey('notebooks-create-fab')));
          await tester.pumpAndSettle();
          final familyChip = find.byKey(ValueKey('notebook-family-$familyId'));
          await tester.ensureVisible(familyChip);
          await tester.tap(familyChip);
          await tester.pumpAndSettle();
          final tile = find.byKey(
            ValueKey('pick-template-$familyId-$templateKey'),
          );
          await tester.ensureVisible(tile);
          await tester.pumpAndSettle();
          expect(tile.hitTestable(), findsOneWidget);
          await tester.tap(tile);
          await tester.pumpAndSettle();
          await tester.enterText(
            find.byKey(const ValueKey('notebook-create-name')),
            name,
          );
          await tester.tap(
            find.byKey(const ValueKey('notebook-create-confirm')),
          );
          await tester.pumpAndSettle();
        }

        // 1. Create first Tailoring notebook -> opens Tailoring screen.
        await createThroughUi(
          familyId: 'orders_projects',
          templateKey: 'tailoring',
          name: 'کارگاه ۱',
        );
        expect(find.text('کارگاه ۱'), findsWidgets);
        expect(find.byType(JournalsHome), findsNothing);
        Navigator.of(tester.element(find.byType(Scaffold).last)).pop();
        await tester.pumpAndSettle();

        // 2. Create second Tailoring notebook from the same template.
        await createThroughUi(
          familyId: 'orders_projects',
          templateKey: 'tailoring',
          name: 'کارگاه ۲',
        );
        expect(find.text('کارگاه ۲'), findsWidgets);
        expect(find.byType(JournalsHome), findsNothing);
        Navigator.of(tester.element(find.byType(Scaffold).last)).pop();
        await tester.pumpAndSettle();

        // 3. Create Journal notebook -> opens specialized JournalsHome.
        await createThroughUi(
          familyId: 'personal_journals',
          templateKey: 'five_minutes',
          name: 'ژورنال شبانه',
        );
        expect(find.byType(JournalsHome), findsOneWidget);
        expect(find.text('ژورنال شبانه'), findsWidgets);
        Navigator.of(tester.element(find.byType(Scaffold).last)).pop();
        await tester.pumpAndSettle();

        // All three notebooks are listed on Notebooks home.
        expect(find.text('کارگاه ۱'), findsOneWidget);
        expect(find.text('کارگاه ۲'), findsOneWidget);
        expect(find.text('ژورنال شبانه'), findsOneWidget);
      },
    );

    test('two Tailoring notebooks and one Journal keep records, photos, reminders, and backup/restore strictly isolated', () async {
      const module = NotebooksModule(catalog: nexNotebookCatalog);
      final rootStore = NexModuleStore(harness.services, module.id);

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
      final journal = await createNotebookBook(
        rootStore,
        catalog: nexNotebookCatalog,
        name: 'ژورنال شبانه',
        familyId: 'personal_journals',
        templateKey: 'five_minutes',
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
      final journalStore = NotebookBookStore(
        rootStore,
        bookId: journal.id,
        familyId: journal.familyId,
      );

      // Save distinct photos in each Tailoring notebook.
      final tempDir = Directory.systemTemp.createTempSync('nb_p2_photos_');
      addTearDown(() => tempDir.deleteSync(recursive: true));
      final src1 = File(p.join(tempDir.path, 'suit.png'))
        ..writeAsBytesSync([1, 2, 3, 4, 5]);
      final src2 = File(p.join(tempDir.path, 'dress.png'))
        ..writeAsBytesSync([9, 8, 7, 6, 5]);
      final photo1 = await store1.saveModulePhoto(src1.path);
      final photo2 = await store2.saveModulePhoto(src2.path);
      expect(photo1, isNotNull);
      expect(photo2, isNotNull);
      expect(photo1, isNot(photo2));

      // Write pages with the SAME record id 'order-1' in both Tailoring books
      // and distinct fitting + delivery reminders in the future.
      final future = DateTime.now().add(const Duration(days: 10));
      final fit1 = future.toIso8601String().substring(0, 10);
      final deliv1 = future
          .add(const Duration(days: 3))
          .toIso8601String()
          .substring(0, 10);
      final fit2 = future
          .add(const Duration(days: 5))
          .toIso8601String()
          .substring(0, 10);
      final deliv2 = future
          .add(const Duration(days: 8))
          .toIso8601String()
          .substring(0, 10);

      final tailoringTpl = nexNotebookCatalog
          .entryFor('orders_projects', 'tailoring')!
          .template;

      final body1 = <String, Object?>{
        'template': 'tailoring',
        'person': 'سارا',
        'style': 'کت و شلوار',
        'photo': photo1,
        'measured': DateTime.now().toIso8601String().substring(0, 10),
        'fitting': fit1,
        'delivery': deliv1,
        'remind': true,
        'reminderLead': 'at',
        'reminderFields': ['fitting', 'delivery'],
      };
      final body2 = <String, Object?>{
        'template': 'tailoring',
        'person': 'مینا',
        'style': 'پیراهن مجلسی',
        'photo': photo2,
        'measured': DateTime.now().toIso8601String().substring(0, 10),
        'fitting': fit2,
        'delivery': deliv2,
        'remind': true,
        'reminderLead': 'at',
        'reminderFields': ['fitting', 'delivery'],
      };

      await store1.put('page', 'order-1', body1);
      await store2.put('page', 'order-1', body2);
      await journalStore.put('page', 'entry-1', {
        'template': 'five_minutes',
        'date': fit1,
        'grateful': 'آرامش شبانه',
      });

      // Verify strict record isolation.
      final pages1 = await store1.list('page');
      final pages2 = await store2.list('page');
      final pagesJ = await journalStore.list('page');
      expect(pages1.map((r) => r.body['style']), ['کت و شلوار']);
      expect(pages2.map((r) => r.body['style']), ['پیراهن مجلسی']);
      expect(pagesJ.map((r) => r.body['grateful']), ['آرامش شبانه']);

      // Arm multi-due reminders independently in both Tailoring books.
      await armNotebookReminders(store1, tailoringTpl, pages1.single, fa);
      await armNotebookReminders(store2, tailoringTpl, pages2.single, fa);

      final rem1 = await store1.list('__reminder');
      final rem2 = await store2.list('__reminder');
      expect(rem1, hasLength(2));
      expect(rem2, hasLength(2));
      expect(plugin.pending, hasLength(4));

      // keepUp renews both books independently without collisions.
      await module.keepUp(rootStore, fa);
      expect(await store1.list('__reminder'), hasLength(2));
      expect(await store2.list('__reminder'), hasLength(2));
      expect(plugin.pending, hasLength(4));

      // dues returns items from both Tailoring books.
      final dues = await module.dues(
        rootStore,
        DateTime.now(),
        future.add(const Duration(days: 15)),
      );
      expect(dues.length, greaterThanOrEqualTo(4));

      // Backup & Restore onto a completely fresh library.
      final backupDir = Directory.systemTemp.createTempSync('nb_p2_bak_');
      final restoreDir = Directory.systemTemp.createTempSync('nb_p2_res_');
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

      // Verify restored DB + media files preserve books, isolation & photo bytes.
      final freshDb = NexDatabase.open(freshDbPath);
      addTearDown(freshDb.close);
      final restoredReminders = freshDb.db.select(
        "SELECT id FROM module_records WHERE module = 'notebooks' "
        "AND kind = '__reminder'",
      );
      expect(
        restoredReminders.map((row) => row['id']),
        unorderedEquals([
          for (final reminder in rem1) 'b:${tailor1.id}:${reminder.id}',
          for (final reminder in rem2) 'b:${tailor2.id}:${reminder.id}',
        ]),
      );
      final restoredPhoto1 = File(p.join(freshMedia.path, photo1!));
      final restoredPhoto2 = File(p.join(freshMedia.path, photo2!));
      expect(restoredPhoto1.existsSync(), isTrue);
      expect(restoredPhoto2.existsSync(), isTrue);
      expect(restoredPhoto1.readAsBytesSync(), [1, 2, 3, 4, 5]);
      expect(restoredPhoto2.readAsBytesSync(), [9, 8, 7, 6, 5]);

      // Deleting Tailoring 1 removes only Tailoring 1's pages & reminders,
      // leaving Tailoring 2 and Journal untouched.
      final oldScheduled = Set<int>.of(plugin.pending);
      final oldReminders = {
        for (final record in await store1.list('__reminder'))
          record.id: record.body,
      };
      await expectLater(
        deleteNotebookBook(_FailingNotebookDeleteStore(rootStore), tailor1),
        throwsStateError,
      );
      expect(await listNotebookBooks(rootStore), hasLength(3));
      expect(await store1.list('page'), hasLength(1));
      expect(plugin.pending, oldScheduled);
      expect({
        for (final record in await store1.list('__reminder'))
          record.id: record.body,
      }, oldReminders);

      await deleteNotebookBook(rootStore, tailor1);
      final remainingBooks = await listNotebookBooks(rootStore);
      expect(remainingBooks.map((b) => b.name).toSet(), {
        'کارگاه ۲',
        'ژورنال شبانه',
      });
      expect(await store1.list('page'), isEmpty);
      expect(await store1.list('__reminder'), isEmpty);
      expect(await store2.list('page'), hasLength(1));
      expect(await store2.list('__reminder'), hasLength(2));
      expect(await journalStore.list('page'), hasLength(1));
      expect(plugin.pending, hasLength(2));
    });
  });
}
