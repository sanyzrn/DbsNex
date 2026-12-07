import 'package:nex_client/modules/module_api.dart';

import 'dues.dart';
import 'strings.dart';

/// The pinned tile and quick view show counts and dates. Amounts and
/// purchase details stay inside the module.
Future<ModuleGlance?> installmentsGlance(
  NexModuleStore store,
  AppLocalizations l10n,
  DateTime now,
) async {
  final records = [
    ...await store.list('purchase'),
    ...await store.list('statement'),
  ];
  final dues = InstallmentDues.fromRecords(records, today: now);
  final lines = dues.lines();
  String t(String key, [Map<String, Object?> args = const {}]) =>
      installmentsStrings.text(l10n, key, args);
  if (lines.isEmpty) return ModuleGlance(headline: t('glanceNone'));
  final overdue = lines.where((l) => l.standing.isOverdue).length;
  final next = lines.first;
  return ModuleGlance(
    headline: overdue > 0
        ? t('glanceLate', {'n': overdue})
        : t('glanceNext', {'when': nexDueWhen(l10n, next.due, now)}),
    detail: t('nextOf', {'n': lines.length}),
    facts: [
      ModuleGlanceFact(
        t('glanceOpen'),
        nexDigits('${lines.length}', persian: l10n.localeName.startsWith('fa')),
      ),
    ],
  );
}
