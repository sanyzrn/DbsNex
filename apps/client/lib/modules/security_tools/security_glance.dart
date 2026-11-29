import 'package:nex_client/modules/module_api.dart';

import 'account_model.dart';
import 'security_strings.dart';

/// The pinned tile and quick view of the Security toolbox (2.8.5): how many
/// accounts still have a step to take; each account's checks done in the
/// quick view — never a password, which the toolbox never keeps.
Future<ModuleGlance?> securityGlance(
  NexModuleStore store,
  AppLocalizations l10n,
  DateTime now,
) async {
  String t(String key, [Map<String, Object?> args = const {}]) =>
      securityStrings.text(l10n, key, args);
  final accounts = (await store.list('account'))
      .map(SecurityAccount.fromRecord)
      .where((a) => a.valid)
      .toList();
  if (accounts.isEmpty) return ModuleGlance(headline: t('glanceEmpty'));
  final open = accounts.where((a) => a.next != null).length;
  // A check the service does not offer is never "not done" by it, so both
  // the bar and each account's counts follow what can still be acted on.
  final reviewable = accounts.fold(0, (sum, a) => sum + a.reviewable);
  final done = accounts.fold(0, (sum, a) => sum + a.done);
  return ModuleGlance(
    headline: switch (open) {
      0 => t('glanceAllDone'),
      1 => t('glanceOpenOne'),
      _ => t('glanceOpen', {'n': open}),
    },
    detail: accounts.length == 1
        ? t('glanceAccountOne')
        : t('glanceAccounts', {'n': accounts.length}),
    progress: reviewable == 0 ? null : done / reviewable,
    facts: [
      for (final a in accounts)
        ModuleGlanceFact(
          a.label,
          a.reviewable == 0
              ? t('glanceReviewed')
              : t('glanceChecks', {'done': a.done, 'total': a.reviewable}),
          strong: a.next != null,
        ),
    ],
  );
}
