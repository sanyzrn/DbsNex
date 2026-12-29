import 'package:flutter/material.dart';
import 'package:nex_client/modules/module_api.dart';

import 'medicine_reminders.dart';
import 'medicine_screen.dart';
import 'medicine_strings.dart';
import 'medicine_models.dart';
import 'medicine_shared.dart';
import 'medicine_schedule.dart';
import 'medicine_glance.dart';

/// Medicine cabinet — a stored module, one folder wide.
///
/// Everything about adding, removing, keeping or deleting its data is done
/// by [NexStoredModule]; this class is its id, its look and its screen.
class MedicineModule extends NexStoredModule {
  const MedicineModule();

  @override
  String get id => 'medicine';

  @override
  IconData get icon => Icons.medication_outlined;

  @override
  NexHue get hue => NexHue.rose;

  @override
  NexModuleStrings get strings => medicineStrings;

  @override
  Widget screen(NexModuleStore store) => MedicineScreen(store: store);

  /// Keeps the reminders ahead when Nex starts and comes back, whether or
  /// not the cabinet is opened (2.8.4).
  @override
  Future<void> keepUp(NexModuleStore store, AppLocalizations l10n) async =>
      MedicineReminders.plan(store, await store.list('medicine'), l10n);

  @override
  Future<List<ModuleDue>> dues(
    NexModuleStore store,
    DateTime from,
    DateTime to,
  ) async {
    // A dose that was not marked before today is not a task left to do: the
    // home screen's dates start today for doses (2.8.5), while a box's
    // expiry still counts from [from].
    final today = DateTime.now();
    final start = DateTime(today.year, today.month, today.day);
    return [
      for (final due in MedicineShared(
        medicines: await store.list(MedicineModels.medicine),
        doses: await store.list(MedicineModels.dose),
        boxes: await store.list(MedicineModels.box),
      ).duesBetween(from, to))
        if (due.kind != 'dose' || !due.at.isBefore(start)) due,
    ];
  }

  @override
  Future<List<ModuleDue>> monthDues(
    NexModuleStore store,
    DateTime from,
    DateTime to,
    DateTime now,
  ) async {
    final (medicines, doses, boxes) = await (
      store.list(MedicineModels.medicine),
      store.list(MedicineModels.dose),
      store.list(MedicineModels.box),
    ).wait;
    final today = DateTime(now.year, now.month, now.day);
    final shared = MedicineShared(
      medicines: medicines,
      doses: doses,
      boxes: boxes,
    );
    final result = [
      for (final due in shared.duesBetween(from, to))
        if (due.kind != 'dose' || !due.at.isBefore(today)) due,
    ];
    // Use recorded slots, not the current routine, for earlier dates.
    if (!from.isBefore(today)) return result;
    final ids = medicines.map((m) => m.id).toSet();
    final seen = <String>{};
    for (final log in doses) {
      final key = MedicineShared.answeredKey(log);
      if (key == null || !seen.add(key)) continue;
      final id = MedicineModels.readString(log.body, 'medicineId');
      final day = MedicineModels.readDate(log.body, 'at')?.toLocal();
      if (day == null || !ids.contains(id) || !day.isBefore(today)) continue;
      final slot = key.split('|').last;
      final at = MedicineSchedule.at(day, slot);
      if (at == null || at.isBefore(from) || at.isAfter(to)) continue;
      result.add(
        ModuleDue(
          id: 'dose:$key',
          recordKind: MedicineModels.medicine,
          recordId: id,
          at: at,
          title: '',
          kind: 'dose',
          private: true,
          done: true,
        ),
      );
    }
    return result;
  }

  @override
  Future<ModuleGlance?> glance(
    NexModuleStore store,
    AppLocalizations l10n,
    DateTime now,
  ) => medicineGlance(store, l10n, now);
}
