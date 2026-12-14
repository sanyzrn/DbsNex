import 'package:flutter/material.dart';
import 'package:nex_core/nex_core.dart' show nexSearchFold;
import 'package:nex_data/nex_data.dart' show ModuleRecord;

import 'module_dates.dart';
import 'module_shared.dart';
import 'nex_module_store.dart';
import 'nex_module_strings.dart';
import 'money_entry.dart' show nexUngroupMoney;

part 'module_notebooks_input.dart';

typedef NotebookWords = ({String en, String fa});

NotebookWords notebookWords(String en, String fa) => (en: en, fa: fa);

extension NotebookTranslation on NotebookWords {
  String inContext(BuildContext context) =>
      NexModuleStrings.persian(context) ? fa : en;
}

/// The words one record of a notebook is known by. A salon's page is a
/// «مراجعه», a library's is a «کتاب»: the shared screens say this instead of
/// calling everything a «برگه», so each family reads as its own app and the
/// person can always tell an added record from a changed one.
///
/// Every form is written whole. Persian joins words with an ezafe no stem can
/// supply («مراجعهٔ تازه», never «مراجعه تازه»), so the phrases are the units
/// here, not the words they might be built from.
class NotebookNoun {
  const NotebookNoun({
    required this.one,
    required this.fresh,
    required this.editing,
    required this.create,
    required this.update,
    required this.none,
    this.count = (en: 'pages', fa: 'برگه'),
  });

  /// The record on its own: «مراجعه».
  final NotebookWords one;

  /// The screen of a record that does not exist yet: «مراجعهٔ تازه».
  final NotebookWords fresh;

  /// The screen of a record that does: «ویرایش مراجعه».
  final NotebookWords editing;

  /// The button that saves a first record: «ثبت مراجعهٔ تازه».
  final NotebookWords create;

  /// The button that saves changes to one: «به‌روزرسانی مراجعه».
  final NotebookWords update;

  /// The list with nothing in it: «مراجعه‌ای برای نمایش نیست».
  final NotebookWords none;

  /// How a number of these records is counted: «۲ مراجعه», «۲ کتاب». A
  /// library counted in «برگه» reads as a pile of paper, so each family
  /// says its own word here too.
  final NotebookWords count;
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
  photo,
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
    this.hidden = false,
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

  /// Hidden by the person who uses this notebook, not by the template's own
  /// status rules ([visibleForStatus]): the field stays in the template so
  /// the values a record already holds ride along untouched — hidden is a
  /// way of reading the form, never a way of forgetting the data. A field
  /// that a save needs (required, the title, the date, the state) cannot be
  /// hidden, so a hidden field is always one an empty value survives.
  final bool hidden;
  NotebookWords get label => notebookWords(en, fa);
}

/// One way of reading a notebook's records besides the plain list, and the
/// hook a module uses to offer a way of its own: how the records group.
/// The shared list screen renders every view the same way — bands of a
/// [NotebookGroup], the rows exactly as the list shows them — so a new view
/// is one grouper, never a new screen.
class NotebookViewSpec {
  const NotebookViewSpec(
    this.key,
    this.en,
    this.fa, {
    required this.grouper,
    this.icon = Icons.apps_outlined,
  });

  final String key;
  final String en;
  final String fa;

  /// The mark of the view on the switcher.
  final IconData icon;

  /// The group each record belongs to in this view. Null leaves the record
  /// out of the bands, gathered under the view's own "no date" corner.
  final NotebookGrouper grouper;
  NotebookWords get label => notebookWords(en, fa);
}

/// The group one record belongs to in a grouped view: the band it sits in
/// ([key]), where that band sorts ([order], ascending — the list reads
/// newest first, so a day's order is its date), and the band's own words
/// ([label]) — built at runtime, so a group may name itself with the
/// calendar the person reading it is reading.
typedef NotebookGrouper = NotebookGroup? Function(
  NotebookTemplate template,
  Map<String, Object?> body,
);

class NotebookGroup {
  const NotebookGroup({
    required this.key,
    required this.order,
    required this.label,
  });

  final String key;
  final Comparable<Object> order;
  final String Function(BuildContext context) label;
}

/// The rhythm a record carries in its own fields (2.9.19): the count and
/// the unit a person sets on the record itself — «every 6 months» — the day
/// the rhythm counts from, the due day it moves, and the table each
/// completion is logged to. A template with a rhythm runs on the record's
/// own rhythm, where [NotebookTemplate.cycle] is the one rhythm a template
/// sets once for every record it holds; a notebook keeps one or the other,
/// never both.
///
/// The unit is the choice field's own option key — 'day', 'week', 'month'
/// or 'year' — so each module names the rhythm in its own words while the
/// engine keeps one way of counting it.
class NotebookRhythm {
  const NotebookRhythm({
    required this.every,
    required this.unit,
    required this.from,
    required this.due,
    required this.log,
    this.logDate = 'date',
  });

  /// The count field: every N of the unit, a whole number of one or more.
  final String every;

  /// The choice field whose option keys name the units — 'day', 'week',
  /// 'month', 'year'.
  final String unit;

  /// The day field a completion is dated by — «last done». The rhythm counts
  /// from it, so the next due day always follows the day the work actually
  /// happened, never the day it was written down.
  final String from;

  /// The day field the next turn is booked into — «next due». A due field:
  /// the dues the home screen reads and the reminder the record stands for
  /// both follow it.
  final String due;

  /// The rows field a completion is logged to — the history the rhythm
  /// leaves behind, one row a completion, dated the day the work was done.
  final String log;

  /// The dated column of the log's rows, which the engine writes a
  /// completion's own day into. 'date' unless a module names it otherwise.
  final String logDate;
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
    this.retainHiddenInput = false,
    this.views = const [],
    this.cycle,
    this.rhythm,
    this.icon = Icons.menu_book_outlined,
    this.noun = const NotebookNoun(
      one: (en: 'page', fa: 'برگه'),
      fresh: (en: 'New page', fa: 'برگهٔ تازه'),
      editing: (en: 'Edit page', fa: 'ویرایش برگه'),
      create: (en: 'Save new page', fa: 'ثبت برگهٔ تازه'),
      update: (en: 'Update page', fa: 'به‌روزرسانی برگه'),
      none: (en: 'No pages to show', fa: 'برگه‌ای برای نمایش نیست'),
    ),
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

  /// Ways of reading this notebook's records the module adds to the two the
  /// shared screen offers on its own — a client view, a course view, whatever
  /// the family reads by. Empty for every notebook today; the hook is the
  /// point, not the population of it.
  final List<NotebookViewSpec> views;

  /// Allows a multi-phase form to save text entered before a phase switch.
  /// Other templates continue to keep the stored value for hidden fields.
  final bool retainHiddenInput;

  /// The touch-up rhythm a completed visit of this notebook runs on
  /// (2.9.18): the field the next visit is booked into — the lash fill
  /// three weeks later, the keratin session a month later — and the days
  /// that pass before it. Null for a notebook whose records do not recur.
  final ({String field, int days})? cycle;

  /// The rhythm each record carries in its own fields (2.9.19) — every N
  /// days, months or years, set on the record itself. A maintenance engine
  /// rather than a touch-up: the completion is logged to its history, the
  /// next due day is booked from the day the work happened, and the
  /// reminder follows the due day. Null for a notebook that keeps no such
  /// rhythm; [cycle] and [rhythm] are never both set.
  final NotebookRhythm? rhythm;

  /// What the entry on the module's landing page carries, so each notebook
  /// reads as itself at a glance rather than one line among many.
  final IconData icon;

  /// What one record of this notebook is called, so the shared screens say
  /// «مراجعه» where a visit is meant and «کتاب» where a book is — and say
  /// which of the two the person is looking at.
  final NotebookNoun noun;
  NotebookWords get label => notebookWords(en, fa);
  NotebookField? get status =>
      fields.where((field) => field.key == statusKey).firstOrNull;

  /// The same notebook with the field list a person has made of it — the one
  /// constructor the stored customizations (2.9.18) build from, keeping every
  /// rule the built-in carries: its title key, its dates, its shell.
  factory NotebookTemplate.rewrite(
    NotebookTemplate base, {
    List<NotebookField>? fields,
    String? en,
    String? fa,
    String? titleKey,
    String? dateKey,
    String? statusKey,
  }) => NotebookTemplate(
    base.number,
    base.key,
    en ?? base.en,
    fa ?? base.fa,
    titleKey: titleKey ?? base.titleKey,
    dateKey: dateKey ?? base.dateKey,
    statusKey: statusKey ?? base.statusKey,
    finished: base.finished,
    ordered: base.ordered,
    orderAmounts: base.orderAmounts,
    repeatVisitFields: base.repeatVisitFields,
    retainHiddenInput: base.retainHiddenInput,
    views: base.views,
    cycle: base.cycle,
    rhythm: base.rhythm,
    icon: base.icon,
    noun: base.noun,
    fields: fields ?? base.fields,
  );

  String title(Map<String, Object?> body) => notebookText(body[titleKey]);
  bool shows(NotebookField field, Map<String, Object?> raw) =>
      field.visibleForStatus == null ||
      field.visibleForStatus == raw[statusKey];

  bool complete(Map<String, Object?> body) =>
      finished.contains(body[statusKey]);

  Map<String, NotebookWords> validate(Map<String, Object?> raw) {
    final issues = <String, NotebookWords>{};
    for (final field in fields) {
      if (!shows(field, raw) || field.hidden) continue;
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
        // A field the form showed is written from it; one it did not —
        // hidden by the person's own arrangement, or by the state the
        // record is in — keeps what the record already holds. Hidden is a
        // way of reading a form, never a way of forgetting what it held.
        field.key:
            (shows(field, raw) && !field.hidden) ||
                (retainHiddenInput && raw.containsKey(field.key))
            ? raw[field.key]
            : seed[field.key],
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
  if (RegExp(r'^\d{4}-\d{2}-\d{2}(?:T00:00:00\.000)?$').hasMatch(raw)) {
    final date = DateTime.tryParse(raw);
    if (date != null &&
        date.year >= 1900 &&
        date.year <= 2100 &&
        date.toIso8601String().startsWith(raw.substring(0, 10))) {
      return date;
    }
  }
  // The field itself is on the person's own calendar now: a day typed there
  // («۱۴۰۵/۰۹/۱۴») is the same day as the civil one a record keeps. Stored
  // dates always took the branch above, so nothing recorded ever moves.
  return nexModuleTypedDay(notebookText(value));
}

String notebookDateText(DateTime date) =>
    date.toIso8601String().substring(0, 10);

/// The field whose title is its own date — a journal's way of keeping a
/// page, where the title and the day are one field. Null for a notebook
/// whose title is not a date.
String? notebookTitleDateKey(NotebookTemplate template) {
  for (final field in template.fields) {
    if (field.input != NotebookInput.date) continue;
    if (field.key == template.titleKey) return field.key;
  }
  return null;
}

/// A whole, non-negative number as the shared engine accepts one — money
/// through its grouping commas. The one reader of a stored amount, so a
/// list row and the record itself can never disagree about what was written.
int? notebookWholeRial(String text, {required bool money}) {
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
        when notebookWholeRial(
              text,
              money: field.input == NotebookInput.money,
            ) ==
            null =>
      notebookWords(
        'Enter a whole number of zero or more.',
        'صفر یا عدد صحیح مثبت بنویسید.',
      ),
    NotebookInput.reference || NotebookInput.photo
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
      NotebookInput.money || NotebookInput.count => notebookWholeRial(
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

String notebookClientId(String name) =>
    nexSearchFold(name.trim()).toLowerCase().replaceAll(RegExp(r'\s+'), ' ');

/// The repeatable craft of one visit, as the copy of a new one (2.9.18):
/// the fields the notebook itself marks as repeating — the formula, the
/// colour code, the materials — carried over exactly as they were, and
/// nothing else. A field the person has hidden stays out, the same as it
/// stays out of the form; rows keep their own columns. The dates, the
/// amounts and the photos of the old visit are never among them: a new
/// appointment starts on its own day.
Map<String, Object?> notebookRepeatVisitCopy(
  NotebookTemplate template,
  Map<String, Object?> source,
) => {
  for (final field in template.fields)
    if (!field.hidden &&
        (template.repeatVisitFields ?? const <String>[]).contains(field.key) &&
        source[field.key] != null)
      field.key: field.input == NotebookInput.rows
          ? [
              for (final row in notebookRows(source[field.key])) {...row},
            ]
          : source[field.key],
};

/// The state of an order's money in the words a person reads first: a
/// balance of zero is «settled», a payment with no amount yet is not a
/// smaller number, and «nothing paid yet» is a state, not arithmetic on a
/// total. The list row, the card on the record and the tests all read this
/// one place, so none of them can disagree about what an order is.
enum NotebookOrderState {
  /// No total: no item rows that can be summed and no manual total.
  noTotal,

  /// Item rows exist but at least one is missing a quantity or a price, and
  /// no manual total stands in for them.
  itemsUnpriced,

  /// Nothing is recorded as paid.
  unpaid,

  /// A payment row has no amount yet, so the balance is not knowable.
  awaitingAmount,

  /// Deposit and payments leave part of the total open.
  partial,

  /// The recorded balance is zero.
  settled,

  /// More was recorded as paid than the total asks for.
  overpaid,
}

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

/// The appointment statuses that establish that a service did not happen.
String? notebookVisitNoService(Map<String, Object?> body) =>
    switch (body['status']) {
      'cancelled' => 'cancelledVisit',
      'no_show' => 'missedVisit',
      _ => null,
    };

/// The primary calendar day of a record: its template's [NotebookTemplate.dateKey]
/// (or first due date when none), falling back to `visitDate` without a template.
DateTime? notebookRecordDay(
  Map<String, Object?> body, {
  NotebookTemplate? template,
}) {
  if (template == null) return notebookDay(body['visitDate']);
  if (template.dateKey case final key?) {
    final day = notebookDay(body[key]);
    if (day != null) return day;
  }
  for (final field in template.fields) {
    if (!field.due) continue;
    final day = notebookDay(body[field.key]);
    if (day != null) return day;
  }
  return null;
}

/// Used for date-based grouping only. A calendar day does not mark a visit
/// completed. An explicit cancellation or no-show stays outside Upcoming.
bool notebookVisitIsUpcoming(
  Map<String, Object?> body,
  DateTime now, {
  NotebookTemplate? template,
}) {
  final day = notebookRecordDay(body, template: template);
  return notebookVisitNoService(body) == null &&
      day != null &&
      day.isAfter(DateTime(now.year, now.month, now.day));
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

/// Whether [body] is finished by either [NotebookTemplate.complete] or a
/// checklist-driven delivery step (`tailoring` `deliver`, `confectionery`
/// `delivered`).
bool notebookRecordDone(NotebookTemplate template, Map<String, Object?> body) {
  if (template.complete(body)) return true;
  if (template.key == 'tailoring') {
    final stages = body['stages'];
    return stages is List && stages.contains('deliver');
  }
  if (template.key == 'confectionery') {
    final steps = body['steps'];
    return steps is List && steps.contains('delivered');
  }
  return false;
}

/// Whether [fieldKey]'s due obligation has already been fulfilled via
/// checklist/step completion on [body], even when the record itself does not
/// have a single terminal `statusKey`.
bool notebookDueFieldDone(
  NotebookTemplate template,
  String fieldKey,
  Map<String, Object?> body,
) {
  if (notebookRecordDone(template, body)) return true;
  if (template.key == 'tailoring') {
    final stages = body['stages'];
    return stages is List && fieldKey == 'fitting' && stages.contains('fit');
  }
  if (template.key == 'updo' && fieldKey == 'trialDate') {
    final steps = body['steps'];
    return steps is List &&
        (steps.contains('trial') || steps.contains('finished'));
  }
  return false;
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
                if (field.due && !field.hidden)
                  if (notebookDay(record.body[field.key]) case final day?)
                    if (!day.isBefore(first) && !day.isAfter(last))
                      ModuleDue(
                        id: '${record.id}.${field.key}',
                        recordKind: kind,
                        recordId: record.id,
                        at: day,
                        title: template.title(record.body),
                        kind: '${template.key}.${field.key}',
                        labelEn: field.en,
                        labelFa: field.fa,
                        private: true,
                      ),
  ];
}
