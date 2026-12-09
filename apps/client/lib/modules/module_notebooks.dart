import 'package:flutter/material.dart';
import 'package:nex_core/nex_core.dart' show nexSearchFold;
import 'package:nex_data/nex_data.dart' show ModuleRecord;

import '../l10n/app_localizations.dart';
import 'module_dates.dart';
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
      // A field the current state hides is not a field the person cleared:
      // «Five Minutes with Myself» shows the morning half or the evening
      // half, and switching the page from one to the other must not erase
      // what was already written in the half that went out of sight. What
      // is hidden keeps its stored value; it is only ever dropped when the
      // page never had one.
      for (final field in fields)
        field.key: shows(field, raw) ? raw[field.key] : seed[field.key],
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

/// A money figure a record holds, as whole rials — null when the field is
/// empty or holds something that is not a whole number. The one place a
/// screen reads a single stored amount, so a list row and the record itself
/// can never disagree about what was written.
BigInt? notebookMoneyAmount(Object? raw) {
  final parsed = _whole(notebookText(raw), money: true);
  return parsed == null ? null : BigInt.from(parsed);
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
  // Tailoring and confectionery call the agreed total `amountRial` and
  // record only a deposit against it. Reading it last — the manual total
  // and the item sum keep their precedence and their sums — makes the
  // balance those templates already store readable on every screen that
  // reads amounts, without rewriting either field on save.
  total ??= number(body['amountRial']);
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

/// Total, paid and balance, together with the facts behind them — the
/// deposit, the payment rows and where the total came from — through the
/// shared [notebookOrderAmounts] sums, so no screen that tells this story
/// invents its own arithmetic.
typedef NotebookOrderSettlement = ({
  NotebookOrderState state,
  BigInt? total,
  BigInt? paid,
  BigInt? balance,
  BigInt? deposit,
  int paymentRows,
  BigInt? paymentsSum,
  int itemRows,
  bool manualTotal,
  bool amountTotal,
});

NotebookOrderSettlement notebookOrderSettlement(Map<String, Object?> body) {
  BigInt? number(Object? raw) {
    final parsed = _whole(notebookText(raw), money: true);
    return parsed == null ? null : BigInt.from(parsed);
  }

  final (:total, :balance) = notebookOrderAmounts(body);
  final deposit = number(body['depositRial']);
  final payments = notebookRows(body['payments']);
  final amounts = [for (final row in payments) number(row['amountRial'])];
  final paymentsSum = amounts.any((amount) => amount == null)
      ? null
      : amounts.fold<BigInt>(BigInt.zero, (sum, amount) => sum + amount!);
  final paid = total == null || balance == null ? null : total - balance;
  final itemRows = notebookRows(body['items']);
  final itemsPriced =
      itemRows.isNotEmpty &&
      itemRows.every(
        (row) =>
            number(row['quantity']) != null && number(row['priceRial']) != null,
      );
  final state = () {
    if (total == null) {
      // With no total, an empty items table and one with rows are different
      // problems: nothing recorded yet, against rows that cannot be summed.
      return itemRows.isEmpty
          ? NotebookOrderState.noTotal
          : NotebookOrderState.itemsUnpriced;
    }
    if (balance == null) {
      // A null balance with nothing recorded as paid is unpaid; with any
      // payment row present it is unfinished — and saying which is the
      // difference between «nothing to do» and «fix this row».
      return deposit == null && payments.isEmpty
          ? NotebookOrderState.unpaid
          : NotebookOrderState.awaitingAmount;
    }
    if (balance == BigInt.zero) return NotebookOrderState.settled;
    if (balance.isNegative) return NotebookOrderState.overpaid;
    // A balance equal to the whole total is a record that has never been
    // paid, not a partial payment of nothing to show as arithmetic.
    if (paid == BigInt.zero) return NotebookOrderState.unpaid;
    return NotebookOrderState.partial;
  }();
  return (
    state: state,
    total: total,
    paid: paid,
    balance: balance,
    deposit: deposit,
    paymentRows: payments.length,
    paymentsSum: paymentsSum,
    itemRows: itemRows.length,
    manualTotal: number(body['totalRial']) != null,
    // The agreed `amountRial` stands in for the total only where neither
    // a manual total nor a priced item list already does — the same
    // precedence `notebookOrderAmounts` reads them in.
    amountTotal:
        total != null &&
        number(body['totalRial']) == null &&
        !itemsPriced &&
        number(body['amountRial']) != null,
  );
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

/// Used for date-based grouping only. A calendar day does not mark a visit
/// completed. An explicit cancellation or no-show stays outside Upcoming.
bool notebookVisitIsUpcoming(Map<String, Object?> body, DateTime now) {
  final day = notebookDay(body['visitDate']);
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
    hue: hue,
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
