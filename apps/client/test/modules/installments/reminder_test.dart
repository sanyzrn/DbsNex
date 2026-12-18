import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nex_client/l10n/app_localizations.dart';
import 'package:nex_client/modules/installments/dues.dart';
import 'package:nex_client/modules/installments/reminders.dart';
import 'package:nex_client/modules/installments/repository.dart';
import 'package:nex_client/modules/installments/strings.dart';
import 'package:nex_client/modules/installments/model.dart';
import 'package:nex_client/modules/module_api.dart';

import '../../support/nex_harness.dart';
import 'fixtures.dart';

void main() {
  final l10n = lookupAppLocalizations(const Locale('en'));

  test('the default plan is the due day and two days before, at nine', () {
    final record = purchase(
      remind: true,
      rows: [rowBody('r1', 100000, due: '2026-02-10')],
    );
    final standing = record.standing('r1', DateTime(2026, 2, 1));
    final plan = instalmentAlarmPlan(record, standing, DateTime(2026, 2, 1));
    expect(plan, hasLength(2));
    expect(plan[0].type, 'due');
    expect(plan[0].days, 2);
    expect(plan[0].at, DateTime(2026, 2, 8, 9));
    expect(plan[1].days, 0);
    expect(plan[1].at, DateTime(2026, 2, 10, 9));
  });

  test('a deadline adds its own alarms unless it shares the due day', () {
    final record = purchase(
      remind: true,
      remindDeadline: true,
      rows: [rowBody('r1', 100000, due: '2026-02-10', deadline: '2026-02-15')],
    );
    final standing = record.standing('r1', DateTime(2026, 2, 1));
    final plan = instalmentAlarmPlan(record, standing, DateTime(2026, 2, 1));
    expect(plan.where((a) => a.type == 'deadline'), hasLength(2));
    expect(plan.where((a) => a.type == 'due'), hasLength(2));

    final sameDay = purchase(
      remind: true,
      remindDeadline: true,
      rows: [rowBody('r1', 100000, due: '2026-02-10', deadline: '2026-02-10')],
    );
    final same = instalmentAlarmPlan(
      sameDay,
      sameDay.standing('r1', DateTime(2026, 2, 1)),
      DateTime(2026, 2, 1),
    );
    expect(same.where((a) => a.type == 'deadline'), isEmpty);
    expect(same, hasLength(2));
  });

  test('a paid, cancelled or archived row asks for no alarm', () {
    final paid = purchase(
      remind: true,
      rows: [rowBody('r1', 100000, due: '2026-02-10')],
      events: [eventBody('e1', 'r1', 'payment', '2026-01-01', amount: 100000)],
    );
    expect(
      instalmentAlarmPlan(
        paid,
        paid.standing('r1', DateTime(2026, 2, 1)),
        DateTime(2026, 2, 1),
      ),
      isEmpty,
    );
    final archived = purchase(
      remind: true,
      archived: true,
      rows: [rowBody('r1', 100000, due: '2026-02-10')],
    );
    expect(
      instalmentAlarmPlan(
        archived,
        archived.standing('r1', DateTime(2026, 2, 1)),
        DateTime(2026, 2, 1),
      ),
      isEmpty,
    );
  });

  test('past alarms are dropped rather than scheduled late', () {
    final record = purchase(
      remind: true,
      rows: [rowBody('r1', 100000, due: '2026-02-10')],
    );
    final plan = instalmentAlarmPlan(
      record,
      record.standing('r1', DateTime(2026, 2, 11)),
      DateTime(2026, 2, 11),
    );
    expect(plan, isEmpty);
  });

  group('reconciliation', () {
    late NexTestHarness h;
    late NexModuleStore store;
    setUp(() async {
      h = await NexTestHarness.create(name: 'installments_rem_');
      store = NexModuleStore(h.services, 'installments');
    });
    tearDown(() => h.dispose());

    Future<void> seed(String key, String rowId) =>
        h.services.worker.modulePut('installments', '__reminder', key, {
          'sourceKind': 'purchase',
          'sourceId': 'p1',
          'at': DateTime.now().add(const Duration(days: 3)).toIso8601String(),
          'title': 'My Installments',
          'body': 'An instalment is due.',
        });

    test('a row that no longer needs an alarm loses its old ones', () async {
      await seed('instalment:r1:due:0', 'r1');
      await seed('instalment:r1:deadline:0', 'r1');
      final repo = InstallmentRepository(store);
      await repo.save(purchase(), l10n: l10n);
      expect(await store.list('__reminder'), isEmpty);
    });

    test('a full payment removes the row alarms', () async {
      await seed('instalment:r1:due:0', 'r1');
      await seed('instalment:r1:due:2', 'r1');
      final repo = InstallmentRepository(store);
      var record = await repo.save(
        purchase(rows: [rowBody('r1', 100000, due: '2026-02-10')]),
        l10n: l10n,
      );
      record = await repo.addEvent(
        record,
        InstalmentEvent(
          id: 'e1',
          rowId: 'r1',
          kind: 'payment',
          day: DateTime(2026, 1, 1),
          amountRial: BigInt.from(100000),
        ),
        l10n: l10n,
      );
      expect(record.standing('r1', DateTime(2026, 2, 1)).isPaid, isTrue);
      expect(await store.list('__reminder'), isEmpty);
    });

    test('a reschedule drops the alarms for the old date', () async {
      await seed('instalment:r1:due:0', 'r1');
      final repo = InstallmentRepository(store);
      var record = await repo.save(
        purchase(
          remind: true,
          rows: [rowBody('r1', 100000, due: '2026-02-10')],
        ),
        l10n: l10n,
      );
      record = await repo.addEvent(
        record,
        InstalmentEvent(
          id: 'e1',
          rowId: 'r1',
          kind: 'reschedule',
          day: DateTime(2026, 1, 1),
          newDue: DateTime(2026, 3, 10),
        ),
        l10n: l10n,
      );
      expect(
        record.standing('r1', DateTime(2026, 2, 1)).due,
        DateTime(2026, 3, 10),
      );
      expect(await store.list('__reminder'), isEmpty);
    });

    test('a reminder failure keeps the saved record', () async {
      final repo = InstallmentRepository(store);
      await repo.save(
        purchase(
          remind: true,
          rows: [rowBody('r1', 100000, due: '2027-02-10')],
        ),
        l10n: l10n,
      );
      expect(await store.list('purchase'), hasLength(1));
      expect(repo.lastReminderOk, isFalse);
    });

    test('renew withdraws an alarm whose row is gone', () async {
      await seed('instalment:gone:due:0', 'gone');
      await renewInstallments(store, l10n);
      expect(await store.list('__reminder'), isEmpty);
    });
  });
  test(
    'a return clears the due and deadline alarms for cancelled rows',
    () async {
      final store = _AlarmStore();
      final repo = InstallmentRepository(store);
      final today = DateTime.now();
      final due = instalmentDayKey(today.add(const Duration(days: 14)));
      final deadline = instalmentDayKey(today.add(const Duration(days: 20)));
      var record = await repo.save(
        purchase(
          remind: true,
          remindDeadline: true,
          rows: [
            rowBody('r1', 100000, due: due, deadline: deadline),
            rowBody('r2', 100000, due: due),
          ],
          events: [
            eventBody(
              'p',
              'r1',
              'payment',
              instalmentDayKey(today),
              amount: 40000,
            ),
          ],
        ),
        l10n: l10n,
      );
      expect(await store.list('__reminder'), hasLength(6));
      record = await repo.recordReturn(
        record,
        day: today,
        rowId: 'r2',
        reduction: BigInt.from(100000),
        l10n: l10n,
      );
      expect(await store.list('__reminder'), hasLength(4));
      record = await repo.recordReturn(
        record,
        day: today,
        cancelOpen: true,
        l10n: l10n,
      );
      expect(record.isCancelled('r1'), isTrue);
      expect(record.standing('r1', today).paid, BigInt.from(40000));
      expect(await store.list('__reminder'), isEmpty);
      await renewInstallments(store, l10n);
      expect(await store.list('__reminder'), isEmpty);
    },
  );

  test(
    'links, mode changes, deletion, undo and recovery hand off one debt',
    () async {
      final store = _AlarmStore();
      final repo = InstallmentRepository(store);
      final today = DateTime.now();
      final due = instalmentDayKey(today.add(const Duration(days: 14)));
      final p = await repo.save(
        purchase(remind: true, rows: [rowBody('shared', 100, due: due)]),
        l10n: l10n,
      );

      Future<void> expectDebt(String id, int amount) async {
        final records = [
          ...await store.list('purchase'),
          ...await store.list('statement'),
        ];
        final debt = InstallmentDues.fromRecords(records, today: today);
        expect(debt.lines().single.remaining, BigInt.from(amount));
        expect(
          debt.duesBetween(today, DateTime.parse(due)).single.recordId,
          id,
        );
        final alarms = await store.list('__reminder');
        expect(alarms.map((alarm) => alarm.body['sourceId']), [id, id]);
        expect(
          alarms.every((alarm) => alarm.id.contains(':shared:due:')),
          isTrue,
        );
        expect(
          alarms.every(
            (alarm) =>
                alarm.body['body'] ==
                installmentsStrings.text(l10n, 'reminderBodyPrivate'),
          ),
          isTrue,
        );
      }

      await expectDebt(p.id, 100);
      var bill = await repo.save(
        InstalmentRecord('s1', 'statement', {
          ...statementBody(
            mode: 'reconcile',
            linkedPurchaseIds: ['p1'],
            rows: [rowBody('shared', 200, due: due)],
          ),
          'remind': true,
        }),
        l10n: l10n,
      );
      Future<void> updateBill(Map<String, Object?> changes) async {
        bill = await repo.save(
          InstalmentRecord(bill.id, bill.kind, {...bill.raw, ...changes}),
          expected: bill.raw,
          l10n: l10n,
        );
      }

      await expectDebt(p.id, 100);
      await updateBill({'mode': 'debt'});
      await expectDebt(bill.id, 200);

      await updateBill({'linkedPurchaseIds': <String>[]});
      expect(
        (await store.list('__reminder')).map((r) => r.body['sourceId']),
        unorderedEquals(['p1', 'p1', 's1', 's1']),
      );
      await updateBill({
        'linkedPurchaseIds': ['p1'],
      });
      await expectDebt(bill.id, 200);

      final removed = await repo.delete(bill, l10n: l10n);
      await expectDebt(p.id, 100);
      await repo.restore(bill.kind, bill.id, removed, l10n: l10n);
      await expectDebt(bill.id, 200);

      await store.put('purchase', p.id, {...p.raw, 'archived': true});
      await store.put('__reminder', 'instalment:shared:due:0', {
        'sourceKind': p.kind,
        'sourceId': p.id,
      });
      await renewInstallments(store, l10n);
      await expectDebt(bill.id, 200);

      await updateBill({'mode': 'reconcile'});
      await expectDebt(p.id, 100);
      expect((await store.get(p.kind, p.id))!['archived'], isFalse);

      final saved = await repo.delete(p, l10n: l10n);
      expect(await store.list('__reminder'), isEmpty);
      await repo.restore(p.kind, p.id, saved, l10n: l10n);
      await expectDebt(p.id, 100);
    },
  );
}

class _AlarmStore implements NexModuleStore {
  final Map<(String, String), ModuleRecord> _records = {};
  int _nextId = 0;

  @override
  String newId() => 'event-${_nextId++}';

  @override
  String get module => 'installments';

  @override
  Future<List<ModuleRecord>> list(String kind) async =>
      _records.values.where((record) => record.kind == kind).toList();

  @override
  Future<Map<String, Object?>?> get(String kind, String id) async =>
      _records[(kind, id)]?.body;

  @override
  Future<void> put(String kind, String id, Map<String, Object?> body) async {
    _records[(kind, id)] = ModuleRecord(
      module: module,
      kind: kind,
      id: id,
      body: body,
      updatedAt: DateTime.now(),
    );
  }

  @override
  Future<void> deleteRecords(List<({String kind, String id})> records) async {
    for (final record in records) {
      _records.remove((record.kind, record.id));
    }
  }

  @override
  Future<bool> setReminder(
    String key, {
    required String sourceKind,
    required String sourceId,
    required DateTime at,
    required String title,
    required String body,
  }) async {
    final source = await get(sourceKind, sourceId);
    if (source == null || source['archived'] == true) return false;
    await put('__reminder', key, {
      'sourceKind': sourceKind,
      'sourceId': sourceId,
      'at': at.toUtc().toIso8601String(),
      'title': title,
      'body': body,
    });
    return true;
  }

  @override
  Future<void> clearReminder(String key) async {
    _records.remove(('__reminder', key));
  }

  @override
  Future<void> withdrawReminder(String key) => clearReminder(key);

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
