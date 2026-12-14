import 'package:flutter/material.dart';
import 'package:nex_ui/nex_ui.dart';

import 'module_dates.dart';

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

  @override
  bool get listedInModules => false;

  List<NotebookTemplate> get templates => const [];
  bool get sharedClients => false;

  /// The templates as this person has made them — built-ins with their
  /// overrides applied, personal notebooks following. This is the list every
  /// part of the module that reads records resolves through: the screen, the
  /// dues, the reminder pass. A module that only ever says [templates] still
  /// works, and sees exactly the built-ins.
  Future<List<NotebookTemplate>> effectiveTemplates(NexModuleStore store) =>
      notebookEffectiveTemplates(templates, store);

  /// The shared shelf this module's own home opens at one notebook — the
  /// pages of [template], and the editor of [record] when the home sends the
  /// person straight to a page (the empty string for one that does not exist
  /// yet). A module's home gathers its own readings; the records stay the
  /// shared engine's to list, edit and archive, so nothing is listed twice
  /// and no editor is written twice.
  NotebookScreen pagesScreen(
    NexModuleStore store, {
    String? template,
    String? record,
    String? initialStatus,
  }) => NotebookScreen(
    store: store,
    templates: templates,
    strings: strings,
    icon: icon,
    sharedClients: sharedClients,
    hue: hue,
    openTemplate: template,
    openRecord: record,
    initialStatus: initialStatus,
  );

  /// Opens [page] the way the shared screens open their own: the calendar
  /// setting travels with it, so a module's home and the pages it opens read
  /// the same dates. A page that shows no amounts keeps no privacy to carry.
  static Future<T?> pushNotebookPage<T>(BuildContext context, Widget page) {
    final solar = NexModuleCalendar.solarOf(context);
    return Navigator.of(context).push(
      NexPageRoute<T>(
        builder: (_) => NexModuleCalendar(solar: solar, child: page),
      ),
    );
  }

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
