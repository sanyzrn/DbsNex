import 'package:flutter/material.dart';
import 'package:nex_data/nex_data.dart' show ModuleRecord;

import 'module_notebooks.dart';
import 'nex_module_store.dart';

// --- The person's own templates (2.9.18) --------------------------------

/// The kind the stored customizations live under, one record a notebook
/// that has been made the person's own: an override record ("custom:{key}")
/// carries the fields the built-in's form now has; a personal record (a
/// uuid id) carries a whole notebook of its own, born from a duplicate or
/// from nothing. Like every module record they ride in every backup.
const notebookTemplateKind = 'tpl';

/// Record-body keys owned by the notebook engine itself — custom field IDs
/// must never collide with these, or a person's own field could overwrite a
/// page's template marker, archive state, reminder choice, follow-up clear
/// marker, or course identity.
const notebookReservedFieldKeys = <String>{
  'template',
  'archived',
  'remind',
  'reminderLead',
  'reminderFields',
  'cycleCleared',
  'rhythmDueClearedFor',
  'courseId',
  'id',
  'kind',
  'recordId',
  'clientPerson',
  'usedPreviousDetails',
  'reminderChoice',
  'bookingClientId',
};

/// Generates a unique, valid, collision-safe key for a custom field from its
/// label, guaranteed to match `^[a-zA-Z][a-zA-Z0-9_]{0,39}$` and never clash
/// with [taken] or [reserved].
String notebookCustomFieldKey(
  String label, {
  required Set<String> taken,
  Set<String> reserved = notebookReservedFieldKeys,
}) {
  final cleaned = label
      .trim()
      .toLowerCase()
      .replaceAll(RegExp(r'[^a-z0-9_]+'), '_')
      .replaceAll(RegExp(r'^_+|_+$'), '');
  var base = cleaned;
  if (base.isEmpty || !RegExp(r'^[a-z]').hasMatch(base)) {
    base = base.isEmpty ? 'field' : 'f_$base';
  }
  if (base.length > 32) {
    base = base.substring(0, 32).replaceAll(RegExp(r'_+$'), '');
    if (base.isEmpty) base = 'field';
  }
  if (reserved.contains(base)) {
    base = 'custom_$base';
    if (base.length > 32) {
      base = base.substring(0, 32).replaceAll(RegExp(r'_+$'), '');
    }
  }
  final blocked = {...taken, ...reserved};
  var key = base;
  for (var n = 2; blocked.contains(key); n++) {
    final suffix = '_$n';
    final stem = base.length + suffix.length <= 40
        ? base
        : base.substring(0, 40 - suffix.length);
    key = '$stem$suffix';
  }
  return key;
}

/// Generates a unique, valid key for a custom choice option, never colliding
/// with [taken].
String notebookCustomOptionKey(
  String label, {
  required Set<String> taken,
  int index = 0,
}) {
  final cleaned = label
      .trim()
      .toLowerCase()
      .replaceAll(RegExp(r'[^a-z0-9_]+'), '_')
      .replaceAll(RegExp(r'^_+|_+$'), '');
  var base = cleaned;
  if (base.isEmpty || !RegExp(r'^[a-z]').hasMatch(base)) {
    base = 'o${index + 1}';
  }
  if (base.length > 32) {
    base = base.substring(0, 32).replaceAll(RegExp(r'_+$'), '');
    if (base.isEmpty) base = 'o${index + 1}';
  }
  var key = base;
  for (var n = 2; taken.contains(key); n++) {
    final suffix = '_$n';
    final stem = base.length + suffix.length <= 40
        ? base
        : base.substring(0, 40 - suffix.length);
    key = '$stem$suffix';
  }
  return key;
}

/// A field as a stored customization writes it. Every property the shared
/// form reads is kept, so a record decodes into exactly what was arranged —
/// and a built-in's field, serialized or not, stays byte-identical in its
/// label and input because the override record is the only copy once it
/// exists.
Map<String, Object?> notebookFieldToMap(NotebookField field) => {
  'key': field.key,
  'en': field.en,
  'fa': field.fa,
  'input': field.input.name,
  if (field.required) 'required': true,
  if (field.featured) 'featured': true,
  if (field.due) 'due': true,
  if (field.hidden) 'hidden': true,
  if (field.visibleForStatus != null)
    'visibleForStatus': field.visibleForStatus,
  if (field.requiredForStatus != null)
    'requiredForStatus': field.requiredForStatus,
  if (field.options.isNotEmpty)
    'options': [
      for (final option in field.options)
        {'key': option.key, 'en': option.en, 'fa': option.fa},
    ],
  if (field.columns.isNotEmpty)
    'columns': [for (final column in field.columns) notebookFieldToMap(column)],
};

/// The inputs a person's own field may be given. Rows stay a built-in's
/// alone — a person's own table wants its own editor, and that is a change
/// for another day, not a silent half of one.
const notebookCustomFieldInputs = {
  NotebookInput.text,
  NotebookInput.notes,
  NotebookInput.person,
  NotebookInput.date,
  NotebookInput.time,
  NotebookInput.count,
  NotebookInput.money,
  NotebookInput.choice,
  NotebookInput.checks,
  NotebookInput.reference,
  NotebookInput.photo,
};

/// One stored field back again — null when it is not a field a record could
/// be trusted with (an unknown input, a key that could collide, a nameless
/// label), because a customization that cannot be honored is dropped
/// rather than half-applied.
NotebookField? notebookFieldFromMap(Object? raw) {
  if (raw is! Map) return null;
  final key = notebookText(raw['key']);
  final en = notebookText(raw['en']);
  final fa = notebookText(raw['fa']);
  // The keys the shared engine already keeps are camelCase — `visitDate`,
  // `amountRial` — so a stored field accepts exactly those letters, and
  // nothing a JSON key could not safely be.
  if (!RegExp(r'^[a-zA-Z][a-zA-Z0-9_]{0,39}$').hasMatch(key)) return null;
  if (en.isEmpty || fa.isEmpty) return null;
  final input = NotebookInput.values.where(
    (value) => value.name == raw['input'],
  );
  if (input.isEmpty) return null;
  final options = [
    for (final option in raw['options'] is List ? raw['options'] as List : [])
      if (notebookText(option is Map ? option['key'] : null).isNotEmpty)
        NotebookOption(
          notebookText(option['key']),
          notebookText(option['en']).isEmpty
              ? notebookText(option['key'])
              : notebookText(option['en']),
          notebookText(option['fa']).isEmpty
              ? notebookText(option['key'])
              : notebookText(option['fa']),
        ),
  ];
  final columns = [
    for (final column in raw['columns'] is List ? raw['columns'] as List : [])
      ?notebookFieldFromMap(column),
  ].nonNulls.toList();
  return NotebookField(
    key,
    en,
    fa,
    input: input.single,
    required: raw['required'] == true,
    featured: raw['featured'] == true,
    visibleForStatus: raw['visibleForStatus'] is String
        ? raw['visibleForStatus'] as String
        : null,
    requiredForStatus: raw['requiredForStatus'] is String
        ? raw['requiredForStatus'] as String
        : null,
    options: options,
    columns: columns,
    due: raw['due'] == true,
    hidden: raw['hidden'] == true,
  );
}

List<NotebookField>? notebookFieldsFromMaps(Object? raw) {
  if (raw is! List) return null;
  final fields = [for (final entry in raw) ?notebookFieldFromMap(entry)]
      .nonNulls
      .toList();
  // One key twice is one field remembered twice — a record could not say
  // which — so the whole customization is refused, not the loser kept.
  if (fields.length != raw.length) return null;
  if ({for (final field in fields) field.key}.length != fields.length) {
    return null;
  }
  return fields;
}

/// The built-in's form as the person has arranged it: hidden fields kept,
/// custom ones added, the order theirs. Writes the override record the
/// shared screens read back.
Future<void> putNotebookOverride(
  NexModuleStore store,
  NotebookTemplate base,
  List<NotebookField> fields,
) => store.put(notebookTemplateKind, 'custom:${base.key}', {
  'base': base.key,
  'fields': [for (final field in fields) notebookFieldToMap(field)],
});

Future<void> clearNotebookOverride(
  NexModuleStore store,
  NotebookTemplate base,
) => store.delete(notebookTemplateKind, 'custom:${base.key}');

/// A personal notebook of the person's own: born from [base] when there is
/// one to be born from (its shell — icon, noun, dates, finished states —
/// comes with it) or from nothing. Its key is its record id, and its pages
/// keep that key as their `template`, so it is a notebook in every place a
/// built-in is one.
Future<NotebookTemplate> putNotebookPersonal(
  NexModuleStore store, {
  required String name,
  required String nameFa,
  required List<NotebookField> fields,
  required String titleKey,
  String? dateKey,
  String? statusKey,
  NotebookTemplate? base,
}) async {
  final key = 'user:${store.newId()}';
  final body = <String, Object?>{
    'personal': true,
    if (base != null) 'base': base.key,
    'name': name,
    'nameFa': nameFa,
    'titleKey': titleKey,
    'dateKey': ?dateKey,
    'statusKey': ?statusKey,
    'fields': [for (final field in fields) notebookFieldToMap(field)],
  };
  await store.put(notebookTemplateKind, key, body);
  return _notebookPersonalTemplate(key, body, base);
}

NotebookTemplate _notebookPersonalTemplate(
  String key,
  Map<String, Object?> body,
  NotebookTemplate? base,
) {
  final fields =
      notebookFieldsFromMaps(body['fields']) ?? const <NotebookField>[];
  final titleKey = notebookText(body['titleKey']);
  return NotebookTemplate(
    0,
    key,
    notebookText(body['name']).isEmpty
        ? (base?.en ?? 'My notebook')
        : notebookText(body['name']),
    notebookText(body['nameFa']).isEmpty
        ? (base?.fa ?? 'دفتر من')
        : notebookText(body['nameFa']),
    titleKey: fields.any((field) => field.key == titleKey) || titleKey.isEmpty
        ? (titleKey.isEmpty ? fields.firstOrNull?.key ?? '' : titleKey)
        : fields.firstOrNull?.key ?? '',
    dateKey: fields
        .where((field) => field.key == notebookText(body['dateKey']))
        .firstOrNull
        ?.key,
    statusKey: fields
        .where((field) => field.key == notebookText(body['statusKey']))
        .firstOrNull
        ?.key,
    finished: base?.finished ?? const [],
    ordered: base?.ordered ?? const [],
    orderAmounts: base?.orderAmounts ?? false,
    repeatVisitFields: base?.repeatVisitFields,
    retainHiddenInput: base?.retainHiddenInput ?? false,
    views: base?.views ?? const [],
    cycle: base?.cycle,
    icon: base?.icon ?? Icons.menu_book_outlined,
    noun:
        base?.noun ??
        const NotebookNoun(
          one: (en: 'page', fa: 'برگه'),
          fresh: (en: 'New page', fa: 'برگهٔ تازه'),
          editing: (en: 'Edit page', fa: 'ویرایش برگه'),
          create: (en: 'Save new page', fa: 'ثبت برگهٔ تازه'),
          update: (en: 'Update page', fa: 'به‌روزرسانی برگه'),
          none: (en: 'No pages to show', fa: 'برگه‌ای برای نمایش نیست'),
        ),
    fields: fields,
  );
}

/// The built-ins with the person's own layered over them: an override
/// replaces the form of its built-in — in place, so the landing and every
/// rule the module already has keep their order — and personal notebooks
/// follow, in the order they were made. A record that cannot be honored is
/// quietly skipped, the way a template is bigger than any one record of it.
Future<List<NotebookTemplate>> notebookEffectiveTemplates(
  List<NotebookTemplate> builtIn,
  NexModuleStore store,
) async =>
    notebookMergeTemplates(builtIn, await store.list(notebookTemplateKind));

List<NotebookTemplate> notebookMergeTemplates(
  List<NotebookTemplate> builtIn,
  List<ModuleRecord> custom,
) {
  final byKey = {for (final template in builtIn) template.key: template};
  final overridden = <String, List<NotebookField>>{};
  final personal = <NotebookTemplate>[];
  for (final record in custom) {
    final body = record.body;
    if (body['personal'] == true) {
      final template = _notebookPersonalTemplate(
        record.id,
        body,
        body['base'] is String ? byKey[body['base']] : null,
      );
      if (template.fields.isNotEmpty && template.titleKey.isNotEmpty) {
        personal.add(template);
      }
      continue;
    }
    final base = body['base'] is String ? byKey[body['base'] as String] : null;
    if (base != null) {
      final fields = notebookFieldsFromMaps(body['fields']);
      // The title has to survive the arrangement or the records lose the
      // only key they are known by; a customization that drops it is not a
      // customization, it is a corruption, and it is not applied.
      if (fields != null && fields.any((field) => field.key == base.titleKey)) {
        overridden[base.key] = _mergeOverrideFields(base, fields);
      }
    }
  }
  return [
    for (final template in builtIn)
      overridden[template.key] != null
          ? NotebookTemplate.rewrite(template, fields: overridden[template.key])
          : template,
    ...personal,
  ];
}

/// Merges a stored override with the current built-in fields of [base]:
/// - Preserves the person's field order, hidden choices (for hideable fields),
///   custom fields, and field IDs.
/// - Refreshes built-in field definitions (labels, options, columns, status
///   rules) from [base] so updates carry through.
/// - Appends any built-in fields added in newer versions of Nex that the older
///   override did not yet know about, so older overrides never hide new
///   built-in fields.
List<NotebookField> _mergeOverrideFields(
  NotebookTemplate base,
  List<NotebookField> overrideFields,
) {
  final baseByKey = {for (final field in base.fields) field.key: field};
  final seen = <String>{};
  final merged = <NotebookField>[];
  bool hideable(NotebookField field) =>
      !field.required &&
      field.key != base.titleKey &&
      field.key != base.dateKey &&
      field.key != base.statusKey;

  for (final field in overrideFields) {
    seen.add(field.key);
    final builtIn = baseByKey[field.key];
    if (builtIn != null) {
      final hidden = field.hidden && hideable(builtIn);
      merged.add(
        hidden == builtIn.hidden
            ? builtIn
            : NotebookField(
                builtIn.key,
                builtIn.en,
                builtIn.fa,
                input: builtIn.input,
                required: builtIn.required,
                featured: builtIn.featured,
                visibleForStatus: builtIn.visibleForStatus,
                requiredForStatus: builtIn.requiredForStatus,
                options: builtIn.options,
                columns: builtIn.columns,
                due: builtIn.due,
                hidden: hidden,
              ),
      );
    } else {
      merged.add(field);
    }
  }
  for (final builtIn in base.fields) {
    if (!seen.contains(builtIn.key)) {
      merged.add(builtIn);
    }
  }
  return merged;
}
