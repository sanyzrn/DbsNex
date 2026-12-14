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
/// a day but the person never wrote a time on it.
const notebookReminderDefaultHour = 9;

/// One remindable date target on a record (either a specific due field or the
/// record's primary date).
typedef NotebookReminderTarget = ({
  String? fieldKey,
  NotebookWords? label,
  DateTime at,
  bool timed,
});

/// One concrete alarm derived from a [NotebookReminderTarget] and lead.
typedef NotebookReminderScheduled = ({
  String? fieldKey,
  NotebookWords? label,
  NotebookReminderLead lead,
  DateTime at,
  DateTime targetAt,
  bool timed,
});

/// Visible due fields on [template] that can be reminded independently.
List<NotebookField> notebookReminderDueFields(NotebookTemplate template) => [
  for (final field in template.fields)
    if (field.due && !field.hidden) field,
];

/// Which due fields are selected for reminding on [body]. When `reminderFields`
/// is absent, all visible due fields are selected by default.
Set<String> notebookSelectedReminderFields(
  NotebookTemplate template,
  Map<String, Object?> body,
) {
  final dueKeys = {
    for (final field in notebookReminderDueFields(template)) field.key,
  };
  final raw = body['reminderFields'];
  if (raw is List) {
    return {
      for (final item in raw)
        if (item is String && dueKeys.contains(item)) item,
    };
  }
  return dueKeys;
}

({int hour, int minute, bool timed}) _reminderClock(
  NotebookTemplate template,
  Map<String, Object?> body,
) {
  for (final field in template.fields) {
    if (field.input != NotebookInput.time) continue;
    final match = RegExp(r'^(\d{1,2}):(\d{2})$')
        .firstMatch(notebookAscii(notebookText(body[field.key])));
    if (match == null) continue;
    return (
      hour: int.parse(match[1]!),
      minute: int.parse(match[2]!),
      timed: true,
    );
  }
  return (hour: notebookReminderDefaultHour, minute: 0, timed: false);
}

/// All active reminder targets for [body].
///
/// A recording/entry date (`template.dateKey`) that is today or in the past
/// never suppresses upcoming `due: true` dates (e.g. recording today's
/// measurement in Tailoring keeps both fitting and delivery reminders alive).
/// A strictly future `dateKey` (e.g. a future booked visit) remains the active
/// target; when no upcoming due date exists, `dateKey` is still used as before.
List<NotebookReminderTarget> notebookReminderTargets(
  NotebookTemplate template,
  Map<String, Object?> body, {
  DateTime? now,
  bool respectSelection = true,
}) {
  final clock = now ?? DateTime.now();
  final today = DateTime(clock.year, clock.month, clock.day);
  final (:hour, :minute, :timed) = _reminderClock(template, body);
  NotebookReminderTarget makeTarget(
    DateTime day, {
    String? fieldKey,
    NotebookWords? label,
  }) => (
    fieldKey: fieldKey,
    label: label,
    at: DateTime(day.year, day.month, day.day, hour, minute),
    timed: timed,
  );

  if (notebookRecordDone(template, body)) return const [];

  final dueFields = notebookReminderDueFields(template);
  final selectedDue = respectSelection && dueFields.length > 1
      ? notebookSelectedReminderFields(template, body)
      : {for (final field in dueFields) field.key};

  if (selectedDue.isEmpty && dueFields.length > 1) return const [];

  final upcomingDues = <NotebookReminderTarget>[];
  final allDues = <NotebookReminderTarget>[];
  for (final field in dueFields) {
    if (!selectedDue.contains(field.key) ||
        notebookDueFieldDone(template, field.key, body)) {
      continue;
    }
    final day = notebookDay(body[field.key]);
    if (day == null) continue;
    final target = makeTarget(day, fieldKey: field.key, label: field.label);
    allDues.add(target);
    if (!day.isBefore(today)) upcomingDues.add(target);
  }
  upcomingDues.sort((a, b) => a.at.compareTo(b.at));
  allDues.sort((a, b) => a.at.compareTo(b.at));

  var datedKey = template.dateKey;
  var datedDay = datedKey == null ? null : notebookDay(body[datedKey]);
  if (datedDay == null) {
    datedKey = notebookTitleDateKey(template);
    datedDay = datedKey == null ? null : notebookDay(body[datedKey]);
  }
  final datedIsDue =
      datedKey != null && dueFields.any((f) => f.key == datedKey);

  // A strictly future primary date (e.g. a future booked visit) rings first.
  if (datedDay != null && !datedIsDue && datedDay.isAfter(today)) {
    return [makeTarget(datedDay, fieldKey: datedKey)];
  }
  // Real due dates on/after today take precedence over a recording date <= today.
  if (upcomingDues.isNotEmpty) return upcomingDues;
  if (datedDay != null && !datedIsDue) {
    return [makeTarget(datedDay, fieldKey: datedKey)];
  }
  if (allDues.isNotEmpty) return allDues;
  return const [];
}

/// The earliest remindable moment for [body], or null when none exists.
({DateTime at, bool timed})? notebookReminderMoment(
  NotebookTemplate template,
  Map<String, Object?> body, {
  DateTime? now,
}) {
  final targets = notebookReminderTargets(template, body, now: now);
  if (targets.isEmpty) return null;
  final first = targets.first;
  return (at: first.at, timed: first.timed);
}

/// Concrete future alarms for [body], one independent entry per selected due
/// target whose lead time is still in the future.
List<NotebookReminderScheduled> notebookReminderSchedule(
  NotebookTemplate template,
  Map<String, Object?> body, {
  DateTime? now,
}) {
  final clock = now ?? DateTime.now();
  if (body['remind'] != true || body['archived'] == true) return const [];
  if (notebookRecordDone(template, body)) return const [];
  final lead =
      NotebookReminderLead.byKey(notebookText(body['reminderLead'])) ??
      NotebookReminderLead.at;
  final targets = notebookReminderTargets(template, body, now: clock);
  return [
    for (final target in targets)
      if (target.at.subtract(lead.before).isAfter(clock))
        (
          fieldKey: target.fieldKey,
          label: target.label,
          lead: lead,
          at: target.at.subtract(lead.before),
          targetAt: target.at,
          timed: target.timed,
        ),
  ];
}

/// The reminders a record stands for: each active target taken back by the
/// chosen lead, skipping any lead already in the past.
List<({NotebookReminderLead lead, DateTime at})> notebookReminderPlan(
  NotebookTemplate template,
  Map<String, Object?> body, {
  DateTime? now,
}) => [
  for (final item in notebookReminderSchedule(template, body, now: now))
    (lead: item.lead, at: item.at),
];

/// The key a notebook reminder is kept under: `{kind}:{record}:{lead}` for
/// single-target templates, or `{kind}:{record}:{fieldKey}:{lead}` when a
/// template has multiple independent due dates.
String notebookReminderKey(
  String recordId,
  NotebookReminderLead lead, {
  String kind = 'page',
  String? fieldKey,
}) => fieldKey == null || fieldKey.isEmpty
    ? '$kind:$recordId:${lead.key}'
    : '$kind:$recordId:$fieldKey:${lead.key}';

bool _isNotebookReminderKey(
  String id,
  String recordId, {
  String kind = 'page',
}) {
  final prefix = '$kind:$recordId:';
  if (!id.startsWith(prefix)) return false;
  final tail = id.substring(prefix.length);
  if (NotebookReminderLead.byKey(tail) != null) return true;
  final sep = tail.lastIndexOf(':');
  return sep > 0 &&
      !tail.substring(0, sep).contains(':') &&
      NotebookReminderLead.byKey(tail.substring(sep + 1)) != null;
}

/// Clears every automatic notebook reminder for [recordId] (both legacy
/// 3-part keys and multi-due 4-part keys).
Future<void> clearNotebookAutoReminders(
  NexModuleStore store,
  String recordId, {
  String kind = 'page',
}) async {
  final alarms = await store.list('__reminder');
  for (final alarm in alarms) {
    if (_isNotebookReminderKey(alarm.id, recordId, kind: kind)) {
      await store.clearReminder(alarm.id);
    }
  }
}

/// What the notification says — the notebook's own name, the record's own
/// title, the due field label (when present), the day on the wall, and the
/// clock only if the person wrote one.
String notebookReminderText(
  NotebookTemplate template,
  Map<String, Object?> body, {
  required bool persian,
  bool? solar,
  DateTime? now,
  NotebookReminderTarget? target,
}) {
  final resolved =
      target ??
      switch (notebookReminderTargets(template, body, now: now)) {
        [final first, ...] => first,
        _ => null,
      };
  final title = template.title(body);
  final label = resolved?.label;
  final parts = <String>[
    persian ? template.fa : template.en,
    if (title.isNotEmpty) title,
    if (label != null) persian ? label.fa : label.en,
    if (resolved != null)
      nexReadableDate(
        DateTime(resolved.at.year, resolved.at.month, resolved.at.day),
        persian: persian,
        solar: solar ?? persian,
      ),
    if (resolved != null && resolved.timed)
      nexDigits(
        '${nexPad2(resolved.at.hour)}:${nexPad2(resolved.at.minute)}',
        persian: persian,
      ),
  ];
  return parts.join(' · ');
}

/// Puts a record's reminders in step with what it now is: schedules every
/// active target independently, clears/withdraws stale automatic reminders,
/// and clears/withdraws any manual custom reminder on archive or when an
/// explicit save arms an automatic reminder.
Future<bool> armNotebookReminders(
  NexModuleStore store,
  NotebookTemplate template,
  ModuleRecord record,
  AppLocalizations l10n, {
  bool upkeep = false,
  List<ModuleRecord>? existing,
  DateTime? now,
}) async {
  final schedule = notebookReminderSchedule(template, record.body, now: now);
  final multiDue = notebookReminderDueFields(template).length > 1;
  final alarms = existing ?? await store.list('__reminder');
  final kind = record.kind.isEmpty ? 'page' : record.kind;
  final manualKey = '$kind:${record.id}';
  final hasManual = alarms.any((alarm) => alarm.id == manualKey);
  final existingAuto = {
    for (final alarm in alarms)
      if (_isNotebookReminderKey(alarm.id, record.id, kind: kind))
        alarm.id: alarm,
  };
  final plannedByKey = {
    for (final item in schedule)
      notebookReminderKey(
        record.id,
        item.lead,
        kind: kind,
        fieldKey: multiDue ? item.fieldKey : null,
      ): item,
  };
  final persian = l10n.localeName.startsWith('fa');
  final templateTitle = persian ? template.fa : template.en;
  final customBookName = store.notebookBookName?.trim();
  final notificationTitle = customBookName != null && customBookName.isNotEmpty
      ? customBookName
      : templateTitle;
  // Try new keys before touching any existing alarms. Until every target is
  // armed, keep the manual alarm and older automatic plan intact.
  final attempted = <String>[];
  final ordered = [
    ...plannedByKey.entries.where((e) => !existingAuto.containsKey(e.key)),
    ...plannedByKey.entries.where((e) => existingAuto.containsKey(e.key)),
  ];
  for (final entry in ordered) {
    final key = entry.key;
    final planned = entry.value;
    attempted.add(key);
    bool scheduled;
    try {
      scheduled = await store.setReminder(
        key,
        sourceKind: kind,
        sourceId: record.id,
        at: planned.at,
        title: notificationTitle,
        body: notebookReminderText(
          template,
          record.body,
          persian: persian,
          solar: store.solarCalendar,
          now: now,
          target: (
            fieldKey: planned.fieldKey,
            label: multiDue ? planned.label : null,
            at: planned.targetAt,
            timed: planned.timed,
          ),
        ),
      );
    } catch (_) {
      scheduled = false;
    }
    if (!scheduled) {
      for (final attemptedKey in attempted.reversed) {
        try {
          final previous = existingAuto[attemptedKey];
          if (previous == null) {
            await store.withdrawReminder(attemptedKey);
            continue;
          }
          final previousAt = DateTime.tryParse(
            notebookText(previous.body['at']),
          );
          if (previousAt == null ||
              !previousAt.isAfter(now ?? DateTime.now())) {
            continue;
          }
          await store.setReminder(
            attemptedKey,
            sourceKind: kind,
            sourceId: record.id,
            at: previousAt,
            title: notebookText(previous.body['title']),
            body: notebookText(previous.body['body']),
          );
        } catch (_) {
          // Best effort if the platform is now refusing reminders entirely.
        }
      }
      return false;
    }
  }
  if (hasManual &&
      (record.body['archived'] == true || (!upkeep && schedule.isNotEmpty))) {
    if (upkeep) {
      await store.withdrawReminder(manualKey);
    } else {
      await store.clearReminder(manualKey);
    }
  }
  for (final key in existingAuto.keys) {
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
/// reminders — the keepUp pass.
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
