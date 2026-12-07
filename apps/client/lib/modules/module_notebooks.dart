import 'package:flutter/material.dart';
import 'package:nex_core/nex_core.dart' show nexSearchFold;
import 'package:nex_data/nex_data.dart' show ModuleRecord;

import '../l10n/app_localizations.dart';
import 'module_shared.dart';
import 'nex_module_store.dart';
import 'nex_stored_module.dart';
import 'nex_module_strings.dart';
import 'money_entry.dart' show nexUngroupMoney;
import '../widgets/notebooks/notebook_screen.dart';

typedef NotebookWords = ({String en, String fa});

NotebookWords notebookWords(String en, String fa) => (en: en, fa: fa);

extension NotebookTranslation on NotebookWords {
  String inContext(BuildContext context) =>
      NexModuleStrings.persian(context) ? fa : en;
}

enum NotebookInput {
  text,
  notes,
  person,
  date,
  time,
  count,
  money,
  choice,
  checks,
  rows,
  reference,
}

class NotebookOption {
  const NotebookOption(this.key, this.en, this.fa);
  final String key;
  final String en;
  final String fa;
  NotebookWords get label => notebookWords(en, fa);
}

class NotebookField {
  const NotebookField(
    this.key,
    this.en,
    this.fa, {
    this.input = NotebookInput.text,
    this.required = false,
    this.featured = false,
    this.visibleForStatus,
    this.requiredForStatus,
    this.options = const [],
    this.columns = const [],
    this.due = false,
  });

  final String key;
  final String en;
  final String fa;
  final NotebookInput input;
  final bool required;
  final bool featured;
  final String? visibleForStatus;
  final String? requiredForStatus;
  final List<NotebookOption> options;
  final List<NotebookField> columns;
  final bool due;
  NotebookWords get label => notebookWords(en, fa);
}

class NotebookTemplate {
  const NotebookTemplate(
    this.number,
    this.key,
    this.en,
    this.fa, {
    required this.titleKey,
    required this.fields,
    this.dateKey,
    this.statusKey,
    this.finished = const [],
    this.ordered = const [],
    this.orderAmounts = false,
    this.repeatVisitFields,
  });

  final int number;
  final String key;
  final String en;
  final String fa;
  final String titleKey;
  final String? dateKey;
  final String? statusKey;
  final List<String> finished;
  final List<NotebookField> fields;
  final List<(String, String)> ordered;
  final bool orderAmounts;
  final List<String>? repeatVisitFields;
  NotebookWords get label => notebookWords(en, fa);
  NotebookField? get status =>
      fields.where((field) => field.key == statusKey).firstOrNull;

  String title(Map<String, Object?> body) => notebookText(body[titleKey]);
  bool shows(NotebookField field, Map<String, Object?> raw) =>
      field.visibleForStatus == null ||
      field.visibleForStatus == raw[statusKey];

  bool complete(Map<String, Object?> body) =>
      finished.contains(body[statusKey]);

  Map<String, NotebookWords> validate(Map<String, Object?> raw) {
    final issues = <String, NotebookWords>{};
    for (final field in fields) {
      if (!shows(field, raw)) continue;
      final value = raw[field.key];
      final error =
          field.requiredForStatus != null &&
              field.requiredForStatus == raw[statusKey] &&
              notebookText(value).isEmpty
          ? notebookWords('Required for this state', 'برای این وضعیت ضروری است')
          : validateNotebookField(field, value);
      if (error != null) issues[field.key] = error;
      if (field.input != NotebookInput.rows) continue;
      final rows = notebookRows(value);
      for (final (index, row) in rows.indexed) {
        if (!notebookHasRow(row, field.columns)) continue;
        for (final column in field.columns) {
          final error = validateNotebookField(column, row[column.key]);
          if (error != null) {
            issues['${field.key}.$index.${column.key}'] = error;
          }
        }
      }
    }
    for (final (first, after) in ordered) {
      final start = notebookText(raw[first]);
      final end = notebookText(raw[after]);
      if (start.isEmpty ||
          end.isEmpty ||
          issues.containsKey(first) ||
          issues.containsKey(after)) {
        continue;
      }
      final a = notebookDay(start)?.toIso8601String() ?? notebookAscii(start);
      final b = notebookDay(end)?.toIso8601String() ?? notebookAscii(end);
      if (b.compareTo(a) < 0) {
        issues[after] = notebookWords(
          'Choose a value on or after the starting value.',
          'مقداری برابر یا بعد از مقدار شروع انتخاب کنید.',
        );
      }
    }
    return issues;
  }

  Map<String, Object?> encode(
    Map<String, Object?> seed,
    Map<String, Object?> raw,
  ) => {
    ...encodeNotebookFields(seed, fields, {
      for (final field in fields)
        if (shows(field, raw)) field.key: raw[field.key],
    }),
    'template': key,
  };
}

Map<String, Object?> notebookMap(Object? value) => value is Map
    ? {
        for (final entry in value.entries)
          if (entry.key is String) entry.key as String: entry.value,
      }
    : {};

List<Map<String, Object?>> notebookRows(Object? value) => value is List
    ? value.whereType<Map<Object?, Object?>>().map(notebookMap).toList()
    : [];

String notebookText(Object? value) => switch (value) {
  String() => value.trim(),
  num() => value.toString(),
  Map() => notebookText(value['name']),
  _ => '',
};

String notebookAscii(String value) =>
    value.replaceAllMapped(RegExp('[۰-۹٠-٩]'), (match) {
      final code = match[0]!.codeUnitAt(0);
      return (code - (code >= 0x6f0 ? 0x6f0 : 0x660)).toString();
    });

DateTime? notebookDay(Object? value) {
  final raw = notebookAscii(notebookText(value)).replaceAll('/', '-');
  if (!RegExp(r'^\d{4}-\d{2}-\d{2}(?:T00:00:00\.000)?$').hasMatch(raw)) {
    return null;
  }
  final date = DateTime.tryParse(raw);
  if (date == null ||
      date.year < 1900 ||
      date.year > 2100 ||
      !date.toIso8601String().startsWith(raw.substring(0, 10))) {
    return null;
  }
  return date;
}

String notebookDateText(DateTime date) =>
    date.toIso8601String().substring(0, 10);

int? _whole(String text, {required bool money}) {
  final value = notebookAscii(money ? nexUngroupMoney(text) : text);
  if (!RegExp(r'^\d+$').hasMatch(value)) return null;
  final parsed = int.tryParse(value);
  return parsed != null && parsed >= 0 && parsed <= 9007199254740991
      ? parsed
      : null;
}

bool notebookHasRow(Map<String, Object?> row, List<NotebookField> columns) =>
    row.entries.any((entry) {
      final isKnown = columns.any((column) => column.key == entry.key);
      return !isKnown ||
          notebookText(entry.value).isNotEmpty ||
          entry.value is List && (entry.value as List).isNotEmpty;
    });

NotebookWords? validateNotebookField(NotebookField field, Object? value) {
  final text = notebookText(value);
  if (field.input == NotebookInput.rows ||
      field.input == NotebookInput.checks) {
    return null;
  }
  if (text.isEmpty) {
    return field.required ? notebookWords('Required', 'ضروری') : null;
  }
  return switch (field.input) {
    NotebookInput.date when notebookDay(text) == null => notebookWords(
      'Choose a valid date.',
      'تاریخ معتبر انتخاب کنید.',
    ),
    NotebookInput.time
        when !RegExp(r'^(?:[01]\d|2[0-3]):[0-5]\d$')
            .hasMatch(notebookAscii(text)) =>
      notebookWords(
        'Enter a time in HH:MM format.',
        'ساعت را به شکل ساعت:دقیقه بنویسید.',
      ),
    NotebookInput.count || NotebookInput.money
        when _whole(text, money: field.input == NotebookInput.money) == null =>
      notebookWords(
        'Enter a whole number of zero or more.',
        'صفر یا عدد صحیح مثبت بنویسید.',
      ),
    NotebookInput.reference
        when text.contains('://') && !_isWebReference(text) =>
      notebookWords(
        'Enter a valid HTTP or HTTPS address.',
        'نشانی معتبر HTTP یا HTTPS بنویسید.',
      ),
    _ => null,
  };
}

bool _isWebReference(String value) {
  final uri = Uri.tryParse(value);
  return uri != null &&
      (uri.scheme == 'https' || uri.scheme == 'http') &&
      uri.host.isNotEmpty &&
      !RegExp(r'\s').hasMatch(value);
}

Map<String, Object?> encodeNotebookFields(
  Map<String, Object?> seed,
  List<NotebookField> fields,
  Map<String, Object?> raw,
) {
  final result = {...seed};
  for (final field in fields) {
    final value = raw[field.key];
    final text = notebookText(value);
    final normalized = switch (field.input) {
      NotebookInput.person =>
        text.isEmpty
            ? null
            : {
                ...notebookMap(seed[field.key]),
                ...notebookMap(value),
                'name': text,
              },
      NotebookInput.date => notebookDay(text)?.toIso8601String(),
      NotebookInput.time => text.isEmpty ? null : notebookAscii(text),
      NotebookInput.money || NotebookInput.count => _whole(
        text,
        money: field.input == NotebookInput.money,
      ),
      NotebookInput.checks => value is List && value.isNotEmpty ? value : null,
      NotebookInput.rows => [
        for (final row in notebookRows(value))
          if (notebookHasRow(row, field.columns))
            encodeNotebookFields(row, field.columns, row),
      ],
      _ => text.isEmpty ? null : text,
    };
    if (normalized == null || normalized is List && normalized.isEmpty) {
      result.remove(field.key);
    } else {
      result[field.key] = normalized;
    }
  }
  return result;
}

({BigInt? total, BigInt? balance}) notebookOrderAmounts(
  Map<String, Object?> body,
) {
  BigInt? number(Object? raw) {
    final parsed = _whole(notebookText(raw), money: true);
    return parsed == null ? null : BigInt.from(parsed);
  }

  BigInt? total = number(body['totalRial']);
  final items = notebookRows(body['items']);
  if (total == null && items.isNotEmpty) {
    final amounts = [
      for (final row in items)
        if (number(row['quantity']) case final quantity?)
          if (number(row['priceRial']) case final price?) quantity * price,
    ];
    if (amounts.length == items.length) {
      total = amounts.fold<BigInt>(BigInt.zero, (sum, amount) => sum + amount);
    }
  }
  final deposit = number(body['depositRial']);
  final payments = notebookRows(body['payments']);
  final paid = [
    ?deposit,
    for (final row in payments) ?number(row['amountRial']),
  ];
  return (
    total: total,
    balance:
        total != null &&
            paid.isNotEmpty &&
            paid.length == payments.length + (deposit == null ? 0 : 1)
        ? total - paid.fold(BigInt.zero, (sum, amount) => sum + amount)
        : null,
  );
}

String notebookClientId(String name) =>
    nexSearchFold(name.trim()).toLowerCase().replaceAll(RegExp(r'\s+'), ' ');

/// A shared client is an independent record. Each visit stores its stable
/// reference and a readable name, so old visits survive edits and backups.
Future<void> ensureNotebookClient(NexModuleStore store, Object? person) async {
  final name = notebookText(person);
  if (name.isEmpty) return;
  final id = notebookClientId(name);
  if (await store.get('client', id) == null) {
    await store.put('client', id, {
      'person': {'id': id, 'name': name},
    });
  }
}

abstract class NotebookShelfModule extends NexStoredModule {
  const NotebookShelfModule();

  List<NotebookTemplate> get templates => const [];
  bool get sharedClients => false;

  @override
  Widget screen(NexModuleStore store) => NotebookScreen(
    store: store,
    templates: templates,
    strings: strings,
    icon: icon,
    sharedClients: sharedClients,
  );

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
  ) async => notebookDues(await store.list('page'), templates, from, to);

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
