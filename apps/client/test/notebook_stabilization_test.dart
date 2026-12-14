import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nex_client/modules/module_api.dart';
import 'package:nex_client/modules/orders_projects/module.dart';
import 'package:nex_client/platform/reminders.dart';
import 'package:nex_client/platform/tools_for_assistant.dart';
import 'package:nex_client/widgets/module_peek.dart';
import 'package:nex_client/widgets/notebooks/notebook_screen.dart';
import 'package:path/path.dart' as p;

import 'support/nex_harness.dart';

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
  int? failNextId;

  @override
  dynamic noSuchMethod(Invocation invocation) {
    final id = invocation.namedArguments[#id] as int?;
    switch (invocation.memberName) {
      case #initialize:
        return Future<bool?>.value(true);
      case #zonedSchedule:
        if (id == failNextId) {
          failNextId = null;
          return Future<void>.error(StateError('Test scheduling failure'));
        }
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

void main() {
  group('notebook reminders stabilization', () {
    late NexTestHarness harness;
    late AppLocalizations en;
    late AppLocalizations fa;
    late NotebookTemplate tailoring;
    late _FakeNotificationPlugin plugin;

    setUp(() async {
      NexReminders.debugSupported = true;
      plugin = _FakeNotificationPlugin();
      harness = await NexTestHarness.create(
        name: 'nb_stab_',
        reminders: NexReminders(plugin: plugin),
      );
      await harness.preferences.setModuleOn('orders_projects', true);
      en = await AppLocalizations.delegate.load(const Locale('en'));
      fa = await AppLocalizations.delegate.load(const Locale('fa'));
      tailoring = const OrdersProjectsModule().templates.firstWhere(
        (t) => t.key == 'tailoring',
      );
    });

    tearDown(() async {
      NexReminders.debugSupported = null;
      await harness.dispose();
    });

    test('recording date today does not suppress fitting and delivery reminders; both arm independently', () async {
      final store = NexModuleStore(harness.services, 'orders_projects');
      final now = DateTime(2027, 4, 1, 10, 0);
      final page = ModuleRecord(
        module: 'orders_projects',
        kind: 'page',
        id: 't1',
        body: {
          'template': 'tailoring',
          'person': 'Mina',
          'measured': '2027-04-01',
          'fitting': '2027-04-06',
          'delivery': '2027-04-12',
          'remind': true,
          'reminderLead': 'at',
          'reminderFields': ['fitting', 'delivery'],
        },
        updatedAt: now,
      );

      final schedule = notebookReminderSchedule(tailoring, page.body, now: now);
      expect(schedule.length, 2);
      expect(schedule.map((e) => e.fieldKey), ['fitting', 'delivery']);
      expect(schedule[0].at, DateTime(2027, 4, 6, 9));
      expect(schedule[1].at, DateTime(2027, 4, 12, 9));

      await store.put('page', 't1', page.body);
      expect(
        await armNotebookReminders(store, tailoring, page, en, now: now),
        isTrue,
      );
      final armed = await store.list('__reminder');
      expect(
        armed.map((r) => r.id),
        unorderedEquals(['page:t1:fitting:at', 'page:t1:delivery:at']),
      );
      final fittingAlarm = armed.firstWhere(
        (r) => r.id == 'page:t1:fitting:at',
      );
      final deliveryAlarm = armed.firstWhere(
        (r) => r.id == 'page:t1:delivery:at',
      );
      expect(fittingAlarm.body['body'], contains('Fitting'));
      expect(deliveryAlarm.body['body'], contains('Delivery'));

      // Deselecting fitting clears only fitting and keeps delivery intact.
      final deliveryOnly = ModuleRecord(
        module: 'orders_projects',
        kind: 'page',
        id: 't1',
        body: {
          ...page.body,
          'reminderFields': ['delivery'],
        },
        updatedAt: now,
      );
      await store.put('page', 't1', deliveryOnly.body);
      expect(
        await armNotebookReminders(
          store,
          tailoring,
          deliveryOnly,
          en,
          now: now,
        ),
        isTrue,
      );
      expect((await store.list('__reminder')).map((r) => r.id), [
        'page:t1:delivery:at',
      ]);

      // Once fitting passes, re-arming both keeps delivery independent.
      final afterFitting = DateTime(2027, 4, 7, 10, 0);
      await store.put('page', 't1', page.body);
      expect(
        await armNotebookReminders(
          store,
          tailoring,
          page,
          en,
          now: afterFitting,
        ),
        isTrue,
      );
      expect((await store.list('__reminder')).map((r) => r.id), [
        'page:t1:delivery:at',
      ]);

      // Clearing auto reminders removes multi-due 4-part keys as well.
      await clearNotebookAutoReminders(store, 't1');
      expect(await store.list('__reminder'), isEmpty);
    });

    for (final existingAuto in [false, true]) {
      test(
        'partial scheduling failure rolls back new alarms and preserves existing plan (automatic: $existingAuto)',
        () async {
          const module = 'orders_projects';
          const id = 'partial';
          final store = NexModuleStore(harness.services, module);
          final now = DateTime.now().add(const Duration(days: 1));
          String day(int offset) =>
              notebookDateText(now.add(Duration(days: offset)));
          final record = ModuleRecord(
            module: module,
            kind: 'page',
            id: id,
            body: {
              'template': 'tailoring',
              'person': 'Sara',
              'measured': day(0),
              'fitting': day(2),
              'delivery': day(4),
              'remind': true,
            },
            updatedAt: now,
          );
          await store.put('page', id, record.body);
          if (existingAuto) {
            expect(
              await armNotebookReminders(
                store,
                tailoring,
                record,
                en,
                now: now,
              ),
              isTrue,
            );
          } else {
            expect(
              await store.setReminder(
                'page:$id',
                sourceKind: 'page',
                sourceId: id,
                at: now.add(const Duration(days: 1)),
                title: 'Keep me',
                body: 'Manual reminder',
              ),
              isTrue,
            );
          }
          final before = {
            for (final alarm in await store.list('__reminder'))
              alarm.id: alarm.body,
          };
          expect(before, hasLength(existingAuto ? 2 : 1));
          final pendingBefore = {...plugin.pending};
          final revised = ModuleRecord(
            module: module,
            kind: 'page',
            id: id,
            body: {...record.body, 'fitting': day(3), 'delivery': day(5)},
            updatedAt: now,
          );
          await store.put('page', id, revised.body);
          plugin.failNextId = NexModuleAlarms.moduleId(
            module,
            'page:$id:delivery:at',
          );
          expect(
            await armNotebookReminders(store, tailoring, revised, en, now: now),
            isFalse,
          );
          expect(plugin.failNextId, isNull);
          expect(plugin.pending, pendingBefore);
          expect({
            for (final alarm in await store.list('__reminder'))
              alarm.id: alarm.body,
          }, before);
        },
      );
    }

    test('archiving clears both automatic and manual reminders; restoring re-arms once without duplicates', () async {
      final store = NexModuleStore(harness.services, 'orders_projects');
      final now = DateTime(2027, 4, 1, 10, 0);
      final active = ModuleRecord(
        module: 'orders_projects',
        kind: 'page',
        id: 't2',
        body: {
          'template': 'tailoring',
          'person': 'Neda',
          'measured': '2027-04-01',
          'fitting': '2027-04-06',
          'delivery': '2027-04-12',
          'remind': true,
          'reminderLead': '1d',
        },
        updatedAt: now,
      );
      await store.put('page', 't2', active.body);
      expect(
        await armNotebookReminders(store, tailoring, active, fa, now: now),
        isTrue,
      );
      // Simulate an existing manual reminder alongside automatic ones.
      await store.setReminder(
        'page:t2',
        sourceKind: 'page',
        sourceId: 't2',
        at: DateTime(2027, 4, 5, 11),
        title: 'خیاطی',
        body: 'ندای دستی',
      );
      expect((await store.list('__reminder')).length, 3);

      // Archive: both automatic and manual reminders must be cleared.
      final archived = ModuleRecord(
        module: 'orders_projects',
        kind: 'page',
        id: 't2',
        body: {...active.body, 'archived': true},
        updatedAt: now,
      );
      await store.put('page', 't2', archived.body);
      expect(
        await armNotebookReminders(store, tailoring, archived, fa, now: now),
        isTrue,
      );
      expect(await store.list('__reminder'), isEmpty);

      // Restore: re-arms each due date once; repeated arming never duplicates.
      await store.put('page', 't2', active.body);
      expect(
        await armNotebookReminders(store, tailoring, active, fa, now: now),
        isTrue,
      );
      await store.put('page', 't2', active.body);
      expect(
        await armNotebookReminders(store, tailoring, active, fa, now: now),
        isTrue,
      );
      final restored = await store.list('__reminder');
      expect(
        restored.map((r) => r.id),
        unorderedEquals(['page:t2:fitting:1d', 'page:t2:delivery:1d']),
      );
    });

    testWidgets(
      'tailoring editor handles multiple due dates without crashing and archive/restore syncs reminders',
      (tester) async {
        final store = NexModuleStore(harness.services, 'orders_projects');
        final today = DateTime.now();
        final fitting = today.add(const Duration(days: 5));
        final delivery = today.add(const Duration(days: 10));
        await tester.runAsync(() async {
          await store.put('page', 't_ui', {
            'template': 'tailoring',
            'person': 'Roya',
            'measured': notebookDateText(today),
            'fitting': notebookDateText(fitting),
            'delivery': notebookDateText(delivery),
            'remind': true,
            'reminderLead': 'at',
          });
          await armNotebookReminders(
            store,
            tailoring,
            (await store.list('page')).single,
            en,
          );
        });
        expect(
          (await tester.runAsync(() => store.list('__reminder')))!
              .map((r) => r.id),
          unorderedEquals(['page:t_ui:fitting:at', 'page:t_ui:delivery:at']),
        );

        await tester.pumpWidget(
          _host(
            const OrdersProjectsModule().pagesScreen(
              store,
              template: 'tailoring',
              record: 't_ui',
            ),
          ),
        );
        await tester.pumpAndSettle();

        // Both due-field chips appear without throwing plan.single StateError.
        expect(
          find.byKey(const ValueKey('notebook-reminder-field-fitting')),
          findsOneWidget,
        );
        expect(
          find.byKey(const ValueKey('notebook-reminder-field-delivery')),
          findsOneWidget,
        );

        // Archive from editor menu -> reminders cleared immediately.
        await tester.tap(find.byKey(const ValueKey('notebook-archive')));
        await tester.pump();
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 80)),
        );
        await tester.pump(const Duration(milliseconds: 300));
        expect(await tester.runAsync(() => store.list('__reminder')), isEmpty);

        // Reopen archived page and restore -> both reminders re-armed once.
        await tester.pumpWidget(
          KeyedSubtree(
            key: const ValueKey('reopen-archived'),
            child: _host(
              const OrdersProjectsModule().pagesScreen(
                store,
                template: 'tailoring',
                record: 't_ui',
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const ValueKey('notebook-archive')));
        await tester.pump();
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 80)),
        );
        await tester.pump(const Duration(milliseconds: 300));
        expect(
          (await tester.runAsync(() => store.list('__reminder')))!
              .map((r) => r.id),
          unorderedEquals(['page:t_ui:fitting:at', 'page:t_ui:delivery:at']),
        );
      },
    );
  });

  group(
    'client date filtering and upcoming appointments without visitDate',
    () {
      test('notebookRecordDay, notebookVisitIsUpcoming, and notebookVisitsByClient resolve template dateKey', () {
        final tailoring = const OrdersProjectsModule().templates.firstWhere(
          (t) => t.key == 'tailoring',
        );
        final lookup = {tailoring.key: tailoring};
        final now = DateTime(2027, 4, 10);

        final past = ModuleRecord(
          module: 'orders_projects',
          kind: 'page',
          id: 'p_past',
          body: {
            'template': 'tailoring',
            'person': {'id': 'c1', 'name': 'Sara'},
            'measured': '2027-04-02',
          },
          updatedAt: DateTime(2027, 4, 20),
        );
        final future = ModuleRecord(
          module: 'orders_projects',
          kind: 'page',
          id: 'p_future',
          body: {
            'template': 'tailoring',
            'person': {'id': 'c1', 'name': 'Sara'},
            'measured': '2027-04-18',
          },
          updatedAt: DateTime(2027, 4, 1),
        );
        final dueOnly = ModuleRecord(
          module: 'orders_projects',
          kind: 'page',
          id: 'p_due',
          body: {
            'template': 'tailoring',
            'person': {'id': 'c1', 'name': 'Sara'},
            'delivery': '2027-04-25',
          },
          updatedAt: DateTime(2027, 4, 1),
        );

        expect(
          notebookRecordDay(past.body, template: tailoring),
          DateTime(2027, 4, 2),
        );
        expect(
          notebookRecordDay(dueOnly.body, template: tailoring),
          DateTime(2027, 4, 25),
        );
        expect(
          notebookVisitIsUpcoming(past.body, now, template: tailoring),
          isFalse,
        );
        expect(
          notebookVisitIsUpcoming(future.body, now, template: tailoring),
          isTrue,
        );
        expect(
          notebookVisitIsUpcoming(dueOnly.body, now, template: tailoring),
          isTrue,
        );

        final client = ModuleRecord(
          module: 'orders_projects',
          kind: 'client',
          id: 'c1',
          body: {
            'person': {'id': 'c1', 'name': 'Sara'},
          },
          updatedAt: now,
        );
        final grouped = notebookVisitsByClient(
          [past, future, dueOnly],
          clients: [client],
          templates: lookup,
        );
        expect(grouped['id:c1']!.map((r) => r.id), [
          'p_due',
          'p_future',
          'p_past',
        ]);
      });
    },
  );

  group('due labels for custom notebooks and custom due fields', () {
    late NexTestHarness harness;

    setUp(() async {
      harness = await NexTestHarness.create(name: 'nb_due_lbl_');
    });

    tearDown(() => harness.dispose());

    testWidgets(
      'custom notebook and custom due field keep localized labels in ModuleDue, ModulePeek, and assistant context',
      (tester) async {
        final module = const OrdersProjectsModule();
        final store = NexModuleStore(harness.services, module.id);
        final customTemplate = await putNotebookPersonal(
          store,
          name: 'Studio',
          nameFa: 'استودیو',
          titleKey: 'title',
          fields: const [
            NotebookField('title', 'Title', 'عنوان', required: true),
            NotebookField(
              'reviewDue',
              'Client review',
              'بازبینی مشتری',
              input: NotebookInput.date,
              due: true,
            ),
          ],
        );
        final dueDay = DateTime.now().add(const Duration(days: 3));
        await store.put('page', 'c1', {
          'template': customTemplate.key,
          'title': 'Logo pack',
          'reviewDue': notebookDateText(dueDay),
        });

        final dues = await module.dues(
          store,
          DateTime.now().subtract(const Duration(days: 1)),
          DateTime.now().add(const Duration(days: 14)),
        );
        expect(dues.length, 1);
        expect(dues.single.kind, '${customTemplate.key}.reviewDue');
        expect(dues.single.labelEn, 'Client review');
        expect(dues.single.labelFa, 'بازبینی مشتری');
        // Static dueLabel does not know custom templates, so ModuleDue carries it.
        final en = await AppLocalizations.delegate.load(const Locale('en'));
        expect(module.dueLabel(en, dues.single.kind), isNull);

        // ModulePeek renders the custom due label (Persian).
        await tester.pumpWidget(
          _host(
            Scaffold(
              body: ModulePeek(
                module: module,
                services: harness.services,
                preferences: harness.preferences,
              ),
            ),
            locale: const Locale('fa'),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.textContaining('بازبینی مشتری'), findsOneWidget);

        // Assistant context falls back to labelEn for non-private dues too.
        final summary = nexToolsContext([
          NexToolReport(
            id: 'custom',
            title: 'Studio',
            dues: [
              ModuleDue(
                id: 'd1',
                recordKind: 'page',
                recordId: 'c1',
                at: dueDay,
                title: 'Logo pack',
                kind: 'custom_studio.reviewDue',
                labelEn: 'Client review',
                labelFa: 'بازبینی مشتری',
              ),
            ],
            dueLabel: (_) => null,
          ),
        ], DateTime.now());
        expect(summary, contains('Logo pack (Client review)'));
      },
    );
  });

  group('module photo resolution after restore', () {
    late NexTestHarness harness;

    setUp(() async {
      harness = await NexTestHarness.create(name: 'nb_photo_open_');
    });

    tearDown(() => harness.dispose());

    test('modulePhotoPath opens restored owned photos across modules and rejects external/arbitrary paths', () {
      final mediaDir = harness.services.mediaDir;
      const orderPhoto =
          'module-orders_projects-01960000-0000-7000-8000-000000000010.png';
      const bookCover =
          'module-my_library-01960000-0000-7000-8000-000000000011.jpg';
      File(p.join(mediaDir, orderPhoto)).writeAsBytesSync([1, 2, 3]);
      File(p.join(mediaDir, bookCover)).writeAsBytesSync([4, 5, 6]);
      File(p.join(mediaDir, 'plain.jpg')).writeAsBytesSync([7, 8, 9]);

      final orders = NexModuleStore(harness.services, 'orders_projects');
      final library = NexModuleStore(harness.services, 'my_library');

      expect(orders.modulePhotoPath(orderPhoto), isNotNull);
      expect(library.modulePhotoPath(bookCover), isNotNull);
      // External URL, arbitrary path, plain name, and cross-module file are rejected.
      expect(library.modulePhotoPath('https://example.org/a.jpg'), isNull);
      expect(library.modulePhotoPath('/tmp/a.jpg'), isNull);
      expect(library.modulePhotoPath('plain.jpg'), isNull);
      expect(library.modulePhotoPath(orderPhoto), isNull);
    });
  });
}
