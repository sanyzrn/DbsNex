import 'package:nex_data/nex_data.dart' show ModuleRecord;

import '../l10n/app_localizations.dart';
import '../platform/display_date.dart' show nexDigits, nexPad2, nexReadableDate;
import 'module_notebooks.dart';
import 'module_notebooks_custom.dart';
import 'nex_module_store.dart';

/// When before its own moment a notebook reminder rings.
enum NotebookReminderLead {
  /// At the moment itself — «در زمان خود».
  at(Duration.zero),

  /// An hour before — «۱ ساعت پیش».
  hour(Duration(hours: 1)),

  /// A day before — «۱ روز پیش».
  day(Duration(days: 1));

  const NotebookReminderLead(this.before);
  final Duration before;

  /// What the record stores: 'at', '1h' or '1d'.
  String get key => switch (this) {
    NotebookReminderLead.at => 'at',
    NotebookReminderLead.hour => '1h',
    NotebookReminderLead.day => '1d',
  };

  static NotebookReminderLead? byKey(String? raw) => switch (raw) {
    'at' => NotebookReminderLead.at,
    '1h' => NotebookReminderLead.hour,
    '1d' => NotebookReminderLead.day,
    _ => null,
  };

  NotebookWords get label => switch (this) {
    NotebookReminderLead.at => notebookWords('At its time', 'در زمان خود'),
    NotebookReminderLead.hour => notebookWords('1 hour before', '۱ ساعت پیش'),
    NotebookReminderLead.day => notebookWords('1 day before', '۱ روز پیش'),
  };
}

/// Nine in the morning: the clock a reminder takes when the notebook keeps
/// a day but the person never wrote a time on it. Not noon — a reminder for
/// a day without a clock is a question about that day, and it belongs to
/// the part of the day that still has some of it left.
const notebookReminderDefaultHour = 9;

/// The moment a record's reminder is measured from: the day of its date
/// field (the title's day where the title is the date, as a journal's is;
/// else the first due day the record still holds), with the clock of its
/// first time field — or the default hour where there is no clock to read.
/// `timed` is false for that default, so a notification never claims a time
/// the person never wrote. Null when the record keeps no day at all.
///
/// A day the record was dated by that has already passed does not ring for
/// itself (2.9.18): the moment moves to the first due day still ahead — the
/// follow-up a completed visit stands for — so a reminder follows the
/// record's next moment, never a day that is gone.
({DateTime at, bool timed})? notebookReminderMoment(
  NotebookTemplate template,
  Map<String, Object?> body, {
  DateTime? now,
}) {
  final clock = now ?? DateTime.now();
  final today = DateTime(clock.year, clock.month, clock.day);
  final dated = template.dateKey;
  DateTime? day = dated == null ? null : notebookDay(body[dated]);
  day ??= notebookDay(body[notebookTitleDateKey(template) ?? '']);
  if (day == null) {
    for (final field in template.fields) {
      if (!field.due) continue;
      day = notebookDay(body[field.key]);
      if (day != null) break;
    }
  }
  if (day != null && day.isBefore(today)) {
    DateTime? ahead;
    for (final field in template.fields) {
      if (!field.due) continue;
      final candidate = notebookDay(body[field.key]);
      if (candidate == null || candidate.isBefore(today)) continue;
      if (ahead == null || candidate.isBefore(ahead)) ahead = candidate;
    }
    day = ahead ?? day;
  }
  if (day == null) return null;
  var hour = notebookReminderDefaultHour;
  var minute = 0;
  var timed = false;
  for (final field in template.fields) {
    if (field.input != NotebookInput.time) continue;
    final match = RegExp(r'^(\d{1,2}):(\d{2})$')
        .firstMatch(notebookAscii(notebookText(body[field.key])));
    if (match == null) continue;
    hour = int.parse(match[1]!);
    minute = int.parse(match[2]!);
    timed = true;
    break;
  }
  return (
    at: DateTime(day.year, day.month, day.day, hour, minute),
    timed: timed,
  );
}

/// The reminders a record stands for: its own moment, taken back by the lead
/// the person chose. Archived records, finished ones, and records with no
/// moment stand for nothing, and a lead already past is skipped exactly as
/// the cheques skip theirs — a missed lead is not replaced by one that lies
/// about when it rings.
List<({NotebookReminderLead lead, DateTime at})> notebookReminderPlan(
  NotebookTemplate template,
  Map<String, Object?> body, {
  DateTime? now,
}) {
  final clock = now ?? DateTime.now();
  if (body['remind'] != true || body['archived'] == true) return const [];
  if (template.complete(body)) return const [];
  final lead =
      NotebookReminderLead.byKey(notebookText(body['reminderLead'])) ??
      NotebookReminderLead.at;
  final moment = notebookReminderMoment(template, body, now: clock);
  if (moment == null) return const [];
  final at = moment.at.subtract(lead.before);
  if (!at.isAfter(clock)) return const [];
  return [(lead: lead, at: at)];
}

/// The key a notebook reminder is kept under: `{kind}:{record}:{lead}` — the
/// kind the platform's own reconciliation already knows how to follow, so
/// an archived page's reminders fall away with it even when the notebook
/// never speaks again.
String notebookReminderKey(
  String recordId,
  NotebookReminderLead lead, {
  String kind = 'page',
}) => '$kind:$recordId:${lead.key}';

bool _isNotebookReminderKey(
  String id,
  String recordId, {
  String kind = 'page',
}) =>
    id.startsWith('$kind:$recordId:') &&
    NotebookReminderLead.byKey(id.substring('$kind:$recordId:'.length)) != null;

/// What the notification says — the notebook's own name, the record's own
/// title, the day on the wall, and the clock only if the person wrote one.
/// An amount never rides along: a reminder that names a figure is a
/// reminder readable over a shoulder.
String notebookReminderText(
  NotebookTemplate template,
  Map<String, Object?> body, {
  required bool persian,
  bool? solar,
}) {
  final moment = notebookReminderMoment(template, body);
  final title = template.title(body);
  final parts = <String>[
    persian ? template.fa : template.en,
    if (title.isNotEmpty) title,
    if (moment != null)
      nexReadableDate(
        DateTime(moment.at.year, moment.at.month, moment.at.day),
        persian: persian,
        solar: solar ?? persian,
      ),
    if (moment != null && moment.timed)
      nexDigits(
        '${nexPad2(moment.at.hour)}:${nexPad2(moment.at.minute)}',
        persian: persian,
      ),
  ];
  return parts.join(' · ');
}

/// Puts a record's reminders in step with what it now is: the plan its body
/// stands for is set, and every notebook reminder of this record that is no
/// longer in it is taken away — cleared when the person's own save did it,
/// withdrawn when upkeep did, so a notice already in the shade stays. The
/// source is the record itself, so the platform's reconciliation keeps
/// holding the ring: an archived page loses its reminders without the
/// notebook saying a word.
Future<bool> armNotebookReminders(
  NexModuleStore store,
  NotebookTemplate template,
  ModuleRecord record,
  AppLocalizations l10n, {
  bool upkeep = false,
  List<ModuleRecord>? existing,
  DateTime? now,
}) async {
  final plan = notebookReminderPlan(template, record.body, now: now);
  final alarms = existing ?? await store.list('__reminder');
  final kind = record.kind.isEmpty ? 'page' : record.kind;
  final manualKey = '$kind:${record.id}';
  final hasManual = alarms.any((alarm) => alarm.id == manualKey);
  final existingAutoKeys = {
    for (final alarm in alarms)
      if (_isNotebookReminderKey(alarm.id, record.id, kind: kind)) alarm.id,
  };
  final plannedByKey = {
    for (final alarm in plan)
      notebookReminderKey(record.id, alarm.lead, kind: kind): alarm,
  };
  var ok = true;
  final failedNewKeys = <String>[];
  // Phase 1: schedule replacement automatic alarms BEFORE clearing any existing
  // manual or automatic alarm so a scheduling failure (e.g. denied permission
  // or OS rejection) preserves what the person already had armed.
  for (final entry in plannedByKey.entries) {
    final key = entry.key;
    final planned = entry.value;
    bool scheduled;
    try {
      scheduled = await store.setReminder(
        key,
        sourceKind: kind,
        sourceId: record.id,
        at: planned.at,
        // The notebook's own name is the title — the notification shade
        // says which planner is calling, and the module's name would say
        // the app instead.
        title: l10n.localeName.startsWith('fa') ? template.fa : template.en,
        body: notebookReminderText(
          template,
          record.body,
          persian: l10n.localeName.startsWith('fa'),
          solar: store.solarCalendar,
        ),
      );
    } catch (_) {
      scheduled = false;
    }
    if (!scheduled) {
      ok = false;
      if (!existingAutoKeys.contains(key)) {
        failedNewKeys.add(key);
      }
    }
  }
  // Phase 2: if scheduling failed, keep the existing manual and prior
  // automatic alarms intact and clean up any orphaned failed intents.
  if (!ok) {
    for (final key in failedNewKeys) {
      try {
        await store.withdrawReminder(key);
      } catch (_) {}
    }
    return false;
  }
  // When an explicit save arms an automatic lead reminder, clear any manual
  // custom reminder on the same page so the person does not receive duplicate
  // notifications for one record.
  if (!upkeep && plan.isNotEmpty && hasManual) {
    await store.clearReminder(manualKey);
  }
  for (final key in existingAutoKeys) {
    if (plannedByKey.containsKey(key)) continue;
    if (upkeep) {
      await store.withdrawReminder(key);
    } else {
      await store.clearReminder(key);
    }
  }
  return true;
}

/// Keeps every page of every notebook of this module in step with its own
/// reminders — the keepUp pass: the app started, or came back to the front,
/// and the reminders a page stands for are armed again from the body it has
/// now, while ones whose moment has passed or whose "remind" was turned
/// off are quietly withdrawn. Personalized templates are read like any
/// other, because the pass resolves them through the stored list.
Future<bool> renewNotebookReminders(
  NexModuleStore store,
  List<NotebookTemplate> builtIn,
  AppLocalizations l10n,
) async {
  final templates = await notebookEffectiveTemplates(builtIn, store);
  final byKey = {for (final template in templates) template.key: template};
  final alarms = await store.list('__reminder');
  var ok = true;
  for (final page in await store.list('page')) {
    final template = byKey[page.body['template']];
    if (template == null) continue;
    ok =
        await armNotebookReminders(
          store,
          template,
          page,
          l10n,
          upkeep: true,
          existing: alarms,
        ) &&
        ok;
  }
  return ok;
}
