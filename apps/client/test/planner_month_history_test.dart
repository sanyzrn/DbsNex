import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nex_client/l10n/app_localizations.dart';
import 'package:nex_client/modules/medicine/medicine_models.dart';
import 'package:nex_client/modules/nex_module_store.dart';
import 'package:nex_client/modules/module_registry.dart';
import 'package:nex_client/modules/notebooks/notebook_book.dart';
import 'package:nex_client/widgets/planner/planner_module_loader.dart';
import 'package:nex_client/widgets/planner/planner_month_sheet.dart';
import 'package:nex_client/widgets/plan_calendar_model.dart';

import 'support/nex_harness.dart';

void main() {
  testWidgets('a midnight parking expiry must be a timed event', (t) async {
    final h = await NexTestHarness.create();
    addTearDown(h.dispose);
    await h.preferences.setModuleOn('parking', true);
    final store = NexModuleStore(h.services, 'parking');
    final due = DateTime(2026, 1, 21);
    await store.put('session', 'p1', {
      'place': 'Parking A',
      'startedAt': DateTime(2026, 1, 20, 22).toUtc().toIso8601String(),
      'expiresAt': due.toUtc().toIso8601String(),
    });
    final l = await AppLocalizations.delegate.load(const Locale('en'));
    final days = await loadPlannerMonth(
      h.services,
      l,
      from: DateTime(2026, 1),
      to: DateTime(2026, 1, 31),
      now: due.add(const Duration(minutes: 1)),
    );
    final parking = days[due]!.singleWhere(
      (e) => e.moduleDue?.moduleId == 'parking',
    );
    expect(parking.at, due);
    expect(parking.isDateOnly, isFalse);
    expect(parking.isOverdue, isTrue);
  });
  testWidgets('a logged dose today survives a same-day schedule edit', (
    t,
  ) async {
    final h = await NexTestHarness.create();
    addTearDown(h.dispose);
    await h.preferences.setModuleOn('medicine', true);
    final store = NexModuleStore(h.services, 'medicine');
    final date = DateTime(2026, 1, 21);
    await store.put('medicine', 'm', {
      'v': 3,
      'name': 'Private',
      'times': ['08:00'],
    });
    await store.put(
      'dose',
      'd',
      MedicineModels.doseBody(
        medicineId: 'm',
        action: MedicineModels.taken,
        at: DateTime(2026, 1, 21, 8, 15),
        slot: '08:00',
      ),
    );
    final l = await AppLocalizations.delegate.load(const Locale('en'));
    Future<List<PlanAgendaEntry>> items() async {
      final days = await loadPlannerMonth(
        h.services,
        l,
        from: date,
        to: date,
        now: DateTime(2026, 1, 21, 12),
      );
      return (days[date] ?? [])
          .where((e) => e.moduleDue?.moduleId == 'medicine')
          .toList();
    }

    final original = (await items()).single;
    expect(original.at, DateTime(2026, 1, 21, 8));
    expect(original.isDone, isTrue);
    await store.put('medicine', 'm', {
      'v': 3,
      'name': 'Private',
      'times': ['19:00'],
    });
    final after = await items();
    expect(after, hasLength(2));
    expect(
      after.every((e) => e.title.isEmpty && e.moduleDue!.title.isEmpty),
      isTrue,
    );
    expect(after.any((e) => e.at.hour == 19 && !e.isDone), isTrue);
    expect(
      after.any((e) => e.at.hour == 8 && e.isDone),
      isTrue,
      reason: 'the earlier recorded dose must not disappear when editing the routine',
    );
  });
  testWidgets('completed notebook deadlines stay visible in monthly history', (
    t,
  ) async {
    final h = await NexTestHarness.create();
    addTearDown(h.dispose);
    await h.preferences.setModuleOn('notebooks', true);
    final store = NexModuleStore(h.services, 'notebooks');
    final book = await createNotebookBook(
      store,
      catalog: nexNotebookCatalog,
      name: 'Studio',
      familyId: 'orders_projects',
      templateKey: 'tailoring',
    );
    final b = NotebookBookStore(
      store,
      bookId: book.id,
      familyId: book.familyId,
      bookName: book.name,
    );
    final body = <String, Object?>{
      'template': 'tailoring',
      'person': 'Client',
      'measured': '2026-01-03',
      'fitting': '2026-01-13',
      'delivery': '2026-01-25',
      'stages': ['cut', 'sew'],
    };
    await b.put('page', 'p1', body);
    final date = DateTime(2026, 1, 13);
    final l = await AppLocalizations.delegate.load(const Locale('en'));
    Future<List<PlanAgendaEntry>> items() async {
      final days = await loadPlannerMonth(
        h.services,
        l,
        from: DateTime(2026, 1),
        to: DateTime(2026, 1, 31),
        now: DateTime(2026, 1, 14, 12),
      );
      return (days[date] ?? [])
          .where((e) => e.moduleDue?.moduleId == 'notebooks')
          .toList();
    }

    expect(await items(), hasLength(1));
    await b.put('page', 'p1', {
      ...body,
      'stages': ['cut', 'sew', 'fit'],
    });
    final after = await items();
    expect(after, hasLength(1));
    expect(after.single.isDone, isTrue);
    expect(after.single.isOverdue, isFalse);
    expect(after.single.isDateOnly, isTrue);
    expect(after.single.title, isEmpty);
    expect(after.single.moduleDue!.title, isEmpty);

    // Only the delivery still belongs in the actionable daily list.
    final pending = await nexLoadPlanModuleDues(
      h.services,
      l,
      from: DateTime(2026),
      to: DateTime(2026, 1, 31),
    );
    expect(
      pending.where((d) => d.moduleId == 'notebooks').single.at,
      DateTime(2026, 1, 25),
    );
    await b.put('page', 'p1', {
      ...body,
      'stages': ['cut', 'sew', 'fit', 'deliver'],
    });
    expect((await items()).single.isDone, isTrue);
    await b.put('page', 'p1', body);
    expect((await items()).single.isDone, isFalse);
    await b.put('page', 'p1', {...body, 'archived': true});
    expect(await items(), isEmpty);
  });
}
