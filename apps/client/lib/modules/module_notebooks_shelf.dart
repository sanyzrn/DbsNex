import 'package:flutter/material.dart';

import '../l10n/app_localizations.dart';
import '../widgets/notebooks/notebook_screen.dart' show NotebookScreen;
import 'module_notebooks.dart';
import 'module_notebooks_custom.dart';
import 'module_notebooks_reminders.dart';
import 'module_shared.dart';
import 'nex_module_store.dart';
import 'nex_stored_module.dart';

abstract class NotebookShelfModule extends NexStoredModule {
  const NotebookShelfModule();

  List<NotebookTemplate> get templates => const [];
  bool get sharedClients => false;

  /// The templates as this person has made them — built-ins with their
  /// overrides applied, personal notebooks following. This is the list every
  /// part of the module that reads records resolves through: the screen, the
  /// dues, the reminder pass. A module that only ever says [templates] still
  /// works, and sees exactly the built-ins.
  Future<List<NotebookTemplate>> effectiveTemplates(NexModuleStore store) =>
      notebookEffectiveTemplates(templates, store);

  @override
  Widget screen(NexModuleStore store) => NotebookScreen(
    store: store,
    templates: templates,
    strings: strings,
    icon: icon,
    sharedClients: sharedClients,
    hue: hue,
  );

  /// Keeps the reminders the pages stand for armed from the body each has
  /// now — the keepUp contract (2.4.0): a reminder a page changed while the
  /// app was closed is re-read at the moment Nex comes back. Quiet by the
  /// same contract; a page that cannot be armed is left for its own save to
  /// say so.
  @override
  Future<void> keepUp(NexModuleStore store, AppLocalizations l10n) async {
    await renewNotebookReminders(store, templates, l10n);
  }

  @override
  Future<ModuleGlance> glance(
    NexModuleStore store,
    AppLocalizations l10n,
    DateTime now,
  ) async {
    final records = await store.list('page');
    final count = records
        .where((record) => record.body['archived'] != true)
        .length;
    return ModuleGlance(
      headline: strings.text(l10n, 'pageCount', {'count': count}),
    );
  }

  @override
  Future<List<ModuleDue>> dues(
    NexModuleStore store,
    DateTime from,
    DateTime to,
  ) async => notebookDues(
    await store.list('page'),
    await notebookEffectiveTemplates(templates, store),
    from,
    to,
  );

  @override
  String? dueLabel(AppLocalizations l10n, String kind) {
    for (final template in templates) {
      for (final field in template.fields) {
        if (kind == '${template.key}.${field.key}') {
          return l10n.localeName.startsWith('fa') ? field.fa : field.en;
        }
      }
    }
    return null;
  }
}
