import 'package:flutter/material.dart';
import 'package:nex_client/modules/module_api.dart';

import 'dues.dart';
import 'glance.dart';
import 'home.dart';
import 'privacy.dart';
import 'reminders.dart';
import 'strings.dart';

/// **My Installments** — Iranian credit purchases and their statements in
/// one place: every provider, a schedule the person can edit, a due date and
/// a payment deadline kept apart, full/partial/pending payments and
/// reversible adjustments. Bank loans and their instalments stay in Cheques
/// & instalments; this module never reads or moves those records.
class InstallmentsModule extends NexStoredModule {
  const InstallmentsModule();

  @override
  String get id => 'installments';

  @override
  IconData get icon => Icons.calendar_view_month_outlined;

  @override
  NexHue get hue => NexHue.violet;

  @override
  NexModuleStrings get strings => installmentsStrings;

  @override
  Widget screen(NexModuleStore store) =>
      InstallmentPrivacy(child: InstallmentsHome(store: store));

  @override
  Future<void> keepUp(NexModuleStore store, AppLocalizations l10n) =>
      renewInstallments(store, l10n);

  @override
  Future<List<ModuleDue>> dues(
    NexModuleStore store,
    DateTime from,
    DateTime to,
  ) async => InstallmentDues.fromRecords([
    ...await store.list('purchase'),
    ...await store.list('statement'),
  ]).duesBetween(from, to);

  @override
  Future<ModuleGlance?> glance(
    NexModuleStore store,
    AppLocalizations l10n,
    DateTime now,
  ) => installmentsGlance(store, l10n, now);

  @override
  String? dueLabel(AppLocalizations l10n, String kind) =>
      kind == 'instalment' ? installmentsStrings.text(l10n, 'dueKind') : null;
}
