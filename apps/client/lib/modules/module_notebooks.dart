/// The shared engine of Nex's notebook modules: the words a template's own
/// family reads, and the shelf module that turns a list of templates into a
/// screen, a glance and dues. The shapes a page is written in live in
/// `notebook_model.dart`; what a saved page carries with it lives in
/// `notebook_records.dart`.
library;

import 'package:flutter/material.dart';
import 'package:nex_core/nex_core.dart' show nexSearchFold;
import 'package:nex_data/nex_data.dart' show ModuleRecord;

import '../l10n/app_localizations.dart';
import 'module_shared.dart';
import 'nex_module_store.dart';
import 'nex_stored_module.dart';
import '../widgets/notebooks/notebook_screen.dart';
import 'notebook_model.dart';
import 'notebook_records.dart';
/// The Persian alphabet, in order, for a list a person scans by name. Code
/// points alone do not read: «و» (0648) sorts after «ه» (0647), and a list
/// starting «هانا، هدیه، ویدا» is one nobody can find a name in.
const _persianAlphabet = {
  0x0622: '\u0001\x01', // آ
  0x0627: '\u0001\x02', // ا
  0x0628: '\u0001\x03', // ب
  0x067E: '\u0001\x04', // پ
  0x062A: '\u0001\x05', // ت
  0x062B: '\u0001\x06', // ث
  0x062C: '\u0001\x07', // ج
  0x0686: '\u0001\x08', // چ
  0x062D: '\u0001\x09', // ح
  0x062E: '\u0001\x0A', // خ
  0x062F: '\u0001\x0B', // د
  0x0630: '\u0001\x0C', // ذ
  0x0631: '\u0001\x0D', // ر
  0x0632: '\u0001\x0E', // ز
  0x0698: '\u0001\x0F', // ژ
  0x0633: '\u0001\x10', // س
  0x0634: '\u0001\x11', // ش
  0x0635: '\u0001\x12', // ص
  0x0636: '\u0001\x13', // ض
  0x0637: '\u0001\x14', // ط
  0x0638: '\u0001\x15', // ظ
  0x0639: '\u0001\x16', // ع
  0x063A: '\u0001\x17', // غ
  0x0641: '\u0001\x18', // ف
  0x0642: '\u0001\x19', // ق
  0x06A9: '\u0001\x1A', // ک
  0x06AF: '\u0001\x1B', // گ
  0x0644: '\u0001\x1C', // ل
  0x0645: '\u0001\x1D', // م
  0x0646: '\u0001\x1E', // ن
  0x0648: '\u0001\x1F', // و
  0x0647: '\u0001\x20', // ه
  0x06CC: '\u0001\x21', // ی
};

/// A name as an alphabetical list orders it. Persian reads in the Persian
/// alphabet whatever way it was spelled (nexSearchFold); Latin reads case
/// folded. Persian names lead a mixed list, the way a Persian dictionary
/// orders its own letters first.
String notebookNameSortKey(String name) {
  final folded = nexSearchFold(name);
  final buffer = StringBuffer();
  for (final letter in folded.runes) {
    final mapped = _persianAlphabet[letter];
    if (mapped != null) {
      buffer.write(mapped);
    } else if (letter < 0x0300) {
      // Latin, digits and punctuation.
      buffer
        ..write('\u0002')
        ..writeCharCode(
          letter >= 0x41 && letter <= 0x5A ? letter + 0x20 : letter,
        );
    } else {
      // Everything else keeps its place after both alphabets.
      buffer
        ..write('\u0003')
        ..writeCharCode(letter);
    }
  }
  return buffer.toString();
}

/// A shared client is an independent record. Each visit stores its stable
/// reference and a readable name, so old visits survive edits and backups.
Future<void> ensureNotebookClient(
  NexModuleStore store,
  Object? person, {
  String? id,
}) async {
  final name = notebookText(person);
  if (name.isEmpty) return;
  final key = id ?? notebookClientId(name);
  if (key.isEmpty) return;
  if (await store.get('client', key) == null) {
    await store.put('client', key, {
      'person': {'id': key, 'name': name},
    });
  }
}

abstract class NotebookShelfModule extends NexStoredModule {
  const NotebookShelfModule();

  List<NotebookTemplate> get templates => const [];
  bool get sharedClients => false;

  /// The templates this person actually sees: the built-ins with their own
  /// tweaks applied (a hidden field stops asking, a made field starts), and
  /// the ones they made from them. Reads the module's own store, so a
  /// duplicate someone created is on the shelf the next time it opens —
  /// everywhere: the landing page, its records' due dates, its summaries.
  Future<List<NotebookTemplate>> effectiveTemplates(NexModuleStore store) async =>
      notebookEffectiveTemplates(templates, await store.list('template'));

  @override
  Widget screen(NexModuleStore store) => NotebookScreen(
    store: store,
    templates: templates,
    strings: strings,
    icon: icon,
    sharedClients: sharedClients,
    hue: hue,
  );

  /// Re-arms every record's reminder after a restart or a resume, the way the
  /// record itself came back: a reminder a person set survives the app going
  /// away, and one whose moment has passed stops ringing without a sound.
  @override
  Future<void> keepUp(NexModuleStore store, AppLocalizations l10n) async {
    final persian = l10n.localeName.startsWith('fa');
    final records = await store.list('page');
    final byKey = {
      for (final template in await effectiveTemplates(store))
        template.key: template,
    };
    for (final record in records) {
      final template = byKey[record.body['template']];
      if (template == null) continue;
      try {
        await armNotebookReminder(
          store,
          template,
          record.body,
          record.id,
          kind: 'page',
          persian: persian,
        );
      } catch (_) {
        // One record's reminder never stops the rest from coming back.
      }
    }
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
    await effectiveTemplates(store),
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

ModuleSummary? summarizeNotebook(
  ModuleRecord record,
  List<NotebookTemplate> templates,
) {
  if (record.body['archived'] == true) return null;
  for (final template in templates) {
    if (record.body['template'] != template.key) continue;
    final title = template.title(record.body);
    return title.isEmpty ? null : ModuleSummary(title: title, private: true);
  }
  return null;
}

List<ModuleDue> notebookDues(
  List<ModuleRecord> records,
  List<NotebookTemplate> templates,
  DateTime from,
  DateTime to, {
  String kind = 'page',
}) {
  final first = DateTime(from.year, from.month, from.day);
  final last = DateTime(to.year, to.month, to.day);
  final byKey = {for (final template in templates) template.key: template};
  return [
    for (final record in records)
      if (record.body['archived'] != true)
        // A cancelled visit or a no-show is not a due date: its next
        // appointment was called off with it.
        if (notebookVisitNoService(record.body) == null)
          if (byKey[record.body['template']] case final template?)
            if (!template.complete(record.body))
              for (final field in template.fields)
                if (field.due)
                  if (notebookDay(record.body[field.key]) case final day?)
                    if (!day.isBefore(first) && !day.isAfter(last))
                      ModuleDue(
                        id: '${record.id}.${field.key}',
                        recordKind: kind,
                        recordId: record.id,
                        at: day,
                        title: template.title(record.body),
                        kind: '${template.key}.${field.key}',
                        private: true,
                      ),
  ];
}
