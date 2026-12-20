import 'package:flutter/material.dart';
import 'package:nex_client/modules/module_api.dart';

import 'screen.dart';
import 'strings.dart';

class DamavandModule extends NexStoredModule {
  const DamavandModule();

  /// This scene stores no records. Unknown records have no public summary.
  static ModuleSummary? summarize(ModuleRecord record) => null;

  @override
  String get id => 'damavand';

  @override
  IconData get icon => Icons.landscape_rounded;

  @override
  NexHue get hue => NexHue.sky;

  @override
  NexModuleStrings get strings => damavandStrings;

  @override
  Widget screen(NexModuleStore store) => const DamavandScreen();

  @override
  Future<ModuleGlance?> glance(
    NexModuleStore store,
    AppLocalizations l10n,
    DateTime now,
  ) async => ModuleGlance(
    headline: strings.text(l10n, 'tagline'),
    detail: strings.text(l10n, 'point1'),
  );
}
