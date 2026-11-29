import 'package:nex_client/modules/module_api.dart';

import 'account_model.dart';

/// The Security toolbox in the shared shapes (`docs/18-module-kit.md`,
/// "Shared across modules").
class SecurityShared {
  /// One line about an account checklist, in the person's own words; null to
  /// keep a record that is not a readable checklist (an unreadable one, or
  /// one never saved) out of any later summary.
  ///
  /// The line is the alias alone. How many checks are done is the module's
  /// own business, and what the alias names is the person's, so no count and
  /// nothing else is offered here. Account aliases are private.
  static ModuleSummary? summarize(ModuleRecord record) {
    final account = SecurityAccount.fromRecord(record);
    if (record.kind != 'account' || !account.valid) return null;
    return ModuleSummary(title: account.label, private: true);
  }
}
