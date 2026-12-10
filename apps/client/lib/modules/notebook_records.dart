/// What one saved page carries with it beyond its fields: the reminder it
/// rings, the counts its list states, the templates its person makes of it,
/// the text it leaves the app as, and the shapes its family reads it
/// through — a book's pages, a session's course, a plant's cycle, a
/// journal's mood. Split from `module_notebooks.dart` (REL-10).
library;

import 'package:nex_core/nex_core.dart' show nexDigits;
import 'package:nex_data/nex_data.dart' show ModuleRecord;

import 'module_dates.dart';
import 'nex_module_store.dart';
import 'notebook_model.dart';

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

// ---------------------------------------------------------------------------
// Reminders
// ---------------------------------------------------------------------------

/// The date a record's reminder hangs from: its own day when it has one, and
/// otherwise the first of the days its notebook marks as due. Null when
/// neither exists — a notebook without a day anywhere has nothing to ring
/// about, and its editor offers no reminder at all.
String? notebookReminderAnchor(NotebookTemplate template) =>
    template.dateKey ??
    template.fields.where((field) => field.due).firstOrNull?.key;

/// The lead a record's reminder is set with: at the moment itself, an hour
/// before it or a day before it. Null when no reminder is set.
String? notebookReminderLead(Map<String, Object?> body) {
  final reminder = notebookMap(body['reminder']);
  if (reminder['on'] == false) return null;
  return switch (reminder['lead']) {
    'at' || 'hour' || 'day' => reminder['lead'] as String,
    _ => null,
  };
}

/// The moment a record's reminder counts from: its anchor day at the time its
/// notebook names, when it names one, and otherwise at nine in the morning —
/// a time a person can act on rather than midnight.
DateTime? notebookReminderMoment(
  NotebookTemplate template,
  Map<String, Object?> body,
) {
  final day = notebookDay(body[notebookReminderAnchor(template)]);
  if (day == null) return null;
  var hour = 9, minute = 0;
  for (final field in template.fields) {
    if (field.input != NotebookInput.time) continue;
    final parts = notebookAscii(notebookText(body[field.key])).split(':');
    final h = parts.length == 2 ? int.tryParse(parts[0]) : null;
    final m = parts.length == 2 ? int.tryParse(parts[1]) : null;
    if (h != null && m != null && h >= 0 && h < 24 && m >= 0 && m < 60) {
      hour = h;
      minute = m;
      break;
    }
  }
  return DateTime(day.year, day.month, day.day, hour, minute);
}

/// When the reminder actually rings, given its lead. Null when the record
/// carries no reminder or no day to hang it from.
DateTime? notebookReminderAt(
  NotebookTemplate template,
  Map<String, Object?> body,
) {
  final lead = notebookReminderLead(body);
  final moment = notebookReminderMoment(template, body);
  if (lead == null || moment == null) return null;
  return switch (lead) {
    'hour' => moment.subtract(const Duration(hours: 1)),
    'day' => moment.subtract(const Duration(days: 1)),
    _ => moment,
  };
}

/// The key one record's reminder is armed under — stable, so arming it again
/// replaces the old alarm instead of ringing twice for the same page.
String notebookReminderKey(String kind, String id) => 'nb:$kind:$id';

/// Arms, re-arms or clears one record's reminder from the body it was saved
/// with. Called after every write, and again by [NotebookShelfModule.keepUp]:
/// a reminder a person set survives a restart the way the record it belongs
/// to does.
Future<bool> armNotebookReminder(
  NexModuleStore store,
  NotebookTemplate template,
  Map<String, Object?> body,
  String id, {
  required String kind,
  required bool persian,
  DateTime? now,
}) async {
  final key = notebookReminderKey(kind, id);
  final at = notebookReminderAt(template, body);
  if (at == null) {
    await store.clearReminder(key);
    return true;
  }
  final today = (now ?? DateTime.now());
  if (!at.isAfter(today)) {
    // A moment already gone by rings for nothing: the alarm comes down, and
    // the record itself still says the day it keeps.
    await store.withdrawReminder(key);
    return true;
  }
  final label = persian ? template.fa : template.en;
  final when = notebookDateText(at);
  final timeKey = template.fields
      .where((field) => field.input == NotebookInput.time)
      .firstOrNull
      ?.key;
  final time = timeKey == null ? '' : notebookText(body[timeKey]);
  return store.setReminder(
    key,
    sourceKind: kind,
    sourceId: id,
    at: at,
    title: label,
    // The record's own words, never a money figure: a notification is read
    // on a lock screen over a shoulder, and the page itself is one tap away.
    body: notebookReminderWords(template, body, when, time, persian),
  );
}

/// What the reminder says: the page's own name and the moment it is about,
/// in the language the app is showing. Amounts stay off the lock screen.
String notebookReminderWords(
  NotebookTemplate template,
  Map<String, Object?> body,
  String day,
  String time,
  bool persian,
) {
  final name = template.title(body);
  final moment = time.isEmpty ? day : '$day $time';
  return '$name — $moment';
}

/// Takes a record's reminder down without conditions — archiving a page
/// means its day no longer rings.
Future<void> withdrawNotebookReminder(
  NexModuleStore store,
  String kind,
  String id,
) => store.clearReminder(notebookReminderKey(kind, id));

// ---------------------------------------------------------------------------
// The counts a notebook states at a glance
// ---------------------------------------------------------------------------

/// What a notebook's headline strip states, counted once from the rows it is
/// looking at. Every number is one the family acts on: the appointments
/// ahead, the orders still owing, the plants past their day. Pure, so a list
/// and its strip can never disagree about the records they share.
class NotebookSummary {
  const NotebookSummary({
    required this.open,
    required this.overdue,
    required this.upcoming,
    required this.finished,
    required this.thisMonth,
    required this.dueSoon,
    required this.streak,
    this.owing,
    this.reading,
    this.toRead,
  });

  /// Records not finished yet, among the rows on screen.
  final int open;

  /// Open records whose nearest due day has already gone by.
  final int overdue;

  /// Records dated from today onwards (a cancelled visit is not one).
  final int upcoming;

  /// Records their notebook counts as finished.
  final int finished;

  /// Records dated in the month the strip is read in.
  final int thisMonth;

  /// Open records falling due within the coming week, today included.
  final int dueSoon;

  /// How many days in a row, ending today or yesterday, hold a record. A
  /// journal's own rhythm, counted in civil days on the reader's calendar.
  final int streak;

  /// Orders: what the open ones still owe, whole rials. Null when no open
  /// order owes anything knowable.
  final BigInt? owing;

  /// Books being read, and waiting to be read, among the rows on screen.
  final int? reading;
  final int? toRead;

  /// Finished against everything on screen, when there is anything to count.
  double? get completionRate =>
      open + finished == 0 ? null : finished / (open + finished);
}

/// Counts a template's rows into a [NotebookSummary]. [rows] are the records
/// the list is showing; [now] and [solar] place "this month" on the reader's
/// own calendar.
NotebookSummary notebookSummaryOf(
  List<ModuleRecord> rows,
  NotebookTemplate template, {
  DateTime? now,
  bool solar = false,
}) {
  final today = DateTime.now();
  final month = NexModuleMonth.of(now ?? today, solar: solar);
  var open = 0, overdue = 0, upcoming = 0, finished = 0, thisMonth = 0;
  var dueSoon = 0;
  BigInt? owing;
  var hasOwing = false;
  var reading = 0, toRead = 0;
  final countsReading = template.statusKey == 'state';
  final days = <DateTime>{};
  for (final record in rows) {
    final body = record.body;
    final done = template.complete(body);
    done ? finished++ : open++;
    final day = notebookDay(body[template.dateKey]);
    if (day != null) {
      final plain = DateTime(day.year, day.month, day.day);
      days.add(plain);
      if (NexModuleMonth.of(plain, solar: solar) == month) thisMonth++;
    }
    if (!done) {
      DateTime? nearest;
      for (final field in template.fields) {
        if (!field.due) continue;
        final due = notebookDay(body[field.key]);
        if (due != null && (nearest == null || due.isBefore(nearest))) {
          nearest = due;
        }
      }
      final plainToday = DateTime(today.year, today.month, today.day);
      if (nearest != null) {
        if (nearest.isBefore(plainToday)) {
          overdue++;
        } else if (nearest.isBefore(plainToday.add(const Duration(days: 7)))) {
          dueSoon++;
        }
      }
      if (day != null &&
          !day.isBefore(DateTime(today.year, today.month, today.day)) &&
          notebookVisitNoService(body) == null) {
        upcoming++;
      }
      if (template.orderAmounts) {
        final settlement = notebookOrderSettlement(body);
        final outstanding = settlement.state == NotebookOrderState.unpaid
            ? settlement.total
            : settlement.balance;
        if (outstanding != null && outstanding > BigInt.zero) {
          owing = (owing ?? BigInt.zero) + outstanding;
          hasOwing = true;
        }
      }
    }
    if (countsReading) {
      switch (notebookText(body['state'])) {
        case 'reading':
          reading++;
        case 'wishlist' || 'queued':
          toRead++;
        default:
          if (notebookText(body['state']).isEmpty &&
              notebookDay(body['started']) != null &&
              notebookDay(body['ended']) == null) {
            reading++;
          }
      }
    }
  }
  // The run of days a journal kept: today's or yesterday's entry keeps it
  // alive, and the first gap ends it.
  var streak = 0;
  final plainToday = DateTime(today.year, today.month, today.day);
  var cursor = days.contains(plainToday)
      ? plainToday
      : days.contains(plainToday.subtract(const Duration(days: 1)))
      ? plainToday.subtract(const Duration(days: 1))
      : null;
  while (cursor != null && days.contains(cursor)) {
    streak++;
    cursor = cursor.subtract(const Duration(days: 1));
  }
  return NotebookSummary(
    open: open,
    overdue: overdue,
    upcoming: upcoming,
    finished: finished,
    thisMonth: thisMonth,
    dueSoon: dueSoon,
    streak: streak,
    owing: hasOwing ? owing : null,
    reading: countsReading ? reading : null,
    toRead: countsReading ? toRead : null,
  );
}

// ---------------------------------------------------------------------------
// Templates a person makes their own
// ---------------------------------------------------------------------------

/// A customizer for one notebook's templates, stored as the module's own
/// records of kind `template`:
///
/// * a tweak of a built-in keeps the built-in's key as its id — the records
///   already saved keep matching, only the fields they offer change;
/// * a duplicate names its own key (`custom-<id>`), so its records are
///   records of it and removing the tweak never touches them.
///
/// The 35 built-ins stay the defaults: with no record, the engine shows
/// exactly what it always did.
class NotebookTemplateSettings {
  const NotebookTemplateSettings({
    required this.key,
    required this.base,
    required this.en,
    required this.fa,
    this.hidden = const <String>{},
    this.extra = const <Map<String, Object?>>[],
  });

  /// Reads one stored record. A body that says nothing (an old record of a
  /// kind that changed shape) is read as a no-op tweak of its base.
  factory NotebookTemplateSettings.of(
    String id,
    Map<String, Object?> body,
  ) => NotebookTemplateSettings(
    key: notebookText(body['key']).isEmpty ? id : notebookText(body['key']),
    base: notebookText(body['base']).isEmpty ? id : notebookText(body['base']),
    en: notebookText(body['en']),
    fa: notebookText(body['fa']),
    hidden: {
      for (final key in body['hidden'] is List
          ? (body['hidden'] as List).whereType<String>()
          : const <String>[])
        key,
    },
    extra: [
      for (final row in notebookRows(body['extra']))
        if (notebookText(row['key']).isNotEmpty) row,
    ],
  );

  /// The key this template's records are stored under.
  final String key;

  /// The built-in it came from — its fields, its icon, its noun.
  final String base;

  /// The person's own name for it, when they gave one.
  final String en;
  final String fa;

  /// Field keys of the base this person keeps out of their way.
  final Set<String> hidden;

  /// Their own fields, each `{key, en, fa, input}`, appended after the
  /// built-in's own.
  final List<Map<String, Object?>> extra;

  bool get renamed => en.isNotEmpty || fa.isNotEmpty;

  Map<String, Object?> get body => {
    'v': 1,
    'base': base,
    if (key != base) 'key': key,
    if (en.isNotEmpty) 'en': en,
    if (fa.isNotEmpty) 'fa': fa,
    'hidden': hidden.toList(),
    'extra': extra,
  };
}

/// The custom inputs a person's own field may take. Kept to the plain ones:
/// a field a person makes themselves carries a line of text, a number, a day
/// or a choice — the structured kinds (rows, photos) belong to the built-ins
/// that know what to do with them.
const notebookCustomInputs = <(String, String, String)>[
  ('text', 'One line', 'یک سطر'),
  ('notes', 'Paragraph', 'متن بلند'),
  ('date', 'Date', 'تاریخ'),
  ('count', 'Number', 'عدد'),
  ('money', 'Amount', 'مبلغ'),
];

NotebookInput _notebookCustomInput(String raw) => switch (raw) {
  'notes' => NotebookInput.notes,
  'date' => NotebookInput.date,
  'count' => NotebookInput.count,
  'money' => NotebookInput.money,
  _ => NotebookInput.text,
};

/// The slug a made field is filed under: the English label, folded to the
/// characters a key may hold, numbered apart from anything already there.
String notebookTemplateFieldKey(
  String label, {
  required Set<String> taken,
}) {
  final slug = label
      .toLowerCase()
      .replaceAll(RegExp(r'[^a-z0-9]+'), '-')
      .replaceAll(RegExp(r'^-+|-+$'), '');
  var key = 'my-${slug.isEmpty ? 'field' : slug}';
  var n = 2;
  while (taken.contains(key)) {
    key = 'my-$slug-${n++}';
  }
  return key;
}

NotebookField _notebookCustomField(Map<String, Object?> row) => NotebookField(
  notebookText(row['key']),
  notebookText(row['en']),
  notebookText(row['fa']),
  input: _notebookCustomInput(notebookText(row['input'])),
);

/// Applies one stored settings record to the built-in it belongs to. A tweak
/// hides nothing a record already holds — the values stay, the field simply
/// stops asking; a duplicate is the same fields under the person's own name.
NotebookTemplate notebookEffectiveTemplate(
  NotebookTemplate base,
  NotebookTemplateSettings settings,
) {
  final fields = [
    for (final field in base.fields)
      if (!settings.hidden.contains(field.key)) field,
    for (final row in settings.extra) _notebookCustomField(row),
  ];
  return NotebookTemplate(
    base.number,
    settings.key,
    settings.en.isEmpty ? base.en : settings.en,
    settings.fa.isEmpty ? base.fa : settings.fa,
    titleKey: base.titleKey,
    fields: fields,
    dateKey: base.dateKey,
    statusKey: base.statusKey,
    finished: base.finished,
    ordered: base.ordered,
    orderAmounts: base.orderAmounts,
    repeatVisitFields: base.repeatVisitFields,
    retainHiddenInput: base.retainHiddenInput,
    icon: base.icon,
    noun: base.noun,
  );
}

/// Reads every stored settings record against a module's built-ins: the
/// tweaks land on the template they belong to, a duplicate becomes a template
/// of its own, and one whose base is gone (a module that changed its
/// built-ins) is quietly left out.
List<NotebookTemplate> notebookEffectiveTemplates(
  List<NotebookTemplate> builtIns,
  List<ModuleRecord> stored,
) {
  final byKey = {for (final template in builtIns) template.key: template};
  final templates = <NotebookTemplate>[...builtIns];
  final custom = <String, NotebookTemplateSettings>{};
  for (final record in stored) {
    final settings = NotebookTemplateSettings.of(record.id, record.body);
    if (settings.key == settings.base) {
      custom[settings.key] = settings;
    } else if (byKey.containsKey(settings.base)) {
      templates.add(
        notebookEffectiveTemplate(byKey[settings.base]!, settings),
      );
    }
  }
  return [
    for (final template in templates)
      _notebookWithSettings(template, custom[template.key]),
  ];
}

/// One template with its settings applied, or exactly what it was when the
/// person never made any.
NotebookTemplate _notebookWithSettings(
  NotebookTemplate template,
  NotebookTemplateSettings? settings,
) => settings == null ? template : notebookEffectiveTemplate(template, settings);

// ---------------------------------------------------------------------------
// Shareable text
// ---------------------------------------------------------------------------

/// The text a record becomes when it leaves the app: a clean, human summary
/// in the language the reader is reading, one line a field, only what was
/// actually written. An order becomes a receipt; an appointment, a card; a
/// book, its quotes. Amounts follow [hideAmounts].
String notebookShareText(
  NotebookTemplate template,
  Map<String, Object?> body, {
  required bool persian,
  bool hideAmounts = false,
}) {
  final buffer = StringBuffer();
  final title = template.title(body);
  if (title.isNotEmpty) {
    buffer
      ..write(persian ? template.fa : template.en)
      ..write('\n')
      ..write(title)
      ..write('\n');
  }
  String label(NotebookField field) =>
      persian ? field.fa : field.en;
  String value(NotebookField column, Object? raw) {
    if (column.input == NotebookInput.money) {
      final amount = notebookMoneyAmount(raw);
      if (amount == null) return '';
      return hideAmounts ? '••••' : _notebookShareMoney(amount);
    }
    if (column.input == NotebookInput.choice) {
      final option = column.options
          .where((option) => option.key == notebookText(raw))
          .firstOrNull;
      return option == null ? '' : (persian ? option.fa : option.en);
    }
    final text = notebookText(raw);
    if (text.isEmpty) return text;
    final day = notebookDay(raw);
    if (day != null) return notebookDateText(day);
    return text;
  }
  for (final field in template.fields) {
    if (field.key == template.titleKey) continue;
    if (!template.shows(field, body)) continue;
    if (field.input == NotebookInput.rows) {
      final rows = notebookRows(body[field.key]);
      if (rows.isEmpty) continue;
      buffer
        ..write(label(field))
        ..write(':\n');
      for (final (index, row) in rows.indexed) {
        buffer
          ..write(
            persian
                ? '  ${nexDigits('${index + 1}', persian: true)}. '
                : '  ${index + 1}. ',
          )
          ..write(
            [
              for (final column in field.columns)
                if (column.input == NotebookInput.checks)
                  if (row[column.key] is List &&
                      (row[column.key] as List).isNotEmpty)
                    '${label(column)}: ${persian ? column.options.map((option) => option.fa).join('، ') : column.options.map((option) => option.en).join(', ')}'
                  else
                    ''
                else if (value(column, row[column.key]).isNotEmpty)
                  '${label(column)}: ${value(column, row[column.key])}',
            ]
                .where((part) => part.isNotEmpty)
                .join(' · '),
          )
          ..write('\n');
      }
      continue;
    }
    if (field.input == NotebookInput.checks) {
      final selected = body[field.key];
      if (selected is! List || selected.isEmpty) continue;
      final picked = [
        for (final option in field.options)
          if (selected.contains(option.key))
            persian ? option.fa : option.en,
      ];
      buffer.write('${label(field)}: ${picked.join(persian ? '، ' : ', ')}\n');
      continue;
    }
    final raw = body[field.key];
    if (field.input == NotebookInput.money) {
      final amount = notebookMoneyAmount(raw);
      if (amount == null) continue;
      buffer.write(
        '${label(field)}: ${hideAmounts ? '••••' : _notebookShareMoney(amount)}\n',
      );
      continue;
    }
    if (field.input == NotebookInput.person) {
      final name = notebookText(raw);
      if (name.isEmpty) continue;
      buffer.write('${label(field)}: $name\n');
      continue;
    }
    final text = value(field, raw);
    if (text.isEmpty) continue;
    buffer.write('${label(field)}: $text\n');
  }
  // An order tells its money story last, the way the card on its record does:
  // total, paid, balance — or nothing, when it has no total to tell.
  if (template.orderAmounts) {
    final settlement = notebookOrderSettlement(body);
    final total = settlement.total;
    if (total != null) {
      final toman = hideAmounts ? '••••' : _notebookShareMoney(total);
      buffer.write('${persian ? 'مبلغ کل' : 'Total'}: $toman\n');
      if (settlement.balance case final balance?
          when balance != BigInt.zero) {
        final owed = hideAmounts ? '••••' : _notebookShareMoney(balance.abs());
        buffer.write(
          balance.isNegative
              ? '${persian ? 'بیش‌پرداخت' : 'Overpaid'}: $owed\n'
              : '${persian ? 'مانده' : 'Balance'}: $owed\n',
        );
      } else if (settlement.balance == BigInt.zero) {
        buffer.write(persian ? 'تسویه شد\n' : 'Paid in full\n');
      }
    }
  }
  return buffer.toString().trimRight();
}

/// Whole rials said as grouped tomans, for the lines a person sends out.
String _notebookShareMoney(BigInt rial) {
  final negative = rial.isNegative;
  final abs = rial.abs() ~/ BigInt.from(10);
  final whole = abs.toString().replaceAllMapped(
    RegExp(r'\B(?=(\d{3})+(?!\d))'),
    (_) => ',',
  );
  return '${negative ? '−' : ''}$whole';
}

// ---------------------------------------------------------------------------
// The shapes a family reads its records through
// ---------------------------------------------------------------------------

/// How far a book has been read: the current page against the whole, when
/// both are written. Null when the record does not say.
({int current, int total, double rate})? notebookReadingProgress(
  Map<String, Object?> body,
) {
  final current = _notebookWhole(body['currentPage']);
  final total = _notebookWhole(body['pages']);
  if (current == null || total == null || total <= 0) return null;
  return (
    current: current,
    total: total,
    rate: (current / total).clamp(0.0, 1.0).toDouble(),
  );
}

int? _notebookWhole(Object? raw) {
  final parsed = int.tryParse(notebookAscii(notebookText(raw)));
  return parsed != null && parsed >= 0 ? parsed : null;
}

/// Where a session stands in its course: its own number against the course's
/// length, when the notebook records one. Null when there is no course to
/// count.
({int current, int total, double rate})? notebookCourseProgress(
  Map<String, Object?> body,
  int? sessionNumber,
) {
  final total = _notebookWhole(body['courseSessions']);
  if (total == null || total <= 0 || sessionNumber == null) return null;
  return (
    current: sessionNumber,
    total: total,
    rate: (sessionNumber / total).clamp(0.0, 1.0).toDouble(),
  );
}

/// The recurring care a home notebook records: what to log on completion and
/// how the next due day is computed. Present when the template has the four
/// parts of a cycle — a history to log into, an interval, a unit and the next
/// day itself.
class NotebookRecurrence {
  const NotebookRecurrence({
    required this.historyKey,
    required this.everyKey,
    required this.unitKey,
    required this.nextKey,
  });

  final String historyKey;
  final String everyKey;
  final String unitKey;
  final String nextKey;
}

NotebookRecurrence? notebookRecurrence(NotebookTemplate template) {
  final keys = template.fields.map((field) => field.key).toSet();
  return keys.containsAll({'history', 'everyCount', 'everyUnit', 'nextDate'})
      ? const NotebookRecurrence(
          historyKey: 'history',
          everyKey: 'everyCount',
          unitKey: 'everyUnit',
          nextKey: 'nextDate',
        )
      : null;
}

/// The day a completed cycle lands on: every N days, weeks or months from
/// [from], with a month's month arithmetic rather than thirty fixed days.
DateTime notebookAdvanceDate(DateTime from, int every, String unit) =>
    switch (unit) {
      'week' => DateTime(
          from.year,
          from.month,
          from.day + every * 7,
        ),
      'month' => DateTime(from.year, from.month + every, from.day),
      'year' => DateTime(from.year + every, from.month, from.day),
      _ => DateTime(from.year, from.month, from.day + every),
    };

/// The moods a journal can carry, in the order they are offered, with their
/// colour shares. A mood is read from a record's `mood` field by key.
const notebookMoods = <(String, String, String)>[
  ('great', 'Great', 'عالی'),
  ('good', 'Good', 'خوب'),
  ('okay', 'Okay', 'قابل قبول'),
  ('low', 'Low', 'کم‌حال'),
  ('tough', 'Rough', 'سخت'),
];

String? notebookMoodOf(Map<String, Object?> body) {
  final mood = notebookText(body['mood']);
  return notebookMoods.any((entry) => entry.$1 == mood) ? mood : null;
}

/// The tags a journal entry carries: its `tags` line, split on commas and
/// trimmed, in the order they were written.
List<String> notebookTagsOf(Map<String, Object?> body) => [
  for (final part in notebookText(body['tags']).split(','))
    if (part.trim().isNotEmpty) part.trim(),
];

/// The touch-up cycle a salon's service asks for, in days: the presets the
/// editor offers when a visit is saved. A service that does not return on a
/// cycle (a one-off event) offers none.
const notebookFollowUpDays = <int>[21, 28, 42];
